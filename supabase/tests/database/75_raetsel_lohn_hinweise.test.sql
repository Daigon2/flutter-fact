-- Rätsel-Lohn mit Hinweisen (P91, J30, Janek 22.12.2026).
--
-- Hinweise kosten keine Münzen. Jeder aufgedeckte Hinweis senkt den Lohn für
-- das Rätsel: 10 Münzen ohne Hinweis, 7 mit einem, 4 mit zwei, nie weniger als
-- 1. Gezahlt wird weiter höchstens einmal je Konto und Rätsel, mit Anlass,
-- Anspruch und Journalzeile, und das Journal nimmt nur den Betrag, der zur
-- Regel und zu den Hinweisen passt.
--
-- Die Rätsel entstehen hier selbst, am ersten veröffentlichten Fakt des Seeds.
-- Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(44);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('75111111-1111-4111-8111-111111111111', 'p91a@test.local'),
               ('75222222-2222-4222-8222-222222222222', 'p91b@test.local')) u(id, mail);
select set_config('t.a', '75111111-1111-4111-8111-111111111111', true),
       set_config('t.b', '75222222-2222-4222-8222-222222222222', true),
       set_config('t.fact', min(id)::text, true)
  from app.facts where status = 'published';

-- Ein veröffentlichtes Rätsel mit der Lösung „Blau“ und p_hints Hinweisen je Sprache.
create function pg_temp.make_puzzle(p_name text, p_hints integer) returns void language plpgsql as $$
declare v_puzzle uuid; v_version uuid; l text;
begin
  insert into app.puzzles (fact_id) values (current_setting('t.fact')::bigint) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  foreach l in array array['de', 'en'] loop
    insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, l, 'Farbe ' || l);
    insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) values (v_version, l, array['Blau']);
    insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text)
    select v_version, l, n, p_name || ' ' || l || ' ' || n from generate_series(1, p_hints) n;
  end loop;
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  perform set_config('t.' || p_name, v_version::text, true);
end $$;
select pg_temp.make_puzzle(n, h) from (values ('ohne', 3), ('eins', 3), ('zwei', 3), ('drei', 3), ('vier', 4),
  ('sprache', 2), ('falsch', 2), ('danach', 2), ('regel', 2)) v(n, h);

create function pg_temp.login(p_user text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', current_setting('t.' || p_user), 'role',
    'authenticated', 'is_anonymous', false)::text, true)
$$;
-- Deckt die Hinweise 1 bis p_count auf, zum angezeigten Preis 0.
create function pg_temp.hints(p_name text, p_count integer, p_language text default 'de') returns bigint language sql as $$
  select coalesce(sum((public.buy_puzzle_hint(current_setting('t.' || p_name)::uuid, p_language, n, 0, gen_random_uuid()) #>> '{data,paid_coins}')::bigint), 0)
  from generate_series(1, p_count) n
$$;
create function pg_temp.answer(p_name text, p_answer text default 'Blau', p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.submit_puzzle_answer(current_setting('t.' || p_name)::uuid, 'de', p_answer, p_operation) -> 'data'
$$;
create function pg_temp.lohn(p_name text) returns text language sql as $$
  select concat_ws('/', r ->> 'rewarded', r ->> 'credited_coins', r ->> 'hints_used') from pg_temp.answer(p_name) r
$$;
-- Was das Journal für ein Rätsel gebucht hat.
create function pg_temp.journal(p_user text, p_name text) returns bigint language sql as $$
  select coalesce(sum(w.coin_delta), 0)::bigint from private.wallet_entries w
  join private.reward_cause_claims c on c.id = w.cause_claim_id and c.user_id = w.user_id
  join private.reward_sources s on s.id = c.source_id
  join app.puzzle_versions v on v.puzzle_id = s.puzzle_id
  where w.user_id = current_setting('t.' || p_user)::uuid and v.id = current_setting('t.' || p_name)::uuid
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- 1. Hinweise kosten nichts ------------------------------------------------------
select is((select prices from private.hint_price_rules order by version desc limit 1), array[0]::bigint[], 'die Preisregel steht auf 0 für jeden Hinweis');
set local role authenticated;
select pg_temp.login('a');
select is((select jsonb_agg(h -> 'price') from jsonb_array_elements(public.get_puzzle_hints(current_setting('t.vier')::uuid, 'de')) h),
  '[0,0,0,0]'::jsonb, 'die App sieht für jeden Hinweis den Preis 0');
select is(pg_temp.hints('vier', 4), 0::bigint, 'vier Hinweise aufgedeckt, keine Münze bezahlt');

-- 2. Der Lohn sinkt mit jedem Hinweis ---------------------------------------------
select is(pg_temp.lohn('ohne'), 'true/10/0', 'ohne Hinweis 10 Münzen');
select pg_temp.hints('eins', 1);
select is(pg_temp.lohn('eins'), 'true/7/1', 'mit einem Hinweis 7');
select pg_temp.hints('zwei', 2);
select is(pg_temp.lohn('zwei'), 'true/4/2', 'mit zwei Hinweisen 4');
select pg_temp.hints('drei', 3);
select is(pg_temp.lohn('drei'), 'true/1/3', 'mit drei Hinweisen 1');
select is(pg_temp.lohn('vier'), 'true/1/4', 'nie weniger als 1, auch mit vier');
select pg_temp.hints('sprache', 1, 'en');
select is(pg_temp.lohn('sprache'), 'true/7/1', 'ein Hinweis auf Englisch zählt auch für die deutsche Antwort');

-- 3. Falsch, dann richtig: es zählt, was beim Lösen offen war ----------------------
select pg_temp.hints('falsch', 1);
select is(pg_temp.answer('falsch', 'Rot') ->> 'credited_coins', '0', 'eine falsche Antwort zahlt nichts');
select pg_temp.hints('falsch', 2);
select is(pg_temp.lohn('falsch'), 'true/4/2', 'der zweite Versuch zahlt nach zwei Hinweisen 4');

-- 4. Nach dem Lösen ändert ein Hinweis nichts mehr ----------------------------------
select is(pg_temp.lohn('danach'), 'true/10/0', 'gelöst ohne Hinweis');
select is(pg_temp.hints('danach', 2), 0::bigint, 'danach aufgedeckt, wieder ohne Münzen');
select is(pg_temp.lohn('danach'), 'false/0/2', 'noch einmal gelöst zahlt nichts');
reset role;
select is(pg_temp.journal('a', 'danach'), 10::bigint, 'im Journal bleiben die 10 vom ersten Lösen');

-- 5. Wiederholung, Journal und Stand ------------------------------------------------
set local role authenticated;
select pg_temp.login('b');
select pg_temp.hints('regel', 1);
select set_config('t.erst', pg_temp.answer('regel', 'Blau', 'a9100000-0000-4000-8000-000000000001')::text, true);
select is(current_setting('t.erst')::jsonb ->> 'credited_coins', '7', 'Konto B zahlt mit einem Hinweis 7');
select is(pg_temp.answer('regel', 'Blau', 'a9100000-0000-4000-8000-000000000001')::text, current_setting('t.erst'), 'dieselbe Operation liefert dieselbe Quittung');
select is(pg_temp.lohn('eins'), 'true/10/0', 'die Hinweise von Konto A zählen bei B nicht');
reset role;
select is(pg_temp.journal('b', 'regel'), 7::bigint, 'die Wiederholung hat nicht doppelt gebucht');
select results_eq($$ select pg_temp.journal('a', n) from unnest(array['ohne', 'eins', 'zwei', 'drei', 'vier', 'sprache', 'falsch']) n $$,
  $$ values (10::bigint), (7::bigint), (4::bigint), (1::bigint), (1::bigint), (7::bigint), (4::bigint) $$,
  'das Journal hat je Rätsel genau den Lohn gebucht, den die Antwort nannte');
select is((select count(*) from private.wallet_entries where user_id in (current_setting('t.a')::uuid, current_setting('t.b')::uuid) and kind = 'purchase'),
  0::bigint, 'kein Hinweis hat eine Kaufbuchung erzeugt');
select is((select coin_balance from app.wallet_balances where user_id = current_setting('t.a')::uuid),
  (select sum(coin_delta)::bigint from private.wallet_entries where user_id = current_setting('t.a')::uuid), 'Journal und Stand von A stimmen überein');
select is((select count(*) from private.reward_cause_claims where user_id = current_setting('t.a')::uuid and cause_code = 'puzzle_solved'), 8::bigint,
  'acht gelöste Rätsel, acht Ansprüche');

-- 6. Das Journal nimmt nur den Betrag, der zu den Hinweisen passt --------------------
select set_config('t.claim', c.id::text, true) from private.reward_cause_claims c join private.reward_sources s on s.id = c.source_id
  join app.puzzle_versions v on v.puzzle_id = s.puzzle_id where c.user_id = current_setting('t.a')::uuid and v.id = current_setting('t.eins')::uuid;
select throws_ok($$ insert into private.wallet_entries (user_id, kind, source_key, cause_claim_id, coin_delta)
  values (current_setting('t.a')::uuid, 'reward', 'puzzle_solved:x', current_setting('t.claim')::uuid, 10) $$,
  '23514', 'journal amount must match the claimed rule', 'die vollen 10 passen nicht zu einem Rätsel mit Hinweis');
select throws_ok($$ insert into private.wallet_entries (user_id, kind, source_key, cause_claim_id, coin_delta)
  values (current_setting('t.a')::uuid, 'reward', 'puzzle_solved:x', current_setting('t.claim')::uuid, 7) $$,
  '23505', null, 'der richtige Betrag scheitert ein zweites Mal an der Tabelle');

-- 7. Die Regel bleibt der Ausgangswert -----------------------------------------------
select is(private.configure_puzzle_reward_rule(15, 0, 0, 2, 'Test', gen_random_uuid()) ->> 'coins', '15', 'der Eigentümer setzt 15 Münzen');
select results_eq($$ select private.puzzle_reward_coins(15, n, 3, 1) from generate_series(0, 6) n $$,
  $$ values (15::bigint), (12::bigint), (9::bigint), (6::bigint), (3::bigint), (1::bigint), (1::bigint) $$, 'je Hinweis 3 weniger, nie unter 1');
select is(private.puzzle_reward_coins(0, 0, 3, 1), 0::bigint, 'eine Regel ohne Münzen zahlt auch ohne Hinweis keine');

-- 8. Rechte -----------------------------------------------------------------------------
select is_empty($$ select p.oid::regprocedure::text, r.role from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r(role)
  where p.pronamespace = 'private'::regnamespace and p.proname in ('puzzle_reward_coins', 'puzzle_hints_used') and has_function_privilege(r.role, p.oid, 'execute') $$,
  'die Rechnung ruft niemand von außen auf');

-- 9. D32: changing the deduction/floor makes a new immutable rule version ----
select results_eq($$ select hint_deduction,minimum_coins from private.reward_cause_versions
  where cause_code='puzzle_solved' and version in (1,2,3) order by version $$,
  $$ values (3::bigint,1::bigint),(3,1),(3,1) $$,
  'all earlier puzzle versions carry the initial 3/1 parameters');
select set_config('t.hint_config_operation','a9100000-0000-4000-8000-000000000022',true);
select set_config('t.hint_config_result',private.configure_puzzle_hint_reward_rule(
  2,2,3,'D32 test',current_setting('t.hint_config_operation')::uuid)::text,true);
select is(current_setting('t.hint_config_result')::jsonb ->> 'config_version','4',
  'changing hint parameters advances the pointer version');
select is(private.configure_puzzle_hint_reward_rule(2,2,3,'D32 test',
  current_setting('t.hint_config_operation')::uuid)::text,current_setting('t.hint_config_result'),
  'retrying the same configuration operation returns the same result');
select throws_ok($$ select private.configure_puzzle_hint_reward_rule(3,2,3,'D32 test',
  current_setting('t.hint_config_operation')::uuid) $$,'22023','configuration operation payload conflict',
  'same operation ID cannot change its parameters');
select is((select count(*) from private.audit_log
  where operation_id=current_setting('t.hint_config_operation')::uuid),1::bigint,
  'an idempotent retry leaves exactly one audit record');
select is(private.puzzle_reward_coins(15,2,2,2),11::bigint,'new deduction pays 11 after two hints');
select is(private.puzzle_reward_coins(15,10,2,2),2::bigint,'new floor holds even after many hints');
select pg_temp.make_puzzle('neue_regel',3);
set local role authenticated;
select pg_temp.login('a');
select pg_temp.hints('neue_regel',2);
select is(pg_temp.answer('neue_regel')->>'credited_coins','11',
  'new solution uses the current versioned deduction');
reset role;
select is(pg_temp.journal('a','neue_regel'),11::bigint,
  'new journal entry has the current versioned amount');
select is((select r.version from private.reward_cause_claims c
  join private.reward_cause_versions r on r.id=c.rule_version_id
  join private.reward_sources s on s.id=c.source_id
  join app.puzzle_versions v on v.puzzle_id=s.puzzle_id
  where c.user_id=current_setting('t.a')::uuid and v.id=current_setting('t.neue_regel')::uuid),4::bigint,
  'new claim points to the exact rule version used');
select is(pg_temp.journal('a','eins'),7::bigint,
  'changing the rule does not rewrite an earlier journal entry');
select is((select r.hint_deduction from private.reward_cause_claims c
  join private.reward_cause_versions r on r.id=c.rule_version_id
  join private.reward_sources s on s.id=c.source_id
  join app.puzzle_versions v on v.puzzle_id=s.puzzle_id
  where c.user_id=current_setting('t.a')::uuid and v.id=current_setting('t.eins')::uuid),3::bigint,
  'earlier claim still points to the old deduction');
select is(private.configure_puzzle_reward_rule(20,0,0,4,'base changed',gen_random_uuid()) ->> 'coins','20',
  'the existing base-reward configurator still works');
select results_eq($$ select hint_deduction,minimum_coins from private.reward_cause_versions
  where cause_code='puzzle_solved' and version=5 $$,
  $$ values (2::bigint,2::bigint) $$,
  'a base reward update inherits the current hint settings');
select is_empty($$ select p.oid::regprocedure::text from pg_proc p
  where p.pronamespace='private'::regnamespace and p.proname='configure_puzzle_hint_reward_rule'
    and (has_function_privilege('anon',p.oid,'execute') or has_function_privilege('authenticated',p.oid,'execute')) $$,
  'clients cannot change hint reward settings');

select * from finish();
rollback;
