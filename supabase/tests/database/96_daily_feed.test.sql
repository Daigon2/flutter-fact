-- Daily als Feed (P22, J5): nach der Geschichte von heute weitere aus allen
-- Städten, Gäste raten ohne Konto, und was ein Gast geraten hat, geht beim
-- Anmelden ins Konto, ohne doppelt zu zählen.
--
-- Wie in 93_daily: alles, was die Lösung verrät, heißt in den Testdaten GEHEIM.
-- Die Geschichten entstehen über die echten Redaktionsbefehle und verschwinden
-- mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(48);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a2200000-0000-4000-8000-00000000000a', 'p22-a@test.local'),
               ('a2200000-0000-4000-8000-00000000000b', 'p22-b@test.local'),
               ('a2200000-0000-4000-8000-00000000000e', 'p22-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('a2200000-0000-4000-8000-00000000000e', 'editor', 'a2200000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'a2200000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
create function pg_temp.guest() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
-- Entwurf und Veröffentlichung, ohne Plan. Merkt Version und Geschichte.
create function pg_temp.publish(p_name text, p_document jsonb, p_publish boolean default true) returns void language plpgsql as $$
declare v_result jsonb; v_texts jsonb;
begin
  select jsonb_agg(jsonb_build_object('language', l, 'teaser', 'Anreißer', 'question', 'Frage', 'title', 'GEHEIM Titel',
      'body', 'GEHEIM Text', 'source', 'GEHEIM Quelle', 'unit', 'Meter', 'answer_label', 'GEHEIM Antwort'))
    into v_texts from unnest(array['de', 'en']) l;
  v_result := public.save_daily_draft('p22-' || p_name, 0, p_document || jsonb_build_object('texts', v_texts), 'Test', gen_random_uuid()) -> 'data';
  if p_publish then
    perform public.publish_daily_version((v_result ->> 'version_id')::uuid, 1, 'Test', gen_random_uuid());
  end if;
  perform set_config('t.' || p_name, v_result ->> 'version_id', true);
  perform set_config('t.story.' || p_name, v_result ->> 'story_id', true);
end $$;
-- p_days zählt ab dem heutigen Daily-Tag (Europe/Berlin, Wechsel um 4 Uhr).
create function pg_temp.plan(p_name text, p_days integer) returns void language sql as $$
  select public.plan_daily_issue(((now() at time zone 'Europe/Berlin') - interval '4 hours')::date + p_days,
    current_setting('t.' || p_name)::uuid, 0, 'Test', gen_random_uuid()) -> 'data'
$$;
create function pg_temp.choices(p_format text, p_count integer, p_city text, p_appeal integer) returns jsonb language sql as $$
  select jsonb_build_object('format', p_format, 'city_id', p_city, 'appeal', p_appeal,
    'solution', jsonb_build_object('correct_choice_id', 'c' || p_count),
    'options', (select jsonb_agg(jsonb_build_object('id', 'c' || n, 'position', n, 'de', 'Wahl ' || n, 'en', 'Choice ' || n)) from generate_series(1, p_count) n))
$$;
create function pg_temp.feed(p_exclude uuid[] default '{}') returns jsonb language sql as $$
  select public.get_daily_feed('de', p_exclude, 20)
$$;
-- Die Namen der Geschichten im Feed, in seiner Reihenfolge.
create function pg_temp.names(p_feed jsonb) returns text[] language sql as $$
  select coalesce(array_agg(n order by i), '{}') from jsonb_array_elements(p_feed -> 'next') with ordinality e(q, i)
  cross join lateral (select substr(k, 3) n from unnest(array['t.heute', 't.gestern', 't.morgen', 't.reserve1', 't.reserve2', 't.reserve3', 't.entwurf']) k
    where current_setting(k) = q ->> 'version_id') x
$$;
create function pg_temp.guess(p_name text, p_action text, p_choice text, p_number numeric default null) returns jsonb language sql as $$
  select public.reveal_daily_guess(current_setting('t.' || p_name)::uuid, p_action, p_choice, p_number)
$$;
create function pg_temp.submit(p_name text, p_action text, p_choice text, p_number numeric, p_operation uuid,
  p_at timestamptz default null) returns jsonb language sql as $$
  select public.submit_daily_action(current_setting('t.' || p_name)::uuid, p_action, p_choice, p_number, p_at, p_operation) -> 'data'
$$;
create function pg_temp.secret(p_response jsonb) returns boolean language sql as $$
  select p_response::text ~ 'GEHEIM|correct_choice|expected_number|tolerance|: 4711[,}]'
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;
select set_config('t.city', id::text, true) from app.cities where slug = 'muenchen';
select set_config('t.city2', id::text, true) from app.cities where slug = 'goettingen';

set local role authenticated;
select pg_temp.login('e');
-- heute: „Welche Stadt?“ in München. gestern: Schätzfrage aus dem Plan.
-- reserve1 bis 3: veröffentlicht, nie geplant, also Reserve wie in der PWA.
-- morgen: geplant, aber noch nicht dran. entwurf: nie veröffentlicht.
select pg_temp.publish('heute', pg_temp.choices('city', 4, current_setting('t.city'), 3)),
       pg_temp.publish('gestern', '{"format":"estimate","minimum":0,"maximum":9000,"step":1,"tolerance":100,"options":[],"solution":{"expected_number":4711}}'::jsonb
         || jsonb_build_object('city_id', current_setting('t.city2'))),
       pg_temp.publish('morgen', pg_temp.choices('truefalse', 2, current_setting('t.city2'), 5)),
       pg_temp.publish('reserve1', pg_temp.choices('odd', 3, current_setting('t.city'), 5)),
       pg_temp.publish('reserve2', pg_temp.choices('truefalse', 2, current_setting('t.city2'), 5)),
       pg_temp.publish('reserve3', pg_temp.choices('truefalse', 2, current_setting('t.city'), 5)),
       pg_temp.publish('entwurf', pg_temp.choices('truefalse', 2, current_setting('t.city2'), 5), false);
select pg_temp.plan('heute', 0), pg_temp.plan('gestern', -1), pg_temp.plan('morgen', 3);

-- 1. Der Feed für einen Gast ------------------------------------------------------
reset role;
set local role anon;
select pg_temp.guest();
select set_config('t.anon', pg_temp.feed()::text, true);
select is(current_setting('t.anon')::jsonb #>> '{today,question,version_id}', current_setting('t.heute'), 'heute steht oben');
select is((select array_agg(n order by n) from unnest(pg_temp.names(current_setting('t.anon')::jsonb)) n),
  array['gestern', 'reserve1', 'reserve2', 'reserve3'], 'danach Plan und Reserve, ohne heute, morgen und den Entwurf');
select is(current_setting('t.anon')::jsonb -> 'answered', 'null'::jsonb, 'ein Gast hat auf dem Server keinen Verlauf');
select ok(not pg_temp.secret(public.get_daily_feed(l, '{}', 20)), 'keine Lösung im Feed, ' || l) from unnest(array['de', 'en']) l;
select is(current_setting('t.anon')::jsonb #>> '{today,question,city_id}', null, 'bei „Welche Stadt?“ fehlt die Stadt');
select ok(not exists(select 1 from jsonb_array_elements(current_setting('t.anon')::jsonb -> 'next') q
  where q ->> 'format' = 'city' and q ? 'city_id' and q ->> 'city_id' is not null), 'auch im Feed');
-- Die Städte prüft der Test mit vollen Rechten nach, anon liest die Tabellen nicht.
reset role;
select ok(not exists(select 1 from jsonb_array_elements(current_setting('t.anon')::jsonb -> 'next') with ordinality a(q, i)
  join jsonb_array_elements(current_setting('t.anon')::jsonb -> 'next') with ordinality b(r, j) on j = i + 1
  join app.daily_stories x on x.id = (q ->> 'story_id')::uuid join app.daily_stories y on y.id = (r ->> 'story_id')::uuid
  where x.city_id = y.city_id), 'nie zweimal dieselbe Stadt hintereinander');
select isnt((select s.city_id::text from app.daily_stories s where s.id = (current_setting('t.anon')::jsonb #>> '{next,0,story_id}')::uuid),
  current_setting('t.city'), 'auch nicht direkt nach heute');
set local role anon;
select is(pg_temp.names(pg_temp.feed(array[current_setting('t.story.reserve1')::uuid, current_setting('t.story.gestern')::uuid])),
  array_remove(array_remove(pg_temp.names(pg_temp.feed()), 'reserve1'), 'gestern'),'was der Gast am Gerät schon hat, lässt der Feed weg');
select is(jsonb_array_length(public.get_daily_feed('de', '{}', 2) -> 'next'), 2, 'die Länge ist begrenzt');
select throws_ok($$ select public.get_daily_feed('fr', '{}', 20) $$, '22023', null, 'nur Deutsch und Englisch');
select throws_ok($$ select public.get_daily_feed('de', '{}', 0) $$, '22023', null, 'mindestens eine');
select throws_ok($$ select public.get_daily_feed('de', (select array_agg(gen_random_uuid()) from generate_series(1, 501)), 20) $$,
  '22023', null, 'höchstens 500 ausgelassene');
select ok(not pg_temp.secret(public.get_daily_story(current_setting('t.reserve2')::uuid)), 'eine Reserve-Geschichte ist lesbar, ohne Lösung');
select throws_ok($$ select public.get_daily_story(current_setting('t.morgen')::uuid) $$, '22023', 'Daily not issued', 'was erst kommt, weiterhin nicht');

-- 2. Ein Gast rät ------------------------------------------------------------------
select set_config('t.g1', pg_temp.guess('heute', 'answer', 'c4')::text, true);
select is(current_setting('t.g1')::jsonb #>> '{history,correct}', 'true', 'c4 ist richtig');
select is(current_setting('t.g1')::jsonb #>> '{reveal,de,correct_choice_id}', 'c4', 'danach kommt die Lösung');
select is(current_setting('t.g1')::jsonb #>> '{reveal,en,title}', 'GEHEIM Titel', 'in beiden Sprachen');
select is(current_setting('t.g1')::jsonb #>> '{history,server_day}', current_setting('t.anon')::jsonb ->> 'server_day', 'mit dem Daily-Tag des Servers');
select is(pg_temp.guess('reserve1', 'answer', 'c1') #>> '{history,correct}', 'false', 'eine Reserve-Geschichte geht auch');
select is(pg_temp.guess('gestern', 'answer', null, 4790) #>> '{history,near}', 'true', 'knapp daneben wie beim Konto');
select is(pg_temp.guess('reserve2', 'read', null) #>> '{history,correct}', null, 'nur lesen');
select throws_ok($$ select pg_temp.guess('morgen', 'answer', 'c1') $$, '22023', 'Daily not issued', 'vorab raten geht nicht');
select throws_ok($$ select pg_temp.guess('entwurf', 'answer', 'c1') $$, '22023', null, 'ein Entwurf geht nicht');
select throws_ok($$ select pg_temp.guess('heute', 'answer', 'c9') $$, '22023', 'valid Daily choice required', 'eine erfundene Antwort nicht');
select throws_ok($$ select pg_temp.guess('heute', 'read', 'c1') $$, '22023', null, 'lesen mit Antwort nicht');
reset role;
select is((select count(*) from app.daily_answers), 0::bigint, 'Raten als Gast hinterlässt nichts');

-- 3. Ein Konto -----------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select throws_ok($$ select pg_temp.guess('heute', 'answer', 'c4') $$, '42501', null, 'ein Konto rät nicht ohne Eintrag');
select pg_temp.login('a', true);
select throws_ok($$ select pg_temp.guess('heute', 'answer', 'c4') $$, '42501', null, 'ein Gastkonto auch nicht');
-- Auch wenn die Rechte einmal weiter gefasst wären: wer eine Kennung trägt,
-- rät hier nicht.
reset role;
set local role anon;
select pg_temp.login('a');
select throws_ok($$ select pg_temp.guess('heute', 'answer', 'c4') $$, '42501', 'guests only, accounts use submit_daily_action',
  'die Funktion selbst weist ein Konto ab');
reset role;
set local role authenticated;
select pg_temp.login('a');
select is(pg_temp.submit('reserve1', 'answer', 'c3', null, gen_random_uuid()) #>> '{history,correct}', 'true',
  'eine Reserve-Geschichte nimmt der Server jetzt an');
select set_config('t.feedA', pg_temp.feed()::text, true);
select is(pg_temp.names(current_setting('t.feedA')::jsonb) @> array['reserve1'], false, 'und lässt sie im Feed weg');
select is(jsonb_path_query_array(current_setting('t.feedA')::jsonb, '$.answered[*].story_id'), to_jsonb(array[current_setting('t.story.reserve1')]),
  'der Verlauf des Kontos kommt mit');
select is(current_setting('t.feedA')::jsonb #>> '{answered,0,city_id}', current_setting('t.city'), 'samt Stadt, nach der Antwort');
select ok(not pg_temp.secret(jsonb_build_object('today', current_setting('t.feedA')::jsonb -> 'today', 'next', current_setting('t.feedA')::jsonb -> 'next')),
  'was offen ist, bleibt ohne Lösung');
select is(pg_temp.submit('heute', 'answer', 'c4', null, gen_random_uuid()) #>> '{history,correct}', 'true', 'A beantwortet heute');
select is(pg_temp.feed() #>> '{today,reveal,correct_choice_id}', 'c4', 'danach steht heute mit Auflösung im Feed');

select pg_temp.login('b');
select set_config('t.feedB', pg_temp.feed()::text, true);
select is(pg_temp.names(current_setting('t.feedB')::jsonb) @> array['reserve1'], true, 'B sieht reserve1 weiterhin');
select is(current_setting('t.feedB')::jsonb -> 'answered', '[]'::jsonb, 'und nichts von A');
select is(current_setting('t.feedB')::jsonb #>> '{today,completed_story}', 'false', 'heute ist für B offen');
select ok(not pg_temp.secret(current_setting('t.feedB')::jsonb), 'ohne Lösung');

-- 4. Übergabe beim Anmelden ------------------------------------------------------------
-- Der Gast hat gestern 4711 geschätzt. Die App schickt den Tipp mit der
-- Kennung, die sie beim Raten vergeben hat, und mit dem Zeitpunkt des Ratens.
select pg_temp.login('a');
select set_config('t.handover', pg_temp.submit('gestern', 'answer', null, 4711, 'a2200000-0000-4000-8000-0000000000f1', '2026-12-17 09:30+00')::text, true);
select is(current_setting('t.handover')::jsonb #>> '{history,correct}', 'true', 'der Tipp kommt an');
select is((current_setting('t.handover')::jsonb #>> '{history,client_recorded_at}')::timestamptz, '2026-12-17 09:30+00'::timestamptz,
  'mit dem Zeitpunkt des Ratens');
select is(pg_temp.submit('gestern', 'answer', null, 4711, 'a2200000-0000-4000-8000-0000000000f1', '2026-12-17 09:30+00')::text,
  current_setting('t.handover'), 'eine abgebrochene Übergabe wiederholt sich ohne Folgen');
select is(pg_temp.submit('gestern', 'answer', null, 10, gen_random_uuid(), '2026-12-17 10:00+00') -> 'history',
  current_setting('t.handover')::jsonb -> 'history', 'ein zweites Gerät mit anderem Tipp ändert nichts');
select is(pg_temp.submit('reserve1', 'answer', 'c1', null, gen_random_uuid(), '2026-12-17 08:00+00') #>> '{history,choice_id}', 'c3',
  'was das Konto schon hatte, bleibt die erste Antwort');
reset role;
select is((select count(*) from app.daily_answers where user_id = 'a2200000-0000-4000-8000-00000000000a'), 3::bigint,
  'drei Zeilen für A: reserve1, heute, gestern');

select * from finish();
rollback;
