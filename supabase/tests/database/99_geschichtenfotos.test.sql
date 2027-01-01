-- Fotos zu eigenen Geschichten (P127, F9): D1 bis D10 und E1 bis E6 aus
-- docs/rebuild/nv1-fotos-faelle.md und die Angriffe aus dem Begleittext
-- docs/rebuild/p127-vorschlag-fotos.md.
--
-- Dateien sind hier Zeilen in storage.objects. Was in ihnen steht, prüft die Edge
-- Function submission-photo, siehe supabase/functions/tests/submission-photo-test.ts.

begin;
create extension if not exists pgtap with schema extensions;
select plan(134);
-- Die Texte hier sind kurz, Längen und Tageslimit prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', ('a1270000-0000-4000-8000-00000000000' || tag)::uuid, 'authenticated', 'authenticated', 'p127-' || tag || '@test.local', now(), now(), false, '{}', '{}'
  from unnest(array['a', 'b', 'c', 'd', 'e', 'f']) tag;
insert into private.user_roles (user_id, role, granted_by)
select v, 'editor', v from unnest(array['a1270000-0000-4000-8000-00000000000e', 'a1270000-0000-4000-8000-00000000000f']::uuid[]) v;

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_tag is null then '' else jsonb_build_object('sub', 'a1270000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text end, true)
$$;
create function pg_temp.id(p_name text) returns uuid language sql as $$ select current_setting('t.' || p_name)::uuid $$;
create function pg_temp.payload(p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist', 'latitude', 51.53, 'longitude', 9.93,
    'texts', '[{"language_code":"de","title":"Der Brunnen","body":"Er läuft."},{"language_code":"en","title":"The well","body":"It runs."}]'::jsonb,
    'sources', '[{"position":1,"citation":"Chronik"}]'::jsonb) || p_extra
$$;
create function pg_temp.draft(p_name text, p_extra jsonb default '{}') returns void language sql as $$
  select set_config('t.' || p_name, public.save_submission(null, null, null, pg_temp.payload(p_extra), 0, gen_random_uuid()) #>> '{data,submission_id}', true)
$$;
create function pg_temp.move(p_name text, p_action text, p_version bigint) returns text language sql as $$
  select public.transition_submission(pg_temp.id(p_name), p_action, 'Grund', p_version, gen_random_uuid()) #>> '{data,state}'
$$;
create function pg_temp.reserve(p_story text, p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.reserve_submission_photo(pg_temp.id(p_story), 300000, repeat('a', 64), '2026-12', p_operation) -> 'data'
$$;
-- Hochladen über die Regeln des Speichers, mit der Rolle, die gerade gilt.
create function pg_temp.upload(p_path text, p_operation text default 'storage.object.upload') returns void language plpgsql as $$
begin
  perform set_config('storage.operation', p_operation, true);
  insert into storage.objects (bucket_id, name, metadata) values ('submission-photos', p_path, '{"size":300000,"mimetype":"image/jpeg"}');
end $$;
create function pg_temp.reads(p_photo text, p_operation text default 'storage.object.get_authenticated') returns boolean language plpgsql as $$
begin
  perform set_config('storage.operation', p_operation, true);
  return exists(select 1 from storage.objects where bucket_id = 'story-photos' and name = pg_temp.id(p_photo) || '.jpg');
end $$;
-- Was die Edge Function nach ihrer Prüfung tut.
create function pg_temp.checked(p_photo text) returns text language plpgsql security definer as $$
begin
  insert into storage.objects (bucket_id, name, metadata) values ('story-photos', pg_temp.id(p_photo) || '.jpg', '{"size":290000,"mimetype":"image/jpeg"}') on conflict do nothing;
  return public.finish_photo_check(pg_temp.id(p_photo), jsonb_build_object('byte_size', 290000, 'width', 1600, 'height', 1200, 'sha256', repeat('b', 64)));
end $$;
-- Ein geprüftes Foto an einer Geschichte.
create function pg_temp.photo(p_name text, p_story text) returns void language plpgsql as $$
begin
  perform set_config('t.' || p_name, pg_temp.reserve(p_story) ->> 'media_id', true);
  perform pg_temp.checked(p_name);
end $$;
create function pg_temp.review(p_photo text, p_decision text, p_reason text default null, p_texts jsonb default null, p_operation uuid default gen_random_uuid()) returns text language sql as $$
  select public.review_submission_photo(pg_temp.id(p_photo), p_decision, p_reason, p_texts, p_operation) #>> '{data,state}'
$$;
create function pg_temp.alt() returns jsonb language sql as $$ select '[{"language_code":"de","alt_text":"Ein Brunnen"},{"language_code":"en","alt_text":"A well"}]'::jsonb $$;
create function pg_temp.accept(p_name text, p_story text, p_version bigint default 2) returns void language sql as $$
  select set_config('t.' || p_name, public.approve_new_fact_submission(pg_temp.id(p_story), p_version, 2::smallint, null, null, 'Geprüft', gen_random_uuid()) #>> '{data,fact_id}', true)
$$;
create function pg_temp.shown(p_fact text) returns jsonb language sql as $$ select public.get_story_photo(current_setting('t.' || p_fact)::bigint) $$;
create function pg_temp.mine(p_photo text) returns jsonb language sql as $$
  select i from jsonb_array_elements(public.get_my_submission_photos()) i where i ->> 'media_id' = current_setting('t.' || p_photo)
$$;
create function pg_temp.report(p_photo text, p_reason text) returns jsonb language sql as $$
  select public.report_submission_photo(pg_temp.id(p_photo), p_reason, null, gen_random_uuid()) -> 'data'
$$;
create function pg_temp.due(p_bucket text) returns text[] language sql security definer as $$
  select array(select jsonb_array_elements_text(public.due_photo_files() -> p_bucket) order by 1)
$$;
grant execute on all functions in schema pg_temp to anon, authenticated, service_role;

-- 1. Speicher und Rechte ----------------------------------------------------------
select is((select string_agg((id, public, file_size_limit, allowed_mime_types)::text, ' ' order by id) from storage.buckets where id in ('submission-photos', 'story-photos')),
  '(story-photos,f,2097152,{image/jpeg}) (submission-photos,f,2097152,{image/jpeg})', 'beide Speicher sind privat, nur JPEG, höchstens 2 MB');
select is((select string_agg(cmd || ' ' || roles::text, ', ' order by cmd) from pg_policies where schemaname = 'storage' and coalesce(qual, '') || coalesce(with_check, '') ~ '(submission|story)-photos'),
  'INSERT {authenticated}, SELECT {anon,authenticated}', 'dort gilt eine Regel zum Hochladen und eine zum Lesen, keine zum Ändern oder Löschen');
select is_empty($$ select p.oid::regprocedure::text, r.role from pg_proc p, unnest(array['anon', 'authenticated']) r(role)
    where p.proname in ('finish_photo_check', 'due_photo_files', 'erase_photo_person', 'photo_file_size', 'photo_files') and has_function_privilege(r.role, p.oid, 'execute') $$,
  'prüfen, aufräumen und löschen kann nur der Server');
select is_empty($$ select p.oid::regprocedure::text from pg_proc p where p.proname ~ '(submission_photo|photo_to_check)' and has_function_privilege('anon', p.oid, 'execute') $$, 'D1: Gäste rufen keinen Befehl auf');
select is_empty($$ select t, r from unnest(array['app.submission_photos', 'app.submission_photo_reports']) t, unnest(array['anon', 'authenticated', 'service_role']) r where has_table_privilege(r, t, 'select,insert,update,delete') $$,
  'die Tabellen liest und schreibt niemand direkt');

-- 2. Reservieren -------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select pg_temp.draft('g1'), pg_temp.draft('g2');
select throws_ok(format($$ select public.reserve_submission_photo(pg_temp.id('g1'), %s, %L, %L, gen_random_uuid()) $$, size, sha, rights), '22023', null, why)
  from (values (2097153, repeat('a', 64), '1', 'D4: 2 MB und ein Byte'), (0, repeat('a', 64), '1', 'leere Datei'), (5, 'x', '1', 'keine Prüfsumme'), (5, repeat('a', 64), ' ', 'ohne Fassung der Erklärung')) x(size, sha, rights, why);
select set_config('t.r', pg_temp.reserve('g1', 'a1270000-0000-4000-8000-0000000000f1')::text, true);
select set_config('t.p1', current_setting('t.r')::jsonb ->> 'media_id', true);
select is(current_setting('t.r')::jsonb ->> 'path', current_setting('t.p1') || '.jpg', 'der Pfad ist nur die Nummer des Bildes, ohne Konto');
select is((current_setting('t.r')::jsonb ->> 'expires_at')::timestamptz - now() between interval '23 hours 59 minutes' and interval '24 hours 1 minute', true, 'sie gilt 24 Stunden');
select is(pg_temp.reserve('g1', 'a1270000-0000-4000-8000-0000000000f1')::text, current_setting('t.r'), 'dieselbe Kennung: dieselbe Reservierung');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.reserve('g1') $$, '42501', 'submission not accessible', 'D1: keine Reservierung an fremder Einreichung');
select throws_ok($$ select public.photo_to_check(pg_temp.id('p1')) $$, '42501', 'photo not accessible', 'D1: kein fremdes Foto prüfen');
select throws_ok($$ select public.remove_submission_photo(pg_temp.id('p1'), gen_random_uuid()) $$, '42501', 'photo not accessible', 'D1: kein fremdes Foto entfernen');
select throws_ok($$ select public.carry_submission_photo(pg_temp.id('g1'), pg_temp.id('g2'), gen_random_uuid()) $$, '42501', 'submission not accessible', 'D1: kein fremdes Foto umhängen');
select throws_ok($$ select pg_temp.review('p1', 'approve', null, pg_temp.alt()) $$, '42501', 'editor role required', 'D1: niemand außer der Redaktion entscheidet');
select throws_ok($$ select public.list_submission_photos() $$, '42501', 'editor role required', 'D1: und niemand sonst sieht die Liste');
select is(public.get_my_submission_photos(), '[]', 'D1: B sieht keine Fotos von A');
select set_config('request.jwt.claims', '{"sub":"a1270000-0000-4000-8000-000000000009","role":"authenticated"}', true);
select throws_ok($$ select pg_temp.reserve('g1') $$, '42501', 'registered account required', 'D1: ein geschlossenes Konto reserviert nichts');
select throws_ok($$ select public.photo_to_check(pg_temp.id('p1')) $$, '42501', null, 'D1: und prüft nichts');
select throws_ok($$ select public.get_my_submission_photos() $$, '42501', 'registered account required', 'D1: und liest nichts');

-- 3. Hochladen -----------------------------------------------------------------------
select pg_temp.login('b');
select throws_ok($$ select pg_temp.upload(current_setting('t.p1') || '.jpg') $$, '42501', null, 'niemand lädt auf den Platz eines anderen');
select pg_temp.login('a');
select throws_ok(format($$ select pg_temp.upload(%L) $$, path), '42501', null, 'kein Platz ohne Reservierung: ' || path)
  from unnest(array['x.jpg', 'a1270000-0000-4000-8000-00000000000b/x.jpg', gen_random_uuid() || '.jpg', '../' || current_setting('t.p1') || '.jpg']) path;
select throws_ok(format($$ select pg_temp.upload(current_setting('t.p1') || '.jpg', %L) $$, op), '42501', null, 'nur der gewöhnliche Weg: ' || op)
  from unnest(array['storage.object.sign_upload_url', 'storage.tus.upload.create', '']) op;
select lives_ok($$ select pg_temp.upload(current_setting('t.p1') || '.jpg') $$, 'auf den eigenen Platz geht es');
select throws_ok($$ select pg_temp.upload(current_setting('t.p1') || '.jpg') $$, '23505', null, 'aber nur einmal');
update storage.objects set metadata = '{}' where bucket_id = 'submission-photos';
select is((select count(*)::int from storage.objects where bucket_id = 'submission-photos'), 0, 'D2: im Eingang liest auch die Besitzerin nichts');
select pg_temp.login('e');
select is((select count(*)::int from storage.objects where bucket_id = 'submission-photos'), 0, 'D2: und die Redaktion erst, was geprüft ist');
reset role;
select is((select metadata ->> 'size' from storage.objects where bucket_id = 'submission-photos'), '300000', 'die Datei ist unverändert');

-- 4. Prüfen ----------------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select is(public.photo_to_check(pg_temp.id('p1')), jsonb_build_object('state', 'reserved', 'path', current_setting('t.p1') || '.jpg', 'byte_size', 300000, 'sha256', repeat('a', 64)), 'der Server erfährt, was er erwarten soll');
select is(pg_temp.mine('p1') ->> 'state', 'reserved', 'A sieht den Stand');
reset role;
set local role service_role;
select throws_ok($$ select public.finish_photo_check(pg_temp.id('p1'), '{"byte_size":290000,"width":1600,"height":1200,"sha256":"x"}') $$, null, null, 'ohne geprüfte Datei wird kein Foto daraus');
reset role;
insert into storage.objects (bucket_id, name, metadata) values ('story-photos', current_setting('t.p1') || '.jpg', '{"size":290000,"mimetype":"image/jpeg"}');
set local role service_role;
select throws_ok(format($$ select public.finish_photo_check(pg_temp.id('p1'), '{"byte_size":%s,"width":%s,"height":%s,"sha256":"%s"}') $$, size, w, h, repeat('b', 64)), '22023', null, why)
  from (values (1, 1600, 1200, 'andere Größe als gespeichert'), (290000, 1601, 1200, 'zu breit'), (290000, 1600, 599, 'kurze Seite unter 600')) x(size, w, h, why);
select is(public.finish_photo_check(pg_temp.id('p1'), jsonb_build_object('byte_size', 290000, 'width', 1600, 'height', 600, 'sha256', repeat('b', 64))), 'uploaded', 'geprüft');
select is(public.finish_photo_check(pg_temp.id('p1'), '{}'), 'uploaded', 'zweimal schadet nicht');
reset role;
set local role authenticated;
select throws_ok($$ select pg_temp.upload(current_setting('t.p1') || '.jpg') $$, '42501', null, 'nach der Prüfung überschreibt niemand mehr etwas');
select is(public.photo_to_check(pg_temp.id('p1')), '{"state":"uploaded"}', 'und der Pfad steht nicht noch einmal da');
select is(pg_temp.reads('p1'), true, 'A sieht das eigene Foto');
select pg_temp.login('e');
select is(pg_temp.reads('p1'), false, 'die Redaktion erst, wenn die Geschichte eingereicht ist');
select is(public.list_submission_photos(), '[]', 'auch in der Liste');
select pg_temp.login('a');
select is(pg_temp.move('g1', 'submit', 1), 'submitted', 'A reicht ein');
select throws_ok($$ select pg_temp.reserve('g1') $$, '55000', 'submission is no longer a draft', 'danach kein neues Foto');
select pg_temp.login('e');
select is(pg_temp.reads('p1'), true, 'D2: jetzt liest es die Redaktion');
select is(public.list_submission_photos() #>> '{0,media_id}', current_setting('t.p1'), 'und findet es in der Liste');
select pg_temp.login('b');
select is(pg_temp.reads('p1'), false, 'D2: andere nicht');
set local role anon;
select pg_temp.login(null);
select is(pg_temp.reads('p1'), false, 'D2: und Gäste auch mit der richtigen Adresse nicht');
set local role authenticated;

-- 5. Entscheiden --------------------------------------------------------------------------
select pg_temp.login('e');
select throws_ok($$ select pg_temp.review('p1', 'approve') $$, '22023', 'alt text required in every app language', 'E2: ohne Alternativtext keine Freigabe');
select throws_ok($$ select pg_temp.review('p1', 'approve', null, '[{"language_code":"de","alt_text":"Ein Brunnen"},{"language_code":"en","alt_text":" "}]') $$, '22023', 'alt text required in every app language', 'E2: auch nicht mit einem leeren');
select throws_ok($$ select pg_temp.review('p1', 'reject', 'gefällt mir nicht') $$, '22023', 'photo reason not in list', 'E1: Ablehnen braucht einen Grund aus der Liste');
select throws_ok($$ select pg_temp.review('p1', 'restore') $$, '40001', 'photo state conflict', 'nur Ausgeblendetes lässt sich wiederherstellen');
select is(pg_temp.review('p1', 'approve', null, pg_temp.alt(), 'a1270000-0000-4000-8000-0000000000f2'), 'published', 'E3: das Foto ist vor dem Text frei');
select is(pg_temp.review('p1', 'approve', null, pg_temp.alt(), 'a1270000-0000-4000-8000-0000000000f2'), 'published', 'dieselbe Kennung: derselbe Beleg');
select pg_temp.login('f');
select throws_ok($$ select pg_temp.review('p1', 'reject', 'blurry') $$, '40001', 'photo state conflict', 'E6: die zweite Person in der Redaktion bekommt 40001');
set local role anon;
select pg_temp.login(null);
select is(pg_temp.reads('p1'), false, 'E3: unsichtbar bis zum Text');
set local role authenticated;
select pg_temp.login('a');
select is(pg_temp.mine('p1') ->> 'state', 'approved', 'E3: A sieht „freigegeben“, nicht „veröffentlicht“');
select pg_temp.login('e');
select pg_temp.accept('f1', 'g1');
set local role anon;
select pg_temp.login(null);
select is(pg_temp.shown('f1'), jsonb_build_object('media_id', current_setting('t.p1'), 'path', 'story-photos/' || current_setting('t.p1') || '.jpg', 'width', 1600, 'height', 600,
  'alt_texts', '{"de":"Ein Brunnen","en":"A well"}'::jsonb, 'author_name', null), 'mit dem Text ist es öffentlich, ohne Namen, wenn A ihn nicht zeigen will');
select is(pg_temp.reads('p1'), true, 'und Gäste laden die Datei');
select is(pg_temp.reads('p1', op), false, 'aber nicht über ' || op) from unnest(array['storage.object.sign', 'storage.object.sign_many', 'storage.object.list', 'storage.object.list_v2', 'storage.object.copy', '']) op;
select is((select count(*)::int from storage.objects where bucket_id = 'story-photos' and set_config('storage.operation', 'storage.object.list', true) is not null), 0, 'niemand listet den Speicher auf');
set local role authenticated;
select pg_temp.login('a');
select is(pg_temp.mine('p1') - 'reserved_until', jsonb_build_object('media_id', current_setting('t.p1'), 'submission_id', current_setting('t.g1'), 'state', 'published', 'reject_reason', null, 'replaced_by_editors', false), 'A sieht „veröffentlicht“');

-- 6. Vorrang der Redaktion, Blockieren -------------------------------------------------------
reset role;
savepoint hero;
-- Ein fertiges Redaktionsbild gibt es erst mit P128, hier genügt die Zeile.
set local session_replication_role = replica;
insert into app.media_assets (id, storage_bucket, storage_path, content_sha256, byte_size, mime_type, state, frozen_at, provenance)
values ('a1270000-0000-4000-8000-0000000000aa', 'published-media', 'x.jpg', repeat('a', 64), 5, 'image/jpeg', 'ready', now(), 'editorial');
insert into app.fact_media (fact_id, media_id, role, position) values (current_setting('t.f1')::bigint, 'a1270000-0000-4000-8000-0000000000aa', 'hero', 1);
set local session_replication_role = origin;
set local role authenticated;
select is(pg_temp.shown('f1'), null, 'G8: ein Titelbild der Redaktion geht vor');
select is(pg_temp.mine('p1') ->> 'replaced_by_editors', 'true', 'und A erfährt es');
reset role;
rollback to savepoint hero;
set local role authenticated;
select pg_temp.login('d');
select lives_ok($$ select public.block_user('fact', current_setting('t.f1'), gen_random_uuid()) $$, 'D blockiert A');
select is(pg_temp.shown('f1'), null, 'G9: danach kommt kein Foto');
select is(pg_temp.reads('p1'), false, 'G9: und die Adresse gilt für D nicht mehr');
select throws_ok($$ select pg_temp.report('p1', 'spam') $$, '22023', 'published photo required', 'G9: melden geht dann auch nicht');

-- 7. Melden ------------------------------------------------------------------------------
select pg_temp.login('a');
select throws_ok($$ select pg_temp.report('p1', 'spam') $$, '22023', 'own photo cannot be reported', 'das eigene nicht');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.report('p1', 'quatsch') $$, '22023', 'report reason not in list', 'nur Gründe aus der Liste');
select lives_ok($$ select public.report_content('fact', current_setting('t.f1'), 'spam', null, gen_random_uuid()) $$, 'B meldet die Geschichte');
select is(pg_temp.report('p1', 'spam') - 'report_id', '{"duplicate":false,"hidden":false}', 'D7: und das Foto trotzdem. Spam blendet nicht aus');
select is(pg_temp.report('p1', 'depicts_me') - 'report_id', '{"duplicate":true,"hidden":true}', 'D7: „Ich bin auf dem Bild“ blendet aus, auch als zweite Meldung');
select is(pg_temp.reads('p1'), false, 'sofort, auch unter der bekannten Adresse');
select is(pg_temp.shown('f1'), null, 'und die Geschichte steht ohne Foto da');
select is((select count(*)::int from public.facts where id = current_setting('t.f1')::bigint), 1, 'aber sie steht noch da');
select pg_temp.login('e');
select is(public.list_submission_photos() #>> '{0,reports,0,reason}', 'depicts_me', 'die Redaktion sieht den schwereren Grund');
select is(pg_temp.review('p1', 'restore'), 'published', 'E4: sie stellt es wieder her');
select is(public.list_submission_photos(), '[]', 'die Meldung ist damit erledigt');
select pg_temp.login('c');
select is(pg_temp.report('p1', 'my_photo') - 'report_id', '{"duplicate":false,"hidden":false}', 'D7: danach blendet keine Meldung mehr aus');
select is(pg_temp.reads('p1'), true, 'das Foto bleibt');
select pg_temp.login('e');
select is(jsonb_array_length(public.list_submission_photos()), 1, 'sie steht nur in der Liste');
select is(pg_temp.review('p1', 'remove', 'person'), 'removed', 'E4: oder die Redaktion entfernt es');
set local role anon;
select pg_temp.login(null);
select is(pg_temp.reads('p1'), false, 'dann ist es weg');
reset role;
select is((select count(*)::int from private.audit_log where entity_type = 'submission_photo' and entity_id = current_setting('t.p1')), 3, 'jede Entscheidung steht im Protokoll');
insert into app.content_reports (reporter_id, target_type, fact_id, reason, status, resolved_at, resolution_note)
select 'a1270000-0000-4000-8000-00000000000c', 'fact', (select min(id) from app.facts), 'spam', 'dismissed', now(), 'x' from generate_series(1, 9);

-- 8. Tagesgrenzen ----------------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('b');
select pg_temp.draft('b1'), pg_temp.photo('pb', 'b1'), pg_temp.move('b1', 'submit', 1);
select pg_temp.login('e');
select pg_temp.review('pb', 'approve', null, pg_temp.alt()), pg_temp.accept('fb', 'b1');
select pg_temp.login('c');
select throws_ok($$ select pg_temp.report('pb', 'spam') $$, '54000', 'report limit reached: 10 per 24 hours', 'Meldungen zählen zusammen: neun andere und eine an Fotos sind zehn');
select pg_temp.draft('c1');
select lives_ok($$ select pg_temp.reserve('c1') from generate_series(1, 9) $$, 'D3: neun Reservierungen');
select lives_ok($$ select pg_temp.reserve('c1', 'a1270000-0000-4000-8000-0000000000f3') $$, 'D3: die zehnte');
select throws_ok($$ select pg_temp.reserve('c1') $$, '54000', 'photo limit reached: 10 per 24 hours', 'D3: die elfte nicht');
select lives_ok($$ select pg_temp.reserve('c1', 'a1270000-0000-4000-8000-0000000000f3') $$, 'D3: die zehnte noch einmal zählt nicht');
select is(jsonb_array_length(public.get_my_submission_photos()), 1, 'eine neue Reservierung ersetzt die alte');

-- 9. Umhängen -----------------------------------------------------------------------------------
select pg_temp.login('a');
select pg_temp.photo('p2', 'g2'), pg_temp.move('g2', 'submit', 1);
select pg_temp.login('e');
select pg_temp.move('g2', 'reject', 2);
select pg_temp.login('a');
select pg_temp.draft('g3', jsonb_build_object('revises_submission_id', current_setting('t.g2'))), pg_temp.draft('g4');
select throws_ok($$ select public.carry_submission_photo(pg_temp.id('g2'), pg_temp.id('g4'), gen_random_uuid()) $$, '22023', 'a revision of the same story required', 'D8: nicht zu einer anderen Geschichte');
select throws_ok($$ select public.carry_submission_photo(pg_temp.id('g2'), pg_temp.id('c1'), gen_random_uuid()) $$, '42501', 'submission not accessible', 'D8: nicht zu fremden');
select is(public.carry_submission_photo(pg_temp.id('g2'), pg_temp.id('g3'), 'a1270000-0000-4000-8000-0000000000f4') #>> '{data,media_id}', current_setting('t.p2'), 'D8: es wandert zur neuen Fassung');
select is(public.carry_submission_photo(pg_temp.id('g2'), pg_temp.id('g3'), 'a1270000-0000-4000-8000-0000000000f4') #>> '{data,media_id}', current_setting('t.p2'), 'zweimal mit derselben Kennung');
select is(pg_temp.mine('p2') ->> 'submission_id', current_setting('t.g3'), 'A sieht es dort');
select pg_temp.move('g3', 'submit', 1);
select pg_temp.login('e');
select is(pg_temp.review('p2', 'reject', 'plate'), 'rejected', 'E1: die Redaktion lehnt nur das Foto ab');
select is(pg_temp.move('g3', 'reject', 2), 'rejected', 'und gibt die Geschichte zurück');
select pg_temp.login('a');
select is(pg_temp.mine('p2') ->> 'reject_reason', 'plate', 'A liest den Grund');
select pg_temp.draft('g5', jsonb_build_object('revises_submission_id', current_setting('t.g3')));
select throws_ok($$ select public.carry_submission_photo(pg_temp.id('g3'), pg_temp.id('g5'), gen_random_uuid()) $$, '55000', 'no photo to carry', 'D8: ein abgelehntes Foto wandert nicht');

-- 10. Aufräumen -----------------------------------------------------------------------------------
select pg_temp.photo('p5', 'g5'), pg_temp.draft('g6'), pg_temp.photo('p6', 'g6');
select set_config('t.p7', pg_temp.reserve('g4') ->> 'media_id', true);
select pg_temp.upload(current_setting('t.p7') || '.jpg');
select pg_temp.move('g6', 'withdraw', 1);
reset role;
select is(pg_temp.due('story-photos'), array(select unnest(array[current_setting('t.p1'), current_setting('t.p6')]) || '.jpg' order by 1), 'D6: entfernt und zurückgezogen: Dateien weg');
select is(pg_temp.due('submission-photos'), array[current_setting('t.p1') || '.jpg'], 'im Eingang bleibt nur, was noch zu prüfen ist');
select is((select state from app.submission_photos where id = pg_temp.id('p6')), 'removed', 'das Foto der zurückgezogenen Geschichte ist entfernt');
select is((select state from app.fact_submissions where id = pg_temp.id('g6')), 'withdrawn', 'die Geschichte bleibt unberührt');
update app.submission_photos set expires_at = now() - interval '1 minute' where id = pg_temp.id('p7');
set local role authenticated;
select throws_ok($$ select public.photo_to_check(pg_temp.id('p7')) $$, '40001', 'photo reservation expired', 'nach 24 Stunden ist die Reservierung vorbei');
select throws_ok($$ select pg_temp.upload(current_setting('t.p7') || '.jpg') $$, '42501', null, 'und niemand lädt mehr hoch');
reset role;
select is(current_setting('t.p7') || '.jpg' = any(pg_temp.due('submission-photos')), false, 'eine laufende Prüfung bekommt noch eine Stunde');
update app.submission_photos set expires_at = now() - interval '61 minutes' where id = pg_temp.id('p7');
update app.submission_photos set changed_at = now() - interval '31 days' where id in (pg_temp.id('p2'), pg_temp.id('p5'));
select is(current_setting('t.p5') || '.jpg' = any(pg_temp.due('story-photos')), false, 'wer noch an der Geschichte schreibt, behält das Foto');
update app.fact_submissions set updated_at = now() - interval '31 days' where id = pg_temp.id('g5');
select is(current_setting('t.p7') || '.jpg' = any(pg_temp.due('submission-photos')), true, 'D6: die Datei einer verfallenen Reservierung geht');
select ok(pg_temp.due('story-photos') @> array[current_setting('t.p2') || '.jpg', current_setting('t.p5') || '.jpg'], 'D6: abgelehnt oder nie eingereicht: nach 30 Tagen');
select is((select state || ' ' || reject_reason from app.submission_photos where id = pg_temp.id('p2')), 'rejected plate', 'den Grund behält A');

-- 11. Konto löschen, zwei Konten mit derselben Datei ------------------------------------------------
select is((select count(distinct content_sha256)::int || ' ' || count(*) from app.submission_photos where content_sha256 is not null), '1 5', 'D10: dieselbe Datei, trotzdem lauter eigene Bilder');
insert into storage.objects (bucket_id, name, metadata) select 'story-photos', id || '.jpg', '{"size":1,"mimetype":"image/jpeg"}'
  from app.submission_photos where owner_id = 'a1270000-0000-4000-8000-00000000000a' on conflict do nothing;
select is((select count(*)::int from jsonb_array_elements_text(private.account_files('a1270000-0000-4000-8000-00000000000a') -> 'story-photos')),
  (select count(*)::int from app.submission_photos where owner_id = 'a1270000-0000-4000-8000-00000000000a'),
  'P79: der Löschweg kennt jedes Foto von A, auch wenn die Datei keinen Eigentümer hat');
select is(private.account_files('a1270000-0000-4000-8000-00000000000a') -> 'story-photos' @> to_jsonb(current_setting('t.pb') || '.jpg'), false, 'P79: aber nicht das von B');
set local role fact_runtime;
select private.erase_photo_person('a1270000-0000-4000-8000-00000000000a'), private.erase_photo_person('a1270000-0000-4000-8000-00000000000a');
reset role;
select is((select count(*)::int from app.submission_photos where owner_id = 'a1270000-0000-4000-8000-00000000000a' or submission_id in (select id from app.fact_submissions where author_id = 'a1270000-0000-4000-8000-00000000000a')), 0, 'D9: kein Foto zeigt mehr auf das Konto, auch beim zweiten Mal');
set local role fact_runtime;
select private.erase_photo_person('a1270000-0000-4000-8000-00000000000c'), private.erase_photo_person('a1270000-0000-4000-8000-00000000000e');
reset role;
select is((select count(*)::int from app.submission_photo_reports where reporter_id = 'a1270000-0000-4000-8000-00000000000c') + (select count(*)::int from app.submission_photos where reviewed_by = 'a1270000-0000-4000-8000-00000000000e'), 0,
  'D9: auch keine Meldung und keine Entscheidung');
select is((select state from app.submission_photos where id = pg_temp.id('pb')), 'published', 'D10: das Foto von B bleibt');

-- Der ganze Weg (P79, E-980): B schließt das Konto, die Function löscht die Dateien, dann Daten, Login, Abschluss.
select private.close_account('a1270000-0000-4000-8000-00000000000b');
set local role service_role;
select is(public.list_account_files('a1270000-0000-4000-8000-00000000000b'), jsonb_build_object('story-photos', jsonb_build_array(current_setting('t.pb') || '.jpg')), 'P79: die Function erfährt das Foto von B');
reset role;
-- In echt löscht die Storage-API, von Hand lässt der Speicher es nur mit diesem Schalter zu.
select set_config('storage.allow_delete_query', 'true', true);
delete from storage.objects where bucket_id = 'story-photos' and name = current_setting('t.pb') || '.jpg';
select lives_ok($$ select private.erase_closed_account('a1270000-0000-4000-8000-00000000000b') $$, 'P79: das Konto mit Foto lässt sich leeren');
select is_empty($$ select * from private.account_leftovers('a1270000-0000-4000-8000-00000000000b') $$, 'P79: nichts zeigt mehr darauf');
select results_eq($$ select state, owner_id, submission_id from app.submission_photos where id = pg_temp.id('pb') $$, $$ values ('removed', null::uuid, null::uuid) $$, 'P79: vom Foto bleibt eine Zeile ohne Person');
delete from auth.users where id = 'a1270000-0000-4000-8000-00000000000b';
select lives_ok($$ select private.finish_account_erasure('a1270000-0000-4000-8000-00000000000b') $$, 'P79: mit dem Login ist der Fall abgeschlossen');
select isnt((select login_deleted_at from private.account_closures where user_id = 'a1270000-0000-4000-8000-00000000000b'), null, 'P79: und steht als fertig im Löscheintrag');

select * from finish();
rollback;
