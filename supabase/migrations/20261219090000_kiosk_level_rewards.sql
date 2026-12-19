begin;
-- 024 (P44a, J3 und J4): Kiosk mit den Preisen der PWA und Münzen für jeden
-- Level-Aufstieg. Regeln, Vertrag und Abweichungen von der PWA:
-- docs/rebuild/p44-kiosk.md.
--
-- Rein additiv zum Vertrag in public: drei neue Funktionen (get_kiosk,
-- buy_cosmetic_item, get_my_level_rewards). Keine bestehende Signatur ändert
-- sich. Neu im Schema: die Levelkurve, die Preise und ein dritter Anlass für
-- Belohnungen neben Einreichungen und Rätseln, nämlich „Level erreicht“.

-- 1. Levelkurve ------------------------------------------------------------
-- Bisher kannte nur die App die Kurve (lib/features/progression/domain/level.dart).
-- Wer Münzen für ein Level zahlt, muss sie auf dem Server kennen. Werte aus
-- storage.jsx:335-346 der PWA (Stand 25.10.2026).
create table private.levels (
 level smallint primary key check(level between 1 and 100),
 min_xp bigint not null unique check(min_xp>=0),
 check((level=1)=(min_xp=0))
);
alter table private.levels enable row level security;
revoke all on private.levels from public,anon,authenticated,service_role,fact_runtime;
grant select on private.levels to fact_runtime;
create policy runtime_level_read on private.levels for select to fact_runtime using(true);
insert into private.levels(level,min_xp) values(1,0),(2,50),(3,120),(4,220),(5,350),(6,520),(7,750),(8,1050),(9,1450),(10,2000);

create function private.level_for_xp(p_xp bigint) returns smallint language sql stable security invoker set search_path='' as $$
 select coalesce(max(l.level),1)::smallint from private.levels l where l.min_xp<=greatest(coalesce(p_xp,0),0)
$$;
revoke execute on function private.level_for_xp(bigint) from public,anon,authenticated,service_role;
grant execute on function private.level_for_xp(bigint) to fact_runtime;

-- 2. Anlass „Level erreicht“ -----------------------------------------------
-- Ein Anlass je Level (level_2 bis level_10), jeder mit eigener Regel. So
-- bleibt die Prüfung aus 20261216110000 wörtlich wahr: der gebuchte Betrag ist
-- der Betrag der Regel, auf die der Anspruch zeigt. Ein Level zahlt keine XP
-- und keine Punkte, sonst löste eine Belohnung die nächste aus.
alter table private.reward_causes drop constraint reward_causes_source_kind_check;
alter table private.reward_causes add constraint reward_causes_source_kind_check check(source_kind in ('submission','puzzle','level'));
alter table private.reward_causes drop constraint reward_causes_command_name_check;
alter table private.reward_causes add constraint reward_causes_command_name_check check(
 (source_kind='submission' and command_name in ('save_submission','transition_submission','approve_new_fact_submission')) or
 (source_kind='puzzle' and command_name='submit_puzzle_answer') or
 (source_kind='level' and command_name='reach_level' and code ~ '^level_[0-9]{1,3}$'));
alter table private.reward_causes drop constraint reward_causes_enabled_check;
alter table private.reward_causes add constraint reward_causes_enabled_check check(not enabled or source_kind in ('puzzle','level'));

-- Ein Level hat keinen eigenen Befehl: es wird erreicht, während collect_fact
-- oder ein anderer Weg XP bucht, und die Quittung dieses Befehls entsteht erst
-- danach. Die Operation bleibt deshalb leer, und nur hier.
alter table private.reward_sources drop constraint reward_sources_source_kind_check;
alter table private.reward_sources add column level smallint references private.levels on delete restrict;
alter table private.reward_sources alter column command_operation drop not null;
alter table private.reward_sources add constraint reward_sources_source_kind_check check(
 (source_kind='submission' and submission_id is not null and puzzle_id is null and level is null and command_operation is not null) or
 (source_kind='puzzle' and submission_id is null and puzzle_id is not null and level is null and command_operation is not null) or
 (source_kind='level' and submission_id is null and puzzle_id is null and level is not null and command_operation is null));
-- Je Konto und Level höchstens ein Anlass, also höchstens eine Zahlung.
alter table private.reward_sources add constraint reward_source_level_once unique(cause_code,level,command_actor);
create index reward_source_level_fk on private.reward_sources(level) where level is not null;

alter table private.reward_cause_versions drop constraint reward_cause_versions_active_check;
alter table private.reward_cause_versions add constraint reward_cause_versions_active_check check(
 not active or (cause_code='puzzle_solved' and (coins>0 or xp>0 or score>0)) or (cause_code ~ '^level_[0-9]{1,3}$' and coins>0));
alter table private.reward_cause_versions add constraint reward_cause_versions_level_coins_only check(cause_code !~ '^level_[0-9]{1,3}$' or (xp=0 and score=0));

-- Ein Anlass ist ein Level, wenn es ihn in der Kurve gibt. Die Laufzeitrolle
-- liest private.reward_causes nicht, deshalb diese Prüfung statt eines Joins.
create function private.is_level_cause(p_code text) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from private.levels l where l.level>=2 and 'level_'||l.level::text=p_code)
$$;
revoke execute on function private.is_level_cause(text) from public,anon,authenticated,service_role;
grant execute on function private.is_level_cause(text) to fact_runtime;

-- Wie configure_puzzle_reward_rule, je Level. Nur vertrauenswürdiges SQL; 0
-- schaltet die Zahlung für dieses Level aus.
create function private.configure_level_reward_rule(p_level smallint,p_coins bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare cause text; c private.reward_cause_current; new_rule private.reward_cause_versions; next_version bigint; args jsonb; args_hash text; previous private.reward_config_commands; result jsonb;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if p_level is null or p_level<2 or not exists(select 1 from private.levels where level=p_level) then raise exception using errcode='22023',message='existing level from 2 required'; end if;
 if p_coins is null or p_coins<0 then raise exception using errcode='22023',message='nonnegative coins required'; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='configuration reason required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 cause:='level_'||p_level::text;
 args:=jsonb_build_object('cause',cause,'coins',p_coins,'xp',0,'score',0,'expected_version',p_expected_version,'reason',p_reason);
 args_hash:=encode(sha256(convert_to(args::text,'UTF8')),'hex');
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.config.'||cause,0));
 select * into previous from private.reward_config_commands where operation_id=p_operation;
 if found then
  if previous.payload_hash is distinct from args_hash then raise exception using errcode='22023',message='configuration operation payload conflict'; end if;
  return previous.result;
 end if;
 select * into c from private.reward_cause_current where cause_code=cause for update;
 if (found and c.version is distinct from p_expected_version) or (not found and p_expected_version is distinct from 0::bigint) then
  raise exception using errcode='40001',message='reward configuration version conflict'; end if;
 select coalesce(max(version),0)+1 into next_version from private.reward_cause_versions where cause_code=cause;
 insert into private.reward_cause_versions(cause_code,version,coins,xp,score,active) values(cause,next_version,p_coins,0,0,p_coins>0) returning * into new_rule;
 insert into private.reward_cause_current(cause_code,rule_version_id,version) values(cause,new_rule.id,1)
 on conflict(cause_code) do update set rule_version_id=excluded.rule_version_id,version=reward_cause_current.version+1 returning * into c;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('configure_reward','reward_cause_version',new_rule.id::text,p_reason,p_operation,jsonb_build_object('reason',cause,'rule_version',new_rule.version,'config_version',c.version,'coins',p_coins,'xp',0,'score',0,'active',new_rule.active,'database_role',current_user));
 result:=jsonb_build_object('operation_id',p_operation,'rule_id',new_rule.id,'rule_version',new_rule.version,'config_version',c.version,'coins',new_rule.coins,'xp',0,'score',0,'active',new_rule.active);
 insert into private.reward_config_commands(operation_id,payload_hash,result) values(p_operation,args_hash,result);
 return result;
end $$;
revoke execute on function private.configure_level_reward_rule(smallint,bigint,bigint,text,uuid) from public,anon,authenticated,service_role,fact_runtime;

insert into private.reward_causes(code,source_kind,command_name,description,enabled)
select 'level_'||level::text,'level','reach_level','Level '||level::text||' reached, once per account',true from private.levels where level>=2;
-- Beträge aus FACT_LEVEL_REWARDS, storage.jsx:350 der PWA.
select private.configure_level_reward_rule(v.level::smallint,v.coins,0,'J4: level-up coins as in the PWA (owner decision 2026-12-15)',('70000000-0000-4000-8000-0000000440'||lpad(v.level::text,2,'0'))::uuid)
from (values(2,50),(3,100),(4,150),(5,200),(6,300),(7,400),(8,500),(9,750),(10,1000)) v(level,coins) order by v.level;

-- Die Prüfungen aus 20261216110000, um das Level erweitert. Die Zweige für
-- Einreichungen und Rätsel sind wortgleich.
create or replace function private.validate_reward_source() returns trigger language plpgsql security invoker set search_path='' as $$
declare receipt private.command_receipts;
begin
 if new.source_kind='level' then
  -- Die Laufzeitrolle zahlt beim XP-Zuwachs, postgres in der Nachzahlung unten.
  if current_user not in ('fact_runtime','postgres') then raise exception using errcode='42501',message='level sources come from the server only'; end if;
  if new.command_name is distinct from 'reach_level' or new.cause_code is distinct from 'level_'||new.level::text then
   raise exception using errcode='23514',message='level source must name its own level'; end if;
  if not exists(select 1 from app.progress_totals t join private.levels l on l.level=new.level where t.user_id=new.command_actor and t.xp>=l.min_xp) then
   raise exception using errcode='23514',message='source must match a level the account has reached'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
 if new.source_kind='puzzle' then
  if current_user<>'fact_runtime' then raise exception using errcode='42501',message='puzzle sources come from submit_puzzle_answer only'; end if;
  if not exists(select 1 from app.puzzle_attempts a where a.user_id=new.command_actor and a.puzzle_id=new.puzzle_id and a.operation_id=new.command_operation and a.correct) then
   raise exception using errcode='23514',message='source must match a solved puzzle of the same command'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted source registration only'; end if;
 select * into receipt from private.command_receipts where actor_id=new.command_actor and operation_id=new.command_operation;
 if not found or receipt.command is distinct from new.command_name or
 receipt.result->'data'->>'submission_id' is distinct from new.submission_id::text then
  raise exception using errcode='23514',message='source must match a server receipt and concrete submission';
 end if;
 new.created_at:=clock_timestamp(); return new;
end $$;
create or replace function private.reward_cause_activation_pending() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if new.cause_code is distinct from 'puzzle_solved' and not private.is_level_cause(new.cause_code) then
  raise exception using errcode='0A000',message='new reward causes require an explicitly approved domain validator and activation'; end if;
 perform 1 from private.reward_sources s where s.id=new.source_id and s.cause_code=new.cause_code and s.command_actor=new.user_id;
 if not found then raise exception using errcode='23514',message='claim must belong to the account that solved the puzzle'; end if;
 perform 1 from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.cause_code=new.cause_code and c.rule_version_id=new.rule_version_id and r.active for share of c;
 if not found then raise exception using errcode='23514',message='claim must bind the current active rule'; end if;
 new.created_at:=clock_timestamp(); return new;
end $$;
create or replace function private.guard_cause_journal() returns trigger language plpgsql security invoker set search_path='' as $$
declare rule private.reward_cause_versions; entry jsonb;
begin
 if new.cause_claim_id is null then return new; end if;
 select r.* into rule from private.reward_cause_claims c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.id=new.cause_claim_id and c.user_id=new.user_id and (c.cause_code='puzzle_solved' or private.is_level_cause(c.cause_code));
 if not found then raise exception using errcode='0A000',message='generic reward journal writer not activated'; end if;
 entry:=to_jsonb(new);
 if (tg_table_name='wallet_entries' and (entry->>'coin_delta')::bigint is distinct from rule.coins) or
 (tg_table_name='progress_entries' and ((entry->>'xp_delta')::bigint,(entry->>'score_delta')::bigint) is distinct from (rule.xp,rule.score)) then
  raise exception using errcode='23514',message='journal amount must match the claimed rule'; end if;
 return new;
end $$;

alter policy runtime_reward_source on private.reward_sources using(command_actor=(select private.request_actor()))
 with check(command_actor=(select private.request_actor()) and source_kind in ('puzzle','level'));

-- Zahlt jedes erreichte Level, das das Konto noch nicht bekommen hat, in
-- aufsteigender Reihenfolge. Wer mehrere Level auf einmal überspringt oder
-- schon vor dieser Migration oben war, bekommt jedes genau einmal.
create function private.pay_level_rewards(p_user uuid) returns bigint language plpgsql security invoker set search_path='' as $$
declare total_xp bigint; lv record; v_source uuid; v_claim uuid; paid bigint:=0;
begin
 if p_user is null then return 0; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||p_user::text,0));
 select t.xp into total_xp from app.progress_totals t where t.user_id=p_user;
 if not found then return 0; end if;
 for lv in
  select l.level,r.id as rule_id,r.coins from private.levels l
  join private.reward_cause_current c on c.cause_code='level_'||l.level::text
  join private.reward_cause_versions r on r.id=c.rule_version_id and r.active
  where l.level>=2 and l.min_xp<=total_xp
   and not exists(select 1 from private.reward_sources s where s.cause_code='level_'||l.level::text and s.command_actor=p_user)
  order by l.level
 loop
  insert into private.reward_sources(cause_code,source_kind,level,command_name,command_actor)
  values('level_'||lv.level::text,'level',lv.level,'reach_level',p_user) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id)
  values(p_user,'level_'||lv.level::text,v_source,lv.rule_id) returning id into v_claim;
  insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(p_user,'reward','level_up:'||lv.level::text,v_claim,lv.coins);
  insert into app.wallet_balances(user_id,coin_balance) values(p_user,lv.coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
  paid:=paid+lv.coins;
 end loop;
 return paid;
end $$;
revoke execute on function private.pay_level_rewards(uuid) from public,anon,authenticated,service_role;
grant execute on function private.pay_level_rewards(uuid) to fact_runtime;

-- Ausgelöst dort, wo XP entstehen: jede Server-Funktion, die app.progress_totals
-- erhöht (heute collect_fact und submit_puzzle_answer), läuft
-- als fact_runtime für das Konto im Token. Schreibt postgres von Hand, zahlt
-- der nächste Zuwachs über eine Server-Funktion nach.
create function private.progress_level_rewards() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if current_user<>'fact_runtime' then return null; end if;
 if new.user_id is distinct from private.request_actor() then return null; end if;
 if tg_op='UPDATE' and new.xp<=old.xp then return null; end if;
 perform private.pay_level_rewards(new.user_id);
 return null;
end $$;
revoke execute on function private.progress_level_rewards() from public,anon,authenticated,service_role,fact_runtime;
create trigger progress_level_rewards after insert or update of xp on app.progress_totals for each row execute function private.progress_level_rewards();

-- Einmalige Nachzahlung für Konten, die ihr Level schon vor dieser Migration
-- erreicht hatten (J4, wie app.jsx:297-316 der PWA, aber je Konto auf dem
-- Server statt je Browser).
select private.pay_level_rewards(t.user_id) from app.progress_totals t where t.xp>=(select min_xp from private.levels where level=2) order by t.user_id;

-- 3. Kiosk -----------------------------------------------------------------
-- Preis und Bedingungen eines Teils. Eigene Tabelle, weil ein geänderter Preis
-- sonst als geänderte, freigegebene Metadaten gälte (guard_public_catalog).
create table private.cosmetic_prices (
 item_id uuid primary key references app.cosmetic_items on delete restrict,
 coins bigint not null check(coins>0),
 min_level smallint references private.levels on delete restrict,
 required_city_slug text check(required_city_slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
 required_stories integer check(required_stories>0),
 changed_at timestamptz not null default clock_timestamp(),
 check((required_city_slug is null)=(required_stories is null))
);
create index cosmetic_price_level_fk on private.cosmetic_prices(min_level) where min_level is not null;
alter table private.cosmetic_prices enable row level security;
revoke all on private.cosmetic_prices from public,anon,authenticated,service_role,fact_runtime;
grant select on private.cosmetic_prices to fact_runtime;
create policy runtime_price_read on private.cosmetic_prices for select to fact_runtime using(true);

-- Katalog aus kiosk.jsx:30-82 der PWA. Plätze und Teile, die eine Stadt
-- verraten (Sticker je Stadt, Hüte nach zehn Geschichten in einer Stadt),
-- bleiben Entwurf, bis D28 entschieden ist; ihre Preise stehen schon da.
-- Nicht übernommen: „+5 Fragen zum Ort“ (KI-Guide, nach v1, E3) und die
-- Leveltitel (nie kaufbar, Titel warten auf D8).
insert into app.cosmetic_slots(id,label,public_safe,status) values
 ('shirt','T-Shirt',true,'active'),('head','Kopf',true,'active'),('eyes','Augen',true,'active'),('back','Rücken',true,'active'),
 ('neck','Hals',true,'active'),('coat','Mantel',true,'active'),('sparkle','Funkeln',true,'active'),('trail','Spur',true,'active'),
 ('cover','Einband',true,'active'),('sticker','Sticker',false,'draft'),('frame','Profilrahmen',true,'active'),('title','Titel',true,'active');
with catalogue(key,slot,label,coins,min_level,city,stories) as (values
 ('shirt_navy','shirt','T-Shirt Marineblau',100,null,null,null),
 ('shirt_forest','shirt','T-Shirt Waldgrün',100,null,null,null),
 ('shirt_sun','shirt','T-Shirt Sonnengelb',150,null,null,null),
 ('shirt_berry','shirt','T-Shirt Beere',150,null,null,null),
 ('shirt_night','shirt','T-Shirt Nachtschwarz',300,null,null,null),
 ('shirt_gold','shirt','T-Shirt Gold',1500,null,null,null),
 ('head_cap_blue','head','Kappe Blau',150,null,null,null),
 ('head_cap_green','head','Kappe Grün',150,null,null,null),
 ('head_beanie','head','Mütze',300,null,null,null),
 ('head_sunhat','head','Sonnenhut',300,null,null,null),
 ('head_tracht','head','Trachtenhut',800,null,'muenchen',10),
 ('head_laurel','head','Lorbeerkranz',800,null,'rom',10),
 ('head_skipper','head','Schiffermütze',800,null,'regensburg',10),
 ('head_tricorn','head','Dreispitz',800,null,'weimar',10),
 ('head_straw','head','Strohhut',800,null,'piran',10),
 ('eyes_sun','eyes','Sonnenbrille',250,null,null,null),
 ('back_pack','back','Rucksack',400,null,null,null),
 ('neck_scarf_muc','neck','Schal Weiß-Blau',500,null,null,null),
 ('neck_scarf_rom','neck','Schal Rot-Gold',500,null,null,null),
 ('coat_explorer','coat','Entdecker-Mantel',2500,5,null,null),
 ('sparkle_collect','sparkle','Funkeln beim Sammeln',400,null,null,null),
 ('trail_dots','trail','Fußspur auf der Karte',600,null,null,null),
 ('trail_gold','trail','Goldene Spur',2000,6,null,null),
 ('cover_linen','cover','Einband Leinen',300,null,null,null),
 ('cover_ink','cover','Einband Tinte',400,null,null,null),
 ('cover_leather','cover','Ledereinband mit Prägung',1500,null,null,null),
 ('cover_gilded','cover','Goldschnitt',2000,7,null,null),
 ('sticker_muc','sticker','Sticker Frauenkirche',100,null,null,null),
 ('sticker_rom','sticker','Sticker Kolosseum',100,null,null,null),
 ('sticker_reg','sticker','Sticker Steinerne Brücke',100,null,null,null),
 ('sticker_pas','sticker','Sticker Dreiflüsseeck',100,null,null,null),
 ('sticker_wei','sticker','Sticker Goethes Feder',100,null,null,null),
 ('sticker_pir','sticker','Sticker Salzpfanne',100,null,null,null),
 ('sticker_goe','sticker','Sticker Gänseliesel',100,null,null,null),
 ('sticker_bol','sticker','Sticker Zwei Türme',100,null,null,null),
 ('frame_simple','frame','Profilrahmen Sonnenuntergang',300,null,null,null),
 ('frame_ocean','frame','Profilrahmen Meer',300,null,null,null),
 ('title_flaneur','title','Flaneur',150,null,null,null),
 ('title_spurnase','title','Spürnase',400,null,null,null),
 ('title_chronist','title','Stadtchronist',600,null,null,null),
 ('title_legende','title','Lebende Legende',2500,9,null,null)
), items as (
 insert into app.cosmetic_items(key,slot_id,label,public_safe,status)
 select key,slot,label,city is null and slot<>'sticker',case when city is null and slot<>'sticker' then 'active' else 'draft' end from catalogue
 returning id,key
)
insert into private.cosmetic_prices(item_id,coins,min_level,required_city_slug,required_stories)
select i.id,c.coins,c.min_level::smallint,c.city,c.stories from items i join catalogue c on c.key=i.key;

-- Ein Kauf trägt das Teil ein; mehr darf die Laufzeitrolle an Besitz nicht.
grant insert on app.user_cosmetic_items to fact_runtime;
create policy runtime_purchase on app.user_cosmetic_items for insert to fact_runtime with check(user_id=(select private.request_actor()));

-- Katalog mit Preis und Bedingungen. Für ein Gastkonto ohne Besitz, Level und
-- Guthaben; kaufen kann es nicht.
create function private.get_kiosk() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); registered boolean:=private.is_registered();
begin
 if actor is null then raise exception using errcode='42501',message='signed-in session required'; end if;
 return jsonb_build_object(
  'level',case when registered then private.level_for_xp((select xp from app.progress_totals where user_id=actor)) end,
  'coin_balance',case when registered then coalesce((select coin_balance from app.wallet_balances where user_id=actor),0) end,
  'items',coalesce((select jsonb_agg(jsonb_build_object('item_id',i.id,'item_key',i.key,'slot',i.slot_id,'label',i.label,'price',p.coins,
    'min_level',p.min_level,'required_city',p.required_city_slug,'required_stories',p.required_stories,
    'owned',registered and exists(select 1 from app.user_cosmetic_items o where o.user_id=actor and o.item_id=i.id))
   order by s.id,p.coins,i.key)
   from app.cosmetic_items i join app.cosmetic_slots s on s.id=i.slot_id join private.cosmetic_prices p on p.item_id=i.id
   where i.status='active' and s.status='active'),'[]'::jsonb));
end $$;

-- Den Preis bestimmt der Server. p_shown_price ist nur, was die App angezeigt
-- hat: weicht er ab, wird abgelehnt und nichts gebucht (wie buy_puzzle_hint).
create function private.buy_cosmetic_item(p_item_id uuid,p_shown_price bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; actor uuid:=private.request_actor(); item app.cosmetic_items; price private.cosmetic_prices;
 had_it boolean; reached smallint; have bigint; paid bigint:=0; balance bigint;
begin
 args:=jsonb_build_object('item_id',p_item_id,'shown_price',p_shown_price);
 cached:=private.command_begin(p_operation,'buy_cosmetic_item',args); if cached is not null then return cached; end if;
 if p_item_id is null or p_shown_price is null then raise exception using errcode='22023',message='item and shown price required'; end if;
 select i.* into item from app.cosmetic_items i join app.cosmetic_slots s on s.id=i.slot_id
 where i.id=p_item_id and i.status='active' and s.status='active';
 if not found then raise exception using errcode='22023',message='item not for sale'; end if;
 select * into price from private.cosmetic_prices where item_id=item.id;
 if not found then raise exception using errcode='22023',message='item not for sale'; end if;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 had_it:=exists(select 1 from app.user_cosmetic_items where user_id=actor and item_id=item.id);
 if not had_it then
  if price.coins is distinct from p_shown_price then raise exception using errcode='40001',message='item price changed',detail=price.coins::text; end if;
  if price.min_level is not null then
   reached:=private.level_for_xp((select xp from app.progress_totals where user_id=actor));
   if reached<price.min_level then raise exception using errcode='55000',message='level required',detail=price.min_level::text; end if;
  end if;
  if price.required_city_slug is not null then
   select count(*) into have from app.collected_facts cf join app.facts f on f.id=cf.fact_id join app.cities c on c.id=f.city_id
   where cf.user_id=actor and cf.confirmed_at is not null and c.slug=price.required_city_slug;
   if have<price.required_stories then raise exception using errcode='55000',message='city stories required',detail=(price.required_stories-have)::text; end if;
  end if;
  -- Journal vor Guthaben, wie buy_puzzle_hint. Reicht das Guthaben nicht,
  -- rollt die Ausnahme beides zurück.
  insert into private.wallet_entries(user_id,kind,source_key,coin_delta) values(actor,'purchase','cosmetic:'||item.id::text,-price.coins);
  update app.wallet_balances set coin_balance=coin_balance-price.coins,version=version+1,updated_at=clock_timestamp() where user_id=actor and coin_balance>=price.coins;
  if not found then raise exception using errcode='55000',message='not enough coins',detail=coalesce((select coin_balance from app.wallet_balances where user_id=actor),0)::text; end if;
  insert into app.user_cosmetic_items(user_id,item_id) values(actor,item.id);
  paid:=price.coins;
 end if;
 select coin_balance into balance from app.wallet_balances where user_id=actor;
 return private.command_finish(p_operation,'buy_cosmetic_item',args,null,jsonb_build_object(
  'item_id',item.id,'item_key',item.key,'slot',item.slot_id,'already_owned',had_it,'paid_coins',paid,'coin_balance',coalesce(balance,0)));
end $$;

-- Für den Hinweis in der App (P44b): welches Level gezahlt ist und was das
-- nächste bringt.
create function private.get_my_level_rewards() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); total_xp bigint;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 total_xp:=coalesce((select xp from app.progress_totals where user_id=actor),0);
 return jsonb_build_object('xp',total_xp,'level',private.level_for_xp(total_xp),
  'levels',(select jsonb_agg(jsonb_build_object('level',l.level,'min_xp',l.min_xp,
    'coins',coalesce((select r.coins from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id and r.active where c.cause_code='level_'||l.level::text),0),
    'paid_coins',w.coin_delta,'paid_at',w.created_at) order by l.level)
   from private.levels l
   left join private.reward_sources s on s.cause_code='level_'||l.level::text and s.command_actor=actor
   left join private.reward_cause_claims cc on cc.source_id=s.id and cc.user_id=actor
   left join private.wallet_entries w on w.cause_claim_id=cc.id and w.user_id=actor));
end $$;

create function public.get_kiosk() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_kiosk() $$;
create function public.buy_cosmetic_item(p_item_id uuid,p_shown_price bigint,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.buy_cosmetic_item(p_item_id,p_shown_price,p_operation) $$;
create function public.get_my_level_rewards() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_level_rewards() $$;
comment on function public.get_kiosk() is 'Vertrag zur App (P44): level, coin_balance und items (item_id, item_key, slot, label, price, min_level, required_city, required_stories, owned). Für Gastkonten level und coin_balance null, owned false.';
comment on function public.buy_cosmetic_item(uuid,bigint,uuid) is 'Vertrag zur App (P44): kauft ein Teil zum Serverpreis. p_shown_price ist der angezeigte Preis; weicht er ab, kommt 40001 und nichts wird gebucht. 55000 bei zu wenig Münzen, zu niedrigem Level oder fehlenden Geschichten. Wer es schon hat, zahlt nicht noch einmal (already_owned). Nur mit Konto.';
comment on function public.get_my_level_rewards() is 'Vertrag zur App (P44): xp, level und levels (level, min_xp, coins, paid_coins, paid_at). paid_coins ist null, solange das Level nicht gezahlt ist. Nur mit Konto.';

revoke execute on function private.get_kiosk(),private.buy_cosmetic_item(uuid,bigint,uuid),private.get_my_level_rewards(),
 public.get_kiosk(),public.buy_cosmetic_item(uuid,bigint,uuid),public.get_my_level_rewards() from public,anon,authenticated,service_role;
grant execute on function private.get_kiosk(),private.buy_cosmetic_item(uuid,bigint,uuid),private.get_my_level_rewards(),
 public.get_kiosk(),public.buy_cosmetic_item(uuid,bigint,uuid),public.get_my_level_rewards() to authenticated;
grant create on schema private to fact_runtime;
alter function private.get_kiosk() owner to fact_runtime;
alter function private.buy_cosmetic_item(uuid,bigint,uuid) owner to fact_runtime;
alter function private.get_my_level_rewards() owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
