begin;
-- P108, Teil 2: 50 Münzen für eine freigegebene Geschichte (Entscheidung 6 von
-- Janek, 22.12.2026). Eigene Datei, damit man sie für sich prüfen oder weglassen
-- kann; ohne sie zahlt eine Freigabe nichts, und get_story_terms meldet 0.
-- Einzelheiten in docs/rebuild/p108-creator-server.md.
--
-- Der Weg ist der aus 20261209115139: ein Anlass (story_approved), eine
-- versionierte Regel, eine Quelle mit Quittung, ein Anspruch, eine Buchung. Der
-- Anlass für Einreichungen war dort schon vorgesehen und gesperrt; hier wird
-- genau dieser eine geöffnet, alle anderen bleiben zu.
--
-- Bezahlt wird in der Transaktion der Freigabe, ausgelöst von ihrer Quittung.
-- So bleibt der Rumpf der Freigabe unberührt, und jede ihrer Formen zahlt.
-- Einmal je Einreichung: sie lässt sich nur einmal freigeben, eine Wiederholung
-- mit derselben operation_id schreibt keine zweite Quittung, und
-- unique(cause_code,submission_id) an der Quelle hält es fest.
--
-- Wer die eigene Geschichte freigibt, bekommt nichts (Entscheidung vom 22.12.2026).
-- Die Freigabe selbst bleibt erlaubt. pay_story_reward zahlt dann nicht, und
-- validate_reward_source nimmt so eine Quelle auch auf keinem anderen Weg an.
--
-- Neu gegenüber Rätsel und Level: den Befehl gibt die Redaktion, das Geld
-- bekommt die Verfasserin. Die Zeilenregeln der Laufzeitrolle erlaubten bisher
-- nur Buchungen für das Konto aus dem Token. Abschnitt 4 öffnet sie für genau den
-- Fall, dass das Konto aus dem Token diese Geschichte gerade freigegeben hat.
--
-- Verträgt sich mit PR 97 (versionierter Hinweisabzug): guard_cause_journal wird
-- hier nicht ersetzt, sondern bekommt am Münzjournal eine Bedingung.
--
-- Ausschalten ohne Migration: private.configure_story_reward_rule(0, …).

-- 1. Anlass und Regel -----------------------------------------------------------
alter table private.reward_causes drop constraint reward_causes_enabled_check;
alter table private.reward_causes add constraint reward_causes_enabled_check check(
 not enabled or source_kind in ('puzzle','level') or (code='story_approved' and command_name='approve_new_fact_submission'));
alter table private.reward_cause_versions drop constraint reward_cause_versions_active_check;
alter table private.reward_cause_versions add constraint reward_cause_versions_active_check check(
 not active or (cause_code='puzzle_solved' and (coins>0 or xp>0 or score>0)) or (cause_code ~ '^level_[0-9]{1,3}$' and coins>0)
 or (cause_code='story_approved' and coins>0));
alter table private.reward_cause_versions add constraint reward_cause_versions_story_coins_only check(cause_code<>'story_approved' or (xp=0 and score=0));

insert into private.reward_causes(code,source_kind,command_name,description,enabled)
values('story_approved','submission','approve_new_fact_submission','New story approved by the editors, once per submission',true);

-- Wie configure_level_reward_rule. Nur vertrauenswürdiges SQL, 0 schaltet aus.
create function private.configure_story_reward_rule(p_coins bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare c private.reward_cause_current; new_rule private.reward_cause_versions; next_version bigint; args jsonb; args_hash text; previous private.reward_config_commands; result jsonb;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if p_coins is null or p_coins<0 then raise exception using errcode='22023',message='nonnegative coins required'; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='configuration reason required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 args:=jsonb_build_object('cause','story_approved','coins',p_coins,'xp',0,'score',0,'expected_version',p_expected_version,'reason',p_reason);
 args_hash:=encode(sha256(convert_to(args::text,'UTF8')),'hex');
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.config.story_approved',0));
 select * into previous from private.reward_config_commands where operation_id=p_operation;
 if found then
  if previous.payload_hash is distinct from args_hash then raise exception using errcode='22023',message='configuration operation payload conflict'; end if;
  return previous.result;
 end if;
 select * into c from private.reward_cause_current where cause_code='story_approved' for update;
 if (found and c.version is distinct from p_expected_version) or (not found and p_expected_version is distinct from 0::bigint) then
  raise exception using errcode='40001',message='reward configuration version conflict'; end if;
 select coalesce(max(version),0)+1 into next_version from private.reward_cause_versions where cause_code='story_approved';
 insert into private.reward_cause_versions(cause_code,version,coins,xp,score,active) values('story_approved',next_version,p_coins,0,0,p_coins>0) returning * into new_rule;
 insert into private.reward_cause_current(cause_code,rule_version_id,version) values('story_approved',new_rule.id,1)
 on conflict(cause_code) do update set rule_version_id=excluded.rule_version_id,version=reward_cause_current.version+1 returning * into c;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('configure_reward','reward_cause_version',new_rule.id::text,p_reason,p_operation,jsonb_build_object('reason','story_approved','rule_version',new_rule.version,'config_version',c.version,'coins',p_coins,'xp',0,'score',0,'active',new_rule.active,'database_role',current_user));
 result:=jsonb_build_object('operation_id',p_operation,'rule_id',new_rule.id,'rule_version',new_rule.version,'config_version',c.version,'coins',new_rule.coins,'xp',0,'score',0,'active',new_rule.active);
 insert into private.reward_config_commands(operation_id,payload_hash,result) values(p_operation,args_hash,result);
 return result;
end $$;
revoke execute on function private.configure_story_reward_rule(bigint,bigint,text,uuid) from public,anon,authenticated,service_role,fact_runtime;
select private.configure_story_reward_rule(50,0,'P108: 50 coins per approved story (owner decision 2026-12-22)','70000000-0000-4000-8000-000000000108');

-- 2. Quelle und Anspruch ----------------------------------------------------------
-- Beide Rümpfe aus 20261219090000; neu ist nur je der Zweig story_approved.
create or replace function private.validate_reward_source() returns trigger language plpgsql security invoker set search_path='' as $$
declare receipt private.command_receipts;
begin
 if new.cause_code='story_approved' then
  if current_user<>'fact_runtime' then raise exception using errcode='42501',message='story sources come from the approval only'; end if;
  -- Dieselbe Quittung, die Einreichung ist von genau diesem Konto freigegeben und
  -- von einem anderen geschrieben.
  if not exists(select 1 from private.command_receipts r join app.fact_submissions s on s.id=new.submission_id
   where r.actor_id=new.command_actor and r.operation_id=new.command_operation and r.command=new.command_name
    and r.result->'data'->>'submission_id'=new.submission_id::text
    and s.state='approved' and s.target_fact_id is null and s.reviewer_id=new.command_actor
    and s.author_id<>new.command_actor) then
   raise exception using errcode='23514',message='source must match the approval of this submission'; end if;
  new.created_at:=clock_timestamp(); return new;
 end if;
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
 if new.cause_code='story_approved' then
  perform 1 from private.reward_sources r join app.fact_submissions s on s.id=r.submission_id
  where r.id=new.source_id and r.cause_code=new.cause_code and s.author_id=new.user_id;
  if not found then raise exception using errcode='23514',message='claim must belong to the author of the story'; end if;
 else
  if new.cause_code is distinct from 'puzzle_solved' and not private.is_level_cause(new.cause_code) then
   raise exception using errcode='0A000',message='new reward causes require an explicitly approved domain validator and activation'; end if;
  perform 1 from private.reward_sources s where s.id=new.source_id and s.cause_code=new.cause_code and s.command_actor=new.user_id;
  if not found then raise exception using errcode='23514',message='claim must belong to the account that solved the puzzle'; end if;
 end if;
 perform 1 from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.cause_code=new.cause_code and c.rule_version_id=new.rule_version_id and r.active for share of c;
 if not found then raise exception using errcode='23514',message='claim must bind the current active rule'; end if;
 new.created_at:=clock_timestamp(); return new;
end $$;

-- 3. Münzjournal --------------------------------------------------------------------
-- Eine Buchung mit einem Anspruch story_approved prüft guard_story_journal, alles
-- andere weiter guard_cause_journal. Erkennt is_story_claim einen Anspruch nicht,
-- greift der alte Wächter und lehnt ab. Am XP-Journal ändert sich nichts: dort
-- lehnt er eine Geschichte weiter ab, sie zahlt nur Münzen.
create function private.is_story_claim(p_claim uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select p_claim is not null and exists(select 1 from private.reward_cause_claims c where c.id=p_claim and c.cause_code='story_approved')
$$;
create function private.guard_story_journal() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 perform 1 from private.reward_cause_claims c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.id=new.cause_claim_id and c.user_id=new.user_id and r.coins=new.coin_delta;
 if not found then raise exception using errcode='23514',message='journal amount must match the claimed rule'; end if;
 return new;
end $$;
revoke execute on function private.is_story_claim(uuid),private.guard_story_journal() from public,anon,authenticated,service_role;
grant execute on function private.is_story_claim(uuid) to fact_runtime;
drop trigger wallet_cause_writer_pending on private.wallet_entries;
create trigger wallet_cause_writer_pending before insert on private.wallet_entries for each row
 when (not private.is_story_claim(new.cause_claim_id)) execute function private.guard_cause_journal();
create trigger wallet_story_writer before insert on private.wallet_entries for each row
 when (private.is_story_claim(new.cause_claim_id)) execute function private.guard_story_journal();

-- 4. Zeilenregeln der Laufzeitrolle ----------------------------------------------------
-- Alles hängt an der Quelle, und die gehört dem Konto, das freigegeben hat.
create policy runtime_story_source on private.reward_sources for insert to fact_runtime
 with check(cause_code='story_approved' and source_kind='submission' and command_actor=(select private.request_actor()));
create policy runtime_story_claim on private.reward_cause_claims to fact_runtime
 using(cause_code='story_approved' and exists(select 1 from private.reward_sources s where s.id=source_id and s.command_actor=(select private.request_actor())))
 with check(cause_code='story_approved' and exists(select 1 from private.reward_sources s where s.id=source_id and s.command_actor=(select private.request_actor())));
create policy runtime_story_journal on private.wallet_entries for insert to fact_runtime
 with check(kind='reward' and private.is_story_claim(cause_claim_id));
-- Das Guthaben einer Person, deren Geschichte dieses Konto freigegeben hat.
create function private.approved_story_of(p_user uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from private.reward_cause_claims c join private.reward_sources s on s.id=c.source_id
  where c.user_id=p_user and c.cause_code='story_approved' and s.command_actor=private.request_actor())
$$;
revoke execute on function private.approved_story_of(uuid) from public,anon,authenticated,service_role;
grant execute on function private.approved_story_of(uuid) to fact_runtime;
create policy runtime_story_balance on app.wallet_balances to fact_runtime
 using(private.approved_story_of(user_id)) with check(private.approved_story_of(user_id));

-- 5. Zahlen -------------------------------------------------------------------------------
-- Läuft als fact_runtime nach der Quittung einer Freigabe. Reihenfolge der Sperren
-- wie in submit_puzzle_answer: Regel, dann Konto. Gibt es die Verfasserin nicht
-- mehr, hat sie selbst freigegeben oder ist die Regel aus, geht die Freigabe ohne
-- Zahlung durch.
create function private.pay_story_reward() returns trigger language plpgsql security invoker set search_path='' as $$
declare v_submission uuid:=(new.result #>> '{data,submission_id}')::uuid; v_author uuid; rule private.reward_cause_versions; v_source uuid; v_claim uuid;
begin
 select s.author_id into v_author from app.fact_submissions s join app.profiles p on p.id=s.author_id
 where s.id=v_submission and s.state='approved' and s.target_fact_id is null and s.author_id<>new.actor_id;
 if not found then return null; end if;
 select r.* into rule from private.reward_cause_current c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.cause_code='story_approved' and r.active for share of c;
 if not found then return null; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||v_author::text,0));
 insert into private.reward_sources(cause_code,source_kind,submission_id,command_name,command_actor,command_operation)
 values('story_approved','submission',v_submission,new.command,new.actor_id,new.operation_id) returning id into v_source;
 insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(v_author,'story_approved',v_source,rule.id) returning id into v_claim;
 insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(v_author,'reward','story_approved:'||v_claim::text,v_claim,rule.coins);
 insert into app.wallet_balances(user_id,coin_balance) values(v_author,rule.coins)
 on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
 return null;
end $$;
revoke execute on function private.pay_story_reward() from public,anon,authenticated,service_role,fact_runtime;
create trigger story_reward after insert on private.command_receipts for each row
 when (new.command='approve_new_fact_submission') execute function private.pay_story_reward();
commit;
