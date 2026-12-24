-- Jede Sprache der App ist Pflicht (E8, P16, J75): jeder Weg zur
-- Veröffentlichung verlangt Deutsch und Englisch, ohne Ausnahme und ohne
-- deutschen Rückfall, und öffentlich steht beides da.
--
-- Seit P91 ist das eine Regel: private.app_languages() nennt die Sprachen,
-- validate_fact und validate_puzzle prüfen sie. Eigene Trigger dafür gibt es
-- nicht mehr (Dairen, PR #72).
--
-- Stadt und Kategorie liefert der Seed. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(36);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

-- 1. Was öffentlich ist, gibt es auf Englisch ----------------------------------
set local role anon;
select ok((select count(*) from public.facts) > 0, 'der Seed hat veröffentlichte Fakten');
select is_empty($$ select id from public.facts where coalesce(btrim(_i18n #>> '{en,titel}'), '') = '' or coalesce(btrim(_i18n #>> '{en,text}'), '') = '' $$,
  'jeder öffentliche Fakt hat englischen Titel und Text');
select is_empty($$ select f.id, k.key from public.facts f, unnest(array['titel', 'text', 'text2', 'text3', 'text4', 'ort', 'quelle', 'caption', 'hook']) k(key)
  where btrim(coalesce(to_jsonb(f) ->> k.key, '')) <> '' and btrim(coalesce(f._i18n -> 'en' ->> k.key, '')) = '' $$,
  'kein Feld gibt es nur auf Deutsch');
select ok((select sum(jsonb_array_length(puzzle_fit)) from public.facts) > 0, 'der Seed hat veröffentlichte Rätsel');
select is_empty($$ select id from public.facts where jsonb_array_length(puzzle_fit) <> jsonb_array_length(public.get_fact_puzzles(id, 'en')) $$,
  'jedes Rätsel gibt es auch auf Englisch');
select is_empty($$ select id from public.facts, jsonb_array_elements(public.get_fact_puzzles(id, 'en')) p where p ->> 'language' <> 'en' $$,
  'und was auf Englisch kommt, ist Englisch');
reset role;

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated', 'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('81111111-1111-4111-8111-111111111111', 'p16a@test.local'), ('82222222-2222-4222-8222-222222222222', 'p16b@test.local')) u(id, mail);
insert into private.user_roles (user_id, role) values ('81111111-1111-4111-8111-111111111111', 'editor');
insert into app.cities (slug, country_code, timezone, status) values ('pgtap-nur-de', 'AT', 'Europe/Vienna', 'live');
insert into app.city_texts (city_id, language_code, name) select id, 'de', 'Nur Deutsch' from app.cities where slug = 'pgtap-nur-de';
insert into app.categories (id) values ('pgtap_nur_de');
insert into app.category_texts (category_id, language_code, label) values ('pgtap_nur_de', 'de', 'Nur Deutsch');

-- p_en: Titel, Text und Status der englischen Fassung, null heißt keine.
create function pg_temp.make_fact(p_name text, p_en jsonb, p_city text default 'goettingen', p_category text default 'hist', p_place text default null)
returns void language plpgsql as $$
declare v_fact bigint;
begin
  insert into app.facts (city_id, category_id, location, quality_score, origin, default_language)
  select id, p_category, 'SRID=4326;POINT(9.93 51.53)'::extensions.geography, 2, 'editorial', 'de' from app.cities where slug = p_city returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, place, translation_status) values (v_fact, 'de', 'Titel', 'Text', p_place, 'approved');
  if p_en is not null then
    insert into app.fact_texts (fact_id, language_code, title, body, translation_status) values (v_fact, 'en', p_en ->> 0, p_en ->> 1, p_en ->> 2);
  end if;
  insert into app.fact_sources (fact_id, position, citation) values (v_fact, 1, 'Quelle');
  perform set_config('t.' || p_name, v_fact::text, true);
end $$;
select pg_temp.make_fact('ohne', null), pg_temp.make_fact('entwurf', '["Title","Body","draft"]'), pg_temp.make_fact('leer', '["Title","  ","approved"]'),
       pg_temp.make_fact('luecke', '["Title","Body","approved"]', 'goettingen', 'hist', 'Markt'),
       pg_temp.make_fact('stadt', '["Title","Body","approved"]', 'pgtap-nur-de'), pg_temp.make_fact('kategorie', '["Title","Body","approved"]', 'goettingen', 'pgtap_nur_de'),
       pg_temp.make_fact('gut', '["Title","Body","approved"]');
create function pg_temp.publish(p_name text) returns text language sql as $$
  select public.publish_fact(current_setting('t.' || p_name)::bigint, (select version from app.facts where id = current_setting('t.' || p_name)::bigint), 'Fertig', gen_random_uuid()) #>> '{data,revision}'
$$;
create function pg_temp.login(p_user text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;

-- 2. Fakten -------------------------------------------------------------------
select pg_temp.login('81111111-1111-4111-8111-111111111111');
select throws_ok($$ select pg_temp.publish('ohne') $$, '23514', 'approved complete text required in every app language', 'ohne Englisch keine Veröffentlichung');
select throws_ok($$ select pg_temp.publish('entwurf') $$, '23514', 'approved complete text required in every app language', 'Englisch im Entwurf reicht nicht');
select throws_ok($$ select pg_temp.publish('leer') $$, '23514', null, 'leerer englischer Text reicht nicht');
select throws_ok($$ select pg_temp.publish('luecke') $$, '23514', 'approved translation must cover all populated German base fields', 'ein Feld nur auf Deutsch reicht nicht');
select throws_ok($$ select pg_temp.publish('stadt') $$, '23514', 'city and category names required in every app language', 'Stadt ohne englischen Namen');
select throws_ok($$ select pg_temp.publish('kategorie') $$, '23514', 'city and category names required in every app language', 'Kategorie ohne englischen Namen');
select throws_ok($$ update app.facts set status = 'published', published_revision = 1, published_at = now() where id = current_setting('t.ohne')::bigint $$,
  '23514', 'approved complete text required in every app language', 'auch direktes SQL kommt nicht daran vorbei');
select is((select count(*) from private.fact_revisions where fact_id = current_setting('t.ohne')::bigint), 0::bigint, 'ein abgelehnter Versuch lässt keine Fassung zurück');
select is(pg_temp.publish('gut'), '1', 'mit beiden Sprachen geht es');
insert into app.fact_texts (fact_id, language_code, title, body, translation_status)
values (current_setting('t.ohne')::bigint, 'en', 'Title', 'Body', 'approved'), (current_setting('t.ohne')::bigint, 'it', 'Titolo', 'Testo', 'draft');
select is(pg_temp.publish('ohne'), '1', 'nachgetragen geht es, eine dritte Sprache im Entwurf stört nicht');
set local role anon;
select is((select _i18n from public.facts where id = current_setting('t.ohne')::bigint) - 'de' - 'en', '{}'::jsonb, 'der italienische Entwurf bleibt unsichtbar');
select is((select _i18n #>> '{en,titel}' from public.facts where id = current_setting('t.gut')::bigint), 'Title', 'Englisch steht in der View');
reset role;
select lives_ok($$ update app.facts set status = 'archived' where id = current_setting('t.gut')::bigint $$, 'archivieren geht weiter');

-- 3. Rätsel -------------------------------------------------------------------
create function pg_temp.make_puzzle(p_name text, p_languages text[], p_hints jsonb default '{}') returns void language plpgsql as $$
declare v_puzzle uuid; v_version uuid; l text; n integer;
begin
  insert into app.puzzles (fact_id) values (current_setting('t.ohne')::bigint) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  foreach l in array p_languages loop
    insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, l, 'Frage ' || l);
    insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) values (v_version, l, array['x']);
    for n in select value::integer from jsonb_array_elements_text(coalesce(p_hints -> l, '[]')) loop
      insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) values (v_version, l, n, 'Hinweis');
    end loop;
  end loop;
  perform set_config('t.' || p_name, v_version::text, true);
end $$;
create function pg_temp.publish_puzzle(p_name text) returns text language sql as $$
  select public.publish_puzzle(v.puzzle_id, v.id, p.version, 'Fertig', gen_random_uuid()) #>> '{data,puzzle_version_id}'
  from app.puzzle_versions v join app.puzzles p on p.id = v.puzzle_id where v.id = current_setting('t.' || p_name)::uuid
$$;
select pg_temp.make_puzzle('nur_de', array['de']), pg_temp.make_puzzle('nur_en', array['en']), pg_temp.make_puzzle('de_it', array['de', 'it']),
       pg_temp.make_puzzle('hinweis_de', array['de', 'en'], '{"de":[1]}'), pg_temp.make_puzzle('hinweis_schief', array['de', 'en'], '{"de":[1,2],"en":[1,3]}'),
       pg_temp.make_puzzle('beide', array['de', 'en', 'it'], '{"de":[1,2],"en":[1,2]}');
select throws_ok($$ select pg_temp.publish_puzzle('nur_de') $$, '23514', 'puzzle text required in every app language', 'Rätsel nur auf Deutsch');
select throws_ok($$ select pg_temp.publish_puzzle('nur_en') $$, '23514', 'puzzle text required in every app language', 'Rätsel nur auf Englisch');
select throws_ok($$ select pg_temp.publish_puzzle('de_it') $$, '23514', 'puzzle text required in every app language', 'Italienisch ersetzt Englisch nicht');
select throws_ok($$ select pg_temp.publish_puzzle('hinweis_de') $$, '23514', 'every hint required in every app language', 'Hinweis nur auf Deutsch');
select throws_ok($$ select pg_temp.publish_puzzle('hinweis_schief') $$, '23514', 'every hint required in every app language', 'gleich viele, aber verschiedene Nummern');
select throws_ok($$ update app.puzzle_versions set state = 'published' where id = current_setting('t.nur_de')::uuid $$, '23514', null, 'auch direktes SQL kommt nicht daran vorbei');
select is(pg_temp.publish_puzzle('beide'), current_setting('t.beide'), 'mit beiden Sprachen geht es, eine dritte darf dazu');
select is(jsonb_array_length(public.get_fact_puzzles(current_setting('t.ohne')::bigint, 'en')), 1, 'auf Englisch kommt genau das veröffentlichte Rätsel');
select is(public.get_fact_puzzles(current_setting('t.ohne')::bigint, 'fr'), '[]'::jsonb, 'für eine fehlende Sprache kommt nichts, nicht Deutsch');

-- 4. Einreichungen aus der Community --------------------------------------------
create function pg_temp.submission(p_languages text[]) returns uuid language plpgsql as $$
declare v_id uuid;
begin
  perform pg_temp.login('82222222-2222-4222-8222-222222222222');
  v_id := (public.save_submission(null, null, null, jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist', 'latitude', 51.5, 'longitude', 9.9,
    'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', 'T', 'body', 'B')) from unnest(p_languages) l),
    'sources', '[{"position":1,"citation":"Quelle"}]'::jsonb), 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  perform public.transition_submission(v_id, 'submit', null, 1, gen_random_uuid());
  perform pg_temp.login('81111111-1111-4111-8111-111111111111');
  return v_id;
end $$;
select set_config('t.sub_de', pg_temp.submission(array['de'])::text, true), set_config('t.sub_beide', pg_temp.submission(array['de', 'en'])::text, true);
select throws_ok($$ select public.approve_new_fact_submission(current_setting('t.sub_de')::uuid, 2, 2::smallint, 'Gut', gen_random_uuid()) $$,
  '23514', 'approved complete text required in every app language', 'eine nur deutsche Einreichung lässt sich nicht freigeben');
select is((select state::text from app.fact_submissions where id = current_setting('t.sub_de')::uuid), 'submitted', 'sie bleibt eingereicht und geht nicht verloren');
select isnt(public.approve_new_fact_submission(current_setting('t.sub_beide')::uuid, 2, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,fact_id}', null, 'mit beiden Sprachen geht die Freigabe');

-- 5. Eine Regel an einer Stelle -------------------------------------------------
select is(private.app_languages(), array['de', 'en']::text[], 'die Sprachen der App stehen an genau einer Stelle');
select ok(to_regprocedure('private.require_fact_languages()') is null and to_regprocedure('private.require_puzzle_languages()') is null,
  'keine zweite Prüfung neben validate_fact und validate_puzzle');
select is_empty($$ select tgname from pg_trigger where tgname in ('fact_languages', 'puzzle_version_languages') $$, 'und kein eigener Trigger dafür');
select is_empty($$ select p.oid::regprocedure::text from pg_proc p where p.pronamespace = 'private'::regnamespace
    and p.proname in ('validate_fact', 'validate_puzzle') and p.prosrc !~ 'private\.app_languages\(\)' $$,
  'beide Prüfungen fragen dieselbe Liste');

-- 6. Rechte -------------------------------------------------------------------
select is_empty($$ select p.oid::regprocedure::text, r.role from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r(role)
  where p.pronamespace = 'private'::regnamespace and p.proname in ('app_languages', 'validate_fact', 'validate_puzzle') and has_function_privilege(r.role, p.oid, 'execute') $$,
  'die Prüfungen ruft niemand direkt auf');

select * from finish();
rollback;
