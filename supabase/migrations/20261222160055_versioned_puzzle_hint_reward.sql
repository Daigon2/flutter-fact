begin;
-- D32: a puzzle reward version carries its hint deduction and floor. Existing
-- claims already point to a reward_cause_versions row; later configuration
-- therefore cannot change the amount that an earlier claim was based on.
-- The initial settings remain 3 coins per revealed hint and a floor of 1.

-- The columns and initial 3/1 values are installed in the still-unapplied
-- 20261216110000 migration, before puzzle versions are first inserted. The
-- append-only versions table is never updated here.

-- Keep the existing six-argument API and its operation hash. A base reward
-- change copies the current hint parameters into the next immutable version.
create or replace function private.configure_puzzle_reward_rule(p_coins bigint,p_xp bigint,p_score bigint,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security invoker set search_path='' as $$
declare c private.reward_cause_current; current_rule private.reward_cause_versions; new_rule private.reward_cause_versions; next_version bigint; args jsonb; args_hash text; previous private.reward_config_commands; result jsonb;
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
 select * into strict current_rule from private.reward_cause_versions where id=c.rule_version_id;
 if p_coins>0 and current_rule.minimum_coins>p_coins then
  raise exception using errcode='22023',message='minimum cannot exceed active base coins'; end if;
 select coalesce(max(version),0)+1 into next_version from private.reward_cause_versions where cause_code='puzzle_solved';
 insert into private.reward_cause_versions(cause_code,version,coins,xp,score,active,hint_deduction,minimum_coins) values('puzzle_solved',next_version,p_coins,p_xp,p_score,p_coins>0 or p_xp>0 or p_score>0,current_rule.hint_deduction,current_rule.minimum_coins) returning * into new_rule;
 insert into private.reward_cause_current(cause_code,rule_version_id,version) values('puzzle_solved',new_rule.id,1)
 on conflict(cause_code) do update set rule_version_id=excluded.rule_version_id,version=reward_cause_current.version+1 returning * into c;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('configure_reward','reward_cause_version',new_rule.id::text,p_reason,p_operation,jsonb_build_object('reason','puzzle_solved','rule_version',new_rule.version,'config_version',c.version,'coins',p_coins,'xp',p_xp,'score',p_score,'hint_deduction',new_rule.hint_deduction,'minimum_coins',new_rule.minimum_coins,'active',new_rule.active,'database_role',current_user));
 result:=jsonb_build_object('operation_id',p_operation,'rule_id',new_rule.id,'rule_version',new_rule.version,'config_version',c.version,'coins',new_rule.coins,'xp',new_rule.xp,'score',new_rule.score,'hint_deduction',new_rule.hint_deduction,'minimum_coins',new_rule.minimum_coins,'active',new_rule.active);
 insert into private.reward_config_commands(operation_id,payload_hash,result) values(p_operation,args_hash,result);
 return result;
end $$;

-- Postgres-only, versioned configuration. The same lock and optimistic version
-- as configure_puzzle_reward_rule serialize changes to the common pointer.
create function private.configure_puzzle_hint_reward_rule(
 p_deduction bigint,p_minimum bigint,p_expected_version bigint,p_reason text,p_operation uuid
) returns jsonb language plpgsql security invoker set search_path='' as $$
declare c private.reward_cause_current; current_rule private.reward_cause_versions;
 new_rule private.reward_cause_versions; next_version bigint; args jsonb;
 args_hash text; previous private.reward_config_commands; result jsonb;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL reward configuration required'; end if;
 if p_deduction is null or p_deduction<0 or p_deduction>1000000000 or p_minimum is null or p_minimum<0 then
  raise exception using errcode='22023',message='nonnegative bounded puzzle hint reward values required'; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then
  raise exception using errcode='22023',message='configuration reason required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 args:=jsonb_build_object('cause','puzzle_solved','hint_deduction',p_deduction,'minimum_coins',p_minimum,
  'expected_version',p_expected_version,'reason',p_reason);
 args_hash:=encode(sha256(convert_to(args::text,'UTF8')),'hex');
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.config.puzzle_solved',0));
 select * into previous from private.reward_config_commands where operation_id=p_operation;
 if found then
  if previous.payload_hash is distinct from args_hash then
   raise exception using errcode='22023',message='configuration operation payload conflict'; end if;
  return previous.result;
 end if;
 select * into c from private.reward_cause_current where cause_code='puzzle_solved' for update;
 if not found or c.version is distinct from p_expected_version then
  raise exception using errcode='40001',message='reward configuration version conflict'; end if;
 select * into strict current_rule from private.reward_cause_versions where id=c.rule_version_id;
 if current_rule.coins>0 and p_minimum>current_rule.coins then
  raise exception using errcode='22023',message='minimum cannot exceed active base coins'; end if;
 select coalesce(max(version),0)+1 into next_version from private.reward_cause_versions where cause_code='puzzle_solved';
 insert into private.reward_cause_versions(cause_code,version,coins,xp,score,active,hint_deduction,minimum_coins)
 values('puzzle_solved',next_version,current_rule.coins,current_rule.xp,current_rule.score,current_rule.active,p_deduction,p_minimum)
 returning * into new_rule;
 update private.reward_cause_current set rule_version_id=new_rule.id,version=version+1
 where cause_code='puzzle_solved' returning * into c;
 insert into private.audit_log(action,entity_type,entity_id,reason,operation_id,changes)
 values('configure_reward','reward_cause_version',new_rule.id::text,p_reason,p_operation,
  jsonb_build_object('reason','puzzle_solved','rule_version',new_rule.version,'config_version',c.version,
   'coins',new_rule.coins,'xp',new_rule.xp,'score',new_rule.score,'hint_deduction',p_deduction,
   'minimum_coins',p_minimum,'active',new_rule.active,'database_role',current_user));
 result:=jsonb_build_object('operation_id',p_operation,'rule_id',new_rule.id,'rule_version',new_rule.version,
  'config_version',c.version,'coins',new_rule.coins,'xp',new_rule.xp,'score',new_rule.score,
  'hint_deduction',p_deduction,'minimum_coins',p_minimum,'active',new_rule.active);
 insert into private.reward_config_commands(operation_id,payload_hash,result) values(p_operation,args_hash,result);
 return result;
end $$;
revoke execute on function private.configure_puzzle_hint_reward_rule(bigint,bigint,bigint,text,uuid)
 from public,anon,authenticated,service_role,fact_runtime;

create function private.puzzle_reward_coins(p_rule_coins bigint,p_hints integer,p_deduction bigint,p_minimum bigint)
returns bigint language sql immutable security invoker set search_path='' as $$
 select case when coalesce(p_rule_coins,0)<=0 then 0::bigint
 else greatest(p_minimum,p_rule_coins-p_deduction*greatest(coalesce(p_hints,0),0)) end
$$;
revoke execute on function private.puzzle_reward_coins(bigint,integer,bigint,bigint)
 from public,anon,authenticated,service_role;
grant execute on function private.puzzle_reward_coins(bigint,integer,bigint,bigint) to fact_runtime;

-- The journal and award function below use the claim's or locked current
-- version respectively. No reward amount is accepted from a client.
create or replace function private.guard_cause_journal() returns trigger language plpgsql security invoker set search_path='' as $$
declare rule private.reward_cause_versions; entry jsonb; expected_coins bigint;
begin
 if new.cause_claim_id is null then return new; end if;
 select r.* into rule from private.reward_cause_claims c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.id=new.cause_claim_id and c.user_id=new.user_id and (c.cause_code='puzzle_solved' or private.is_level_cause(c.cause_code));
 if not found then raise exception using errcode='0A000',message='generic reward journal writer not activated'; end if;
 expected_coins:=rule.coins;
 if rule.cause_code='puzzle_solved' then
  select private.puzzle_reward_coins(rule.coins,private.puzzle_hints_used(new.user_id,s.puzzle_id),rule.hint_deduction,rule.minimum_coins) into strict expected_coins
  from private.reward_cause_claims c join private.reward_sources s on s.id=c.source_id where c.id=new.cause_claim_id;
 end if;
 entry:=to_jsonb(new);
 if (tg_table_name='wallet_entries' and (entry->>'coin_delta')::bigint is distinct from expected_coins) or
 (tg_table_name='progress_entries' and ((entry->>'xp_delta')::bigint,(entry->>'score_delta')::bigint) is distinct from (rule.xp,rule.score)) then
  raise exception using errcode='23514',message='journal amount must match the claimed rule'; end if;
 return new;
end $$;

grant create on schema private to fact_runtime;
set local role fact_runtime;
create or replace function private.submit_puzzle_answer(p_puzzle_version_id uuid,p_language text,p_answer text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor();
 v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid; ver app.puzzle_versions;
 is_correct boolean; was_solved boolean; answered_at timestamptz; st record;
 rule private.reward_cause_versions; pays boolean:=false; v_source uuid; v_claim uuid; balance bigint; total_xp bigint; total_score bigint;
 hints integer; coins bigint:=0;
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
 st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 was_solved:=st.solved;
 pays:=pays and is_correct and not was_solved;
 -- J30: unter der Sperre gezählt, die auch buy_puzzle_hint nimmt.
 hints:=private.puzzle_hints_used(actor,v_puzzle);
 if pays then coins:=private.puzzle_reward_coins(rule.coins,hints,rule.hint_deduction,rule.minimum_coins); end if;
 if not was_solved then
  if st.locked_until is not null then raise exception using errcode='55000',message='puzzle attempts exhausted',detail=to_char(st.locked_until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'); end if;
  insert into app.puzzle_attempts(user_id,puzzle_id,attempt_no,puzzle_version_id,language_code,correct,attempted_at,operation_id)
  values(actor,v_puzzle,(select coalesce(max(attempt_no),0)+1 from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle),ver.id,p_language,is_correct,answered_at,p_operation);
  st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 end if;
 if pays and coins>0 then
  insert into app.wallet_balances(user_id,coin_balance) values(actor,coins)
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
  'attempts_left',case when not is_correct and not was_solved then st.allowed-st.used end,
  'locked_until',case when not is_correct and not was_solved then st.locked_until end,
  -- Die Erklärung nennt meist die Lösung. Nach einer falschen Antwort bleibt sie weg.
  'explanation',case when is_correct then (select explanation from private.puzzle_solutions where puzzle_version_id=ver.id and language_code=p_language) end,
  'rewarded',pays,'credited_coins',coins,'credited_xp',case when pays then rule.xp else 0 end,'credited_score',case when pays then rule.score else 0 end,
  'hints_used',hints,
  'coin_balance',coalesce(balance,0),'xp',coalesce(total_xp,0),'score',coalesce(total_score,0)));
 -- Anlass und Journal hängen an der Quittung, deshalb erst nach command_finish.
 if pays then
  insert into private.reward_sources(cause_code,source_kind,puzzle_id,command_name,command_actor,command_operation)
  values('puzzle_solved','puzzle',v_puzzle,'submit_puzzle_answer',actor,p_operation) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(actor,'puzzle_solved',v_source,rule.id) returning id into v_claim;
  if coins>0 then insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(actor,'reward','puzzle_solved:'||v_claim::text,v_claim,coins); end if;
  if rule.xp>0 or rule.score>0 then insert into private.progress_entries(user_id,cause_claim_id,xp_delta,score_delta) values(actor,v_claim,rule.xp,rule.score); end if;
 end if;
 return result;
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;
drop function private.puzzle_reward_coins(bigint,integer);
commit;
