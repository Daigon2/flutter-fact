begin;
-- Eine Belohnung geht nicht mehr verloren, wenn sich ihre Regel genau in dem
-- Moment ändert.
--
-- Beide Funktionen lasen Zeiger und Fassung in einer Abfrage mit „for share of c“.
-- Wartet diese Abfrage auf eine Änderung der Regel, liest Postgres danach nur die
-- gesperrte Zeile neu. Die eben angelegte Fassung sieht die Abfrage nicht, sie
-- findet also keine Zeile. Das Rätsel galt dann als gelöst und die Geschichte als
-- freigegeben, gezahlt wurde nie, auch später nicht. Mit zwei Sitzungen
-- nachgestellt, vorher 0 Münzen, nachher die neue Regel.
--
-- Jetzt sperrt die erste Abfrage den Zeiger, und eine zweite liest die Fassung.
-- Die Reihenfolge der Sperren bleibt: Regel, dann Konto.
--
-- Rümpfe aus 20261222160055 und 20261222190000, sonst unverändert. Rechte und
-- Besitzer bleiben. Rückweg: die Rümpfe von dort wieder einspielen.
grant create on schema private to fact_runtime;
set local role fact_runtime;
create or replace function private.submit_puzzle_answer(p_puzzle_version_id uuid,p_language text,p_answer text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor();
 v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid; ver app.puzzle_versions;
 is_correct boolean; was_solved boolean; answered_at timestamptz; st record;
 rule private.reward_cause_versions; pays boolean:=false; v_source uuid; v_claim uuid; balance bigint; total_xp bigint; total_score bigint;
 hints integer; coins bigint:=0; v_rule uuid;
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
 select rule_version_id into v_rule from private.reward_cause_current where cause_code='puzzle_solved' for share;
 select * into rule from private.reward_cause_versions where id=v_rule and active;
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

create or replace function private.pay_story_reward() returns trigger language plpgsql security invoker set search_path='' as $$
declare v_submission uuid:=(new.result #>> '{data,submission_id}')::uuid; v_author uuid; rule private.reward_cause_versions; v_source uuid; v_claim uuid; v_rule uuid;
begin
 select s.author_id into v_author from app.fact_submissions s join app.profiles p on p.id=s.author_id
 where s.id=v_submission and s.state='approved' and s.target_fact_id is null and s.author_id<>new.actor_id;
 if not found then return null; end if;
 select rule_version_id into v_rule from private.reward_cause_current where cause_code='story_approved' for share;
 select * into rule from private.reward_cause_versions where id=v_rule and active;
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
commit;
