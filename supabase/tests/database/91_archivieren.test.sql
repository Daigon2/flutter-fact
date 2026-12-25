-- Fakten archivieren (P92, J74, J79): nur die Redaktion setzt einen
-- veröffentlichten Fakt auf archiviert, mit erwarteter Version, Grund und
-- Protokoll. Danach ist er aus allen öffentlichen Lesewegen verschwunden: Karte
-- (public.facts), Rätsel und Jagd, Hinweise, Sammeln, Merken, Daily. Wer ihn
-- gesammelt hat, behält Sammlung, Münzen, XP, Punkte und Medaillen und sieht
-- ihn weiter in seinem Reisebuch (get_my_archived_facts). Alles verschwindet
-- mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(55);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a9200000-0000-4000-8000-00000000000a', 'p92-a@test.local'),
               ('a9200000-0000-4000-8000-00000000000b', 'p92-b@test.local'),
               ('a9200000-0000-4000-8000-00000000000d', 'p92-d@test.local'),
               ('a9200000-0000-4000-8000-00000000000e', 'p92-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('a9200000-0000-4000-8000-00000000000e', 'editor', 'a9200000-0000-4000-8000-00000000000e'),
       ('a9200000-0000-4000-8000-00000000000d', 'moderator', 'a9200000-0000-4000-8000-00000000000e');

-- X wird archiviert, Y aus derselben Stadt bleibt. Beide haben einen Ort.
select set_config('t.x', f.id::text, true), set_config('t.x.lat', extensions.st_y(f.location::extensions.geometry)::text, true),
       set_config('t.x.lng', extensions.st_x(f.location::extensions.geometry)::text, true),
       set_config('t.city', c.id::text, true), set_config('t.slug', c.slug, true)
  from app.facts f join app.cities c on c.id = f.city_id
 where f.id = (select min(id) from app.facts where status = 'published' and location is not null);
select set_config('t.y', min(id)::text, true) from app.facts
 where status = 'published' and location is not null and city_id = current_setting('t.city')::uuid and id <> current_setting('t.x')::bigint;
-- Ein Entwurf für den Zustandskonflikt.
insert into app.facts (city_id, category_id, origin, default_language)
select current_setting('t.city')::uuid, category_id, 'editorial', 'de' from app.facts where id = current_setting('t.x')::bigint
returning set_config('t.draft', id::text, true);

-- Ein Rätsel zu X, wie in 95_bilanz.
create function pg_temp.make_puzzle(p_fact bigint) returns void language plpgsql as $$
declare v_puzzle uuid; v_version uuid;
begin
  insert into app.puzzles (fact_id) values (p_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) select v_version, l, 'Frage' from unnest(array['de', 'en']) l;
  insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) select v_version, l, array['Blau'] from unnest(array['de', 'en']) l;
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text)
  select v_version, l, 1, 'Hinweis' from unnest(array['de', 'en']) l;
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  perform set_config('t.puzzle', v_version::text, true);
end $$;
select pg_temp.make_puzzle(current_setting('t.x')::bigint);

create function pg_temp.login(p_tag text, p_anonymous boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'a9200000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
create function pg_temp.guest() returns void language sql as $$
  select set_config('request.jwt.claims', '', true)
$$;
create function pg_temp.archive(p_fact bigint, p_version bigint, p_reason text default 'Quelle widerlegt',
  p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.archive_fact(p_fact, p_version, p_reason, p_operation)
$$;
create function pg_temp.fact_version(p_fact bigint) returns bigint language sql security definer as $$
  select version from app.facts where id = p_fact
$$;
-- Was das angemeldete Konto selbst von seinem Stand sieht.
create function pg_temp.shown() returns jsonb language sql as $$
  select jsonb_build_array(coin_balance, xp, score) from public.wallet_balance join public.progress_totals using (user_id)
$$;
create function pg_temp.city_total() returns jsonb language sql as $$
  select jsonb_build_array(c -> 'have', c -> 'total') from jsonb_array_elements(public.get_my_medals() -> 'cities') c where c ->> 'slug' = current_setting('t.slug')
$$;
-- Daily wie in 96_daily_feed: Entwurf, Veröffentlichung, auf Wunsch Plan für heute.
create function pg_temp.story(p_name text, p_fact bigint, p_today boolean default false) returns void language plpgsql as $$
declare v_result jsonb; v_texts jsonb;
begin
  select jsonb_agg(jsonb_build_object('language', l, 'teaser', 'Anreißer', 'question', 'Frage', 'title', 'Titel',
      'body', 'Text', 'source', 'Quelle', 'unit', 'Meter', 'answer_label', 'Antwort'))
    into v_texts from unnest(array['de', 'en']) l;
  v_result := public.save_daily_draft('p92-' || p_name, 0, jsonb_build_object('format', 'truefalse', 'city_id', current_setting('t.city'),
      'fact_id', p_fact, 'appeal', 5, 'texts', v_texts, 'solution', jsonb_build_object('correct_choice_id', 'c1'),
      'options', jsonb_build_array(jsonb_build_object('id', 'c1', 'position', 1, 'de', 'Wahr', 'en', 'True'),
                                   jsonb_build_object('id', 'c2', 'position', 2, 'de', 'Falsch', 'en', 'False'))),
    'Test', gen_random_uuid()) -> 'data';
  perform public.publish_daily_version((v_result ->> 'version_id')::uuid, 1, 'Test', gen_random_uuid());
  if p_today then
    perform public.plan_daily_issue(((now() at time zone 'Europe/Berlin') - interval '4 hours')::date,
      (v_result ->> 'version_id')::uuid, 0, 'Test', gen_random_uuid());
  end if;
  perform set_config('t.' || p_name, v_result ->> 'version_id', true);
end $$;
create function pg_temp.next_versions(p_feed jsonb) returns text[] language sql as $$
  select coalesce(array_agg(q ->> 'version_id'), '{}') from jsonb_array_elements(p_feed -> 'next') q
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Vorher: A sammelt X, löst nichts, beantwortet die Daily-Geschichte zu X ----------
set local role authenticated;
select pg_temp.login('e');
select pg_temp.story('heute', current_setting('t.x')::bigint, true),
       pg_temp.story('reserve', current_setting('t.x')::bigint),
       pg_temp.story('kontrolle', current_setting('t.y')::bigint);

select pg_temp.login('a');
select public.collect_fact(current_setting('t.x')::bigint, current_setting('t.x.lat')::float8, current_setting('t.x.lng')::float8,
  5, clock_timestamp(), gen_random_uuid());
select public.set_saved(current_setting('t.x')::bigint, true, gen_random_uuid());
select public.submit_daily_action(current_setting('t.heute')::uuid, 'answer', 'c1', null, null, gen_random_uuid());
select set_config('t.shown_before', pg_temp.shown()::text, true);
select set_config('t.city_before', pg_temp.city_total()::text, true);
select ok((current_setting('t.shown_before')::jsonb ->> 0)::bigint > 0, 'A hat fürs Sammeln Münzen bekommen');
select is(public.get_my_archived_facts(), '[]'::jsonb, 'solange X veröffentlicht ist, ist nichts archiviert');
select pg_temp.login('b');
select set_config('t.city_before_b', pg_temp.city_total()::text, true);
reset role;
select set_config('t.medals_before', coalesce(jsonb_agg(jsonb_build_array(medal_id, tier) order by medal_id), '[]')::text, true)
  from app.user_medals where user_id = 'a9200000-0000-4000-8000-00000000000a';
select set_config('t.version', pg_temp.fact_version(current_setting('t.x')::bigint)::text, true);

set local role anon;
select pg_temp.guest();
select ok(current_setting('t.reserve') = any(pg_temp.next_versions(public.get_daily_feed('de', '{}', 50))), 'vorher: die Reserve zu X steht im Feed');
select is(public.get_daily_feed('de', '{}', 50) #>> '{today,question,version_id}', current_setting('t.heute'), 'vorher: heute ist die Geschichte zu X');

-- 2. Wer archivieren darf -------------------------------------------------------------
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint) $$,
  '42501', null, 'ohne Anmeldung nicht');
reset role;
set local role authenticated;
select pg_temp.login('b');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint) $$,
  '42501', 'editor role required', 'ein Konto ohne Rolle nicht');
select pg_temp.login('d');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint) $$,
  '42501', 'editor role required', 'Moderation nicht');
select pg_temp.login('e', true);
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint) $$,
  '42501', 'editor role required', 'eine anonyme Sitzung mit derselben Kennung nicht');

-- 3. Was die Redaktion angeben muss ------------------------------------------------------
select pg_temp.login('e');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint, '  ') $$,
  '22023', 'archive reason required', 'ohne Grund nicht');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint, null) $$,
  '22023', 'archive reason required', 'auch nicht mit null');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint, repeat('x', 4001)) $$,
  '22023', 'archive reason required', 'und nicht über 4000 Zeichen');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint - 1) $$,
  '40001', 'fact state/version conflict', 'mit veralteter Version nicht');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, null) $$,
  '40001', 'fact state/version conflict', 'ohne Version nicht');
select throws_ok($$ select pg_temp.archive(current_setting('t.draft')::bigint, 1) $$,
  '40001', 'fact state/version conflict', 'einen Entwurf nicht');
select throws_ok($$ select pg_temp.archive(-1, 1) $$, '40001', 'fact state/version conflict', 'einen unbekannten Fakt nicht');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint, 'Grund', null) $$,
  '22023', 'operation_id required', 'ohne Operation nicht');

-- 4. Archivieren, Wiederholung, Protokoll ---------------------------------------------------
select set_config('t.result', pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint,
  'Quelle widerlegt', 'a9200000-0000-4000-8000-000000000092')::text, true);
select is(current_setting('t.result')::jsonb -> 'data',
  jsonb_build_object('fact_id', current_setting('t.x')::bigint, 'state', 'archived'), 'die Antwort nennt Fakt und Zustand');
select is((current_setting('t.result')::jsonb ->> 'entity_version')::bigint, current_setting('t.version')::bigint + 1,
  'die Version steigt um eins');
select is(pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint, 'Quelle widerlegt',
  'a9200000-0000-4000-8000-000000000092'), current_setting('t.result')::jsonb, 'dieselbe Operation liefert dieselbe Quittung');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint, 'anders',
  'a9200000-0000-4000-8000-000000000092') $$, '22023', 'operation_id payload conflict', 'dieselbe Operation mit anderem Inhalt nicht');
select throws_ok($$ select pg_temp.archive(current_setting('t.x')::bigint, current_setting('t.version')::bigint + 1) $$,
  '40001', 'fact state/version conflict', 'ein zweites Mal nicht');
reset role;
select is((select status from app.facts where id = current_setting('t.x')::bigint), 'archived', 'X ist archiviert');
select is((select jsonb_agg(jsonb_build_array(actor_id, entity_type, entity_id, reason, changes))
  from private.audit_log where action = 'archive'),
  jsonb_build_array(jsonb_build_array('a9200000-0000-4000-8000-00000000000e', 'fact', current_setting('t.x'), 'Quelle widerlegt',
    jsonb_build_object('status', 'archived', 'version', current_setting('t.version')::bigint + 1))),
  'genau eine Zeile im Protokoll, mit Grund und Redaktion');
select throws_ok($$ update app.facts set status = 'published' where id = current_setting('t.x')::bigint $$,
  '55000', 'published fact edits not activated', 'zurück geht es nicht, auch nicht mit vollen Rechten');

-- 5. Aus allen öffentlichen Lesewegen verschwunden -----------------------------------------
set local role anon;
select pg_temp.guest();
select is((select count(*) from public.facts where id = current_setting('t.x')::bigint), 0::bigint, 'Gast: nicht mehr auf der Karte');
select is((select count(*) from public.facts where id = current_setting('t.y')::bigint), 1::bigint, 'Gast: Y bleibt');
select is((select count(*) from app.facts where id = current_setting('t.x')::bigint), 0::bigint, 'Gast: auch nicht in der Tabelle');
select is((select count(*) from app.fact_texts where fact_id = current_setting('t.x')::bigint), 0::bigint, 'Gast: keine Texte');
select is(public.get_fact_text(current_setting('t.x')::bigint, 'de'), null, 'Gast: get_fact_text liefert nichts');
select is(public.get_fact_puzzles(current_setting('t.x')::bigint, 'de'), '[]'::jsonb, 'Gast: keine Rätsel für die Jagd');
select ok(not (current_setting('t.reserve') = any(pg_temp.next_versions(public.get_daily_feed('de', '{}', 50)))),
  'Gast: die Reserve zu X ist aus dem Daily-Feed');
select ok(current_setting('t.kontrolle') = any(pg_temp.next_versions(public.get_daily_feed('de', '{}', 50))),
  'Gast: die Geschichte zu Y bleibt');
select is(public.get_daily_feed('de', '{}', 50) -> 'today', 'null'::jsonb, 'Gast: heute ist leer, weil die Geschichte zu X gehört');
select is(public.get_daily_today('de') -> 'scheduled', 'null'::jsonb, 'Gast: get_daily_today auch');
select throws_ok($$ select public.reveal_daily_guess(current_setting('t.reserve')::uuid, 'answer', 'c1', null) $$,
  '22023', 'Daily not issued', 'Gast: raten geht nicht mehr');
select throws_ok($$ select public.get_my_archived_facts() $$, '42501', null, 'Gast: kein Reisebuch');

reset role;
set local role authenticated;
select pg_temp.login('b');
select is((select count(*) from public.facts where id = current_setting('t.x')::bigint), 0::bigint, 'Konto B: nicht auf der Karte');
select throws_ok($$ select public.collect_fact(current_setting('t.x')::bigint, current_setting('t.x.lat')::float8,
  current_setting('t.x.lng')::float8, 5, clock_timestamp(), gen_random_uuid()) $$, '22023', null, 'Konto B: sammeln geht nicht');
select throws_ok($$ select public.record_offline_collection(current_setting('t.x')::bigint, gen_random_uuid()) $$,
  '22023', 'published fact required', 'Konto B: offline vormerken auch nicht');
select throws_ok($$ select public.set_saved(current_setting('t.x')::bigint, true, gen_random_uuid()) $$,
  '22023', 'published fact required', 'Konto B: merken auch nicht');
select throws_ok($$ select public.submit_puzzle_answer(current_setting('t.puzzle')::uuid, 'de', 'Blau', gen_random_uuid()) $$,
  '22023', 'published puzzle required', 'Konto B: das Rätsel nimmt keine Antwort mehr');
select throws_ok($$ select public.get_puzzle_hints(current_setting('t.puzzle')::uuid, 'de') $$,
  '22023', 'published puzzle required', 'Konto B: keine Hinweise');
select is(public.get_my_archived_facts(), '[]'::jsonb, 'Konto B hat X nie gesammelt und sieht es nicht');
select is(pg_temp.city_total(), jsonb_build_array(0, (current_setting('t.city_before_b')::jsonb ->> 1)::integer - 1),
  'Konto B: X fehlt in der Stadt, die Stadt hat einen Fakt weniger');

-- 6. Wer X gesammelt hat, behält alles (J74) und sieht es im Reisebuch (J79) -----------------
select pg_temp.login('a');
select is((select count(*) from public.collected_facts where fact_id = current_setting('t.x')::bigint), 1::bigint,
  'A: X bleibt in der Sammlung');
select is(pg_temp.shown(), current_setting('t.shown_before')::jsonb, 'A: Münzen, XP und Punkte unverändert');
select is(jsonb_array_length(public.get_my_archived_facts()), 1, 'A: X steht im eigenen Reisebuch');
select is(public.get_my_archived_facts() #>> '{0,id}', current_setting('t.x'), 'genau X');
select is((select array_agg(k order by k) from jsonb_object_keys(public.get_my_archived_facts() -> 0) k),
  (select array_agg(attname::text order by attname::text) from pg_attribute
    where attrelid = 'public.facts'::regclass and attnum > 0 and not attisdropped and attname <> 'hint_media'),
  'in derselben Form wie eine Zeile aus public.facts, nur ohne Titelbild (P128)');
select is(public.get_my_archived_facts() #> '{0,puzzle_fit}', '[]'::jsonb, 'ohne Rätsel');
select ok(public.get_my_archived_facts() #>> '{0,titel}' is not null and public.get_my_archived_facts() #> '{0,_i18n,en}' is not null,
  'mit Titel und beiden Sprachen');
select is(pg_temp.city_total(), current_setting('t.city_before')::jsonb,
  'A: der Stadtfortschritt bleibt, X zählt für A weiter mit (Stadtsiegel geht nicht verloren)');
select is(public.get_daily_story(current_setting('t.heute')::uuid) #>> '{history,choice_id}', 'c1',
  'A: die schon beantwortete Daily-Geschichte bleibt lesbar');
select lives_ok($$ select public.set_saved(current_setting('t.x')::bigint, false, gen_random_uuid()) $$, 'A: das Lesezeichen lässt sich entfernen');
reset role;
select is((select coalesce(jsonb_agg(jsonb_build_array(medal_id, tier) order by medal_id), '[]') from app.user_medals
  where user_id = 'a9200000-0000-4000-8000-00000000000a'), current_setting('t.medals_before')::jsonb, 'A: Medaillen unverändert');

select * from finish();
rollback;
