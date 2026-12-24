-- Redaktionsverträge für die Faktenpipeline (P93, D3, D11, Dairen 21.12.2026
-- Abschnitt 6): Hook, Englisch, Rätsel und Hinweise kommen über den
-- Entwurfs- und Freigabeweg in die Datenbank, nie über service_role.
--
-- Geprüft wird als `authenticated` mit echten Rechten, nicht als postgres.
-- Jeder Vertrag: Rolle editor/admin, erwartete Version, Grund bei der
-- Freigabe, Protokoll, dieselbe Quittung bei Wiederholung, klare Codes.
-- Die Sprachen kommen aus private.app_languages() (J75).
--
-- Stadt und Kategorie liefert der Seed. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(59);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated', 'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a9300000-0000-4000-8000-00000000000e', 'p93-e@test.local'),
               ('a9300000-0000-4000-8000-00000000000a', 'p93-a@test.local'),
               ('a9300000-0000-4000-8000-00000000000b', 'p93-b@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('a9300000-0000-4000-8000-00000000000e', 'editor', 'a9300000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'a9300000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
-- Texte eines Fakts. p_en_status null heißt: keine englische Fassung.
create function pg_temp.texts(p_de_hook jsonb, p_en_hook jsonb, p_en_status text default 'approved') returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('language_code', 'de', 'title', 'Der Turm', 'body', 'Er steht schief.', 'hook', p_de_hook, 'translation_status', 'approved'))
    || case when p_en_status is null then '[]'::jsonb
       else jsonb_build_array(jsonb_build_object('language_code', 'en', 'title', 'The tower', 'body', 'It leans.', 'hook', p_en_hook, 'translation_status', p_en_status)) end
$$;
create function pg_temp.fact_payload(p_texts jsonb, p_ref jsonb default null) returns jsonb language sql as $$
  select jsonb_build_object('payload_version', 1, 'city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist',
    'latitude', 51.5335, 'longitude', 9.9355, 'quality_score', 2, 'texts', p_texts, 'sources', '[{"position":1,"citation":"Stadtarchiv Göttingen"}]'::jsonb)
    || case when p_ref is null then '{}'::jsonb else jsonb_build_object('external_ref', p_ref) end
$$;
create function pg_temp.save_fact(p_id bigint, p_version bigint, p_payload jsonb, p_op uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.save_editor_fact_draft(p_id, p_version, p_payload, p_op)
$$;
-- Entwurf anlegen und sofort veröffentlichen; gibt die Fassung zurück.
create function pg_temp.publish_new(p_payload jsonb) returns text language plpgsql as $$
declare r jsonb;
begin
  r := public.save_editor_fact_draft(null, 0, p_payload, gen_random_uuid());
  return public.publish_fact((r #>> '{data,fact_id}')::bigint, (r ->> 'entity_version')::bigint, 'Test', gen_random_uuid()) #>> '{data,revision}';
end $$;
create function pg_temp.puzzle_payload(p_hints jsonb, p_langs text[] default array['de', 'en']) returns jsonb language sql as $$
  select jsonb_build_object('payload_version', 1, 'presentation_type', 'vor-ort', 'evaluation_type', 'text', 'difficulty', 'mittel', 'texts',
    (select jsonb_agg(jsonb_build_object('language_code', l,
       'question', case l when 'de' then 'Wie viele Glocken hängen im Turm?' else 'How many bells hang in the tower?' end,
       'choices', '[]'::jsonb, 'solution', jsonb_build_object('accepted_texts', jsonb_build_array('3')))
       || case when p_hints ? l then jsonb_build_object('hints', p_hints -> l) else '{}'::jsonb end order by o)
     from unnest(p_langs) with ordinality u(l, o)))
$$;
create function pg_temp.save_puzzle(p_id uuid, p_version bigint, p_payload jsonb, p_op uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.save_editor_puzzle_draft(p_id, current_setting('t.f1')::bigint, p_version, p_payload, p_op)
$$;
create function pg_temp.publish_new_puzzle(p_payload jsonb) returns text language plpgsql as $$
declare r jsonb;
begin
  r := public.save_editor_puzzle_draft(null, current_setting('t.f1')::bigint, 0, p_payload, gen_random_uuid());
  return public.publish_puzzle((r #>> '{data,puzzle_id}')::uuid, (r #>> '{data,puzzle_version_id}')::uuid, (r ->> 'entity_version')::bigint, 'Test', gen_random_uuid()) #>> '{data,puzzle_version_id}';
end $$;
-- Eine Einreichung von Konto A in den angegebenen Sprachen, eingereicht.
create function pg_temp.submission(p_langs text[]) returns text language plpgsql as $$
declare v_id uuid;
begin
  perform pg_temp.login('a');
  v_id := (public.save_submission(null, null, null, jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist',
    'latitude', 51.53, 'longitude', 9.93,
    'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', 'Titel ' || l, 'body', 'Text ' || l, 'place', 'Ort ' || l)) from unnest(p_langs) l),
    'sources', '[{"position":1,"citation":"Quelle"}]'::jsonb), 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  perform public.transition_submission(v_id, 'submit', null, 1, gen_random_uuid());
  perform pg_temp.login('e');
  return v_id::text;
end $$;
-- plpgsql, damit der Test gegen einen Stand ohne den Vertrag rot wird statt
-- schon beim Anlegen abzubrechen.
create function pg_temp.approve(p_name text, p_translations jsonb, p_op uuid default gen_random_uuid()) returns jsonb language plpgsql as $$
begin
  return public.approve_new_fact_submission(current_setting('t.' || p_name)::uuid, 2::bigint, 2::smallint, p_translations, 'Übersetzt und geprüft'::text, p_op);
end $$;
create function pg_temp.en(p_place text default 'Old town') returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('language_code', 'en', 'title', 'The bridge', 'body', 'It is old.', 'place', p_place))
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Rechte und eine Sprachliste ------------------------------------------------
select is_empty($$ select p.oid::regprocedure::text, r.role from pg_proc p, unnest(array['anon', 'service_role']) r(role)
    where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
      and p.proname in ('save_editor_fact_draft', 'get_editor_fact_draft', 'save_editor_puzzle_draft', 'get_editor_puzzle_draft',
                        'approve_new_fact_submission', 'publish_fact', 'publish_puzzle')
      and has_function_privilege(r.role, p.oid, 'execute') $$,
  'weder Gast noch service_role rufen einen Redaktionsvertrag auf');
select ok(coalesce((select has_function_privilege('authenticated', p.oid, 'execute') from pg_proc p
    where p.oid = to_regprocedure('public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid)')), false),
  'die Freigabe mit Übersetzungen gibt es für angemeldete Konten');
select is_empty($$ select p.oid::regprocedure::text from pg_proc p
    where p.pronamespace = 'private'::regnamespace and p.prolang = (select oid from pg_language where lanname = 'plpgsql')
      and p.proname in ('save_editor_fact_draft', 'save_editor_puzzle_draft', 'approve_new_fact_submission')
      and (p.prosrc !~ 'private\.app_languages\(\)' or p.prosrc ~ $re$in \('de', ?'en'\)$re$) $$,
  'die Verträge fragen private.app_languages() statt de und en fest im Code');
select ok(not has_table_privilege('authenticated', 'private.puzzle_hints', 'select') and not has_table_privilege('anon', 'private.puzzle_hints', 'select'),
  'Hinweistexte bleiben für Clients gesperrt');

set local role authenticated;

-- 2. Fakt mit Hook, Englisch und externer Kennung --------------------------------
select pg_temp.login('b');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts('"Hook"', '"Hook"'))) $$,
  '42501', 'editor role required', 'ohne Redaktionsrolle kein Entwurf');
select pg_temp.login('e');
select set_config('t.r1', pg_temp.save_fact(null, 0,
  pg_temp.fact_payload(pg_temp.texts('"Hier kippt ein Turm seit 1300."', '"A tower tipping since 1300."'), '{"source_system":"fact_pipeline","external_id":"GOE-0001"}'),
  'c9300000-0000-4000-8000-000000000001')::text, true);
select set_config('t.f1', current_setting('t.r1')::jsonb #>> '{data,fact_id}', true);
select is(current_setting('t.r1')::jsonb #>> '{data,state}', 'draft', 'Entwurf mit Hook, Englisch und externer Kennung');
select is(pg_temp.save_fact(null, 0,
  pg_temp.fact_payload(pg_temp.texts('"Hier kippt ein Turm seit 1300."', '"A tower tipping since 1300."'), '{"source_system":"fact_pipeline","external_id":"GOE-0001"}'),
  'c9300000-0000-4000-8000-000000000001'), current_setting('t.r1')::jsonb, 'dieselbe Operation liefert dieselbe Quittung');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts('"Anders"', '"Other"')), 'c9300000-0000-4000-8000-000000000001') $$,
  '22023', 'operation_id payload conflict', 'dieselbe Operation mit anderem Inhalt wird abgelehnt');
select is((select jsonb_object_agg(t ->> 'language_code', t ->> 'hook') from jsonb_array_elements(public.get_editor_fact_draft(current_setting('t.f1')::bigint) -> 'texts') t),
  '{"de":"Hier kippt ein Turm seit 1300.","en":"A tower tipping since 1300."}'::jsonb, 'der Entwurf liefert beide Hooks zurück');
select is(public.get_editor_fact_draft(current_setting('t.f1')::bigint) -> 'external_ids', '[{"source_system":"fact_pipeline","external_id":"GOE-0001"}]'::jsonb,
  'und die externe Kennung');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts(null, null), '{"source_system":"fact_pipeline","external_id":"GOE-0001"}')) $$,
  '23505', 'external id already linked', 'ein zweiter Lauf der Pipeline legt keinen zweiten Fakt an');
select throws_ok($$ select pg_temp.save_fact(current_setting('t.f1')::bigint, 1, pg_temp.fact_payload(pg_temp.texts(null, null), '{"source_system":"fact_pipeline","external_id":"GOE-0002"}')) $$,
  '22023', 'fact already has another external id in this source system', 'ein Fakt hat je Quelle genau eine Kennung');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts('"Gut"', '"Good"'), '{"source_system":"Fact Pipeline","external_id":"x"}')) $$,
  '22023', 'invalid external_ref', 'eine Quelle ist ein kurzer Bezeichner');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts(to_jsonb(repeat('a', 61)), null))) $$,
  '22023', 'hook must be 1 to 60 characters', 'ein Hook mit 61 Zeichen ist zu lang');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts('"   "', null))) $$,
  '22023', 'hook must be 1 to 60 characters', 'ein Hook nur aus Leerraum ist kein Hook, dafür gibt es null');
select lives_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts(to_jsonb(repeat('ü', 60)), to_jsonb(repeat('u', 60))))) $$,
  '60 Umlaute gehen durch, gezählt werden Zeichen');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts('5', null))) $$,
  '22023', 'invalid draft text field', 'ein Hook ist Text');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload('[{"language_code":"fr","title":"La tour","body":"Elle penche.","translation_status":"approved"}]')) $$,
  '22023', 'unique app-language texts and explicit translation_status required', 'Französisch ist keine Sprache der App');
select throws_ok($$ select pg_temp.save_fact(null, 0, pg_temp.fact_payload(pg_temp.texts(null, null) || pg_temp.texts(null, null, null))) $$,
  '22023', 'fact array limit exceeded', 'mehr Texte als Sprachen der App');
select throws_ok($$ select pg_temp.save_fact(current_setting('t.f1')::bigint, 5, pg_temp.fact_payload(pg_temp.texts(null, null))) $$,
  '40001', 'editorial fact draft state/version conflict', 'falsche Version');
select is(pg_temp.save_fact(current_setting('t.f1')::bigint, 1,
  pg_temp.fact_payload(pg_temp.texts('"Hier kippt ein Turm seit 1300."', '"A leaning tower since 1300."'), '{"source_system":"fact_pipeline","external_id":"GOE-0001"}')) ->> 'entity_version',
  '2', 'Übersetzung korrigiert, dieselbe Kennung stört nicht');
select is(public.publish_fact(current_setting('t.f1')::bigint, 2, 'Pipeline-Lauf 22.12.2026', gen_random_uuid()) #>> '{data,revision}', '1',
  'mit Grund veröffentlicht');
set local role anon;
select is((select hook from public.facts where id = current_setting('t.f1')::bigint), 'Hier kippt ein Turm seit 1300.', 'der deutsche Hook steht in der View');
select is((select _i18n #>> '{en,hook}' from public.facts where id = current_setting('t.f1')::bigint), 'A leaning tower since 1300.', 'der englische auch');
set local role authenticated;
select throws_ok($$ select pg_temp.publish_new(pg_temp.fact_payload(pg_temp.texts('"Nur deutsch"', null))) $$,
  '23514', 'approved translation must cover all populated German base fields', 'hat Deutsch einen Hook, braucht ihn Englisch auch');
select throws_ok($$ select pg_temp.publish_new(pg_temp.fact_payload(pg_temp.texts(null, null, null))) $$,
  '23514', 'approved complete text required in every app language', 'ohne Englisch keine Veröffentlichung (J75)');
select throws_ok($$ select pg_temp.publish_new(pg_temp.fact_payload(pg_temp.texts(null, null, 'draft'))) $$,
  '23514', 'approved complete text required in every app language', 'Englisch im Entwurf reicht nicht');
reset role;
select is((select count(*) from private.audit_log where entity_type = 'fact' and entity_id = current_setting('t.f1') and action = 'save_draft'), 2::bigint,
  'zwei Speicherungen, zwei Protokollzeilen, die Wiederholung zählt nicht');
set local role authenticated;

-- 3. Rätsel mit Hinweisen ---------------------------------------------------------
select pg_temp.login('b');
select throws_ok($$ select pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload('{}')) $$, '42501', 'editor role required', 'ohne Redaktionsrolle kein Rätsel');
select pg_temp.login('e');
select set_config('t.r2', pg_temp.save_puzzle(null, 0,
  pg_temp.puzzle_payload('{"de":["Schau nach oben.","Zähl die Fenster."],"en":["Look up.","Count the windows."]}'), 'c9300000-0000-4000-8000-000000000002')::text, true);
select set_config('t.p1', current_setting('t.r2')::jsonb #>> '{data,puzzle_id}', true), set_config('t.v1', current_setting('t.r2')::jsonb #>> '{data,puzzle_version_id}', true);
select is(current_setting('t.r2')::jsonb #>> '{data,state}', 'draft', 'Rätselentwurf mit Hinweisen in beiden Sprachen');
select is((select jsonb_object_agg(t ->> 'language_code', t -> 'hints') from jsonb_array_elements(public.get_editor_puzzle_draft(current_setting('t.p1')::uuid) -> 'texts') t),
  '{"de":["Schau nach oben.","Zähl die Fenster."],"en":["Look up.","Count the windows."]}'::jsonb, 'der Entwurf liefert die Hinweise in ihrer Reihenfolge');
select is(pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload('{"de":["Schau nach oben.","Zähl die Fenster."],"en":["Look up.","Count the windows."]}'),
  'c9300000-0000-4000-8000-000000000002'), current_setting('t.r2')::jsonb, 'dieselbe Operation liefert dieselbe Quittung');
select throws_ok($$ select pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload('{"de":"Schau nach oben."}')) $$,
  '22023', 'hints must be a list of up to 10 nonempty texts', 'Hinweise sind eine Liste');
select throws_ok($$ select pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload(jsonb_build_object('de', (select jsonb_agg('Tipp ' || i) from generate_series(1, 11) i)))) $$,
  '22023', 'hints must be a list of up to 10 nonempty texts', 'höchstens zehn Hinweise');
select throws_ok($$ select pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload('{"de":["  "]}')) $$,
  '22023', 'hints must be a list of up to 10 nonempty texts', 'ein leerer Hinweis ist keiner');
select throws_ok($$ select pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload('{}', array['de', 'fr'])) $$,
  '22023', 'unique app-language question and choices required', 'Französisch ist keine Sprache der App');
select throws_ok($$ select pg_temp.save_puzzle(null, 0, pg_temp.puzzle_payload('{}', array['de', 'en', 'de'])) $$,
  '22023', 'invalid puzzle arrays/numbers', 'mehr Fragen als Sprachen der App');
select throws_ok($$ select pg_temp.save_puzzle(current_setting('t.p1')::uuid, 7, pg_temp.puzzle_payload('{}')) $$,
  '40001', 'new puzzle draft state/version conflict', 'falsche Version');
select is(pg_temp.save_puzzle(current_setting('t.p1')::uuid, (current_setting('t.r2')::jsonb ->> 'entity_version')::bigint,
  pg_temp.puzzle_payload('{"de":["Schau nach oben."],"en":["Look up."]}')) #>> '{data,puzzle_version_id}', current_setting('t.v1'),
  'neu gespeichert ersetzt die Hinweise, die Fassung bleibt');
reset role;
select is((select count(*) from private.puzzle_hints where puzzle_version_id = current_setting('t.v1')::uuid), 2::bigint, 'je Sprache genau noch ein Hinweis');
set local role authenticated;
select throws_ok($$ select pg_temp.publish_new_puzzle(pg_temp.puzzle_payload('{"de":["Schau nach oben."]}')) $$,
  '23514', 'every hint required in every app language', 'ein Hinweis nur auf Deutsch hält die Veröffentlichung auf (J75)');
select is(public.publish_puzzle(current_setting('t.p1')::uuid, current_setting('t.v1')::uuid,
  2, 'Geprüft', gen_random_uuid()) #>> '{data,puzzle_version_id}',
  current_setting('t.v1'), 'mit Grund veröffentlicht');
select pg_temp.login('b');
select is(jsonb_array_length(public.get_puzzle_hints(current_setting('t.v1')::uuid, 'en')), 1, 'ein Spieler sieht den englischen Hinweis');
select pg_temp.login('e');
select throws_ok($$ select pg_temp.save_puzzle(current_setting('t.p1')::uuid, 3, pg_temp.puzzle_payload('{}')) $$,
  '40001', 'new puzzle draft state/version conflict', 'ein veröffentlichtes Rätsel ist kein Entwurf mehr');

-- 4. Einreichung: die Redaktion schreibt die fehlende Sprache bei der Freigabe dazu --
select set_config('t.s1', pg_temp.submission(array['de']), true);
select throws_ok($$ select public.approve_new_fact_submission(current_setting('t.s1')::uuid, 2, 2::smallint, 'Gut', gen_random_uuid()) $$,
  '23514', 'approved complete text required in every app language', 'ohne Übersetzung bleibt es bei J75');
select throws_ok($$ select pg_temp.approve('s1', pg_temp.en(null)) $$,
  '23514', 'approved translation must cover all populated German base fields', 'die Übersetzung braucht jedes Feld, das Deutsch hat');
select throws_ok($$ select pg_temp.approve('s1', '[{"language_code":"de","title":"Andere","body":"Anders","place":"Woanders"}]') $$,
  '22023', 'translation must not replace an authored language', 'den Text der Person überschreibt die Redaktion nicht');
select throws_ok($$ select pg_temp.approve('s1', '[{"language_code":"fr","title":"Le pont","body":"Il est vieux.","place":"Vieille ville"}]') $$,
  '22023', 'translation language must be a unique app language', 'Französisch ist keine Sprache der App');
select throws_ok($$ select pg_temp.approve('s1', pg_temp.en() || pg_temp.en()) $$,
  '22023', 'translation language must be a unique app language', 'jede Sprache nur einmal');
select throws_ok($$ select pg_temp.approve('s1', '[{"language_code":"en","title":"The bridge","body":"It is old.","place":"Old town","hook":"Look"}]') $$,
  '22023', 'unsupported text fields', 'nur die Felder einer Einreichung');
select throws_ok($$ select pg_temp.approve('s1', '{"language_code":"en"}') $$,
  '22023', 'translations must be a list of app-language texts', 'Übersetzungen sind eine Liste');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.approve('s1', pg_temp.en()) $$, '42501', 'editor role required', 'ohne Redaktionsrolle keine Freigabe');
select pg_temp.login('e');
select is((select state || ':' || version from app.fact_submissions where id = current_setting('t.s1')::uuid), 'submitted:2',
  'nach allen Fehlversuchen ist die Einreichung unverändert');
select set_config('t.r3', pg_temp.approve('s1', pg_temp.en(), 'c9300000-0000-4000-8000-000000000003')::text, true);
select is(current_setting('t.r3')::jsonb #>> '{data,state}', 'approved', 'mit englischer Übersetzung freigegeben');
select is(pg_temp.approve('s1', pg_temp.en(), 'c9300000-0000-4000-8000-000000000003'), current_setting('t.r3')::jsonb, 'dieselbe Operation liefert dieselbe Quittung');
set local role anon;
select is((select _i18n #>> '{en,ort}' from public.facts where id = (current_setting('t.r3')::jsonb #>> '{data,fact_id}')::bigint), 'Old town',
  'die Übersetzung ist öffentlich');
reset role;
select is((select changes -> 'translated_languages' from private.audit_log where action = 'approve' and entity_id = current_setting('t.s1')), '["en"]'::jsonb,
  'das Protokoll nennt, welche Sprache die Redaktion geschrieben hat');
set local role authenticated;
select set_config('t.s2', pg_temp.submission(array['en']), true);
select set_config('t.r4', pg_temp.approve('s2', '[{"language_code":"de","title":"Die Brücke","body":"Sie ist alt.","place":"Altstadt"}]')::text, true);
set local role anon;
select is((select titel from public.facts where id = (current_setting('t.r4')::jsonb #>> '{data,fact_id}')::bigint), 'Die Brücke',
  'eine englische Einreichung bekommt ihr Deutsch bei der Freigabe');
set local role authenticated;
select set_config('t.s3', pg_temp.submission(array['de', 'en']), true);
select isnt(public.approve_new_fact_submission(current_setting('t.s3')::uuid, 2, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,fact_id}', null,
  'der bisherige Vertrag ohne Übersetzungen bleibt');

select * from finish();
rollback;
