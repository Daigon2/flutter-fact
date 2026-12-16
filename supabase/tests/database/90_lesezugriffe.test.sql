-- Lesezugriffe (P52): get_my_puzzle_progress, Sprachen je Rätsel, Namen der
-- Kategorien je Sprache und der erste Hinweis auf den Ort.
--
-- Der wichtigste Teil ist Nr. 2: was hier als gesperrt gilt, muss genau das
-- sein, was submit_puzzle_answer ablehnt. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(45);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('91111111-1111-4111-8111-111111111111', 'p52a@test.local'),
               ('92222222-2222-4222-8222-222222222222', 'p52b@test.local')) u(id, mail);

select set_config('t.fact', min(id)::text, true) from app.facts where status = 'published';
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
select pg_temp.make_puzzle(n, 'text', '{"de":{"accept":["Blau"]},"en":{"accept":["Blue"]}}')
  from unnest(array['einmal', 'zweimal', 'gemischt', 'alt', 'richtig', 'spaet', 'kante']) n;
select pg_temp.make_puzzle('wahl', 'choice', '{"de":{"choice":"c2"},"en":{"choice":"c2"}}', 'mcq');
select pg_temp.make_puzzle('kompass', 'text', '{"de":{"accept":["Nordosten"]},"en":{"accept":["Northeast"]}}', 'kompass');

create function pg_temp.login(p_user text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role',
    'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
create function pg_temp.puzzle_of(p_name text) returns uuid language sql security definer as $$
  select puzzle_id from app.puzzle_versions where id = current_setting('t.' || p_name)::uuid
$$;
create function pg_temp.answer(p_name text, p_answer text) returns jsonb language sql as $$
  select public.submit_puzzle_answer(current_setting('t.' || p_name)::uuid, 'de', p_answer, gen_random_uuid()) -> 'data'
$$;
-- Die Zeile zu einem Rätsel aus der neuen Funktion.
create function pg_temp.progress(p_name text) returns jsonb language sql as $$
  select e from jsonb_array_elements(public.get_my_puzzle_progress()) e
   where (e ->> 'puzzle_id')::uuid = pg_temp.puzzle_of(p_name)
$$;
create function pg_temp.past_attempt(p_name text, p_no integer, p_age interval) returns void language sql security definer as $$
  insert into app.puzzle_attempts (user_id, puzzle_id, attempt_no, puzzle_version_id, language_code, correct, attempted_at, operation_id)
  select '91111111-1111-4111-8111-111111111111', puzzle_id, p_no, id, 'de', false, clock_timestamp() - p_age, gen_random_uuid()
    from app.puzzle_versions where id = current_setting('t.' || p_name)::uuid
$$;
-- Lehnt submit_puzzle_answer ab, dann das genannte Ende der Sperre, sonst null.
-- Der Versuch selbst wird zurückgenommen.
create function pg_temp.refused_until(p_name text) returns text language plpgsql as $$
declare v_detail text;
begin
  begin
    perform pg_temp.answer(p_name, case when p_name = 'wahl' then 'c1' when p_name = 'kompass' then 'S' else 'Rot' end);
    raise exception 'angenommen' using errcode = 'P0001';
  exception when sqlstate '55000' then
    get stacked diagnostics v_detail = pg_exception_detail;
  when sqlstate 'P0001' then
    v_detail := null;
  end;
  return v_detail;
end $$;
create function pg_temp.locked_until(p_name text) returns text language sql as $$
  select to_char((pg_temp.progress(p_name) ->> 'locked_until')::timestamptz at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Rechte ------------------------------------------------------------------
set local role anon;
select throws_ok($$ select public.get_my_puzzle_progress() $$, '42501', null, 'anon liest keinen Stand');
reset role;
set local role authenticated;
select pg_temp.login('91111111-1111-4111-8111-111111111111', true);
select throws_ok($$ select public.get_my_puzzle_progress() $$, '42501', 'registered account required', 'ein Gastkonto liest keinen Stand');
select pg_temp.login('91111111-1111-4111-8111-111111111111');
select is(public.get_my_puzzle_progress(), '[]'::jsonb, 'ohne Versuch eine leere Liste, kein null');
select throws_ok(
  $$ select private.puzzle_state('92222222-2222-4222-8222-222222222222', p.id, v, now())
       from app.puzzles p join app.puzzle_versions v on v.id = p.current_version_id $$,
  '42501', null, 'den Helfer, der ein Konto nennt, führt kein Client aus');
reset role;
select is_empty(
  $$ select p.oid::regprocedure::text, r.role from pg_proc p join pg_namespace n on n.oid = p.pronamespace,
       unnest(array['anon', 'service_role', 'public']) r(role)
      where n.nspname in ('public', 'private') and p.proname in ('get_my_puzzle_progress', 'puzzle_state')
        and has_function_privilege(r.role, p.oid, 'execute') $$,
  'weder anon noch service_role führen etwas davon aus');
select is((select pg_get_function_identity_arguments('public.get_my_puzzle_progress'::regproc)), '',
  'kein Argument, also auch kein fremdes Konto');

-- 2. Dieselbe Regel wie submit_puzzle_answer ----------------------------------
select pg_temp.past_attempt('alt', 1, '24 hours 1 minute');
select pg_temp.past_attempt('alt', 2, '24 hours 1 minute');
select pg_temp.past_attempt('gemischt', 1, '20 hours');
select pg_temp.past_attempt('gemischt', 2, '2 hours');
select pg_temp.past_attempt('spaet', 1, '25 hours');
select pg_temp.past_attempt('spaet', 2, '3 hours');
select pg_temp.past_attempt('kante', 1, '23 hours 59 minutes');
select pg_temp.past_attempt('kante', 2, '1 hour');
set local role authenticated;
select set_config('t.r_' || n, pg_temp.answer(n, a)::text, true)
  from (values ('einmal', 'Rot'), ('zweimal', 'Rot'), ('wahl', 'c1'), ('kompass', 'S'), ('richtig', 'Blau')) v(n, a);
select set_config('t.r_zweimal', pg_temp.answer('zweimal', 'Rot')::text, true);

select is(pg_temp.progress(n) ->> 'locked_until', current_setting('t.r_' || n)::jsonb ->> 'locked_until',
    n || ': Ende der Sperre wie in der Antwort')
  from unnest(array['einmal', 'zweimal', 'wahl', 'kompass', 'richtig']) n;
select is(pg_temp.progress(n) ->> 'attempts_left', current_setting('t.r_' || n)::jsonb ->> 'attempts_left',
    n || ': übrige Versuche wie in der Antwort')
  from unnest(array['einmal', 'zweimal', 'wahl', 'kompass', 'richtig']) n;
select is(pg_temp.locked_until(n), pg_temp.refused_until(n), n || ': gesperrt genau dann und so lange, wie der Server ablehnt')
  from unnest(array['einmal', 'zweimal', 'wahl', 'kompass', 'alt', 'gemischt', 'spaet', 'kante']) n;
select ok(pg_temp.locked_until('zweimal') is not null and pg_temp.locked_until('wahl') is not null
  and pg_temp.locked_until('kompass') is not null and pg_temp.locked_until('gemischt') is not null and pg_temp.locked_until('kante') is not null,
  'der Vergleich hatte wirklich gesperrte Rätsel');
select ok(pg_temp.locked_until('einmal') is null and pg_temp.locked_until('alt') is null and pg_temp.locked_until('spaet') is null, 'und wirklich offene');
select is(pg_temp.progress('alt') ->> 'attempts_left', '2', 'nach einem Tag sind beide Versuche wieder da');
select is(pg_temp.progress('richtig') ->> 'solved', 'true', 'gelöst steht da');
select is(pg_temp.progress('zweimal') ->> 'solved', 'false', 'verpasst ist nicht gelöst');
select is((select count(*) from jsonb_array_elements(public.get_my_puzzle_progress()) e where (e ->> 'solved')::boolean), 1::bigint,
  'nur das eine ist gelöst');

-- Nach der Lösung sperrt nichts mehr, auch kein Fehler davor.
select pg_temp.answer('einmal', 'Blau');
select is(pg_temp.progress('einmal') - 'puzzle_id', '{"solved":true,"locked_until":null,"attempts_left":null}'::jsonb,
  'beim zweiten Versuch gelöst: keine Sperre');

-- 3. Was nicht dasteht --------------------------------------------------------
select is_empty($$ select k from jsonb_array_elements(public.get_my_puzzle_progress()) e, jsonb_object_keys(e) k
  where k not in ('puzzle_id', 'solved', 'locked_until', 'attempts_left') $$, 'nur diese vier Angaben');
select ok((select string_agg((e - 'puzzle_id')::text, '') !~* 'blau|blue|rot|c1|c2|nordost|erkl' from jsonb_array_elements(public.get_my_puzzle_progress()) e),
  'keine Antwort, keine Lösung, keine Erklärung');
select pg_temp.login('92222222-2222-4222-8222-222222222222');
select is(public.get_my_puzzle_progress(), '[]'::jsonb, 'ein anderes Konto sieht nichts davon');
select is(pg_temp.refused_until('wahl'), null, 'und ist auch nicht gesperrt');
reset role;

-- 4. public.facts -------------------------------------------------------------
select is((select coalesce(jsonb_agg(p -> 'languages'), '[]') from public.facts, jsonb_array_elements(puzzle_fit) p
    where p -> 'languages' is distinct from '["de", "en"]'::jsonb), '[]'::jsonb,
  'jedes Rätsel der Liste nennt seine Sprachen');
select ok((select sum(jsonb_array_length(puzzle_fit)) from public.facts) > 0, 'und es gibt welche');

with f as (
  insert into app.facts (city_id, category_id, location, quality_score, origin, default_language)
  select city_id, category_id, location, 2, 'editorial', 'de' from app.facts where id = current_setting('t.fact')::bigint
  returning id
)
select set_config('t.neu', id::text, true) from f;
insert into app.fact_sources (fact_id, position, citation) values (current_setting('t.neu')::bigint, 1, 'Testquelle');
insert into app.fact_texts (fact_id, language_code, title, body, translation_status)
select current_setting('t.neu')::bigint, l, 'Titel ' || l, 'Text ' || l, s
  from (values ('de', 'approved'), ('en', 'approved'), ('it', 'draft')) v(l, s);
insert into app.fact_navigation_hints (fact_id, language_code, hint_index, text, kind)
select current_setting('t.neu')::bigint, l, n, k || ' ' || l || ' ' || n, k
  from (values ('de', 1, 'next_station'), ('de', 2, 'station'), ('de', 3, 'station'), ('en', 2, 'station'), ('en', 4, 'station'), ('it', 1, 'station')) v(l, n, k);

set local role anon;
select is(private.fact_first_hints(current_setting('t.neu')::bigint), '{}'::jsonb, 'ein Entwurf gibt keinen Hinweis her');
reset role;
update app.facts set status = 'published', published_revision = 1, published_at = now() where id = current_setting('t.neu')::bigint;
set local role anon;
select is((select next_hints from public.facts where id = current_setting('t.neu')::bigint), array['station de 2'],
  'next_hints: der erste Hinweis auf den Ort, auf Deutsch');
select is((select _i18n -> 'en' -> 'next_hints' from public.facts where id = current_setting('t.neu')::bigint), '["station en 2"]'::jsonb,
  '_i18n.en.next_hints: der erste englische');
select ok((select to_jsonb(f)::text !~ 'station (de 3|en 4|it 1)|next_station' from public.facts f where id = current_setting('t.neu')::bigint),
  'kein weiterer Hinweis, kein Entwurf und kein Vorausblick kommt mit');
select throws_ok($$ select * from app.fact_navigation_hints $$, '42501', null, 'die Tabelle selbst bleibt für anon zu');
select is((select next_hints from public.facts where id = current_setting('t.fact')::bigint), null, 'ohne Hinweis null');
select is_empty($$ select f.id, k.key from public.facts f, jsonb_each(f._i18n) k
    where k.value ->> 'kategorie' is distinct from (select label from app.category_texts t where t.category_id = f.category_id and t.language_code = k.key) $$,
  '_i18n nennt die Kategorie in der eigenen Sprache');
select is_empty($$ select id from public.facts where kategorie <> _i18n -> 'de' ->> 'kategorie' or kategorie = '' $$,
  'die flache Spalte bleibt deutsch');
reset role;

select * from finish();
rollback;
