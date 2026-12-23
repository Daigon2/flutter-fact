begin;
-- 015 (P13): der Server wertet Rätselantworten aus. Regeln, Vertrag und
-- Abweichungen von der PWA: docs/rebuild/p13-raetsel-auswertung.md.
--
-- Rein additiv zum Vertrag in public: eine neue Funktion, sonst nichts. An den
-- Anlässen aus 20261209115139 öffnet diese Migration genau den einen, für den
-- es jetzt eine Prüfung gibt; die Anlässe für Einreichungen bleiben gesperrt.
--
-- Die Belohnung ist eingebaut, aber ausgeschaltet (0 Münzen, 0 XP, 0 Punkte):
-- die PWA zahlt für ein Rätsel nichts zusätzlich zum Fakt. Frage J24. Freigabe
-- durch private.configure_puzzle_reward_rule, ohne neue Migration.

-- Jeder gezählte Versuch. Die Antwort selbst wird nicht gespeichert: sie ist
-- Freitext, und niemand braucht sie.
create table app.puzzle_attempts (
 user_id uuid not null references app.profiles on delete restrict,
 puzzle_id uuid not null references app.puzzles on delete restrict,
 attempt_no integer not null check(attempt_no>0),
 puzzle_version_id uuid not null, language_code app.language_code not null,
 correct boolean not null, attempted_at timestamptz not null default clock_timestamp(),
 operation_id uuid not null,
 primary key(user_id,puzzle_id,attempt_no), unique(user_id,operation_id),
 foreign key(puzzle_id,puzzle_version_id) references app.puzzle_versions(puzzle_id,id) on delete restrict,
 foreign key(user_id,operation_id) references private.command_receipts(actor_id,operation_id) on delete restrict deferrable initially deferred
);
-- Gelöst wird ein Rätsel je Konto einmal, auch bei gleichzeitigen Anfragen.
create unique index puzzle_solved_once on app.puzzle_attempts(user_id,puzzle_id) where correct;
create index puzzle_attempt_version_fk on app.puzzle_attempts(puzzle_id,puzzle_version_id);
create trigger puzzle_attempt_immutable before update or delete on app.puzzle_attempts for each row execute function private.append_only();
alter table app.puzzle_attempts enable row level security;
revoke all on app.puzzle_attempts from public,anon,authenticated,service_role;
grant select,insert on app.puzzle_attempts to fact_runtime;
create policy puzzle_attempt_runtime on app.puzzle_attempts to fact_runtime using(user_id=(select private.request_actor())) with check(user_id=(select private.request_actor()));

-- Der Anlass „Rätsel gelöst“ neben den Einreichungen.
alter table private.reward_causes drop constraint reward_causes_source_kind_check;
alter table private.reward_causes add constraint reward_causes_source_kind_check check(source_kind in ('submission','puzzle'));
alter table private.reward_causes drop constraint reward_causes_command_name_check;
alter table private.reward_causes add constraint reward_causes_command_name_check check(
 (source_kind='submission' and command_name in ('save_submission','transition_submission','approve_new_fact_submission')) or
 (source_kind='puzzle' and command_name='submit_puzzle_answer'));
alter table private.reward_causes drop constraint reward_causes_enabled_check;
alter table private.reward_causes add constraint reward_causes_enabled_check check(not enabled or source_kind='puzzle');

alter table private.reward_sources drop constraint reward_sources_source_kind_check;
alter table private.reward_sources alter column submission_id drop not null;
alter table private.reward_sources add column puzzle_id uuid references app.puzzles on delete restrict;
alter table private.reward_sources add constraint reward_sources_source_kind_check check(
 (source_kind='submission' and submission_id is not null and puzzle_id is null) or
 (source_kind='puzzle' and submission_id is null and puzzle_id is not null));
-- Ein Anlass je Konto und Rätsel. Mit unique(user_id,cause_code,source_id) an
-- den Ansprüchen heißt das: höchstens eine Belohnung.
alter table private.reward_sources add constraint reward_source_puzzle_once unique(cause_code,puzzle_id,command_actor);
create index reward_source_puzzle_fk on private.reward_sources(puzzle_id) where puzzle_id is not null;

alter table private.reward_cause_versions drop constraint reward_cause_versions_active_check;
alter table private.reward_cause_versions add constraint reward_cause_versions_active_check check(
 not active or (cause_code='puzzle_solved' and (coins>0 or xp>0 or score>0)));
create table private.reward_cause_current (
 cause_code text primary key references private.reward_causes on delete restrict, rule_version_id uuid not null,
 version bigint not null check(version>0), changed_at timestamptz not null default clock_timestamp(),
 foreign key(cause_code,rule_version_id) references private.reward_cause_versions(cause_code,id) on delete restrict
);
alter table private.reward_cause_current enable row level security;
revoke all on private.reward_cause_current from public,anon,authenticated,service_role;
create function private.guard_reward_cause_current() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if tg_op='DELETE' then raise exception using errcode='55000',message='reward pointer cannot be deleted; configure zero to pause'; end if;
 if tg_op='UPDATE' and (new.cause_code<>old.cause_code or new.version<>old.version+1) then raise exception using errcode='40001',message='reward pointer version conflict'; end if;
 if tg_op='INSERT' and new.version<>1 then raise exception using errcode='40001',message='initial reward pointer version must be 1'; end if;
 new.changed_at:=clock_timestamp(); return new;
end $$;
create trigger reward_cause_current_guard before insert or update or delete on private.reward_cause_current for each row execute function private.guard_reward_cause_current();

-- Wie configure_discovery_reward_rule, nur vertrauenswürdiges SQL. Dreimal 0
-- schaltet die Belohnung aus; ein einzelner Wert darf 0 sein.
-- D32: These columns are introduced before the first puzzle rule is written.
-- Existing submission causes keep NULL. This migration has not run in
-- production; editing it here avoids an UPDATE of append-only rule versions.
alter table private.reward_cause_versions
 add column hint_deduction bigint,
 add column minimum_coins bigint;
alter table private.reward_cause_versions add constraint puzzle_hint_reward_parameters check (
 (cause_code='puzzle_solved' and hint_deduction is not null and hint_deduction between 0 and 1000000000
   and minimum_coins is not null and minimum_coins>=0 and (coins=0 or minimum_coins<=coins))
 or (cause_code<>'puzzle_solved' and hint_deduction is null and minimum_coins is null)
);
create function private.configure_puzzle_reward_rule(p_coins bigint,p_xp bigint,p_score bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare c private.reward_cause_current; new_rule private.reward_cause_versions; next_version bigint; args jsonb; args_hash text; previous private.reward_config_commands; result jsonb;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if p_coins is null or p_xp is null or p_score is null or p_coins<0 or p_xp<0 or p_score<0 then raise exception using errcode='22023',message='nonnegative reward values required'; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='configuration reason required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 args:=jsonb_build_object('cause','puzzle_solved','coins',p_coins,'xp',p_xp,'score',p_score,'expected_version',p_expected_version,'reason',p_reason);
 args_hash:=encode(sha256(convert_to(args::text,'UTF8')),'hex');
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.config.puzzle_solved',0));
 select * into previous from private.reward_config_commands where operation_id=p_operation;
 if found then
  if previous.payload_hash is distinct from args_hash then raise exception using errcode='22023',message='configuration operation payload conflict'; end if;
  return previous.result;
 end if;
 select * into c from private.reward_cause_current where cause_code='puzzle_solved' for update;
 if (found and c.version is distinct from p_expected_version) or (not found and p_expected_version is distinct from 0::bigint) then
 raise exception using errcode='40001',message='reward configuration version conflict'; end if;
 select coalesce(max(version),0)+1 into next_version from private.reward_cause_versions where cause_code='puzzle_solved';
 insert into private.reward_cause_versions(cause_code,version,coins,xp,score,active,hint_deduction,minimum_coins) values('puzzle_solved',next_version,p_coins,p_xp,p_score,p_coins>0 or p_xp>0 or p_score>0,3,1) returning * into new_rule;
 insert into private.reward_cause_current(cause_code,rule_version_id,version) values('puzzle_solved',new_rule.id,1)
 on conflict(cause_code) do update set rule_version_id=excluded.rule_version_id,version=reward_cause_current.version+1 returning * into c;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('configure_reward','reward_cause_version',new_rule.id::text,p_reason,p_operation,jsonb_build_object('reason','puzzle_solved','rule_version',new_rule.version,'config_version',c.version,'coins',p_coins,'xp',p_xp,'score',p_score,'active',new_rule.active,'database_role',current_user));
 result:=jsonb_build_object('operation_id',p_operation,'rule_id',new_rule.id,'rule_version',new_rule.version,'config_version',c.version,'coins',new_rule.coins,'xp',new_rule.xp,'score',new_rule.score,'active',new_rule.active);
 insert into private.reward_config_commands(operation_id,payload_hash,result) values(p_operation,args_hash,result);
 return result;
end $$;
revoke execute on function private.guard_reward_cause_current(),private.configure_puzzle_reward_rule(bigint,bigint,bigint,bigint,text,uuid) from public,anon,authenticated,service_role,fact_runtime;

insert into private.reward_causes(code,source_kind,command_name,description,enabled)
values('puzzle_solved','puzzle','submit_puzzle_answer','First correct answer per account and puzzle',true);
select private.configure_puzzle_reward_rule(0,0,0,0,'P13: no puzzle reward until the owner decides (J24)','70000000-0000-4000-8000-000000000013');

-- Einreichungen prüft weiter der bisherige Rumpf. Ein Rätsel braucht den
-- gezählten, richtigen Versuch desselben Kontos aus derselben Operation.
create or replace function private.validate_reward_source() returns trigger language plpgsql security invoker set search_path='' as $$
declare receipt private.command_receipts;
begin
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
 if new.cause_code is distinct from 'puzzle_solved' then raise exception using errcode='0A000',message='new reward causes require an explicitly approved domain validator and activation'; end if;
 perform 1 from private.reward_sources s where s.id=new.source_id and s.cause_code=new.cause_code and s.command_actor=new.user_id;
 if not found then raise exception using errcode='23514',message='claim must belong to the account that solved the puzzle'; end if;
 perform 1 from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.cause_code=new.cause_code and c.rule_version_id=new.rule_version_id and r.active for share of c;
 if not found then raise exception using errcode='23514',message='claim must bind the current active rule'; end if;
 new.created_at:=clock_timestamp(); return new;
end $$;
-- Was gebucht wird, steht in der Regel des Anspruchs, nicht im Aufruf.
create or replace function private.guard_cause_journal() returns trigger language plpgsql security invoker set search_path='' as $$
declare rule private.reward_cause_versions; entry jsonb;
begin
 if new.cause_claim_id is null then return new; end if;
 select r.* into rule from private.reward_cause_claims c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.id=new.cause_claim_id and c.user_id=new.user_id and c.cause_code='puzzle_solved';
 if not found then raise exception using errcode='0A000',message='generic reward journal writer not activated'; end if;
 entry:=to_jsonb(new);
 if (tg_table_name='wallet_entries' and (entry->>'coin_delta')::bigint is distinct from rule.coins) or
 (tg_table_name='progress_entries' and ((entry->>'xp_delta')::bigint,(entry->>'score_delta')::bigint) is distinct from (rule.xp,rule.score)) then
  raise exception using errcode='23514',message='journal amount must match the claimed rule'; end if;
 return new;
end $$;

create policy runtime_reward_source on private.reward_sources to fact_runtime using(command_actor=(select private.request_actor())) with check(command_actor=(select private.request_actor()) and source_kind='puzzle');
create policy runtime_cause_version_read on private.reward_cause_versions for select to fact_runtime using(true);
create policy runtime_cause_current_read on private.reward_cause_current for select to fact_runtime using(true);
-- FOR SHARE braucht ein UPDATE-Recht; ändern lässt die Policy nichts.
create policy runtime_cause_current_lock on private.reward_cause_current for update to fact_runtime using(true) with check(false);
create policy runtime_cause_claim on private.reward_cause_claims to fact_runtime using(user_id=(select private.request_actor())) with check(user_id=(select private.request_actor()));
grant select,insert on private.reward_sources,private.reward_cause_claims to fact_runtime;
grant select on private.reward_cause_versions,private.reward_cause_current to fact_runtime;
grant update(cause_code) on private.reward_cause_current to fact_runtime;

-- Text auf eine vergleichbare Form bringen, `pszNormAnswer` der PWA: Groß- und
-- Kleinschreibung, Satzzeichen und Leerraum zählen nicht, Zahlwörter bis 20 und
-- Ja/Nein sind in beiden Sprachen dasselbe.
create function private.puzzle_normalize(p_text text) returns text language sql immutable security invoker set search_path='' as $$
 select coalesce(string_agg(coalesce(
  (array_position(array['null','eins','zwei','drei','vier','fünf','sechs','sieben','acht','neun','zehn','elf','zwölf','dreizehn','vierzehn','fünfzehn','sechzehn','siebzehn','achtzehn','neunzehn','zwanzig'],w.word)-1)::text,
  (array_position(array['zero','one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen','twenty'],w.word)-1)::text,
  case when w.word in ('ein','eine','einen') then '1' when w.word='ja' then 'yes' when w.word='nein' then 'no' end,
  w.word),' ' order by w.position),'')
 from regexp_split_to_table(btrim(regexp_replace(regexp_replace(replace(lower(normalize(p_text,NFC)),chr(160),' '),'[.,;:!?]','','g'),'\s+',' ','g')),' ') with ordinality w(word,position);
$$;
-- Himmelsrichtung als Code, `pszCompassCode` der PWA: Code, deutsche Kurzform
-- oder Name in beiden Sprachen. Sonst null.
create function private.puzzle_compass_code(p_text text) returns text language sql immutable security invoker set search_path='' as $$
 select case lower(regexp_replace(normalize(p_text,NFC),'[^[:alpha:]]','','g'))
  when 'n' then 'N' when 'norden' then 'N' when 'north' then 'N'
  when 'ne' then 'NE' when 'no' then 'NE' when 'nordosten' then 'NE' when 'northeast' then 'NE'
  when 'e' then 'E' when 'o' then 'E' when 'osten' then 'E' when 'east' then 'E'
  when 'se' then 'SE' when 'so' then 'SE' when 'südosten' then 'SE' when 'southeast' then 'SE'
  when 's' then 'S' when 'süden' then 'S' when 'south' then 'S'
  when 'sw' then 'SW' when 'südwesten' then 'SW' when 'southwest' then 'SW'
  when 'w' then 'W' when 'westen' then 'W' when 'west' then 'W'
  when 'nw' then 'NW' when 'nordwesten' then 'NW' when 'northwest' then 'NW' end;
$$;
-- Eine getippte Zahl, auch als Wort. „1.200“ sind auf Deutsch tausendzweihundert
-- und auf Englisch 1,2; „1,200“ umgekehrt. Nicht lesbar ist null.
create function private.puzzle_number(p_text text,p_language text) returns numeric language plpgsql immutable security invoker set search_path='' as $$
declare raw text:=btrim(replace(p_text,chr(160),' ')); word text:=private.puzzle_normalize(p_text); thousands text:=case when p_language='en' then ',' else '.' end; decimals text:=case when p_language='en' then '.' else ',' end;
begin
 if raw !~ '[0-9]' then return case when word ~ '^[0-9]{1,2}$' then word::numeric end; end if;
 if raw ~ ('^[+-]?[0-9]{1,3}(\'||thousands||'[0-9]{3})+(\'||decimals||'[0-9]+)?$') then
  return replace(replace(raw,thousands,''),decimals,'.')::numeric; end if;
 if raw ~ '^[+-]?[0-9]+([.,][0-9]+)?$' then return replace(raw,',','.')::numeric; end if;
 return null;
end $$;
-- Vergleicht mit der Lösung der gefragten Sprache. null heißt: so kann man auf
-- dieses Rätsel nicht antworten, das zählt nicht als Versuch.
create function private.puzzle_is_correct(p_version app.puzzle_versions,p_language text,p_answer text) returns boolean language plpgsql stable security definer set search_path='' as $$
declare sol private.puzzle_solutions; given text; number_given numeric;
begin
 select * into strict sol from private.puzzle_solutions where puzzle_version_id=p_version.id and language_code=p_language;
 if p_version.evaluation_type='choice' then
  if not exists(select 1 from app.puzzle_choices where puzzle_version_id=p_version.id and language_code=p_language and choice_id=p_answer) then return null; end if;
  return p_answer=sol.correct_choice_id;
 elsif p_version.evaluation_type='text' then
  given:=private.puzzle_normalize(p_answer);
  if given='' then return null; end if;
  return exists(select 1 from unnest(sol.accepted_texts) a where private.puzzle_normalize(a)=given
   or (p_version.presentation_type='kompass' and private.puzzle_compass_code(a)=private.puzzle_compass_code(p_answer)));
 elsif p_version.evaluation_type in ('number','count','estimate') then
  number_given:=private.puzzle_number(p_answer,p_language);
  if number_given is null then return null; end if;
  -- Ohne Angabe darf man sich beim Zählen um eins vertun, wie in der PWA.
  return abs(number_given-sol.expected_number)<=coalesce(sol.tolerance,case when p_version.evaluation_type='count' then 1 else 0 end);
 end if;
 raise exception using errcode='0A000',message='evaluation type not activated';
end $$;

create function private.submit_puzzle_answer(p_puzzle_version_id uuid,p_language text,p_answer text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor();
 v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid; ver app.puzzle_versions;
 is_correct boolean; was_solved boolean; allowed integer; used integer:=0; answered_at timestamptz; blocked_until timestamptz;
 rule private.reward_cause_versions; pays boolean:=false; v_source uuid; v_claim uuid; balance bigint; total_xp bigint; total_score bigint;
begin
 args:=jsonb_build_object('puzzle_version_id',p_puzzle_version_id,'language',p_language,'answer',p_answer);
 cached:=private.command_begin(p_operation,'submit_puzzle_answer',args); if cached is not null then return cached; end if;
 if p_puzzle_version_id is null or p_language is null or p_answer is null or octet_length(p_answer)>1000 then raise exception using errcode='22023',message='puzzle version, language and bounded answer required'; end if;
 -- Reihenfolge der Sperren wie in collect_fact: Stadt, Fakt, Rätsel, Regel, Konto.
 select p.id,p.fact_id,f.city_id into v_puzzle,v_fact,v_city from app.puzzle_versions v join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id where v.id=p_puzzle_version_id and v.state='published';
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.cities where id=v_city and status='live' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.facts where id=v_fact and status='published' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 select current_version_id into v_current from app.puzzles where id=v_puzzle and archived_at is null for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 if v_current is distinct from p_puzzle_version_id then raise exception using errcode='40001',message='puzzle version is no longer current'; end if;
 select * into strict ver from app.puzzle_versions where id=p_puzzle_version_id;
 -- Kein Ersatz durch Deutsch: wer auf Englisch spielt, wird auf Englisch geprüft (E-08).
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=ver.id and language_code=p_language) then raise exception using errcode='22023',message='puzzle not available in this language'; end if;
 is_correct:=private.puzzle_is_correct(ver,p_language,p_answer);
 if is_correct is null then raise exception using errcode='22023',message='answer does not fit this puzzle'; end if;
 select r.* into rule from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id where c.cause_code='puzzle_solved' and r.active for share of c;
 pays:=found;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 answered_at:=clock_timestamp();
 was_solved:=exists(select 1 from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle and correct);
 pays:=pays and is_correct and not was_solved;
 if not was_solved then
  -- Wie in der PWA: getippte Antworten dürfen sich einmal vertun, Auswahl nicht.
  -- Dort gilt das je Jagd, hier je 24 Stunden.
  allowed:=case when ver.evaluation_type='choice' or ver.presentation_type='kompass' then 1 else 2 end;
  select count(*),(array_agg(attempted_at order by attempted_at desc))[allowed]+interval '24 hours' into used,blocked_until
  from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle and attempted_at>answered_at-interval '24 hours';
  if used>=allowed then raise exception using errcode='55000',message='puzzle attempts exhausted',detail=to_char(blocked_until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'); end if;
  insert into app.puzzle_attempts(user_id,puzzle_id,attempt_no,puzzle_version_id,language_code,correct,attempted_at,operation_id)
  values(actor,v_puzzle,(select coalesce(max(attempt_no),0)+1 from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle),ver.id,p_language,is_correct,answered_at,p_operation);
  used:=used+1;
  select (array_agg(attempted_at order by attempted_at desc))[allowed]+interval '24 hours' into blocked_until
  from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle and attempted_at>answered_at-interval '24 hours';
 end if;
 if pays and rule.coins>0 then
  insert into app.wallet_balances(user_id,coin_balance) values(actor,rule.coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
 end if;
 if pays and (rule.xp>0 or rule.score>0) then
  insert into app.progress_totals(user_id,xp,score) values(actor,rule.xp,rule.score)
  on conflict(user_id) do update set xp=progress_totals.xp+excluded.xp,score=progress_totals.score+excluded.score,version=progress_totals.version+1,updated_at=clock_timestamp();
 end if;
 select coin_balance into balance from app.wallet_balances where user_id=actor;
 select xp,score into total_xp,total_score from app.progress_totals where user_id=actor;
 result:=private.command_finish(p_operation,'submit_puzzle_answer',args,null,jsonb_build_object(
  'puzzle_id',v_puzzle,'puzzle_version_id',ver.id,'language',p_language,'correct',is_correct,'already_solved',was_solved,
  'attempts_left',case when not is_correct and not was_solved then allowed-used end,
  'locked_until',case when not is_correct and not was_solved and used>=allowed then blocked_until end,
  -- Die Erklärung nennt meist die Lösung. Nach einer falschen Antwort bleibt sie weg.
  'explanation',case when is_correct then (select explanation from private.puzzle_solutions where puzzle_version_id=ver.id and language_code=p_language) end,
  'rewarded',pays,'credited_coins',case when pays then rule.coins else 0 end,'credited_xp',case when pays then rule.xp else 0 end,'credited_score',case when pays then rule.score else 0 end,
  'coin_balance',coalesce(balance,0),'xp',coalesce(total_xp,0),'score',coalesce(total_score,0)));
 -- Anlass und Journal hängen an der Quittung, deshalb erst nach command_finish.
 if pays then
  insert into private.reward_sources(cause_code,source_kind,puzzle_id,command_name,command_actor,command_operation)
  values('puzzle_solved','puzzle',v_puzzle,'submit_puzzle_answer',actor,p_operation) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(actor,'puzzle_solved',v_source,rule.id) returning id into v_claim;
  if rule.coins>0 then insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(actor,'reward','puzzle_solved:'||v_claim::text,v_claim,rule.coins); end if;
  if rule.xp>0 or rule.score>0 then insert into private.progress_entries(user_id,cause_claim_id,xp_delta,score_delta) values(actor,v_claim,rule.xp,rule.score); end if;
 end if;
 return result;
end $$;
create function public.submit_puzzle_answer(p_puzzle_version_id uuid,p_language text,p_answer text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.submit_puzzle_answer(p_puzzle_version_id,p_language,p_answer,p_operation) $$;
comment on function public.submit_puzzle_answer(uuid,text,text,uuid) is 'Vertrag zur App: wertet eine Antwort aus. p_answer ist bei Auswahl die choice_id, sonst der getippte Text. Nur mit Konto.';

revoke execute on function private.puzzle_normalize(text),private.puzzle_compass_code(text),private.puzzle_number(text,text),private.puzzle_is_correct(app.puzzle_versions,text,text),
 private.submit_puzzle_answer(uuid,text,text,uuid),public.submit_puzzle_answer(uuid,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function private.submit_puzzle_answer(uuid,text,text,uuid),public.submit_puzzle_answer(uuid,text,text,uuid) to authenticated;
grant create on schema private to fact_runtime;
alter function private.puzzle_normalize(text) owner to fact_runtime;
alter function private.puzzle_compass_code(text) owner to fact_runtime;
alter function private.puzzle_number(text,text) owner to fact_runtime;
alter function private.puzzle_is_correct(app.puzzle_versions,text,text) owner to fact_runtime;
alter function private.submit_puzzle_answer(uuid,text,text,uuid) owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
