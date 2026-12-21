-- submit_puzzle_answer (P13): Auswertung, Sprache, Versuche, Belohnung, Rechte.
--
-- Die Rätsel entstehen hier selbst, an zwei veröffentlichten Fakten des Seeds,
-- alle auf Deutsch und Englisch (E8). Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(97);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('51111111-1111-4111-8111-111111111111', 'p13a@test.local'),
               ('52222222-2222-4222-8222-222222222222', 'p13b@test.local')) u(id, mail);

select set_config('t.fact', min(id)::text, true),
       set_config('t.fact2', max(id)::text, true)
  from app.facts where status = 'published';

-- Legt ein Rätsel an und veröffentlicht es. texts: {"de":{...},"en":{...}},
-- die Werte sind die Spalten der Lösung.
create function pg_temp.make_puzzle(p_name text, p_evaluation text, p_texts jsonb,
  p_presentation text default 'vor-ort', p_fact text default null)
returns void language plpgsql as $$
declare v_puzzle uuid; v_version uuid; t record;
begin
  insert into app.puzzles (fact_id)
  values (coalesce(p_fact, current_setting('t.fact'))::bigint) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, p_presentation, p_evaluation, 'mittel') returning id into v_version;
  for t in select key as lang, value as s from jsonb_each(p_texts) loop
    insert into app.puzzle_texts (puzzle_version_id, language_code, question)
    values (v_version, t.lang, 'Frage ' || t.lang);
    if p_evaluation = 'choice' then
      insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label)
      select v_version, t.lang, 'c' || n, n, 'Wahl ' || n from generate_series(1, 4) n;
    end if;
    insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts,
      expected_number, tolerance, correct_choice_id, explanation)
    values (v_version, t.lang,
      case when t.s ? 'accept' then array(select jsonb_array_elements_text(t.s->'accept')) end,
      (t.s->>'number')::numeric, (t.s->>'tolerance')::numeric, t.s->>'choice', 'Erklärung ' || t.lang);
  end loop;
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  perform set_config('t.' || p_name, v_version::text, true);
end $$;

select pg_temp.make_puzzle('tuerme', 'text', '{"de":{"accept":["vier"]},"en":{"accept":["4"]}}');
select pg_temp.make_puzzle('farbe', 'text', '{"de":{"accept":["Blau","Himmelblau"]},"en":{"accept":["Blue"]}}');
select pg_temp.make_puzzle('ja_nein', 'text', '{"de":{"accept":["Ja"]},"en":{"accept":["Yes"]}}');
select pg_temp.make_puzzle('wahl', 'choice', '{"de":{"choice":"c2"},"en":{"choice":"c2"}}', 'mcq');
select pg_temp.make_puzzle('kompass', 'text', '{"de":{"accept":["Nordosten"]},"en":{"accept":["Northeast"]}}', 'kompass');
select pg_temp.make_puzzle('zaehlen', 'count', '{"de":{"number":12},"en":{"number":12}}', 'zaehlen');
select pg_temp.make_puzzle('exakt', 'count', '{"de":{"number":12,"tolerance":0},"en":{"number":12,"tolerance":0}}', 'zaehlen');
select pg_temp.make_puzzle('zahl', 'number', '{"de":{"number":1200},"en":{"number":1200}}');
select pg_temp.make_puzzle('schaetzen', 'estimate', '{"de":{"number":100,"tolerance":10},"en":{"number":100,"tolerance":10}}');
select pg_temp.make_puzzle('lohn', 'text', '{"de":{"accept":["Blau"]},"en":{"accept":["Blau"]}}');
select pg_temp.make_puzzle('lohn2', 'text', '{"de":{"accept":["Blau"]},"en":{"accept":["Blau"]}}');
select pg_temp.make_puzzle('lohn3', 'text', '{"de":{"accept":["Blau"]},"en":{"accept":["Blau"]}}');
select pg_temp.make_puzzle('pause', 'text', '{"de":{"accept":["Blau"]},"en":{"accept":["Blue"]}}');
select pg_temp.make_puzzle('anderswo', 'text', '{"de":{"accept":["Blau"]},"en":{"accept":["Blau"]}}', 'vor-ort', current_setting('t.fact2'));
select pg_temp.make_puzzle('frage', 'text', '{"de":{"accept":["?"]},"en":{"accept":["?"]}}');

-- Ein Entwurf und eine überholte Fassung.
insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
select puzzle_id, 2, 'vor-ort', 'text', 'mittel' from app.puzzle_versions
 where id = current_setting('t.lohn3')::uuid
returning set_config('t.entwurf', id::text, true);

create function pg_temp.answer(p_name text, p_answer text, p_language text default 'de',
  p_operation uuid default gen_random_uuid())
returns jsonb language sql as $$
  select public.submit_puzzle_answer(current_setting('t.' || p_name)::uuid, p_language, p_answer, p_operation) -> 'data'
$$;
create function pg_temp.login(p_user text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role',
    'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Rechte ------------------------------------------------------------------
set local role anon;
select throws_ok($$ select pg_temp.answer('tuerme', 'vier') $$, '42501', null, 'anon wertet nichts aus');
reset role;
set local role authenticated;
select pg_temp.login('51111111-1111-4111-8111-111111111111', true);
select throws_ok($$ select pg_temp.answer('tuerme', 'vier') $$, '42501', null, 'ein Gastkonto wertet nichts aus');
select pg_temp.login('51111111-1111-4111-8111-111111111111');
select throws_ok($$ select * from app.puzzle_attempts $$, '42501', null, 'niemand liest die Versuche direkt');
select throws_ok(
  $$ insert into app.puzzle_attempts (user_id, puzzle_id, attempt_no, puzzle_version_id, language_code, correct, operation_id)
     select '51111111-1111-4111-8111-111111111111', puzzle_id, 1, id, 'de', true, gen_random_uuid()
       from app.puzzle_versions limit 1 $$,
  '42501', null, 'niemand trägt sich selbst als Löser ein');
select throws_ok(
  $$ select private.configure_puzzle_reward_rule(1000, 0, 0, 1, 'mehr', gen_random_uuid()) $$,
  '42501', null, 'authenticated stellt keine Belohnung ein');
select throws_ok(
  $$ select private.puzzle_is_correct(v, 'de', 'Blau') from app.puzzle_versions v $$,
  '42501', null, 'authenticated erreicht den Vergleich nicht am Zähler vorbei');
reset role;
select is_empty(
  $$ select p.oid::regprocedure::text, r.role from pg_proc p join pg_namespace n on n.oid = p.pronamespace,
       unnest(array['anon','service_role']) r(role)
      where n.nspname in ('public','private') and p.proname ~ 'puzzle_(answer|normalize|compass|number|is_correct|reward)'
        and has_function_privilege(r.role, p.oid, 'execute') $$,
  'weder anon noch service_role führen etwas davon aus');
select is(
  (select pg_get_function_identity_arguments('public.submit_puzzle_answer'::regproc)),
  'p_puzzle_version_id uuid, p_language text, p_answer text, p_operation uuid',
  'der Aufrufer kann keinen Betrag nennen');

set local role authenticated;

-- 2. Auswertung --------------------------------------------------------------
select is(pg_temp.answer('tuerme', 'vier') ->> 'correct', 'true', 'Text: die Lösung');
select is(pg_temp.answer('tuerme', '4') ->> 'correct', 'true', 'Text: Ziffer statt Zahlwort');
select is(pg_temp.answer('tuerme', '  VIER! ') ->> 'correct', 'true', 'Text: Schreibung, Satzzeichen und Leerraum zählen nicht');
select is(pg_temp.answer('tuerme', 'four', 'en') ->> 'correct', 'true', 'Text: englisches Zahlwort auf Englisch');
select is(pg_temp.answer('tuerme', 'fünf') ->> 'correct', 'false', 'Text: falsche Zahl');
select is(pg_temp.answer('farbe', 'Blue', 'en') ->> 'correct', 'true', 'E-08: auf Englisch zählt die englische Antwort');
select is(pg_temp.answer('farbe', 'Blau', 'en') ->> 'correct', 'false', 'E-08: verglichen wird mit der Lösung der gefragten Sprache');
select is(pg_temp.answer('farbe', 'himmelblau') ->> 'correct', 'true', 'Text: jede akzeptierte Fassung');
select is(pg_temp.answer('ja_nein', 'yes') ->> 'correct', 'true', 'Text: Ja und Yes sind gleich');
select is(pg_temp.answer('wahl', 'c2') ->> 'correct', 'true', 'Auswahl: die richtige Option');
select is(pg_temp.answer('wahl', 'c1') ->> 'correct', 'false', 'Auswahl: eine falsche Option');
select is(pg_temp.answer('kompass', 'NE') ->> 'correct', 'true', 'Kompass: der Code');
select is(pg_temp.answer('kompass', 'NO') ->> 'correct', 'true', 'Kompass: deutsche Kurzform');
select is(pg_temp.answer('kompass', 'Nordosten', 'en') ->> 'correct', 'true', 'Kompass: Richtungen gelten in beiden Sprachen');
select is(pg_temp.answer('kompass', 'SW') ->> 'correct', 'false', 'Kompass: falsche Richtung');
select is(pg_temp.answer('zaehlen', 'elf') ->> 'correct', 'true', 'Zählen: ohne Angabe ist eins daneben erlaubt');
select is(pg_temp.answer('zaehlen', '14') ->> 'correct', 'false', 'Zählen: zwei daneben ist falsch');
select is(pg_temp.answer('exakt', '12') ->> 'correct', 'true', 'Zählen: Toleranz 0, genau');
select is(pg_temp.answer('exakt', '11') ->> 'correct', 'false', 'Zählen: Toleranz 0 gilt');
select is(pg_temp.answer('zahl', '1.200') ->> 'correct', 'true', 'Zahl: deutscher Tausenderpunkt');
select is(pg_temp.answer('zahl', '1,200', 'en') ->> 'correct', 'true', 'Zahl: englisches Tausenderkomma');
select is(pg_temp.answer('zahl', '1.200', 'en') ->> 'correct', 'false', 'Zahl: auf Englisch ist 1.200 eins Komma zwei');
select is(pg_temp.answer('schaetzen', '110') ->> 'correct', 'true', 'Schätzen: am Rand der Toleranz');
select is(pg_temp.answer('schaetzen', '110,5') ->> 'correct', 'false', 'Schätzen: knapp daneben, mit deutschem Komma');

-- 3. Was sich nicht auswerten lässt, zählt nicht -----------------------------
select pg_temp.login('52222222-2222-4222-8222-222222222222');
select throws_ok($$ select pg_temp.answer('wahl', 'c9') $$, '22023', 'answer does not fit this puzzle', 'eine Option, die es nicht gibt');
select throws_ok($$ select pg_temp.answer('wahl', 'Wahl 2') $$, '22023', 'answer does not fit this puzzle', 'die Beschriftung ist keine Option');
select throws_ok($$ select pg_temp.answer('exakt', 'viele') $$, '22023', 'answer does not fit this puzzle', 'keine Zahl');
select throws_ok($$ select pg_temp.answer('farbe', ' ?! ') $$, '22023', 'answer does not fit this puzzle', 'nur Satzzeichen');
select throws_ok($$ select pg_temp.answer('frage', '?') $$, '22023', 'answer does not fit this puzzle', 'leer ist auch dann nicht richtig, wenn die Lösung leer ist');
select throws_ok($$ select pg_temp.answer('farbe', repeat('x', 1001)) $$, '22023', null, 'zu lang');
select throws_ok($$ select pg_temp.answer('farbe', null) $$, '22023', null, 'ohne Antwort');
select throws_ok($$ select pg_temp.answer('farbe', 'Blau', 'de', null) $$, '22023', null, 'ohne Operationskennung');
select throws_ok($$ select pg_temp.answer('ja_nein', 'Ja', 'it') $$, '22023', 'puzzle not available in this language', 'ohne italienische Fassung kein Ersatz durch Deutsch');
select throws_ok($$ select pg_temp.answer('farbe', 'Blau', 'kauderwelsch') $$, '22023', 'puzzle not available in this language', 'unbekannte Sprache');
select throws_ok($$ select public.submit_puzzle_answer(gen_random_uuid(), 'de', 'Blau', gen_random_uuid()) $$, '22023', 'published puzzle required', 'unbekanntes Rätsel');
select throws_ok($$ select pg_temp.answer('entwurf', 'Blau') $$, '22023', 'published puzzle required', 'ein Entwurf klingt wie ein unbekanntes Rätsel');
reset role;
select is((select count(*) from app.puzzle_attempts where user_id = '52222222-2222-4222-8222-222222222222'), 0::bigint,
  'keiner dieser Aufrufe kostet einen Versuch');

-- 4. Versuche ----------------------------------------------------------------
set local role authenticated;
select set_config('t.r1', pg_temp.answer('farbe', 'Rot')::text, true);
select is(current_setting('t.r1')::jsonb ->> 'attempts_left', '1', 'getippt: nach dem ersten Fehler bleibt ein Versuch');
select is(current_setting('t.r1')::jsonb ->> 'locked_until', null, 'und nichts ist gesperrt');
select is(current_setting('t.r1')::jsonb ->> 'explanation', null, 'falsch: keine Erklärung');
select ok(current_setting('t.r1') !~* 'blau|blue|himmel', 'falsch: die Lösung steht nirgends in der Antwort');
select is(pg_temp.answer('farbe', 'Green', 'en') ->> 'attempts_left', '0', 'beide Sprachen teilen sich die Versuche');
select throws_ok($$ select pg_temp.answer('farbe', 'Blau') $$, '55000', 'puzzle attempts exhausted', 'der dritte Versuch ist gesperrt, auch der richtige');
select set_config('t.r2', pg_temp.answer('wahl', 'c1')::text, true);
select is(current_setting('t.r2')::jsonb ->> 'attempts_left', '0', 'Auswahl: nur ein Versuch');
select ok((current_setting('t.r2')::jsonb ->> 'locked_until')::timestamptz between now() + interval '23 hours 59 minutes' and now() + interval '24 hours 1 minute',
  'gesperrt für 24 Stunden');
select throws_ok($$ select pg_temp.answer('wahl', 'c2') $$, '55000', null, 'durchprobieren geht nicht');
select is(pg_temp.answer('kompass', 'S') ->> 'attempts_left', '0', 'Kompass zählt als Auswahl');
select pg_temp.login('51111111-1111-4111-8111-111111111111');
select is(pg_temp.answer('anderswo', 'Blau') ->> 'correct', 'true', 'die Sperre von B trifft A nicht');
reset role;

-- Nach 24 Stunden geht es weiter: alte Versuche, wie vor einem Tag gemacht.
insert into app.puzzle_attempts (user_id, puzzle_id, attempt_no, puzzle_version_id, language_code, correct, attempted_at, operation_id)
select '52222222-2222-4222-8222-222222222222', v.puzzle_id, n, v.id, 'de', false, now() - interval '24 hours 1 minute', gen_random_uuid()
  from app.puzzle_versions v, generate_series(1, 2) n where v.id = current_setting('t.lohn2')::uuid;
insert into app.puzzle_attempts (user_id, puzzle_id, attempt_no, puzzle_version_id, language_code, correct, attempted_at, operation_id)
select '52222222-2222-4222-8222-222222222222', v.puzzle_id, n, v.id, 'de', false, now() - n * interval '9 hours', gen_random_uuid()
  from app.puzzle_versions v, generate_series(1, 2) n where v.id = current_setting('t.lohn3')::uuid;
set local role authenticated;
select pg_temp.login('52222222-2222-4222-8222-222222222222');
select is(pg_temp.answer('lohn2', 'Rot') ->> 'attempts_left', '1', 'ein Tag später zählen die alten Versuche nicht mehr');
select throws_ok($$ select pg_temp.answer('lohn3', 'Blau') $$, '55000', null, 'vor Ablauf des Tages zählen sie');

-- 5. Wiederholen und noch einmal lösen ----------------------------------------
select pg_temp.login('51111111-1111-4111-8111-111111111111');
select set_config('t.r3', pg_temp.answer('lohn', 'Rot', 'de', 'a1300000-0000-4000-8000-000000000001')::text, true);
select is(pg_temp.answer('lohn', 'Rot', 'de', 'a1300000-0000-4000-8000-000000000001')::text, current_setting('t.r3'),
  'dieselbe Operation liefert dieselbe Antwort');
select throws_ok($$ select pg_temp.answer('lohn', 'Blau', 'de', 'a1300000-0000-4000-8000-000000000001') $$,
  '22023', 'operation_id payload conflict', 'mit anderer Antwort wird sie abgelehnt');
-- Zehn andere Rätsel hat Konto A oben schon gelöst, jedes zahlt 10 Münzen (J24).
select is((select coin_balance from public.wallet_balance), 100::bigint, 'ausgeliefert zahlt jedes gelöste Rätsel 10 Münzen');
select is((select count(*) from public.progress_totals where xp <> 0 or score <> 0), 0::bigint, 'aber weder XP noch Punkte');
select set_config('t.r4', pg_temp.answer('lohn', 'Blau', 'de', 'a1300000-0000-4000-8000-000000000003')::text, true);
select is(current_setting('t.r4')::jsonb ->> 'correct', 'true', 'die Wiederholung hat keinen Versuch gekostet');
select is(current_setting('t.r4')::jsonb ->> 'explanation', 'Erklärung de', 'richtig: die Erklärung in der gefragten Sprache');
select is(current_setting('t.r4')::jsonb - 'explanation' - 'puzzle_id' - 'puzzle_version_id' - 'language',
  '{"correct":true,"already_solved":false,"attempts_left":null,"locked_until":null,"rewarded":true,"credited_coins":10,"credited_xp":0,"credited_score":0,"hints_used":0,"coin_balance":110,"xp":0,"score":0}'::jsonb,
  'J24: 10 Münzen, keine XP, keine Punkte');
-- Genau einmal: dieselbe Operation, eine neue und die andere Sprache.
select is(pg_temp.answer('lohn', 'Blau', 'de', 'a1300000-0000-4000-8000-000000000003')::text, current_setting('t.r4'), 'die wiederholte Anfrage zahlt nicht noch einmal');
select is(pg_temp.answer('lohn', 'Blau') -> 'already_solved', 'true'::jsonb, 'noch einmal richtig: schon gelöst');
select is(pg_temp.answer('lohn', 'Blau', 'en') ->> 'credited_coins', '0', 'auf Englisch gelöst zahlt es kein zweites Mal');
select is((select coin_balance from public.wallet_balance), 110::bigint, 'der Stand bleibt bei 110');
select is(pg_temp.answer('lohn', 'Rot') ->> 'attempts_left', null, 'gelöst: es wird nicht mehr gezählt');
reset role;
select results_eq(
  $$ select attempt_no, correct from app.puzzle_attempts a join app.puzzle_versions v on v.id = a.puzzle_version_id
      where user_id = '51111111-1111-4111-8111-111111111111' and v.id = current_setting('t.lohn')::uuid order by 1 $$,
  $$ values (1, false), (2, true) $$, 'gespeichert sind genau die zwei Versuche');
select throws_ok($$ update app.puzzle_attempts set correct = true $$, '55000', null, 'Versuche sind unveränderlich');
select throws_ok(
  $$ insert into app.puzzle_attempts (user_id, puzzle_id, attempt_no, puzzle_version_id, language_code, correct, operation_id)
     select user_id, puzzle_id, 99, puzzle_version_id, 'de', true, gen_random_uuid() from app.puzzle_attempts where correct limit 1 $$,
  '23505', null, 'ein Rätsel ist je Konto höchstens einmal gelöst');

-- 6. Belohnung, hier aus- und mit erfundenen Beträgen wieder eingeschaltet -----
select lives_ok($$ select private.configure_puzzle_reward_rule(0, 0, 0, 2, 'aus', gen_random_uuid()) $$, 'dreimal null schaltet aus');
set local role authenticated;
select is(pg_temp.answer('pause', 'Blau') ->> 'rewarded', 'false', 'ausgeschaltet gibt es nichts');
reset role;
select throws_ok($$ select private.configure_puzzle_reward_rule(7, 3, 2, 2, 'Test', gen_random_uuid()) $$, '40001', null, 'einschalten mit veralteter Version');
select throws_ok($$ select private.configure_puzzle_reward_rule(-1, 3, 2, 3, 'Test', gen_random_uuid()) $$, '22023', null, 'kein negativer Betrag');
select lives_ok($$ select private.configure_puzzle_reward_rule(7, 3, 2, 3, 'Test', gen_random_uuid()) $$, 'der Eigentümer schaltet per SQL ein');
set local role authenticated;
select is(pg_temp.answer('pause', 'Blau') ->> 'rewarded', 'false', 'vorher Gelöstes zahlt nicht nach');
select is(pg_temp.answer('lohn2', 'Rot') ->> 'rewarded', 'false', 'falsch: keine Belohnung');
select set_config('t.r5', pg_temp.answer('lohn2', 'Blau', 'de', 'a1300000-0000-4000-8000-000000000002')::text, true);
select is((current_setting('t.r5')::jsonb - 'explanation' - 'puzzle_id' - 'puzzle_version_id' - 'language'),
  '{"correct":true,"already_solved":false,"attempts_left":null,"locked_until":null,"rewarded":true,"credited_coins":7,"credited_xp":3,"credited_score":2,"hints_used":0,"coin_balance":117,"xp":3,"score":2}'::jsonb,
  'richtig: genau die Regel');
select is(pg_temp.answer('lohn2', 'Blau', 'de', 'a1300000-0000-4000-8000-000000000002')::text, current_setting('t.r5'), 'die Wiederholung zahlt nicht noch einmal');
select is(pg_temp.answer('lohn2', 'Blau') ->> 'credited_coins', '0', 'eine neue Operation auch nicht');
select results_eq($$ select coin_balance from public.wallet_balance $$, $$ values (117::bigint) $$, 'der Stand bleibt bei 117');
reset role;
select results_eq(
  $$ select (select sum(coin_delta)::bigint from private.wallet_entries where user_id = u.id),
            (select sum(xp_delta)::bigint from private.progress_entries where user_id = u.id),
            (select sum(score_delta)::bigint from private.progress_entries where user_id = u.id),
            (select count(*) from private.reward_cause_claims where user_id = u.id)
       from (values ('51111111-1111-4111-8111-111111111111'::uuid)) u(id) $$,
  $$ values (117::bigint, 3::bigint, 2::bigint, 12::bigint) $$, 'Journal und Stand stimmen überein, ein Anspruch je belohntem Rätsel');
-- Auch am Zähler vorbei kommt kein zweiter Anspruch zustande.
select throws_ok(
  $$ insert into private.reward_cause_claims (user_id, cause_code, source_id, rule_version_id)
     select user_id, cause_code, source_id, rule_version_id from private.reward_cause_claims
      where rule_version_id = (select rule_version_id from private.reward_cause_current where cause_code = 'puzzle_solved') limit 1 $$,
  '23505', null, 'ein zweiter Anspruch auf dasselbe Rätsel scheitert an der Tabelle');
select throws_ok(
  $$ insert into private.reward_cause_claims (user_id, cause_code, source_id, rule_version_id)
     select '52222222-2222-4222-8222-222222222222', cause_code, source_id, rule_version_id from private.reward_cause_claims
      where rule_version_id = (select rule_version_id from private.reward_cause_current where cause_code = 'puzzle_solved') limit 1 $$,
  '23514', null, 'ein fremdes Konto beansprucht die Lösung nicht');
set local role fact_runtime;
select throws_ok(
  $$ insert into private.wallet_entries (user_id, kind, source_key, cause_claim_id, coin_delta)
     select user_id, 'reward', 'mehr', id, 1000 from private.reward_cause_claims
      where rule_version_id = (select rule_version_id from private.reward_cause_current where cause_code = 'puzzle_solved') limit 1 $$,
  '23514', null, 'das Journal nimmt nur den Betrag der Regel');
select throws_ok(
  $$ insert into private.reward_cause_claims (user_id, cause_code, source_id, rule_version_id)
     select c.user_id, c.cause_code, c.source_id, r.id from private.reward_cause_claims c
       join private.reward_cause_versions r on r.cause_code = c.cause_code and r.version = 2 limit 1 $$,
  '23514', null, 'eine abgelöste Regel zahlt nicht mehr');
select throws_ok(
  $$ insert into private.reward_sources (cause_code, source_kind, puzzle_id, command_name, command_actor, command_operation)
     select 'puzzle_solved', 'puzzle', puzzle_id, 'submit_puzzle_answer', user_id, operation_id from app.puzzle_attempts where not correct limit 1 $$,
  '23514', null, 'ein falscher Versuch ist kein Anlass');
reset role;
select throws_ok(
  $$ insert into private.reward_causes (code, source_kind, command_name, description, enabled)
     values ('bonus_test', 'submission', 'save_submission', 'x', true) $$,
  '23514', null, 'Anlässe für Einreichungen bleiben gesperrt');
select lives_ok($$ select private.configure_puzzle_reward_rule(5, 0, 0, 4, 'nur Münzen', gen_random_uuid()) $$, 'nur Münzen ist erlaubt');
set local role authenticated;
select is(pg_temp.answer('lohn3', 'Blau') -> 'coin_balance', '122'::jsonb, 'nur Münzen: 5 dazu');
reset role;

-- 7. Nicht mehr veröffentlicht ------------------------------------------------
update app.facts set status = 'archived' where id = current_setting('t.fact2')::bigint;
update app.puzzles set archived_at = now() where id = (select puzzle_id from app.puzzle_versions where id = current_setting('t.zahl')::uuid);
insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (current_setting('t.entwurf')::uuid, 'de', 'Neu'), (current_setting('t.entwurf')::uuid, 'en', 'New');
insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) values (current_setting('t.entwurf')::uuid, 'de', array['Neu']), (current_setting('t.entwurf')::uuid, 'en', array['New']);
update app.puzzle_versions set state = 'published' where id = current_setting('t.entwurf')::uuid;
update app.puzzles set current_version_id = current_setting('t.entwurf')::uuid
 where id = (select puzzle_id from app.puzzle_versions where id = current_setting('t.entwurf')::uuid);
set local role authenticated;
select pg_temp.login('52222222-2222-4222-8222-222222222222');
select throws_ok($$ select pg_temp.answer('anderswo', 'Blau') $$, '22023', 'published puzzle required', 'archivierter Fakt');
select throws_ok($$ select pg_temp.answer('zahl', '1200') $$, '22023', 'published puzzle required', 'archiviertes Rätsel');
select throws_ok($$ select pg_temp.answer('lohn3', 'Blau') $$, '40001', 'puzzle version is no longer current', 'überholte Fassung: neu laden');
reset role;
update app.cities set status = 'draft';
set local role authenticated;
select throws_ok($$ select pg_temp.answer('farbe', 'Blau') $$, '22023', 'published puzzle required', 'Stadt nicht mehr freigeschaltet');

reset role;
select * from finish();
rollback;
