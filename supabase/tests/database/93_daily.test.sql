-- Daily (P04b, Nr. 17 und 18): vor der Antwort keine Lösung, und die erste
-- Abgabe zählt.
--
-- Alles, was die Lösung verrät, trägt in den Testdaten das Wort GEHEIM. Die
-- Geschichten entstehen über die echten Redaktionsbefehle und verschwinden mit
-- dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(41);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a1700000-0000-4000-8000-00000000000a', 'p04b-a@test.local'),
               ('a1700000-0000-4000-8000-00000000000b', 'p04b-b@test.local'),
               ('a1700000-0000-4000-8000-00000000000e', 'p04b-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('a1700000-0000-4000-8000-00000000000e', 'editor', 'a1700000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'a1700000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
-- Entwurf, Veröffentlichung und Plan. p_days zählt ab dem heutigen Daily-Tag in
-- der voreingestellten Zeitzone (Europe/Berlin, Wechsel um 4 Uhr).
create function pg_temp.issue(p_name text, p_days integer, p_document jsonb) returns void language plpgsql as $$
declare v_version uuid; v_texts jsonb;
begin
  select jsonb_agg(jsonb_build_object('language', l, 'teaser', 'Anreißer', 'question', 'Frage', 'title', 'GEHEIM Titel',
      'body', 'GEHEIM Text', 'source', 'GEHEIM Quelle', 'unit', 'Meter', 'answer_label', 'GEHEIM Antwort'))
    into v_texts from unnest(array['de', 'en']) l;
  v_version := (public.save_daily_draft('p04b-' || p_name, 0, p_document || jsonb_build_object('texts', v_texts),
    'Test', gen_random_uuid()) #>> '{data,version_id}')::uuid;
  perform public.publish_daily_version(v_version, 1, 'Test', gen_random_uuid());
  perform public.plan_daily_issue(((now() at time zone 'Europe/Berlin') - interval '4 hours')::date + p_days,
    v_version, 0, 'Test', gen_random_uuid());
  perform set_config('t.' || p_name, v_version::text, true);
end $$;
create function pg_temp.city_quiz() returns jsonb language sql as $$
  select jsonb_build_object('format', 'city', 'city_id', current_setting('t.city'), 'solution', '{"correct_choice_id":"c3"}'::jsonb,
    'options', (select jsonb_agg(jsonb_build_object('id', 'c' || n, 'position', n, 'de', 'Stadt ' || n, 'en', 'City ' || n)) from generate_series(1, 4) n))
$$;
create function pg_temp.answer(p_name text, p_action text, p_choice text, p_number numeric default null,
  p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.submit_daily_action(current_setting('t.' || p_name)::uuid, p_action, p_choice, p_number, null, p_operation) -> 'data'
$$;
-- Verrät eine Antwort des Servers etwas? Die Stadt ist bei „city“ selbst die Lösung.
create function pg_temp.leaks(p_response jsonb) returns boolean language sql as $$
  select p_response::text ~ ('GEHEIM|correct_choice|expected_number|tolerance|: 4711[,}]|' || current_setting('t.city'))
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;
select set_config('t.city', id::text, true) from app.cities where status = 'live' order by slug limit 1;

set local role authenticated;
select pg_temp.login('e');
select pg_temp.issue('heute', 0, pg_temp.city_quiz()),
       pg_temp.issue('schaetzen', -1, '{"format":"estimate","minimum":0,"maximum":9000,"step":1,"tolerance":100,"options":[],"solution":{"expected_number":4711}}'),
       pg_temp.issue('gelesen', -2, pg_temp.city_quiz()),
       pg_temp.issue('morgen', 3, pg_temp.city_quiz());
select ok(pg_temp.leaks(public.get_daily_editor_version(current_setting('t.heute')::uuid))
  and pg_temp.leaks(public.get_daily_editor_version(current_setting('t.schaetzen')::uuid)),
  'die Suche nach der Lösung schlägt an, wenn eine da ist');

-- 1. Vor der Antwort ------------------------------------------------------------
reset role;
select set_config('request.jwt.claims', '', true);
set local role anon;
select is(public.get_daily_today(l) #>> '{scheduled,question,version_id}', current_setting('t.heute'), 'anon bekommt die Frage von heute, ' || l)
  from unnest(array['de', 'en']) l;
select ok(not pg_temp.leaks(public.get_daily_today(l)), 'ohne Lösung, ' || l)
  from unnest(array['de', 'en']) l;
select is(jsonb_array_length(public.get_daily_today() #> '{scheduled,question,options}'), 4, 'aber mit allen vier Möglichkeiten');
select ok(not pg_temp.leaks(public.get_daily_story(current_setting('t.' || n)::uuid)), 'anon, ' || n || ': keine Lösung')
  from unnest(array['heute', 'schaetzen', 'gelesen']) n;
select throws_ok($$ select public.get_daily_story(current_setting('t.morgen')::uuid) $$, '22023', 'Daily not issued', 'was erst kommt, bekommt anon gar nicht');
select throws_ok($$ select pg_temp.answer('heute', 'answer', 'c3') $$, '42501', null, 'anon gibt nichts ab');
select throws_ok($$ select * from private.daily_story_solutions $$, '42501', null, 'anon liest die Lösungstabelle nicht');
reset role;

set local role authenticated;
select pg_temp.login('a', true);
select throws_ok($$ select pg_temp.answer('heute', 'answer', 'c3') $$, '42501', 'registered account required', 'ein Gastkonto gibt nichts ab');
select pg_temp.login('a');
select ok(not pg_temp.leaks(public.get_daily_today()), 'A vor der Antwort: heute ohne Lösung');
select ok(not pg_temp.leaks(public.get_daily_story(current_setting('t.' || n)::uuid)), 'A vor der Antwort, ' || n || ': keine Lösung')
  from unnest(array['heute', 'schaetzen', 'gelesen']) n;
select results_eq($$ select s -> 'completed_story', s -> 'history', s -> 'reveal' from (select public.get_daily_story(current_setting('t.heute')::uuid) s) x $$,
  $$ values ('false'::jsonb, 'null'::jsonb, 'null'::jsonb) $$, 'sie gilt als offen');
select is(public.get_daily_history(), '[]'::jsonb, 'der Verlauf ist leer');
select throws_ok(format('select * from %s', t), '42501', null, 'A liest ' || t || ' nicht')
  from unnest(array['private.daily_story_solutions', 'app.daily_story_texts', 'app.daily_answers', 'app.daily_schedule']) t;
select throws_ok($$ select public.get_daily_editor_version(current_setting('t.heute')::uuid) $$, '42501', null, 'die Redaktionsansicht ist ohne Rolle zu');
select throws_ok($$ select pg_temp.answer('morgen', 'answer', 'c3') $$, '22023', 'Daily not issued', 'vorab antworten geht nicht');
select throws_ok($$ select pg_temp.answer('heute', 'answer', 'c9') $$, '22023', 'valid Daily choice required', 'eine erfundene Antwort wird abgelehnt');
select is(public.get_daily_history(), '[]'::jsonb, 'und hinterlässt nichts');

-- 2. Die erste Abgabe zählt --------------------------------------------------------
select set_config('t.first', pg_temp.answer('heute', 'answer', 'c1', null, 'a1700000-0000-4000-8000-000000000001')::text, true);
select is(current_setting('t.first')::jsonb #>> '{history,correct}', 'false', 'c1 ist falsch');
select is(current_setting('t.first')::jsonb #>> '{reveal,de,correct_choice_id}', 'c3', 'jetzt kommt die Lösung');
select is(pg_temp.answer('heute', 'answer', 'c1', null, 'a1700000-0000-4000-8000-000000000001')::text, current_setting('t.first'),
  'die wiederholte Operation bekommt dieselbe Antwort');
select throws_ok($$ select pg_temp.answer('heute', 'answer', 'c3', null, 'a1700000-0000-4000-8000-000000000001') $$,
  '22023', 'operation_id payload conflict', 'dieselbe Operation mit anderer Antwort nicht');
select is(pg_temp.answer('heute', 'answer', 'c3') -> 'history', current_setting('t.first')::jsonb -> 'history',
  'mit der verratenen Lösung noch einmal abgeben ändert nichts');
select is(pg_temp.answer('heute', 'skip', null) -> 'history', current_setting('t.first')::jsonb -> 'history', 'nachträglich überspringen auch nicht');
select is(jsonb_path_query_array(public.get_daily_history(), '$[*].history.choice_id'), '["c1"]'::jsonb, 'im Verlauf steht eine Abgabe, die erste');

-- Wer die Lösung gelesen hat, kann danach nicht mehr richtig raten.
select is(pg_temp.answer('gelesen', 'read', null) #>> '{reveal,de,correct_choice_id}', 'c3', 'nur lesen zeigt die Lösung');
select is(pg_temp.answer('gelesen', 'answer', 'c3') #>> '{history,action}', 'read', 'danach zählt keine Antwort mehr');
select is(pg_temp.answer('schaetzen', 'answer', null, 4761) #>> '{history,correct}', 'true', 'geschätzt innerhalb der halben Toleranz: richtig');

-- 3. Ein anderes Konto ---------------------------------------------------------------
select pg_temp.login('b');
select ok(not pg_temp.leaks(public.get_daily_today()), 'B sieht nach der Abgabe von A weiterhin keine Lösung');
select is(public.get_daily_history(), '[]'::jsonb, 'und nichts von A');
select is(pg_temp.answer('heute', 'answer', 'c3') #>> '{history,correct}', 'true', 'B antwortet unabhängig von A');
reset role;
select is((select count(*) from app.daily_answers), 4::bigint, 'nach allen Abgaben: drei Zeilen für A, eine für B');

select * from finish();
rollback;
