begin;
-- 026 (P91, J30): Hinweise kosten keine Münzen, senken aber den Lohn des
-- Rätsels. Entschieden von Janek am 22.12.2026: 10 Münzen ohne Hinweis, 7 mit
-- einem, 4 mit zwei, nie weniger als 1. Das ist eine Änderung der
-- Belohnungsregeln, freigegeben vom Eigentümer; Einzelheiten in
-- docs/rebuild/p91-einspielbarer-stand.md.
--
-- Die Regel puzzle_solved bleibt der Ausgangswert (heute 10, J24). Jeder
-- Hinweis, den das Konto zu diesem Rätsel aufgedeckt hat, egal in welcher
-- Sprache und welcher Fassung, zieht 3 ab; zahlt die Regel Münzen, bleibt
-- mindestens 1. XP und Punkte ändern sich nicht (beide sind heute 0).
--
-- Gezählt wird beim Lösen, unter derselben Sperre je Konto, die auch
-- buy_puzzle_hint nimmt. Ein Hinweis nach dem Lösen ändert nichts mehr.
-- Das Journal prüft den Betrag gegen dieselbe Rechnung, ein Aufrufer kann ihn
-- also weiter nicht bestimmen. Am Vertrag in public kommt nur ein Feld dazu:
-- hints_used in der Antwort von submit_puzzle_answer.

-- J30: kein Hinweis kostet Münzen. Die Regel bleibt anpassbar (Dairen, PR #72),
-- ausgeliefert wird sie mit 0. Steht dort etwas anderes, hat jemand von Hand
-- umgestellt, und diese Migration bricht ab, statt doppelt abzuziehen.
do $$ begin
 if exists(select 1 from (select prices from private.hint_price_rules order by version desc limit 1) r where 0<>any(r.prices)) then
  raise exception 'hint prices are not zero; J30 says hints cost no coins';
 end if;
end $$;

-- Der Lohn eines Rätsels nach Hinweisen. Eine Stelle für die Zahlen 3 und 1.
create function private.puzzle_reward_coins(p_rule_coins bigint,p_hints integer) returns bigint language sql immutable security invoker set search_path='' as $$
 select case when coalesce(p_rule_coins,0)<=0 then 0::bigint else greatest(1::bigint,p_rule_coins-3*greatest(coalesce(p_hints,0),0)) end
$$;
-- Wie viele Hinweise ein Konto zu einem Rätsel aufgedeckt hat. Die Käufe hängen
-- am Rätsel, nicht an Fassung oder Sprache.
create function private.puzzle_hints_used(p_user uuid,p_puzzle uuid) returns integer language sql stable security invoker set search_path='' as $$
 select count(*)::integer from app.puzzle_hint_purchases where user_id=p_user and puzzle_id=p_puzzle
$$;
revoke execute on function private.puzzle_reward_coins(bigint,integer),private.puzzle_hints_used(uuid,uuid) from public,anon,authenticated,service_role;
grant execute on function private.puzzle_reward_coins(bigint,integer),private.puzzle_hints_used(uuid,uuid) to fact_runtime;

-- Das Journal nimmt beim Rätsel den Betrag nach Hinweisen. Der Rumpf ist der
-- aus 20261219090000; neu ist nur die Zeile mit expected_coins.
create or replace function private.guard_cause_journal() returns trigger language plpgsql security invoker set search_path='' as $$
declare rule private.reward_cause_versions; entry jsonb; expected_coins bigint;
begin
 if new.cause_claim_id is null then return new; end if;
 select r.* into rule from private.reward_cause_claims c join private.reward_cause_versions r on r.id=c.rule_version_id
 where c.id=new.cause_claim_id and c.user_id=new.user_id and (c.cause_code='puzzle_solved' or private.is_level_cause(c.cause_code));
 if not found then raise exception using errcode='0A000',message='generic reward journal writer not activated'; end if;
 expected_coins:=rule.coins;
 if rule.cause_code='puzzle_solved' then
  select private.puzzle_reward_coins(rule.coins,private.puzzle_hints_used(new.user_id,s.puzzle_id)) into strict expected_coins
  from private.reward_cause_claims c join private.reward_sources s on s.id=c.source_id where c.id=new.cause_claim_id;
 end if;
 entry:=to_jsonb(new);
 if (tg_table_name='wallet_entries' and (entry->>'coin_delta')::bigint is distinct from expected_coins) or
 (tg_table_name='progress_entries' and ((entry->>'xp_delta')::bigint,(entry->>'score_delta')::bigint) is distinct from (rule.xp,rule.score)) then
  raise exception using errcode='23514',message='journal amount must match the claimed rule'; end if;
 return new;
end $$;

-- Der Rumpf ist der aus 20261216160000. Neu: coins, hints und das Feld
-- hints_used; gebucht und gemeldet wird coins statt rule.coins.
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
 if pays then coins:=private.puzzle_reward_coins(rule.coins,hints); end if;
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
comment on function public.submit_puzzle_answer(uuid,text,text,uuid) is 'Vertrag zur App: wertet eine Antwort aus. p_answer ist bei Auswahl die choice_id, sonst der getippte Text. credited_coins ist der Lohn nach Hinweisen (J30), hints_used die Zahl der aufgedeckten Hinweise. Nur mit Konto.';
commit;
