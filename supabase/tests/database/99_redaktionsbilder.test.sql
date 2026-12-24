-- Bilder der Redaktion und Bildrätsel (P128, F10): G1 bis G10 aus
-- docs/rebuild/nv1-fotos-faelle.md und die Angriffe aus dem Begleittext
-- docs/rebuild/p128-vorschlag-bildraetsel.md.
--
-- Die Dateien im Speicher sind hier nur Zeilen in storage.objects, mehr sieht
-- SQL davon ohnehin nicht. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(154);
-- Die Texte hier sind kurz, Längen und Tageslimit prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated', 'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a1280000-0000-4000-8000-00000000000e', 'p128-e@test.local'),
               ('a1280000-0000-4000-8000-00000000000a', 'p128-a@test.local'),
               ('a1280000-0000-4000-8000-00000000000b', 'p128-b@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('a1280000-0000-4000-8000-00000000000e', 'editor', 'a1280000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_tag is null then '' else jsonb_build_object('sub', 'a1280000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text end, true)
$$;
create function pg_temp.payload(p_more jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('file_sha256', repeat('a', 64), 'title', 'Blick zum Turm', 'author', 'Erika Beispiel', 'license', 'CC BY-SA 4.0',
    'license_url', 'https://creativecommons.org/licenses/by-sa/4.0/', 'source_url', 'https://bilder.invalid/turm', 'year', 1890, 'texts', jsonb_build_array(
      jsonb_build_object('language_code', 'de', 'alt_text', 'Eine Häuserzeile', 'year_label', 'um 1890'),
      jsonb_build_object('language_code', 'en', 'alt_text', 'A row of houses', 'year_label', 'around 1890'))) || p_more
$$;
-- Ein fertiges Bild auf dem echten Weg: anlegen, Dateien ablegen, abschließen.
create function pg_temp.picture(p_name text, p_width int default 1600, p_height int default 1200, p_more jsonb default '{}') returns uuid language plpgsql security definer as $$
declare v uuid;
begin
  perform pg_temp.login('e');
  v := (public.register_picture(pg_temp.payload(p_more), gen_random_uuid()) #>> '{data,media_id}')::uuid;
  insert into storage.objects (bucket_id, name, metadata) values
    ('published-media', v || '_1600.jpg', '{"size":300000,"mimetype":"image/jpeg"}'),
    ('published-media', v || '_800.jpg', '{"size":40000,"mimetype":"image/jpeg"}');
  perform public.finish_picture(v, jsonb_build_object('byte_size', 300000, 'width', p_width, 'height', p_height, 'sha256', repeat('b', 64)),
    jsonb_build_object('byte_size', 40000, 'width', p_width / 2, 'height', p_height / 2, 'sha256', repeat('c', 64)));
  perform set_config('t.' || p_name, v::text, true);
  return v;
end $$;
-- Ein Rätselentwurf mit p_choices Einträgen, c2 ist richtig.
create function pg_temp.draft(p_choices int default 5, p_evaluation text default 'choice') returns jsonb language sql as $$
  select public.save_editor_puzzle_draft(null, current_setting('t.fact')::bigint, 0, jsonb_build_object('payload_version', 1, 'presentation_type', 'hotspot',
    'evaluation_type', p_evaluation, 'difficulty', 'mittel', 'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'question', 'Wo ist es? ' || l,
      'choices', case when p_evaluation = 'choice' then (select jsonb_agg(jsonb_build_object('id', 'c' || n, 'position', n, 'label', 'Stelle ' || n)) from generate_series(1, p_choices) n) else '[]' end,
      'solution', case when p_evaluation = 'choice' then jsonb_build_object('correct_choice_id', 'c2', 'explanation', 'Erklärung ' || l) else jsonb_build_object('accepted_texts', jsonb_build_array('Turm')) end))
      from unnest(array['de', 'en']) l)), gen_random_uuid())
$$;
create function pg_temp.publish(p_name text, p_media text, p_region jsonb, p_choices int default 5, p_evaluation text default 'choice') returns void language plpgsql as $$
declare d jsonb; s jsonb;
begin
  perform pg_temp.login('e');
  d := pg_temp.draft(p_choices, p_evaluation);
  s := public.set_puzzle_picture((d #>> '{data,puzzle_id}')::uuid, 1, current_setting('t.' || p_media)::uuid, p_region, false, true, gen_random_uuid());
  perform public.publish_puzzle((d #>> '{data,puzzle_id}')::uuid, (d #>> '{data,puzzle_version_id}')::uuid, (s ->> 'entity_version')::bigint, 'Test', gen_random_uuid());
  perform set_config('t.' || p_name, d #>> '{data,puzzle_version_id}', true);
end $$;
create function pg_temp.box(x1 int, y1 int, x2 int, y2 int, p_margin int default 0) returns jsonb language sql as $$
  select jsonb_build_object('margin', p_margin, 'polygons', jsonb_build_array(jsonb_build_array(jsonb_build_array(x1, y1), jsonb_build_array(x2, y1), jsonb_build_array(x2, y2), jsonb_build_array(x1, y2))))
$$;
create function pg_temp.answer(p_name text, p_answer text, p_op uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.submit_puzzle_answer(current_setting('t.' || p_name)::uuid, 'de', p_answer, p_op) -> 'data'
$$;
create function pg_temp.pictures(p_language text default 'de') returns jsonb language sql as $$
  select public.get_fact_picture_puzzles(current_setting('t.fact')::bigint, p_language)
$$;
-- Schiebt die Versuche eines Kontos in die Vergangenheit.
create function pg_temp.later(p_name text, p_by interval) returns void language plpgsql security definer as $$
begin
  set constraints all immediate;
  alter table app.puzzle_attempts disable trigger puzzle_attempt_immutable;
  update app.puzzle_attempts set attempted_at = attempted_at - p_by where puzzle_version_id = current_setting('t.' || p_name)::uuid;
  alter table app.puzzle_attempts enable trigger puzzle_attempt_immutable;
  set constraints all deferred;
end $$;
grant execute on all functions in schema pg_temp to anon, authenticated;

select set_config('t.fact', min(id)::text, true), set_config('t.fact2', max(id)::text, true) from app.facts where status = 'published' and origin = 'editorial';

-- 1. Speicher und Rechte ----------------------------------------------------------
select is((select (public, file_size_limit, allowed_mime_types)::text from storage.buckets where id = 'published-media'), '(t,1048576,{image/jpeg})',
  'published-media ist öffentlich lesbar, nur JPEG, höchstens 1 MB');
select is_empty($$ select policyname from pg_policies where schemaname = 'storage' and coalesce(qual, '') || coalesce(with_check, '') ~ 'published-media' $$,
  'keine Regel erlaubt einem Client, dort zu schreiben oder aufzulisten');
select is_empty($$ select p.oid::regprocedure::text, r.role from pg_proc p, unnest(array['anon', 'authenticated']) r(role)
    where p.proname in ('finish_picture', 'unused_picture_files', 'stored_file', 'stored_files', 'picture_json', 'fact_picture', 'media_texts_json') and has_function_privilege(r.role, p.oid, 'execute') $$,
  'abschließen und aufräumen kann nur der Server');
select is_empty($$ select p.oid::regprocedure::text from pg_proc p
    where p.proname in ('register_picture', 'withdraw_picture', 'attach_fact_media', 'set_puzzle_picture') and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('service_role', p.oid, 'execute')) $$,
  'die Befehle der Redaktion rufen weder Gäste noch service_role auf');
select ok(not has_table_privilege('authenticated', 'private.puzzle_regions', 'select') and not has_table_privilege('service_role', 'private.puzzle_regions', 'select'),
  'die Fläche liest kein Client und auch service_role nicht');

-- 2. Ein Bild entsteht -------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select throws_ok($$ select public.register_picture(pg_temp.payload(), gen_random_uuid()) $$, '42501', 'editor role required', 'ein gewöhnliches Konto legt kein Bild an');
select pg_temp.login('e');
select throws_ok($$ select public.register_picture(pg_temp.payload('{"texts":[{"language_code":"de","alt_text":"x"}]}'), gen_random_uuid()) $$,
  '22023', 'alt text required in every app language', 'ohne Alternativtext in jeder Sprache kein Bild');
select throws_ok(format($$ select public.register_picture(pg_temp.payload(%L), gen_random_uuid()) $$, v), '22023', 'picture credit incomplete or licence not allowed', 'Nachweis: ' || why)
  from (values ('{"license":" "}', 'ohne Lizenz kein Bild'), ('{"author":null}', 'CC BY-SA ohne Urheber'), ('{"author":" "}', 'CC BY-SA mit leerem Urheber'),
    ('{"license_url":null}', 'CC BY-SA ohne Lizenztext'), ('{"source_url":null}', 'ohne Fundstelle'), ('{"license":"CC0","source_url":null}', 'auch CC0 nicht ohne Fundstelle'),
    ('{"license":"CC BY-NC 4.0"}', 'nicht kommerziell geht nicht'), ('{"license":"CC BY-ND 4.0"}', 'ohne Bearbeitung geht nicht'), ('{"license":"CC BY-SA"}', 'ohne Fassung der Lizenz'),
    ('{"license":"unknown"}', 'unbekannte Lizenz')) x(v, why);
select lives_ok(format($$ select public.register_picture(pg_temp.payload(%L), gen_random_uuid()) $$, v), 'Nachweis: ' || why)
  from (values ('{"license":"CC0","author":null,"license_url":null}', 'CC0 ohne Urheber'), ('{"license":"Public domain","author":null,"license_url":null}', 'gemeinfrei ohne Urheber'),
    ('{"license":"CC BY 3.0 de"}', 'CC BY mit Land')) x(v, why);
select throws_ok(format($$ select public.register_picture(pg_temp.payload(%L), gen_random_uuid()) $$, v), '22023', 'invalid picture value', 'G10: nur ' || v || ' ist kein Standpunkt')
  from unnest(array['{"view_lat":48.1}', '{"view_bearing":90}', '{"view_lat":48.1,"view_lng":11.5}']) v;
select set_config('t.receipt', public.register_picture(pg_temp.payload(), 'a1280000-0000-4000-8000-0000000000f1')::text, true);
select is(public.register_picture(pg_temp.payload(), 'a1280000-0000-4000-8000-0000000000f1')::text, current_setting('t.receipt'), 'dieselbe Kennung: dasselbe Bild');
select throws_ok($$ select public.register_picture(pg_temp.payload(jsonb_build_object('file_sha256', repeat('d', 64))), 'a1280000-0000-4000-8000-0000000000f1') $$,
  '22023', 'operation_id payload conflict', 'dieselbe Kennung mit einer anderen Datei überschreibt nichts');
reset role;
select set_config('t.raw', current_setting('t.receipt')::jsonb #>> '{data,media_id}', true);
select throws_ok($$ select public.finish_picture(current_setting('t.raw')::uuid, '{"byte_size":5,"width":4,"height":3,"sha256":"x"}', '{"byte_size":5,"width":4,"height":3}') $$,
  null, null, 'ohne Datei im Speicher wird kein Bild fertig');
insert into storage.objects (bucket_id, name, metadata) values ('published-media', current_setting('t.raw') || '_1600.jpg', '{"size":300,"mimetype":"image/jpeg"}'),
  ('published-media', current_setting('t.raw') || '_800.jpg', '{"size":100,"mimetype":"image/png"}');
select throws_ok(format($$ select public.finish_picture(current_setting('t.raw')::uuid, '{"byte_size":%s,"width":4,"height":3,"sha256":"%s"}', '{"byte_size":100,"width":4,"height":3,"sha256":"%s"}') $$, size, repeat('a', 64), repeat('a', 64)),
  '0A000', 'trusted storage finalization required', why) from (values (299, 'andere Größe als gemessen'), (300, 'eine der Dateien ist kein JPEG')) x(size, why);
select is((select state from app.media_assets where id = current_setting('t.raw')::uuid), 'draft', 'das Bild bleibt Entwurf');
select lives_ok($$ select pg_temp.picture('quer'), pg_temp.picture('hoch', 1200, 1600), pg_temp.picture('alt', 1600, 1200, '{"view_lat":48.1,"view_lng":11.5,"view_bearing":45}'), pg_temp.picture('heute'), pg_temp.picture('titel') $$, 'fertige Bilder');
set local role service_role;
select is(public.finish_picture(current_setting('t.quer')::uuid, '{}', '{}'), 'ready', 'der Server darf abschließen, und zweimal schadet nicht');
select is(public.unused_picture_files(), '{}', 'und aufräumen');
select throws_ok($$ select polygons from private.puzzle_regions $$, '42501', null, 'mehr als diese zwei Funktionen erreicht er im Schema private nicht');
reset role;
select throws_ok($$ update app.media_assets set license = 'CC0' where id = current_setting('t.quer')::uuid $$, '55000', 'frozen media is immutable', 'ein fertiges Bild ist fest');
select throws_ok($$ update app.media_texts set alt_text = 'x' where media_id = current_setting('t.quer')::uuid $$, '55000', 'media texts are immutable', 'seine Texte auch');

-- 3. Titelbild und Damals-Bild -------------------------------------------------------
select set_config('t.old_view', (select jsonb_agg(to_jsonb(f) - 'hint_media' order by id)::text from public.facts f), true);
set local role authenticated;
create function pg_temp.attach(p_media text, p_role text, p_today text default null, p_fact text default 'fact') returns jsonb language sql as $$
  select public.attach_fact_media(current_setting('t.' || p_fact)::bigint, current_setting('t.' || p_media)::uuid, p_role, current_setting('t.' || p_today)::uuid, gen_random_uuid())
$$;
select pg_temp.login('a');
select throws_ok($$ select pg_temp.attach('titel', 'hero') $$, '42501', 'editor role required', 'G6: nur die Redaktion hängt an');
select pg_temp.login('e');
select throws_ok($$ select pg_temp.attach('titel', 'puzzle') $$, '22023', 'role must be hero or historical', 'G6: nur Titelbild und Damals-Bild');
select throws_ok($$ select pg_temp.attach('raw', 'hero') $$, '55000', 'ready picture required', 'G6: nur fertige Bilder');
select throws_ok($$ select pg_temp.attach('titel', 'hero', 'heute') $$, '22023', 'a picture of today belongs to a historical one', 'G7: Heute-Bild ohne Damals-Bild');
select is(public.get_fact_media(current_setting('t.fact')::bigint), '[]', 'ohne Bild kommt eine leere Liste');
select lives_ok($$ select pg_temp.attach('titel', 'hero'), pg_temp.attach('alt', 'historical') $$, 'an einen veröffentlichten Fakt');
select throws_ok($$ select pg_temp.attach('quer', 'historical') $$, '55000', 'fact already has a picture in this role', 'G7: kein zweites Damals-Bild');
select lives_ok($$ select pg_temp.attach('alt', 'historical', 'heute') $$, 'das Heute-Bild kommt nachträglich dazu');
reset role;
select is((select count(*)::int from private.audit_log where action = 'attach_media' and entity_id = current_setting('t.fact')), 3, 'G6: jedes Anhängen steht im Protokoll');
select throws_ok($$ delete from app.fact_media where fact_id = current_setting('t.fact')::bigint $$, '55000', null, 'ein geltendes Bild lässt sich nicht einfach lösen');
select throws_ok($$ insert into app.fact_media (fact_id, media_id, role, position) values (current_setting('t.fact')::bigint, current_setting('t.quer')::uuid, 'illustration', 1) $$, '55000', null,
  'andere Rollen bleiben an veröffentlichten Fakten gesperrt');
set local role anon;
select pg_temp.login(null);
select is(public.get_fact_media(current_setting('t.fact')::bigint) #> '{1}', jsonb_build_object('role', 'historical',
  'small', 'published-media/' || current_setting('t.alt') || '_800.jpg', 'large', 'published-media/' || current_setting('t.alt') || '_1600.jpg', 'width', 1600, 'height', 1200,
  'title', 'Blick zum Turm', 'author', 'Erika Beispiel', 'license', 'CC BY-SA 4.0', 'license_url', 'https://creativecommons.org/licenses/by-sa/4.0/', 'source_url', 'https://bilder.invalid/turm',
  'view_lat', 48.1, 'view_lng', 11.5, 'view_bearing', 45, 'texts', '{"de":{"alt_text":"Eine Häuserzeile","caption":null,"year_label":"um 1890","changes_note":null},"en":{"alt_text":"A row of houses","caption":null,"year_label":"around 1890","changes_note":null}}'::jsonb,
  'today', jsonb_build_object('small', 'published-media/' || current_setting('t.heute') || '_800.jpg', 'large', 'published-media/' || current_setting('t.heute') || '_1600.jpg', 'width', 1600, 'height', 1200,
    'title', 'Blick zum Turm', 'author', 'Erika Beispiel', 'license', 'CC BY-SA 4.0', 'license_url', 'https://creativecommons.org/licenses/by-sa/4.0/', 'source_url', 'https://bilder.invalid/turm',
    'texts', '{"de":{"alt_text":"Eine Häuserzeile","caption":null,"year_label":"um 1890","changes_note":null},"en":{"alt_text":"A row of houses","caption":null,"year_label":"around 1890","changes_note":null}}'::jsonb)),
  'ein Gast liest Damals-Bild, Standpunkt und Heute-Bild mit allen Sprachen');
select is((select hint_media - 'url' from public.facts where id = current_setting('t.fact')::bigint), jsonb_build_object('thumb_url', 'published-media/' || current_setting('t.titel') || '_800.jpg',
  'width', 1600, 'height', 1200, 'source_url', 'https://bilder.invalid/turm', 'title', 'Blick zum Turm', 'license', 'CC BY-SA 4.0', 'license_url', 'https://creativecommons.org/licenses/by-sa/4.0/', 'attribution', 'Erika Beispiel', 'year', 1890,
  'texts', public.get_fact_media(current_setting('t.fact')::bigint) #> '{0,texts}'), 'das Titelbild steht in public.facts, mit den Texten aller Sprachen (E-542)');
select is((select hint_media #>> '{texts,en,alt_text}' from public.facts where id = current_setting('t.fact')::bigint), 'A row of houses', 'auch auf Englisch');
select is((select count(*)::int from public.facts where hint_media is not null), 1, 'und nur dort');
select is((select jsonb_agg(to_jsonb(f) - 'hint_media' order by id)::text from public.facts f), current_setting('t.old_view'), 'sonst ändert sich an public.facts nichts');
reset role;

-- 4. Bildrätsel: was hinausgeht --------------------------------------------------------
set local role authenticated;
select lives_ok($$ select pg_temp.publish('stelle', 'quer', pg_temp.box(400, 400, 600, 600, 10)) $$, 'eine Bildstelle wird veröffentlicht');
select lives_ok($$ select pg_temp.publish('hochkant', 'hoch', pg_temp.box(400, 400, 600, 600, 10)) $$, 'eine im Hochformat');
select lives_ok($$ select pg_temp.publish('wort', 'quer', null, 5, 'text') $$, 'ein Bildrätsel mit getippter Antwort');
set local role anon;
select pg_temp.login(null);
select ok(public.get_fact_puzzles(current_setting('t.fact')::bigint, l)::text !~ 'Wo ist es', 'G1: get_fact_puzzles nennt kein Bildrätsel, ' || l) from unnest(array['de', 'en']) l;
select ok((select puzzle_fit::text !~ 'Wo ist es' from public.facts where id = current_setting('t.fact')::bigint), 'G1: puzzle_fit auch nicht');
select is(jsonb_array_length(pg_temp.pictures(l)), 3, 'get_fact_picture_puzzles liefert alle drei, ' || l) from unnest(array['de', 'en']) l;
select is(pg_temp.pictures('it'), '[]', 'in einer Sprache ohne Text kommt nichts');
select is((select r - array['puzzle_id', 'question', 'image'] from jsonb_array_elements(pg_temp.pictures()) r where r ->> 'puzzle_version_id' = current_setting('t.stelle')),
  jsonb_build_object('puzzle_version_id', current_setting('t.stelle'), 'language', 'de', 'languages', '["de","en"]'::jsonb, 'type', 'hotspot', 'evaluation_type', 'region', 'difficulty', 'mittel',
    'quality', null, 'findability', null, 'gpsRadius', null, 'choices', '["Stelle 1","Stelle 2","Stelle 3","Stelle 4","Stelle 5"]'::jsonb, 'choice_ids', '["c1","c2","c3","c4","c5"]'::jsonb),
  'die Antwort nennt Art, Sprachen und Liste');
select is((select r -> 'image' from jsonb_array_elements(pg_temp.pictures('en')) r where r ->> 'puzzle_version_id' = current_setting('t.stelle')),
  jsonb_build_object('small', 'published-media/' || current_setting('t.quer') || '_800.jpg', 'large', 'published-media/' || current_setting('t.quer') || '_1600.jpg', 'width', 1600, 'height', 1200,
    'title', 'Blick zum Turm', 'author', 'Erika Beispiel', 'license', 'CC BY-SA 4.0', 'license_url', 'https://creativecommons.org/licenses/by-sa/4.0/', 'source_url', 'https://bilder.invalid/turm',
    'alt_text', 'A row of houses', 'changes_note', null, 'credit_reveals_answer', true, 'solvable_without_picture', false), 'das Bild kommt mit Nachweis und Alternativtext der Sprache');
select ok(pg_temp.pictures()::text !~ 'polygon|"region":|margin|correct|Erklärung|\[400', 'G2: keine Fläche, keine richtige Kennung, keine Erklärung');
reset role;

-- 5. Treffen und danebentippen -------------------------------------------------------------
-- Ein Rand von 10 gilt in Promille der längeren Seite. Im Querbild 1600 x 1200 sind
-- das nach oben 10 * 1600 / 1200, also 13,3 Promille der Höhe.
create temp table points (name text, point text, hit boolean, why text);
insert into points values
  ('stelle', '500;500', true, 'innen'), ('stelle', '400;500', true, 'auf der Kante'), ('stelle', '400;400', true, 'auf der Ecke'),
  ('stelle', '390;500', true, 'genau auf dem Rand'), ('stelle', '389;500', false, 'ein Promille daneben'),
  ('stelle', '500;387', true, 'oben im Rand'), ('stelle', '500;386', false, 'oben daneben'),
  ('hochkant', '387;500', true, 'links im Rand'), ('hochkant', '386;500', false, 'links daneben'),
  ('hochkant', '500;390', true, 'genau auf dem Rand'), ('hochkant', '500;389', false, 'ein Promille daneben'),
  ('stelle', '0;0', false, 'Bildecke'), ('stelle', '1000;1000', false, 'andere Bildecke');
grant select on points to fact_runtime;
set local role fact_runtime;
select set_config('t.hits', jsonb_object_agg(p.name || p.point, private.puzzle_is_correct(v, 'de', p.point))::text, true)
  from points p join app.puzzle_versions v on v.id = current_setting('t.' || p.name)::uuid;
reset role;
select is(current_setting('t.hits')::jsonb -> (name || point), to_jsonb(hit), 'G3: ' || name || ' ' || point || ' ' || why) from points;

-- 6. Antworten und Wege -----------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select throws_ok(format($$ select pg_temp.answer('stelle', %L) $$, a), '22023', 'answer does not fit this puzzle', 'G5: "' || a || '" kostet keinen Versuch')
  from unnest(array['412,655', '-1;5', '1001;5', '', ';', '5;5;5', '4 1;5', '0412;655', 'c9', '4.5;5', '5;5 ']) a;
select is_empty($$ select * from jsonb_array_elements(public.get_my_puzzle_progress()) r where r ->> 'puzzle_id' = (select puzzle_id::text from app.puzzle_versions where id = current_setting('t.stelle')::uuid) $$, 'G5: es wurde wirklich keiner gezählt');
select is(pg_temp.answer('stelle', '10;10') - array['puzzle_id', 'puzzle_version_id', 'language', 'coin_balance', 'xp', 'score', 'hints_used', 'credited_xp', 'credited_score', 'rewarded'],
  '{"correct":false,"already_solved":false,"attempts_left":1,"locked_until":null,"explanation":null,"credited_coins":0}', 'daneben: noch ein Versuch, keine Fläche in der Antwort');
select throws_ok($$ select pg_temp.answer('stelle', 'c2') $$, '55000', 'puzzle answer route already chosen', 'G4: nach einem Tipp geht die Liste nicht mehr');
select ok(pg_temp.answer('stelle', '20;20') ->> 'locked_until' is not null, 'nach dem zweiten Tipp ist Schluss');
select throws_ok($$ select pg_temp.answer('stelle', 'c2') $$, '55000', 'puzzle attempts exhausted', 'G4: Tipp, Tipp, Liste: zuerst die Sperre, denn sie nennt die Zeit');
select is((select r -> 'attempts_left' from jsonb_array_elements(public.get_my_puzzle_progress()) r), '0', 'G4: get_my_puzzle_progress rechnet genauso');
select pg_temp.login('b');
select is(pg_temp.answer('stelle', 'c1') -> 'attempts_left', '0', 'in der Liste gibt es einen Versuch');
select throws_ok($$ select pg_temp.answer('stelle', '500;500') $$, '55000', 'puzzle attempts exhausted', 'G4: Liste, dann Tipp');
select is((select (r -> 'attempts_left')::text || (r ->> 'locked_until' is not null)::text from jsonb_array_elements(public.get_my_puzzle_progress()) r), '0true', 'G4: gesperrt auch in get_my_puzzle_progress');
reset role;
select pg_temp.later('stelle', '24 hours 1 second');
set local role authenticated;
select is(pg_temp.answer('stelle', '500;500') -> 'region', '[[[400, 400], [600, 400], [600, 600], [400, 600]]]', 'G4: nach 24 Stunden ist der Weg frei, und wer trifft, sieht die Fläche');
select is(pg_temp.answer('stelle', 'c2') -> 'already_solved', 'true', 'gelöst ist gelöst, auf jedem Weg');
select pg_temp.login('a');
select is(pg_temp.answer('stelle', 'c2') -> 'credited_coins', '10', 'auch über die Liste gibt es den vollen Lohn');
select is(pg_temp.answer('wort', 'turm') -> 'correct', 'true', 'das Bildrätsel mit Wort wird gewertet');
select ok(not pg_temp.answer('wort', 'turm') ? 'region', 'ohne Bildstelle steht keine Fläche in der Antwort');

-- 7. Was sich nicht veröffentlichen lässt ------------------------------------------------------
select pg_temp.login('e');
create function pg_temp.region_error(p_region jsonb) returns text language plpgsql as $$
declare d jsonb := pg_temp.draft();
begin
  perform public.set_puzzle_picture((d #>> '{data,puzzle_id}')::uuid, 1, current_setting('t.quer')::uuid, p_region, false, true, gen_random_uuid());
  return 'ok';
exception when others then return sqlstate || ' ' || sqlerrm;
end $$;
create function pg_temp.circle(p_corners int) returns jsonb language sql as $$
  select jsonb_build_object('margin', 0, 'polygons', jsonb_build_array(jsonb_agg(jsonb_build_array(round(500 + 150 * cos(2 * pi() * n / p_corners))::int, round(500 + 150 * sin(2 * pi() * n / p_corners))::int) order by n)))
  from generate_series(0, p_corners - 1) n
$$;
select is(pg_temp.region_error(r), e, 'G3: ' || why) from (values
  (pg_temp.box(0, 0, 90, 100), '23514 region with margin must cover 1 to 15 percent of the picture', '0,9 Prozent'),
  (pg_temp.box(0, 0, 100, 100), 'ok', '1 Prozent'), (pg_temp.box(0, 0, 500, 300), 'ok', '15 Prozent'),
  (pg_temp.box(0, 0, 500, 302), '23514 region with margin must cover 1 to 15 percent of the picture', '15,1 Prozent'),
  (pg_temp.box(300, 300, 680, 680, 0), 'ok', '14,4 Prozent ohne Rand'), (pg_temp.box(300, 300, 680, 680, 20), '23514 region with margin must cover 1 to 15 percent of the picture', 'derselbe Kasten mit Rand'),
  (pg_temp.circle(3), 'ok', '3 Ecken'), (pg_temp.circle(40), 'ok', '40 Ecken'), (pg_temp.circle(41), '23514 region polygon needs 3 to 40 corners', '41 Ecken'),
  ('{"margin":0,"polygons":[[[0,0],[500,500]]]}', '23514 region polygon needs 3 to 40 corners', '2 Ecken'),
  ('{"margin":0,"polygons":[[[100,100],[500,500],[500,100],[100,500]]]}', '23514 region polygon must not cross itself', 'Kreuzung'),
  ('{"margin":0,"polygons":[[[100,100],[500,500],[300,300]]]}', '23514 region polygon must not cross itself', 'eine Linie'),
  ('{"margin":0,"polygons":[[[0.5,0],[500,0],[500,300]]]}', '23514 region corners must be whole per mille from 0 to 1000', 'halbe Promille'),
  ('{"margin":0,"polygons":[[[0,0],[1001,0],[500,300]]]}', '23514 region corners must be whole per mille from 0 to 1000', 'außerhalb'),
  ('{"margin":0,"polygons":[]}', '23514 region needs 1 to 5 polygons', 'gar keine Fläche'), ('{"margin":0,"polygons":[5]}', '23514 region polygon needs 3 to 40 corners', 'eine Zahl statt einer Fläche'),
  ('{"polygons":[]}', '22023 unknown or missing draft fields', 'Rand fehlt')) x(r, e, why);
select throws_ok($$ select pg_temp.publish('vier', 'quer', pg_temp.box(400, 400, 600, 600), 4) $$, '23514', 'region puzzle requires at least five options', 'G3: vier Einträge sind zu wenig');
select throws_ok($$ select pg_temp.publish('text', 'quer', pg_temp.box(400, 400, 600, 600), 5, 'text') $$, '22023', 'a region needs a puzzle with choices', 'eine Bildstelle ohne Liste');
select throws_ok($$ select pg_temp.publish('roh', 'raw', null) $$, '55000', 'ready picture required', 'ein Rätsel mit unfertigem Bild');
select set_config('t.d', pg_temp.draft()::text, true);
create function pg_temp.set_d(p_version bigint, p_media text, p_region jsonb) returns bigint language sql as $$
  select (public.set_puzzle_picture((current_setting('t.d')::jsonb #>> '{data,puzzle_id}')::uuid, p_version, current_setting('t.' || p_media)::uuid, p_region, true, false, gen_random_uuid()) ->> 'entity_version')::bigint
$$;
select is(public.get_editor_puzzle_draft((current_setting('t.d')::jsonb #>> '{data,puzzle_id}')::uuid) -> 'picture', 'null', 'ein Entwurf ohne Bild sagt das der Redaktion');
select is(pg_temp.set_d(1, 'quer', pg_temp.box(400, 400, 600, 600)), 2::bigint, 'Bild und Stelle am Entwurf');
select is(public.get_editor_puzzle_draft((current_setting('t.d')::jsonb #>> '{data,puzzle_id}')::uuid) -> 'picture', jsonb_build_object('media_id', current_setting('t.quer'), 'region', pg_temp.box(400, 400, 600, 600)), 'danach liest sie Bild und Fläche zurück');
select is(pg_temp.set_d(2, 'hoch', pg_temp.box(400, 400, 600, 600)), 3::bigint, 'und ein anderes');
select throws_ok($$ select pg_temp.set_d(2, 'quer', null) $$, '40001', 'new puzzle draft state/version conflict', 'mit alter Fassung nicht');
select is((select public.set_puzzle_picture((current_setting('t.d')::jsonb #>> '{data,puzzle_id}')::uuid, 3, null, null, false, true, gen_random_uuid()) ->> 'entity_version'), '4', 'das Bild wieder weg');
select is(public.get_editor_puzzle_draft((current_setting('t.d')::jsonb #>> '{data,puzzle_id}')::uuid) #>> '{version,evaluation_type}', 'choice', 'dann ist der Entwurf wieder eine Auswahl');
select pg_temp.login('a');
select throws_ok($$ select pg_temp.set_d(4, 'quer', null) $$, '42501', 'editor role required', 'nur die Redaktion gibt Rätseln Bilder');
reset role;
select throws_ok($$ insert into private.puzzle_regions values (current_setting('t.wort')::uuid, '[]', 0) $$, '55000', 'published puzzle version is immutable', 'an einer veröffentlichten Fassung ändert niemand die Fläche');
select throws_ok($$ delete from private.puzzle_regions where puzzle_version_id = current_setting('t.stelle')::uuid $$, '55000', 'published puzzle version is immutable', 'und löscht sie nicht');

-- 8. Zurückziehen und aufräumen --------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select throws_ok($$ select public.withdraw_picture(current_setting('t.quer')::uuid, 'x', gen_random_uuid()) $$, '42501', 'editor role required', 'nur die Redaktion zieht zurück');
select pg_temp.login('e');
select throws_ok($$ select public.withdraw_picture(current_setting('t.quer')::uuid, ' ', gen_random_uuid()) $$, '22023', 'withdrawal reason required', 'nur mit Grund');
select lives_ok($$ select public.withdraw_picture(current_setting('t.' || n)::uuid, 'Rechte ungeklärt', gen_random_uuid()) from unnest(array['quer', 'titel', 'heute']) n $$, 'zurückgezogen');
select throws_ok($$ select public.withdraw_picture(current_setting('t.quer')::uuid, 'noch einmal', gen_random_uuid()) $$, '40001', 'ready picture required', 'ein zweites Mal nicht');
set local role anon;
select is((select jsonb_agg(r ->> 'puzzle_version_id') from jsonb_array_elements(pg_temp.pictures()) r), jsonb_build_array(current_setting('t.hochkant')), 'G2: Rätsel mit gesperrtem Bild kommen nicht mehr');
select is((select jsonb_agg(r ->> 'role' || coalesce(r ->> 'today', ' allein')) from jsonb_array_elements(public.get_fact_media(current_setting('t.fact')::bigint)) r), '["historical allein"]', 'Titelbild und Heute-Bild sind weg, das Damals-Bild bleibt');
select is((select count(*)::int from public.facts where hint_media is not null), 0, 'auch in public.facts');
reset role;
select is((select array_agg(p order by p) from unnest(public.unused_picture_files()) p), (select array_agg(current_setting('t.' || n) || '_' || w || '.jpg' order by current_setting('t.' || n) || '_' || w || '.jpg') from unnest(array['quer', 'titel', 'heute']) n, unnest(array['800', '1600']) w),
  'die Dateien der gesperrten Bilder stehen sofort zum Löschen an, die abgebrochene noch nicht');
update app.media_assets set created_at = now() - interval '25 hours' where id = current_setting('t.raw')::uuid;
select is((select count(*)::int from unnest(public.unused_picture_files()) p where p like current_setting('t.raw') || '%'), 2, 'nach einem Tag auch die eines abgebrochenen Einspielens');
select is((select count(*)::int from unnest(public.unused_picture_files()) p where p like current_setting('t.hoch') || '%'), 0, 'ein fertiges Bild nie');
select is(public.finish_picture(current_setting('t.raw')::uuid, '{}', '{}'), 'blocked', 'wer dann noch wiederholt, bekommt kein fertiges Bild ohne Datei');
set local role authenticated;
select lives_ok($$ select pg_temp.attach('hoch', 'hero') $$, 'ein gesperrtes Titelbild hält den Platz nicht besetzt');
-- Ein Entwurf mit zurückgezogenem Bild ließ sich sonst nie mehr veröffentlichen, denn
-- validate_fact verlangt, dass jedes angehängte Bild fertig ist.
select set_config('t.new', public.save_editor_fact_draft(null, 0, jsonb_build_object('payload_version', 1, 'city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist',
  'latitude', 51.53, 'longitude', 9.93, 'quality_score', 2, 'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', 'Neu', 'body', 'Text', 'translation_status', 'approved')) from unnest(array['de', 'en']) l),
  'sources', '[{"position":1,"citation":"Quelle"}]'::jsonb), gen_random_uuid())::text, true);
select set_config('t.draftfact', current_setting('t.new')::jsonb #>> '{data,fact_id}', true);
reset role;
select pg_temp.picture('spaeter');
set local role authenticated;
select lives_ok($$ select pg_temp.attach('spaeter', 'hero', null, 'draftfact') $$, 'ein Entwurf bekommt ein Titelbild');
select lives_ok($$ select public.withdraw_picture(current_setting('t.spaeter')::uuid, 'Beschwerde', gen_random_uuid()) $$, 'das wieder zurückgezogen wird');
select lives_ok($$ select public.publish_fact(current_setting('t.draftfact')::bigint, (current_setting('t.new')::jsonb ->> 'entity_version')::bigint, 'Test', gen_random_uuid()) $$,
  'danach lässt sich der Fakt ohne Bild veröffentlichen');

-- 9. Blockierte Personen ---------------------------------------------------------------------------
reset role;
create function pg_temp.story() returns void language plpgsql as $$
declare v uuid;
begin
  perform pg_temp.login('a');
  perform public.set_username('p128_verfasser', 1, gen_random_uuid());
  v := (public.save_submission(null, null, null, jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist', 'latitude', 51.53, 'longitude', 9.93,
    'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', 'Geschichte', 'body', 'Text')) from unnest(array['de', 'en']) l),
    'sources', '[{"position":1,"citation":"Quelle"}]'::jsonb), 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  perform public.transition_submission(v, 'submit', null, 1, gen_random_uuid());
  perform pg_temp.login('e');
  perform set_config('t.story', public.approve_new_fact_submission(v, 2, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,fact_id}', true);
  perform pg_temp.attach('hoch', 'historical', null, 'story');
end $$;
grant execute on function pg_temp.story() to authenticated;
set local role authenticated;
select lives_ok($$ select pg_temp.story() $$, 'eine Geschichte mit Damals-Bild');
select pg_temp.login('b');
select is(jsonb_array_length(public.get_fact_media(current_setting('t.story')::bigint)), 1, 'vor dem Block ist das Bild da');
select lives_ok($$ select public.block_user('fact', current_setting('t.story'), gen_random_uuid()) $$, 'B blockiert den Verfasser');
select is(public.get_fact_media(current_setting('t.story')::bigint), '[]', 'G9: danach kommt kein Bild mehr');

-- 10. Kontolöschung (P79) ----------------------------------------------------------------------------
-- Die Verfasserin will ihre Geschichte entfernt haben, daran hängt ein Bild der Redaktion.
-- Danach geht die Redakteurin selbst. Ohne 20261223119000 gibt es beides noch nicht.
reset role;
create function pg_temp.erase(p_tag text) returns text language plpgsql as $$
declare v uuid := ('a1280000-0000-4000-8000-00000000000' || p_tag)::uuid; result text;
begin
  if to_regprocedure('private.erase_closed_account(uuid)') is null then return 'closed'; end if;
  execute $q$ select private.close_account($1, 'restore', current_date, true) $q$ into result using v;
  execute $q$ select private.erase_closed_account($1) $q$ using v;
  return result;
exception when others then return sqlerrm;
end $$;
select set_config('t.kept', (select jsonb_agg(to_jsonb(m) order by m.id)::text from app.media_assets m), true);
select is(pg_temp.erase('a'), 'closed', 'ein Bild der Redaktion hält das Entfernen einer Geschichte nicht auf');
select is(pg_temp.erase('e'), 'closed', 'das Konto einer Redakteurin lässt sich leeren');
select is((select jsonb_agg(to_jsonb(m) order by m.id)::text from app.media_assets m), current_setting('t.kept'), 'alle Bilder der Redaktion bleiben, wie sie waren');
select is((select count(*)::int from app.media_assets where owner_id is not null), 0, 'und nennen kein Konto');

select * from finish();
rollback;
