begin;
-- 017 (P15): Hinweise zu Rätseln lesen und kaufen. Regeln, Vertrag und
-- Abweichungen von der PWA: docs/rebuild/p15-hinweise.md.
--
-- Rein additiv zum Vertrag in public: zwei neue Funktionen. Ausgeliefert kostet
-- jeder Hinweis 0 Münzen, wie der Tipp der PWA („kostenlos“). Ob er etwas kostet,
-- ist Frage J30; umstellen geht ohne neue Migration.
--
-- private.puzzle_hints.cost_rule_id bleibt leer und gesperrt: veröffentlichte
-- Hinweise sind unveränderlich, ein Preis an der Zeile ließe sich nie ändern.

-- Preise je Hinweisnummer. Für höhere Nummern gilt der letzte Preis, {0} heißt
-- also: alle kostenlos. Es gilt die Zeile mit der höchsten version.
create table private.hint_price_rules (
 version bigint primary key check(version>0),
 prices bigint[] not null check(cardinality(prices) between 1 and 20 and array_position(prices,null) is null and 0<=all(prices)),
 created_at timestamptz not null default clock_timestamp()
);
create trigger hint_price_rules_immutable before update or delete on private.hint_price_rules for each row execute function private.append_only();
alter table private.hint_price_rules enable row level security;
revoke all on private.hint_price_rules from public,anon,authenticated,service_role;
grant select on private.hint_price_rules to fact_runtime;
create policy runtime_hint_price_read on private.hint_price_rules for select to fact_runtime using(true);

-- Nur vertrauenswürdiges SQL. Ein zweiter Aufruf mit derselben erwarteten
-- Version scheitert, statt noch eine Regel anzulegen.
create function private.configure_puzzle_hint_prices(p_prices bigint[],p_expected_version bigint,p_reason text) returns bigint language plpgsql security invoker set search_path='' as $$
declare current_version bigint;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if p_prices is null or p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='prices and configuration reason required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.hint.config',0));
 select coalesce(max(version),0) into current_version from private.hint_price_rules;
 if current_version is distinct from p_expected_version then raise exception using errcode='40001',message='hint price configuration version conflict'; end if;
 insert into private.hint_price_rules(version,prices) values(current_version+1,p_prices);
 insert into private.audit_log(action,entity_type,entity_id,reason,changes)
 values('configure_hint_prices','hint_price_rule',(current_version+1)::text,p_reason,jsonb_build_object('prices',to_jsonb(p_prices),'database_role',current_user));
 return current_version+1;
end $$;
revoke execute on function private.configure_puzzle_hint_prices(bigint[],bigint,text) from public,anon,authenticated,service_role,fact_runtime;
select private.configure_puzzle_hint_prices(array[0]::bigint[],0,'P15: hints are free as in the PWA until the owner decides (J30)');

-- Was ein Konto aufgedeckt hat. Der Schlüssel nennt das Rätsel und nicht die
-- Fassung: wer Hinweis 2 bezahlt hat, zahlt ihn nach einer Textkorrektur und in
-- der anderen Sprache nicht noch einmal.
create table app.puzzle_hint_purchases (
 user_id uuid not null references app.profiles on delete restrict,
 puzzle_id uuid not null references app.puzzles on delete restrict,
 hint_index smallint not null check(hint_index>0),
 puzzle_version_id uuid not null, coins_paid bigint not null check(coins_paid>=0), wallet_entry_id bigint,
 operation_id uuid not null, bought_at timestamptz not null default clock_timestamp(),
 primary key(user_id,puzzle_id,hint_index), unique(user_id,operation_id), unique(user_id,wallet_entry_id),
 check((coins_paid=0)=(wallet_entry_id is null)),
 foreign key(puzzle_id,puzzle_version_id) references app.puzzle_versions(puzzle_id,id) on delete restrict,
 foreign key(user_id,wallet_entry_id) references private.wallet_entries(user_id,id) on delete restrict,
 foreign key(user_id,operation_id) references private.command_receipts(actor_id,operation_id) on delete restrict deferrable initially deferred
);
create index puzzle_hint_purchase_version_fk on app.puzzle_hint_purchases(puzzle_id,puzzle_version_id);
create trigger puzzle_hint_purchase_immutable before update or delete on app.puzzle_hint_purchases for each row when (current_user<>'fact_eraser') execute function private.append_only();
alter table app.puzzle_hint_purchases enable row level security;
revoke all on app.puzzle_hint_purchases from public,anon,authenticated,service_role;
grant select,insert on app.puzzle_hint_purchases to fact_runtime;
create policy puzzle_hint_purchase_runtime on app.puzzle_hint_purchases to fact_runtime using(user_id=(select private.request_actor())) with check(user_id=(select private.request_actor()));

create function private.puzzle_hint_price(p_number integer) returns bigint language sql stable security invoker set search_path='' as $$
 select prices[least(p_number,cardinality(prices))] from private.hint_price_rules order by version desc limit 1
$$;

-- Nummer, Preis und Besitz; den Text nur, wenn der Hinweis schon aufgedeckt ist.
create function private.get_puzzle_hints(p_puzzle_version_id uuid,p_language text) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); v_puzzle uuid; v_current uuid;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 if p_puzzle_version_id is null or p_language is null then raise exception using errcode='22023',message='puzzle version and language required'; end if;
 select p.id,p.current_version_id into v_puzzle,v_current from app.puzzle_versions v
 join app.puzzles p on p.id=v.puzzle_id and p.archived_at is null join app.facts f on f.id=p.fact_id and f.status='published'
 join app.cities c on c.id=f.city_id and c.status='live' where v.id=p_puzzle_version_id and v.state='published';
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 if v_current is distinct from p_puzzle_version_id then raise exception using errcode='40001',message='puzzle version is no longer current'; end if;
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=p_puzzle_version_id and language_code=p_language) then raise exception using errcode='22023',message='puzzle not available in this language'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('number',h.hint_index,'bought',b.user_id is not null,
   'price',case when b.user_id is null then private.puzzle_hint_price(h.hint_index) else 0 end,
   'text',case when b.user_id is not null then h.text end) order by h.hint_index)
  from private.puzzle_hints h left join app.puzzle_hint_purchases b on b.user_id=actor and b.puzzle_id=v_puzzle and b.hint_index=h.hint_index
  where h.puzzle_version_id=p_puzzle_version_id and h.language_code=p_language),'[]'::jsonb);
end $$;

-- Den Preis bestimmt die Regel. p_shown_price ist nur, was die App angezeigt hat:
-- weicht er ab, wird abgelehnt und nichts gebucht.
create function private.buy_puzzle_hint(p_puzzle_version_id uuid,p_language text,p_number integer,p_shown_price bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; actor uuid:=private.request_actor(); v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid;
 hint_text text; price bigint; had_it boolean; entry_id bigint; balance bigint;
begin
 args:=jsonb_build_object('puzzle_version_id',p_puzzle_version_id,'language',p_language,'number',p_number,'shown_price',p_shown_price);
 cached:=private.command_begin(p_operation,'buy_puzzle_hint',args); if cached is not null then return cached; end if;
 if p_puzzle_version_id is null or p_language is null or p_number is null or p_shown_price is null then raise exception using errcode='22023',message='puzzle version, language, hint number and shown price required'; end if;
 -- Reihenfolge der Sperren wie in submit_puzzle_answer: Stadt, Fakt, Rätsel, Konto.
 select p.id,p.fact_id,f.city_id into v_puzzle,v_fact,v_city from app.puzzle_versions v join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id where v.id=p_puzzle_version_id and v.state='published';
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.cities where id=v_city and status='live' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.facts where id=v_fact and status='published' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 select current_version_id into v_current from app.puzzles where id=v_puzzle and archived_at is null for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 if v_current is distinct from p_puzzle_version_id then raise exception using errcode='40001',message='puzzle version is no longer current'; end if;
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=p_puzzle_version_id and language_code=p_language) then raise exception using errcode='22023',message='puzzle not available in this language'; end if;
 select h.text into hint_text from private.puzzle_hints h where h.puzzle_version_id=p_puzzle_version_id and h.language_code=p_language and h.hint_index=p_number;
 if not found then raise exception using errcode='22023',message='hint not available'; end if;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 had_it:=exists(select 1 from app.puzzle_hint_purchases where user_id=actor and puzzle_id=v_puzzle and hint_index=p_number);
 price:=0;
 if not had_it then
  if exists(select 1 from private.puzzle_hints h where h.puzzle_version_id=p_puzzle_version_id and h.language_code=p_language and h.hint_index<p_number
   and not exists(select 1 from app.puzzle_hint_purchases b where b.user_id=actor and b.puzzle_id=v_puzzle and b.hint_index=h.hint_index)) then
   raise exception using errcode='55000',message='previous hint required'; end if;
  price:=private.puzzle_hint_price(p_number);
  if price is distinct from p_shown_price then raise exception using errcode='40001',message='hint price changed',detail=price::text; end if;
  if price>0 then
   -- Journal vor Guthaben: sein Fremdschlüssel hält die Profilzeile, auf die
   -- auch delete_my_account zuerst zugreift. Andersherum könnten sich beide sperren.
   insert into private.wallet_entries(user_id,kind,source_key,coin_delta) values(actor,'purchase','puzzle_hint:'||v_puzzle::text||':'||p_number::text,-price) returning id into entry_id;
   update app.wallet_balances set coin_balance=coin_balance-price,version=version+1,updated_at=clock_timestamp() where user_id=actor and coin_balance>=price;
   if not found then raise exception using errcode='55000',message='not enough coins',detail=coalesce((select coin_balance from app.wallet_balances where user_id=actor),0)::text; end if;
  end if;
  insert into app.puzzle_hint_purchases(user_id,puzzle_id,hint_index,puzzle_version_id,coins_paid,wallet_entry_id,operation_id)
  values(actor,v_puzzle,p_number,p_puzzle_version_id,price,entry_id,p_operation);
 end if;
 select coin_balance into balance from app.wallet_balances where user_id=actor;
 return private.command_finish(p_operation,'buy_puzzle_hint',args,null,jsonb_build_object(
  'puzzle_id',v_puzzle,'puzzle_version_id',p_puzzle_version_id,'language',p_language,'number',p_number,'text',hint_text,
  'already_bought',had_it,'paid_coins',price,'coin_balance',coalesce(balance,0)));
end $$;
create function public.get_puzzle_hints(p_puzzle_version_id uuid,p_language text) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_puzzle_hints(p_puzzle_version_id,p_language) $$;
create function public.buy_puzzle_hint(p_puzzle_version_id uuid,p_language text,p_number integer,p_shown_price bigint,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.buy_puzzle_hint(p_puzzle_version_id,p_language,p_number,p_shown_price,p_operation) $$;
comment on function public.get_puzzle_hints(uuid,text) is 'Vertrag zur App: Hinweise eines Rätsels als Liste aus number, price, bought und text. text ist null, solange der Hinweis nicht aufgedeckt ist. Nur mit Konto.';
comment on function public.buy_puzzle_hint(uuid,text,integer,bigint,uuid) is 'Vertrag zur App: deckt einen Hinweis auf und bucht seinen Preis. p_shown_price ist der angezeigte Preis; weicht er ab, kommt 40001 und nichts wird gebucht. Nur mit Konto.';

revoke execute on function private.puzzle_hint_price(integer),private.get_puzzle_hints(uuid,text),private.buy_puzzle_hint(uuid,text,integer,bigint,uuid),
 public.get_puzzle_hints(uuid,text),public.buy_puzzle_hint(uuid,text,integer,bigint,uuid) from public,anon,authenticated,service_role;
grant execute on function private.get_puzzle_hints(uuid,text),private.buy_puzzle_hint(uuid,text,integer,bigint,uuid),
 public.get_puzzle_hints(uuid,text),public.buy_puzzle_hint(uuid,text,integer,bigint,uuid) to authenticated;
grant create on schema private to fact_runtime;
alter function private.puzzle_hint_price(integer) owner to fact_runtime;
alter function private.get_puzzle_hints(uuid,text) owner to fact_runtime;
alter function private.buy_puzzle_hint(uuid,text,integer,bigint,uuid) owner to fact_runtime;
revoke create on schema private from fact_runtime;

-- Konto löschen (P14): die Käufe gehören dem Konto und gehen mit. Der Rumpf ist
-- der aus 20261216120000, neu ist nur die Zeile mit puzzle_hint_purchases. Sie
-- steht vor wallet_entries, weil ein Kauf auf seine Buchung zeigt.
grant select(user_id),delete on app.puzzle_hint_purchases to fact_eraser;
create policy erase_own on app.puzzle_hint_purchases for delete to fact_eraser using(user_id=(select private.request_actor()));
create policy erase_read on app.puzzle_hint_purchases for select to fact_eraser using(true);
grant create on schema private to fact_eraser;
set local role fact_eraser;
create or replace function private.delete_my_account() returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); had_profile boolean; had_login boolean;
begin
 if actor is null or coalesce((private.request_claims()->>'is_anonymous')::boolean,false) then raise exception using errcode='42501',message='registered account required'; end if;
 -- Wartet auf laufende Aufrufe des Kontos und hält neue auf: jede neue Zeile
 -- braucht für ihren Fremdschlüssel genau diese Profilzeile.
 perform 1 from app.profiles where id=actor for update;
 had_profile:=found;
 if had_profile then
  if exists(select 1 from private.user_roles where user_id=actor and revoked_at is null) then raise exception using errcode='55000',message='active role must be revoked before account deletion'; end if;
  -- Veröffentlichtes und Redaktionsarbeit bleiben, ohne Person.
  update private.fact_revisions r set
   published_by=nullif(r.published_by,actor),
   submission_id=case when exists(select 1 from app.fact_submissions s where s.id=r.submission_id and s.author_id=actor) then null else r.submission_id end,
   snapshot=case when r.snapshot->'fact'->>'author_id'=actor::text then jsonb_set(r.snapshot,'{fact,author_id}','null') else r.snapshot end
  where r.published_by=actor or r.submission_id in (select s.id from app.fact_submissions s where s.author_id=actor) or r.fact_id in (select f.id from app.facts f where f.author_id=actor);
  update app.facts set author_id=null where author_id=actor;
  update app.daily_stories set created_by=null where created_by=actor;
  update app.daily_story_versions set created_by=null where created_by=actor;
  update app.daily_schedule set planned_by=null where planned_by=actor;
  update app.media_assets m set owner_id=null where m.owner_id=actor and exists(select 1 from app.fact_media fm where fm.media_id=m.id);
  update app.fact_submissions set reviewer_id=null where reviewer_id=actor;
  update private.user_roles set granted_by=null where granted_by=actor;
  -- Redaktionshandlungen bleiben nachvollziehbar, alles übrige geht.
  update private.audit_log set actor_id=null where actor_id=actor and action in ('approve','reject','publish','save_draft','daily_draft','daily_publish','daily_plan');
  delete from private.audit_log where actor_id=actor;
  -- Kinder vor Eltern.
  delete from app.user_equipment where user_id=actor;
  delete from app.user_cosmetic_items where user_id=actor;
  delete from app.user_medal_showcase where user_id=actor;
  delete from app.user_medals where user_id=actor;
  delete from app.player_customizations where user_id=actor;
  delete from app.wallet_balances where user_id=actor;
  delete from app.progress_totals where user_id=actor;
  delete from app.puzzle_hint_purchases where user_id=actor;
  delete from private.wallet_entries where user_id=actor;
  delete from private.progress_entries where user_id=actor;
  delete from private.reward_claims where user_id=actor;
  delete from private.reward_cause_claims where user_id=actor;
  delete from private.reward_sources where command_actor=actor;
  delete from app.puzzle_attempts where user_id=actor;
  delete from app.daily_answers where user_id=actor;
  delete from app.daily_account_settings where user_id=actor;
  delete from app.collected_facts where user_id=actor;
  delete from app.saved_facts where user_id=actor;
  delete from app.fact_submissions where author_id=actor;
  delete from app.media_assets where owner_id=actor;
  delete from private.command_receipts where actor_id=actor;
  delete from private.user_roles where user_id=actor;
  delete from app.account_preferences where user_id=actor;
  delete from app.profiles where id=actor;
 end if;
 had_login:=private.erase_auth_account();
 return jsonb_build_object('api_version',1,'server_time',clock_timestamp(),'data',jsonb_build_object('deleted',true,'already_deleted',not (had_profile or had_login)));
end $$;
reset role;
revoke create on schema private from fact_eraser;
commit;
