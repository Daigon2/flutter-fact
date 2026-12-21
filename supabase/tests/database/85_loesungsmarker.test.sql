-- Keine Lösung im Fragetext (P76, D9, E-101).
--
-- Der Altbestand hängt an manche Frage „→ ANTWORT_KURZ: …“ an, also die
-- Lösung. Jeder Gast liest den Fragetext über public.facts und
-- get_fact_puzzles. validate_puzzle lehnt deshalb jede Frage mit einem
-- bekannten Lösungsmarker ab, auf jedem Weg zur Veröffentlichung. Eine freie
-- Frage kann eine versteckte Lösung trotzdem enthalten; das bleibt Sache der
-- Redaktion (Dairen, PR #72).
--
-- Die Rätsel entstehen hier selbst. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
values ('00000000-0000-0000-0000-000000000000', '85111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated', 'p76@test.local', now(), now(), false, '{}', '{}');
insert into private.user_roles (user_id, role) values ('85111111-1111-4111-8111-111111111111', 'editor');
select set_config('request.jwt.claims', jsonb_build_object('sub', '85111111-1111-4111-8111-111111111111', 'role', 'authenticated', 'is_anonymous', false)::text, true),
       set_config('t.fact', min(id)::text, true)
  from app.facts where status = 'published';

select is_empty($$ select puzzle_version_id, language_code from app.puzzle_texts where private.puzzle_question_has_solution_marker(question) $$,
  'kein Fragetext im Seed hat einen Marker, auch kein Entwurf');

-- Ein Rätselentwurf, dessen englische Frage p_question ist; die deutsche ist sauber.
create function pg_temp.draft(p_name text, p_question text, p_language text default 'en') returns void language plpgsql as $$
declare v_puzzle uuid; v_version uuid; l text;
begin
  insert into app.puzzles (fact_id) values (current_setting('t.fact')::bigint) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  foreach l in array array['de', 'en'] loop
    insert into app.puzzle_texts (puzzle_version_id, language_code, question)
    values (v_version, l, case when l = p_language then p_question else 'Wie viele Türme hat das Tor?' end);
    insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) values (v_version, l, array['4']);
  end loop;
  perform set_config('t.' || p_name, v_version::text, true);
end $$;
create function pg_temp.publish(p_name text) returns text language sql as $$
  select public.publish_puzzle(v.puzzle_id, v.id, p.version, 'Fertig', gen_random_uuid()) #>> '{data,puzzle_version_id}'
  from app.puzzle_versions v join app.puzzles p on p.id = v.puzzle_id where v.id = current_setting('t.' || p_name)::uuid
$$;

select pg_temp.draft('pfeil', E'How many towers?\n\n→ ANTWORT_KURZ: 4', 'de'),
       pg_temp.draft('ascii', E'How many towers?\n-> ANTWORT KURZ: 4'),
       pg_temp.draft('klein', 'How many towers? antwort_kurz: 4'),
       pg_temp.draft('englisch', E'How many towers?\n\nSHORT_ANSWER: 4'),
       pg_temp.draft('andersrum', 'How many towers? Answer short: 4'),
       pg_temp.draft('tipp', E'How many towers?\n\n→ Count them from the bridge.'),
       pg_temp.draft('wort', 'Is the short answer always the right one?');

-- 1. Bekannte Marker werden abgelehnt ---------------------------------------------
select throws_ok($$ select pg_temp.publish('pfeil') $$, '23514', 'puzzle question must not contain a solution marker', 'der Marker aus dem Altbestand');
select throws_ok($$ select pg_temp.publish('ascii') $$, '23514', 'puzzle question must not contain a solution marker', 'mit ASCII-Pfeil und Leerzeichen');
select throws_ok($$ select pg_temp.publish('klein') $$, '23514', 'puzzle question must not contain a solution marker', 'klein geschrieben');
select throws_ok($$ select pg_temp.publish('englisch') $$, '23514', 'puzzle question must not contain a solution marker', 'die englische Form');
select throws_ok($$ select pg_temp.publish('andersrum') $$, '23514', 'puzzle question must not contain a solution marker', 'und andersherum');
select throws_ok($$ update app.puzzle_versions set state = 'published' where id = current_setting('t.pfeil')::uuid $$,
  '23514', 'puzzle question must not contain a solution marker', 'auch direktes SQL kommt nicht daran vorbei');
select is((select state from app.puzzle_versions where id = current_setting('t.pfeil')::uuid), 'draft', 'der Entwurf bleibt Entwurf');

-- 2. Was kein Marker ist, geht durch ----------------------------------------------
select is(pg_temp.publish('tipp'), current_setting('t.tipp'), 'ein Pfeil mit Tipp ist kein Marker');
select is(pg_temp.publish('wort'), current_setting('t.wort'), 'die Wörter allein ohne Doppelpunkt auch nicht');

-- 3. Die Regel steht an einer Stelle ------------------------------------------------
select ok(private.puzzle_question_has_solution_marker(E'x\n→ ANTWORT_KURZ: 4'), 'die Prüfung erkennt den Marker');
select ok(not private.puzzle_question_has_solution_marker('Wie viele Türme?'), 'und lässt eine Frage in Ruhe');

-- 4. Im Seed und öffentlich steht keine Lösung --------------------------------------
set local role anon;
select is_empty($$ select f.id from public.facts f, jsonb_array_elements(f.puzzle_fit) p where p ->> 'question' ~* 'antwort[ _]kurz' $$,
  'public.facts zeigt keine Lösung');
reset role;
select is_empty($$ select p.oid::regprocedure::text, r.role from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r(role)
  where p.pronamespace = 'private'::regnamespace and p.proname = 'puzzle_question_has_solution_marker' and has_function_privilege(r.role, p.oid, 'execute') $$,
  'die Prüfung ruft niemand von außen auf');

select * from finish();
rollback;
