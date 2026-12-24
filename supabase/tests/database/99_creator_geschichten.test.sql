-- Der Serverteil des neuen Creators (P108): eigene Geschichten, Ergänzungen der
-- Redaktion bei der Freigabe, Name an der Geschichte, Überarbeiten nach einer
-- Ablehnung. Vertrag: docs/rebuild/p108-creator-server.md. Die 50 Münzen prüft
-- 99_creator_lohn. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(161);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('b1080000-0000-4000-8000-00000000000a', 'p108-a@test.local'),
               ('b1080000-0000-4000-8000-00000000000b', 'p108-b@test.local'),
               ('b1080000-0000-4000-8000-00000000000c', 'p108-c@test.local'),
               ('b1080000-0000-4000-8000-00000000000e', 'p108-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('b1080000-0000-4000-8000-00000000000e', 'editor', 'b1080000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text, p_anonymous boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_tag is null then '' else jsonb_build_object('sub',
    'b1080000-0000-4000-8000-00000000000' || p_tag, 'role', 'authenticated', 'is_anonymous', p_anonymous)::text end, true)
$$;
create function pg_temp.city(p_slug text) returns text language sql as $$ select id::text from app.cities where slug = p_slug $$;
-- Was der neue Creator mindestens schickt: Ort und Text in einer Sprache.
create function pg_temp.payload(p_extra jsonb default '{}') returns jsonb language sql as $$
  select '{"category_id":null,"latitude":51.53,"longitude":9.93,"texts":[{"language_code":"de","title":"Der Brunen","body":"Er leuft."}],"sources":[]}'::jsonb || p_extra
$$;
-- Dasselbe vollständig, in beiden Sprachen.
create function pg_temp.full(p_extra jsonb default '{}') returns jsonb language sql as $$
  select pg_temp.payload(jsonb_build_object('city_id', pg_temp.city('goettingen'), 'category_id', 'hist',
    'texts', '[{"language_code":"de","title":"Der Brunnen","body":"Er läuft."},{"language_code":"en","title":"The well","body":"It runs."}]'::jsonb,
    'sources', '[{"position":1,"citation":"Chronik"}]'::jsonb) || p_extra)
$$;
create function pg_temp.save(p_payload jsonb, p_id text default null, p_version bigint default 0) returns text language sql as $$
  select public.save_submission(p_id::uuid, null, null, p_payload, p_version, gen_random_uuid()) #>> '{data,submission_id}'
$$;
create function pg_temp.move(p_id text, p_action text, p_version bigint, p_note text default null) returns text language sql as $$
  select public.transition_submission(p_id::uuid, p_action, p_note, p_version, gen_random_uuid()) #>> '{data,state}'
$$;
-- Legt eine eingereichte Geschichte unter t.<name> ab.
create function pg_temp.submitted(p_name text, p_tag text, p_payload jsonb) returns void language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  perform set_config('t.' || p_name, pg_temp.save(p_payload), true);
  perform pg_temp.move(current_setting('t.' || p_name), 'submit', 1);
end $$;
create function pg_temp.approve(p_name text, p_corrections jsonb, p_translations jsonb default null, p_op uuid default gen_random_uuid(), p_version bigint default 2) returns jsonb language sql as $$
  select public.approve_new_fact_submission(current_setting('t.' || p_name)::uuid, p_version, 2::smallint, p_translations, p_corrections, 'Geprüft', p_op)
$$;
-- Freigeben und die Faktkennung unter t.f.<name> ablegen.
create function pg_temp.published(p_name text, p_tag text, p_payload jsonb) returns void language plpgsql as $$
begin
  perform pg_temp.submitted(p_name, p_tag, p_payload);
  perform pg_temp.login('e');
  perform set_config('t.f.' || p_name, pg_temp.approve(p_name, null) #>> '{data,fact_id}', true);
end $$;
create function pg_temp.fid(p_name text) returns bigint language sql as $$ select current_setting('t.f.' || p_name)::bigint $$;
create function pg_temp.mine(p_name text) returns boolean language sql as $$ select is_mine from public.facts where id = pg_temp.fid(p_name) $$;
create function pg_temp.author(p_name text) returns text language sql as $$
  select coalesce(author_name, '-') from public.facts where id = pg_temp.fid(p_name)
$$;
create function pg_temp.show(p_name text, p_visible boolean, p_op uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.set_story_author_name(pg_temp.fid(p_name), p_visible, p_op)
$$;
-- Vollständige Ergänzung für eine knappe Einreichung.
create function pg_temp.fix(p_extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('city_id', pg_temp.city('goettingen'), 'category_id', 'hist',
    'sources', '[{"position":1,"citation":"Stadtarchiv","url":"https://example.org/a"}]'::jsonb) || p_extra
$$;
create function pg_temp.en() returns jsonb language sql as $$ select '[{"language_code":"en","title":"The well","body":"It runs."}]'::jsonb $$;
grant execute on all functions in schema pg_temp to anon, authenticated;

select pg_temp.login('a'), public.set_username('p108_anna', 1, gen_random_uuid());
select pg_temp.login('b'), public.set_username('p108_bert', 1, gen_random_uuid());
select set_config('t.handle', public_handle::text, true) from app.profiles where username = 'p108_anna';

-- 1. Eigene Geschichten ------------------------------------------------------------
set local role authenticated;
select pg_temp.published('ohne', 'a', pg_temp.full()), pg_temp.published('mit', 'a', pg_temp.full('{"show_author_name":true}')),
       pg_temp.published('bert', 'b', pg_temp.full('{"show_author_name":false}'));
select pg_temp.login('a');
select results_eq($$ select id from public.facts where is_mine order by id $$, $$ select unnest(array[pg_temp.fid('ohne'), pg_temp.fid('mit')]) order by 1 $$,
  'A erkennt genau die eigenen zwei');
select is((select count(*) from public.facts where is_mine is null), 0::bigint, 'is_mine ist nie leer');
select pg_temp.login('b');
select results_eq($$ select id from public.facts where is_mine $$, $$ select pg_temp.fid('bert') $$, 'B nur die eigene');
select pg_temp.login('e');
select is((select count(*) from public.facts where is_mine), 0::bigint, 'wer freigegeben hat, ist nicht Verfasser');
select pg_temp.login('a', true);
select is((select count(*) from public.facts where is_mine), 0::bigint, 'ein Gastkonto bekommt immer false, auch mit der Kennung von A');
reset role;
set local role anon;
select pg_temp.login(null);
select is((select count(*) from public.facts where is_mine), 0::bigint, 'ohne Anmeldung auch');
select ok((select count(*) from public.facts) > 3, 'und die Karte bleibt lesbar');
select throws_ok($$ select author_id from app.facts $$, '42501', null, 'die Kennung der Verfasserin liest anon nicht');
select throws_ok($$ select * from private.story_author_credits $$, '42501', null, 'die Zustimmungen auch nicht');
reset role;
set local role authenticated;
select throws_ok($$ select author_id from app.facts $$, '42501', null, 'ein Konto auch nicht');
select throws_ok($$ select * from private.story_author_credits $$, '42501', null, 'und auch keine Zustimmungen');
reset role;
select is_empty($$ select 1 from public.facts f where to_jsonb(f)::text ~ 'b1080000-0000-4000-8000' $$, 'keine Zeile enthält eine Kontokennung');
-- Ein redaktioneller Fakt gehört niemandem, auch nicht der, die ihn angelegt hat.
insert into app.facts (city_id, category_id, origin, author_id, default_language, location, quality_score)
select city_id, category_id, 'editorial', 'b1080000-0000-4000-8000-00000000000a', 'de', location, 2 from app.facts where id = pg_temp.fid('ohne');
select set_config('t.f.redaktion', max(id)::text, true) from app.facts where origin = 'editorial' and author_id = 'b1080000-0000-4000-8000-00000000000a';
insert into app.fact_texts (fact_id, language_code, title, body, translation_status) select pg_temp.fid('redaktion'), l, 'R', 'R', 'approved' from unnest(array['de', 'en']) l;
insert into app.fact_sources (fact_id, position, citation) values (pg_temp.fid('redaktion'), 1, 'Quelle');
insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (pg_temp.fid('redaktion'), 1, 'b1080000-0000-4000-8000-00000000000e', '{}');
update app.facts set status = 'published', published_revision = 1, published_at = now() where id = pg_temp.fid('redaktion');
select pg_temp.login('a');
select is(pg_temp.mine('redaktion'), false, 'ein veröffentlichter redaktioneller Fakt zählt nicht als eigene Geschichte');

-- 2. Ergänzen bei der Freigabe -------------------------------------------------------
set local role authenticated;
select pg_temp.submitted('knapp', 'a', pg_temp.payload());
reset role;
select set_config('t.vorher', (select draft_payload::text from app.fact_submissions where id = current_setting('t.knapp')::uuid), true),
       set_config('t.facts', (select count(*)::text from app.facts), true);
set local role authenticated;
select pg_temp.login('e');
-- Jede Pflichtangabe fehlt einzeln, und die Redaktion erfährt, welche.
select throws_ok($$ select pg_temp.approve('knapp', null, pg_temp.en()) $$, '22023', 'invalid typed submission fields', 'ohne Ergänzung keine Freigabe');
select throws_ok(format('select pg_temp.approve(%L, pg_temp.fix() - %L, pg_temp.en())', 'knapp', k), '22023', 'invalid typed submission fields', 'es fehlt noch: ' || k)
  from unnest(array['city_id', 'category_id', 'sources']) k;
create function pg_temp.missing(p_corrections jsonb) returns text language plpgsql as $$
declare d text;
begin perform pg_temp.approve('knapp', p_corrections, pg_temp.en()); return 'keine';
exception when invalid_parameter_value then get stacked diagnostics d = pg_exception_detail; return d; end $$;
select is(pg_temp.missing(null), 'missing: category_id,city_id,sources', 'das Detail nennt alle drei');
select is(pg_temp.missing(pg_temp.fix() - 'city_id'), 'missing: city_id', 'oder die eine');
select throws_ok(format('select pg_temp.approve(%L, pg_temp.fix(%L), pg_temp.en())', 'knapp', x), c, m, 'abgelehnt: ' || x) from (values
  ('{"latitude":1}', '22023', 'unsupported correction fields'),
  ('{"show_author_name":true}', '22023', 'unsupported correction fields'),
  ('{"author_id":"x"}', '22023', 'unsupported correction fields'),
  ('{"city_id":7}', '22023', 'invalid typed submission fields'),
  ('{"city_id":"keine"}', '22023', 'invalid submission identifier or coordinates'),
  ('{"city_id":"b1080000-0000-4000-8000-0000000000ff"}', '23503', null),
  ('{"category_id":["hist"]}', '22023', 'invalid typed submission fields'),
  ('{"category_id":"gibtsnicht"}', '23503', null),
  ('{"sources":[]}', '22023', 'invalid typed submission fields'),
  ('{"sources":"Buch"}', '22023', 'invalid typed submission fields'),
  ('{"sources":[{"position":1,"citation":"x","autor":"y"}]}', '22023', 'unsupported source fields'),
  ('{"sources":[{"position":1,"citation":" "}]}', '23514', null),
  ('{"sources":[{"position":1,"citation":"x","url":"ftp://x"}]}', '23514', null),
  ('{"texts":{"language_code":"de"}}', '22023', 'invalid typed correction texts'),
  ('{"texts":[{"language_code":"de"}]}', '22023', 'invalid typed correction texts'),
  ('{"texts":[{"title":"x"}]}', '22023', 'invalid typed correction texts'),
  ('{"texts":[{"language_code":"de","title":null}]}', '22023', 'invalid typed correction texts'),
  ('{"texts":[{"language_code":"de","title":3}]}', '22023', 'invalid typed correction texts'),
  ('{"texts":[{"language_code":"de","title":" "}]}', '23514', 'approved complete text required in every app language'),
  ('{"texts":[{"language_code":"de","titel":"x"}]}', '22023', 'unsupported text fields'),
  ('{"texts":[{"language_code":"de","title":"x"},{"language_code":"de","body":"y"}]}', '22023', 'correction language must be unique'),
  ('{"texts":[{"language_code":"en","title":"x"}]}', '22023', 'correction must address an authored language')) v(x, c, m);
select throws_ok($$ select pg_temp.approve('knapp', '[]', pg_temp.en()) $$, '22023', 'bounded corrections object required', 'eine Liste ist keine Ergänzung');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(jsonb_build_object('texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'body', repeat('x', 16385))))), pg_temp.en()) $$,
  '22023', 'invalid typed correction texts', 'ein Feld hat höchstens 16384 Bytes');
select throws_ok($$ select pg_temp.approve('knapp', jsonb_build_object('sources', repeat('x', 66000)), pg_temp.en()) $$,
  '22023', 'bounded corrections object required', 'alles zusammen höchstens 65536');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), null) $$, '23514', 'approved complete text required in every app language', 'die zweite Sprache bleibt Pflicht');
select pg_temp.login('a');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), pg_temp.en()) $$, '42501', 'editor role required', 'die Verfasserin gibt sich nicht selbst frei');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), pg_temp.en()) $$, '42501', 'editor role required', 'ein fremdes Konto auch nicht');
reset role;
set local role anon;
select pg_temp.login(null);
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), pg_temp.en()) $$, '42501', null, 'ein Gast auch nicht');
reset role;
select is((select count(*)::text from app.facts), current_setting('t.facts'), 'bis hier ist kein Fakt entstanden');

set local role authenticated;
select pg_temp.login('e');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), pg_temp.en(), p_version => 1) $$, '40001', 'submission state/version conflict', 'mit veralteter Version nicht');
select set_config('t.r', pg_temp.approve('knapp', pg_temp.fix('{"texts":[{"language_code":"de","title":"Der Brunnen","body":"Er läuft."}]}'), pg_temp.en(), 'c1080000-0000-4000-8000-000000000001')::text, true);
select set_config('t.f.knapp', current_setting('t.r')::jsonb #>> '{data,fact_id}', true);
select is(current_setting('t.r')::jsonb #>> '{data,state}', 'approved', 'mit Stadt, Kategorie, Quelle und Wortlaut geht sie durch');
select is(pg_temp.approve('knapp', pg_temp.fix('{"texts":[{"language_code":"de","title":"Der Brunnen","body":"Er läuft."}]}'), pg_temp.en(), 'c1080000-0000-4000-8000-000000000001'),
  current_setting('t.r')::jsonb, 'dieselbe Operation liefert dieselbe Quittung');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), pg_temp.en(), 'c1080000-0000-4000-8000-000000000001') $$, '22023', 'operation_id payload conflict', 'mit anderen Ergänzungen nicht');
select throws_ok($$ select pg_temp.approve('knapp', pg_temp.fix(), pg_temp.en(), p_version => 3) $$, '40001', 'submission state/version conflict', 'ein zweites Mal gibt sie niemand frei');
select results_eq($$ select titel, text, city_slug, category_id, _i18n #>> '{en,titel}' from public.facts where id = pg_temp.fid('knapp') $$,
  $$ values ('Der Brunnen', 'Er läuft.', 'goettingen', 'hist', 'The well') $$, 'auf der Karte steht die geprüfte Fassung');
reset role;
select is((select draft_payload::text from app.fact_submissions where id = current_setting('t.knapp')::uuid), current_setting('t.vorher'), 'die Einreichung ist Zeichen für Zeichen die alte');
select is((select changes -> 'corrections' from private.audit_log where action = 'approve' and entity_id = current_setting('t.knapp')),
  jsonb_build_object('city_id', jsonb_build_object('from', null, 'to', pg_temp.city('goettingen')), 'category_id', '{"from":null,"to":"hist"}'::jsonb,
    'sources', '{"from":0,"to":1}'::jsonb, 'texts', '{"de":["body","title"]}'::jsonb), 'das Protokoll nennt jede Änderung mit vorher und nachher');
select is((select snapshot #>> '{texts,0,title}' from private.fact_revisions where fact_id = pg_temp.fid('knapp')), 'Der Brunnen', 'der neue Wortlaut steht in der Fassung');
select is((select actor_id::text || ' ' || reason from private.audit_log where action = 'approve' and entity_id = current_setting('t.knapp')),
  'b1080000-0000-4000-8000-00000000000e Geprüft', 'mit der Person aus der Redaktion und dem Grund');
select is((select count(*) from app.fact_sources where fact_id = pg_temp.fid('knapp') and citation = 'Stadtarchiv'), 1::bigint, 'die Quelle der Redaktion hängt am Fakt');
set local role authenticated;
select pg_temp.login('a');
select is(public.get_my_submission(current_setting('t.knapp')::uuid) #>> '{draft_payload,texts,0,title}', 'Der Brunen', 'die Verfasserin liest weiter ihren eigenen Text');
select is(public.get_my_submission(current_setting('t.knapp')::uuid) ->> 'fact_id', current_setting('t.f.knapp'), 'und erfährt, welcher Fakt daraus wurde');
-- Teilweise ergänzen: nur ein Feld eines Textes, der Rest bleibt von der Person.
select pg_temp.submitted('teil', 'a', pg_temp.full('{"zone_id":null}'));
select pg_temp.login('e');
select set_config('t.f.teil', pg_temp.approve('teil', '{"texts":[{"language_code":"de","title":"Der alte Brunnen"}]}') #>> '{data,fact_id}', true);
select results_eq($$ select titel, text, _i18n #>> '{en,titel}' from public.facts where id = pg_temp.fid('teil') $$,
  $$ values ('Der alte Brunnen', 'Er läuft.', 'The well') $$, 'ein einzelnes Feld lässt den Rest stehen');
reset role;
select is((select changes -> 'corrections' from private.audit_log where action = 'approve' and entity_id = current_setting('t.teil')), '{"texts":{"de":["title"]}}'::jsonb, 'und das Protokoll nennt nur dieses');
select is((select changes ? 'corrections' from private.audit_log where action = 'approve' and entity_id = current_setting('t.ohne')), false, 'ohne Ergänzung steht dort nichts');
-- Eine Zone der alten Stadt überlebt die neue Stadt nicht.
insert into app.city_zones (city_id, code) select id, 9108 from app.cities where slug = 'goettingen';
insert into app.cities (id, slug, country_code, timezone, status) values ('b1080000-0000-4000-8000-0000000000c1', 'p108-stadt', 'DE', 'Europe/Berlin', 'live');
insert into app.city_texts (city_id, language_code, name) select 'b1080000-0000-4000-8000-0000000000c1', l, 'P108' from unnest(array['de', 'en']) l;
select pg_temp.submitted('zone', 'a', pg_temp.full(jsonb_build_object('zone_id', (select id from app.city_zones where code = 9108))));
select pg_temp.login('e');
select set_config('t.f.zone', pg_temp.approve('zone', '{"city_id":"b1080000-0000-4000-8000-0000000000c1"}') #>> '{data,fact_id}', true);
select results_eq($$ select city_slug, zone from public.facts where id = pg_temp.fid('zone') $$, $$ values ('p108-stadt', null::integer) $$, 'andere Stadt, also keine alte Zone');

-- Die beiden bisherigen Formen gelten weiter.
set local role authenticated;
select pg_temp.submitted('alt5', 'a', pg_temp.full()), pg_temp.submitted('alt6', 'a', pg_temp.full(jsonb_build_object('texts', pg_temp.payload() -> 'texts')));
select pg_temp.login('e');
select is(public.approve_new_fact_submission(p_id => current_setting('t.alt5')::uuid, p_expected_version => 2, p_quality_score => 2::smallint, p_reason => 'Gut', p_operation => gen_random_uuid()) #>> '{data,state}',
  'approved', 'die Form ohne Übersetzung');
select set_config('t.r6', public.approve_new_fact_submission(p_id => current_setting('t.alt6')::uuid, p_expected_version => 2, p_quality_score => 2::smallint, p_translations => pg_temp.en(), p_reason => 'Gut', p_operation => 'c1080000-0000-4000-8000-000000000006')::text, true);
select is(current_setting('t.r6')::jsonb #>> '{data,state}', 'approved', 'und die mit Übersetzung');
reset role;
select is((select payload_hash from private.command_receipts where operation_id = 'c1080000-0000-4000-8000-000000000006'),
  encode(sha256(convert_to(jsonb_build_object('id', current_setting('t.alt6')::uuid, 'expected_version', 2, 'quality_score', 2, 'reason', 'Gut', 'translations', pg_temp.en())::text, 'UTF8')), 'hex'),
  'ihre Quittung hat dieselbe Prüfsumme wie vor P108');

-- 3. Name an der Geschichte -------------------------------------------------------------
set local role authenticated;
select throws_ok(format('select pg_temp.save(pg_temp.payload(%L))', p), '22023', 'show_author_name must be a boolean', 'kein Schalter: ' || p)
  from unnest(array['{"show_author_name":"true"}', '{"show_author_name":1}', '{"show_author_name":{}}']) p;
select pg_temp.login('a');
select isnt(pg_temp.save(pg_temp.payload('{"show_author_name":null}')), null, 'null ist wie weggelassen');
select is(pg_temp.author('ohne'), '-', 'ohne Zustimmung kein Name, auch nicht für einen selbst');
select is(pg_temp.author('mit'), 'p108_anna', 'mit Zustimmung der Benutzername');
select is(pg_temp.author('bert'), '-', 'ausdrücklich nein heißt nein');
select is(public.get_my_submission(current_setting('t.mit')::uuid) -> 'show_author_name', 'true'::jsonb, 'A liest die eigene Wahl');
select is(public.get_my_submission(current_setting('t.ohne')::uuid) -> 'show_author_name', 'false'::jsonb, 'auch das Nein');
reset role;
set local role anon;
select pg_temp.login(null);
select is(pg_temp.author('mit'), 'p108_anna', 'Gäste sehen den Namen');
select is((select count(*) from public.facts where author_name is not null), 1::bigint, 'und sonst keinen einzigen');
select throws_ok($$ select pg_temp.show('mit', false) $$, '42501', null, 'ein Gast ändert nichts');
reset role;

set local role authenticated;
select pg_temp.login('b');
select throws_ok($$ select pg_temp.show('mit', false) $$, '42501', 'story not accessible', 'B nimmt A den Namen nicht weg');
select throws_ok($$ select pg_temp.show('ohne', true) $$, '42501', 'story not accessible', 'und setzt ihn auch nicht');
select throws_ok($$ select public.set_story_author_name(999999999, true, gen_random_uuid()) $$, '42501', 'story not accessible', 'eine unbekannte Geschichte antwortet genauso');
select pg_temp.login('e');
select throws_ok($$ select pg_temp.show('ohne', true) $$, '42501', 'story not accessible', 'auch die Redaktion entscheidet das nicht');
select pg_temp.login('a', true);
select throws_ok($$ select pg_temp.show('mit', false) $$, '42501', 'registered account required', 'ein Gastkonto auch nicht');
select pg_temp.login('a');
select throws_ok($$ select pg_temp.show('mit', null) $$, '22023', 'fact id and visible boolean required', 'ja oder nein');
select is(pg_temp.show('mit', false, 'c1080000-0000-4000-8000-000000000003') -> 'data', jsonb_build_object('fact_id', pg_temp.fid('mit'), 'show_author_name', false, 'author_name', null), 'A nimmt ihn weg');
select is(pg_temp.author('mit'), '-', 'und er ist weg');
select lives_ok($$ select pg_temp.show('mit', false) $$, 'noch einmal wegnehmen schadet nicht');
select is(pg_temp.show('mit', true) #>> '{data,author_name}', 'p108_anna', 'A setzt ihn wieder');
select is(pg_temp.show('mit', false, 'c1080000-0000-4000-8000-000000000003') #>> '{data,show_author_name}', 'false', 'die alte Operation antwortet aus der Quittung');
select is(pg_temp.author('mit'), 'p108_anna', 'und ändert nichts mehr');
select throws_ok($$ select pg_temp.show('mit', true, 'c1080000-0000-4000-8000-000000000003') $$, '22023', 'operation_id payload conflict', 'dieselbe Operation mit anderer Wahl nicht');
select is(public.get_my_submission(current_setting('t.mit')::uuid) -> 'show_author_name', 'true'::jsonb, 'die eigene Einreichung nennt die heutige Wahl');
-- Ohne Benutzernamen steht nichts da, bis es einen gibt.
select pg_temp.published('namenlos', 'c', pg_temp.full('{"show_author_name":true}'));
select is(pg_temp.author('namenlos'), '-', 'ohne Benutzername kein Name');
select pg_temp.login('c');
select lives_ok($$ select public.set_username('p108_cora', 1, gen_random_uuid()) $$, 'C wählt einen Namen');
select is(pg_temp.author('namenlos'), 'p108_cora', 'dann steht der heutige da');

-- Blocks. Ein Spieler-Block nimmt den Namen, die Geschichte bleibt; ein Block an
-- der Geschichte nimmt beides.
select pg_temp.login('b');
select set_config('t.block', public.block_user('player', current_setting('t.handle'), gen_random_uuid()) #>> '{data,block_id}', true);
select is(pg_temp.author('mit'), '-', 'B hat A blockiert und liest den Namen nicht mehr');
select pg_temp.login('c');
select is(pg_temp.author('mit'), 'p108_anna', 'C schon');
select set_config('t.block2', public.block_user('fact', current_setting('t.f.mit'), gen_random_uuid()) #>> '{data,block_id}', true);
select is(pg_temp.author('mit'), null, 'nach einem Block an der Geschichte fehlt die ganze Zeile');
select ok(public.get_my_blocks()::text !~ 'p108_anna', 'die Liste der Blocks nennt den Namen nicht');
select public.unblock_user(current_setting('t.block2')::uuid, gen_random_uuid());
select is(pg_temp.author('mit'), 'p108_anna', 'nach dem Aufheben ist beides zurück');
reset role;

-- Der Name wird später verboten.
insert into private.username_blocked_terms (term) values ('p108anna');
select is(pg_temp.author('mit'), '-', 'ein nachträglich verbotener Name verschwindet überall');
delete from private.username_blocked_terms where term = 'p108anna';

-- Archiviert: dieselbe Form, dieselben Regeln, auch dann noch abwählbar.
set local role authenticated;
select pg_temp.login('b');
select public.unblock_user(current_setting('t.block')::uuid, gen_random_uuid());
select public.collect_fact(f.id, f.lat, f.lng, 5, clock_timestamp(), gen_random_uuid()) from public.facts f where f.id = pg_temp.fid('mit');
select pg_temp.login('a');
select public.collect_fact(f.id, f.lat, f.lng, 5, clock_timestamp(), gen_random_uuid()) from public.facts f where f.id = pg_temp.fid('mit');
select pg_temp.login('e');
select public.archive_fact(f.id, f.version, 'Test', gen_random_uuid()) from public.facts f where f.id = pg_temp.fid('mit');
create function pg_temp.archived() returns text language sql as $$
  select (r ->> 'is_mine') || ' ' || coalesce(r ->> 'author_name', '-') from jsonb_array_elements(public.get_my_archived_facts()) r where r ->> 'id' = current_setting('t.f.mit')
$$;
select pg_temp.login('b');
select is(pg_temp.archived(), 'false p108_anna', 'im Reisebuch von B steht der Name, und die Geschichte ist nicht seine');
select pg_temp.login('a');
select is(pg_temp.archived(), 'true p108_anna', 'im eigenen gilt sie als eigene');
select lives_ok($$ select pg_temp.show('mit', false) $$, 'auch an einer archivierten Geschichte lässt sich der Name wegnehmen');
select pg_temp.login('b');
select is(pg_temp.archived(), 'false -', 'dann ist er auch dort weg');
reset role;

-- Konto gelöscht. Den Löschweg gibt es noch nicht (P79); nachgestellt sind die zwei
-- Zustände, die er hinterlassen kann: der Fakt ohne Verfasserin oder das Profil
-- ohne Namen.
set constraints all immediate;
alter table app.facts disable trigger fact_guard;
alter table app.profiles disable trigger user;
select is(pg_temp.author('namenlos'), 'p108_cora', 'vorher steht der Name da');
update app.profiles set username = null, username_set_at = null where id = 'b1080000-0000-4000-8000-00000000000c';
select is(pg_temp.author('namenlos'), '-', 'Profil geleert: kein Name');
update app.profiles set username = 'p108_cora', username_set_at = now() where id = 'b1080000-0000-4000-8000-00000000000c';
select is(pg_temp.author('namenlos'), 'p108_cora', 'Gegenprobe');
update app.facts set author_id = null where id = pg_temp.fid('namenlos');
select is(pg_temp.author('namenlos'), '-', 'Verfasserin entfernt: kein Name');
select pg_temp.login('c');
select is(pg_temp.mine('namenlos'), false, 'und niemandes Geschichte mehr');
alter table app.facts enable trigger fact_guard;
alter table app.profiles enable trigger user;
select is_empty($$ select 1 from private.fact_revisions where snapshot::text ~ 'p108_(anna|bert|cora)' union all select 1 from private.audit_log where changes::text ~ 'p108_(anna|bert|cora)' $$,
  'nirgends bleibt eine Kopie des Namens');

-- 4. Überarbeiten nach einer Ablehnung ---------------------------------------------------
set local role authenticated;
select pg_temp.submitted('nein', 'a', pg_temp.payload());
select pg_temp.login('e');
select throws_ok($$ select pg_temp.move(current_setting('t.nein'), 'reject', 2, ' ') $$, '22023', 'review reason required', 'eine Ablehnung braucht einen Grund');
select is(pg_temp.move(current_setting('t.nein'), 'reject', 2, 'Welcher Brunnen ist das?'), 'rejected', 'mit Grund geht sie');
select pg_temp.login('a');
select is(public.get_my_submission(current_setting('t.nein')::uuid) ->> 'review_note', 'Welcher Brunnen ist das?', 'A liest den Grund');
select throws_ok($$ select pg_temp.save(pg_temp.payload(), current_setting('t.nein'), 3) $$, '40001', 'submission state/version conflict', 'dieselbe Einreichung lässt sich nicht mehr ändern');
select throws_ok($$ select pg_temp.move(current_setting('t.nein'), 'submit', 3) $$, '42501', 'submission transition not permitted', 'und nicht noch einmal einreichen');
create function pg_temp.revise(p_id text) returns jsonb language sql as $$ select pg_temp.full(jsonb_build_object('revises_submission_id', p_id)) $$;
select set_config('t.neu', pg_temp.save(pg_temp.revise(current_setting('t.nein'))), true);
select isnt(current_setting('t.neu'), current_setting('t.nein'), 'die Überarbeitung ist eine neue Einreichung');
select is(public.get_my_submission(current_setting('t.neu')::uuid) #>> '{draft_payload,revises_submission_id}', current_setting('t.nein'), 'mit Verweis auf die alte');
select is(public.get_my_submission(current_setting('t.nein')::uuid) ->> 'state', 'rejected', 'die alte bleibt abgelehnt');
select throws_ok(format('select pg_temp.save(pg_temp.payload(%L))', p), '22023', 'revises_submission_id must be a submission id', 'kein Verweis: ' || p)
  from unnest(array['{"revises_submission_id":7}', '{"revises_submission_id":"alt"}', '{"revises_submission_id":[]}']) p;
select throws_ok($$ select pg_temp.save(pg_temp.revise(gen_random_uuid()::text)) $$, '42501', 'submission not accessible', 'eine unbekannte nicht');
select throws_ok($$ select pg_temp.save(pg_temp.revise(current_setting('t.neu'))) $$, '40001', 'only a rejected submission can be revised', 'ein Entwurf nicht');
select throws_ok($$ select pg_temp.save(pg_temp.revise(current_setting('t.ohne'))) $$, '40001', 'only a rejected submission can be revised', 'eine freigegebene nicht');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.save(pg_temp.revise(current_setting('t.nein'))) $$, '42501', 'submission not accessible', 'B hängt sich nicht an eine Ablehnung von A');
select pg_temp.login('a');
select is(pg_temp.move(current_setting('t.neu'), 'submit', 1), 'submitted', 'A reicht sie ein');
select pg_temp.login('e');
select is(pg_temp.approve('neu', null) #>> '{data,state}', 'approved', 'und die Redaktion gibt sie frei');
reset role;
-- Ein Entwurf, der am Befehl vorbei oder vor P108 entstand, wird beim Einreichen geprüft.
insert into app.fact_submissions (id, author_id, payload_version, draft_payload, state) values
  ('c1080000-0000-4000-8000-0000000000d1', 'b1080000-0000-4000-8000-00000000000a', 1, '{"show_author_name":"ja"}', 'draft'),
  ('c1080000-0000-4000-8000-0000000000d2', 'b1080000-0000-4000-8000-00000000000a', 1, pg_temp.full('{"show_author_name":"ja"}'), 'submitted'),
  ('c1080000-0000-4000-8000-0000000000d3', 'b1080000-0000-4000-8000-00000000000a', 1, pg_temp.full('{"unbekannt":1}'), 'submitted');
select set_config('t.d2', 'c1080000-0000-4000-8000-0000000000d2', true), set_config('t.d3', 'c1080000-0000-4000-8000-0000000000d3', true);
set local role authenticated;
select pg_temp.login('a');
select throws_ok($$ select pg_temp.move('c1080000-0000-4000-8000-0000000000d1', 'submit', 1) $$, '22023', 'show_author_name must be a boolean', 'beim Einreichen geprüft');
select pg_temp.login('e');
select throws_ok($$ select pg_temp.approve('d2', null, p_version => 1) $$, '22023', 'invalid typed submission fields', 'und bei der Freigabe');
select throws_ok($$ select pg_temp.approve('d3', null, p_version => 1) $$, '22023', 'unsupported submission payload fields', 'unbekannte Felder bleiben gesperrt');

-- 5. Die Liste der eigenen Einreichungen -------------------------------------------------------
-- Alles aus dem Entwurf gelesen. Was dort nicht passt, wird null und reißt die Liste nicht mit.
reset role;
insert into app.fact_submissions (id, author_id, payload_version, draft_payload, state)
select ('c1080000-0000-4000-8000-0000000001' || lpad(n::text, 2, '0'))::uuid, 'b1080000-0000-4000-8000-00000000000c', 1, p::jsonb, 'submitted' from (values
  (1, '{"category_id":"hist","latitude":48.137,"longitude":11.575,"texts":[{"language_code":"en","title":"  The well ","body":"x"},{"language_code":"de","title":"Der Brunnen"}]}'),
  (2, '{}'),
  (3, '{"category_id":null,"latitude":null,"longitude":null,"texts":null}'),
  (4, '{"category_id":7,"latitude":"48.1","longitude":[11],"texts":"kein Text"}'),
  (5, '{"category_id":{"a":1},"latitude":true,"longitude":{},"texts":{"title":"x"}}'),
  (6, '{"category_id":"Hist Orie","latitude":91,"longitude":-180.5,"texts":[7,null,"x",[],{"title":3},{"title":"  "}]}'),
  (7, '{"category_id":"","latitude":1e400,"longitude":-1e400,"texts":[{"title":null},{"title":"Zweiter"}]}'),
  (8, '{"category_id":"hist","latitude":-90,"longitude":180,"texts":[]}')) v(n, p);
create function pg_temp.item(p_id text) returns jsonb language sql as $$
  select i from jsonb_array_elements(public.list_my_submissions(null, null, 50) -> 'items') i where i ->> 'id' = p_id
$$;
create function pg_temp.brief(n integer) returns text language sql as $$
  select concat_ws(' | ', coalesce(i ->> 'title', '-'), coalesce(i ->> 'category_id', '-'), coalesce(i ->> 'latitude', '-'), coalesce(i ->> 'longitude', '-'))
    from pg_temp.item('c1080000-0000-4000-8000-0000000001' || lpad(n::text, 2, '0')) i
$$;
grant execute on function pg_temp.item(text), pg_temp.brief(integer) to anon, authenticated;
set local role authenticated;
select pg_temp.login('c');
select is(pg_temp.brief(n), e, 'Liste: ' || w) from (values
  (1, 'The well | hist | 48.137 | 11.575', 'Titel in der zuerst geschriebenen Sprache, Kategorie und Ort'),
  (2, '- | - | - | -', 'leerer Entwurf'), (3, '- | - | - | -', 'alles null'), (4, '- | - | - | -', 'falsche Typen'),
  (5, '- | - | - | -', 'Objekte und Wahrheitswerte'), (6, '- | - | - | -', 'keine Kategorie, Ort außerhalb der Welt, Texte aus Resten'),
  (7, 'Zweiter | - | - | -', 'Zahlen jenseits von double, erst der zweite Text hat einen Titel'), (8, '- | hist | -90 | 180', 'genau der Rand')) v(n, e, w);
select is(jsonb_typeof(pg_temp.item('c1080000-0000-4000-8000-000000000101') -> 'latitude'), 'number', 'der Ort kommt als Zahl');
select is((select array_agg(k order by k) from jsonb_object_keys(pg_temp.item('c1080000-0000-4000-8000-000000000102')) k),
  array['category_id', 'created_at', 'id', 'latitude', 'longitude', 'review_note', 'reviewed_at', 'revised_by', 'state', 'taken_down', 'target_fact_id', 'title', 'updated_at', 'version'],
  'alle Schlüssel sind immer da, die sieben alten, die fünf aus P108, revised_by aus P110 und taken_down aus P121');
select is((select count(*) from jsonb_array_elements(public.list_my_submissions(null, null, 50) -> 'items')), 9::bigint, 'keine Zeile fehlt');
-- Seitenweise wie bisher: jede genau einmal.
create function pg_temp.pages() returns text[] language plpgsql as $$
declare page jsonb := public.list_my_submissions(null, null, 4); ids text[] := '{}';
begin
  loop
    ids := ids || coalesce((select array_agg(i ->> 'id') from jsonb_array_elements(page -> 'items') i), '{}');
    exit when page -> 'next_cursor' = 'null'::jsonb;
    page := public.list_my_submissions((page #>> '{next_cursor,created_at}')::timestamptz, (page #>> '{next_cursor,id}')::uuid, 4);
  end loop;
  return ids;
end $$;
select is((select count(*)::text || ' ' || count(distinct x) from unnest(pg_temp.pages()) x), '9 9', 'der Zeiger auf die nächste Seite gilt weiter');
select throws_ok(format('select public.list_my_submissions(null, null, %s)', l), '22023', 'submission page limit 1-50 required', 'Grenze wie bisher: ' || l) from unnest(array[0, 51]) l;
select pg_temp.login('a');
select is(pg_temp.item(current_setting('t.nein')) ->> 'review_note', 'Welcher Brunnen ist das?', 'eine abgelehnte nennt den Grund');
select is(pg_temp.item(current_setting('t.knapp')) -> 'review_note', 'null'::jsonb, 'die Notiz zu einer freigegebenen bleibt bei der Redaktion');
select is(pg_temp.item(current_setting('t.knapp')) ->> 'title', 'Der Brunen', 'der Titel ist der eigene, nicht der korrigierte');
select is(pg_temp.item('c1080000-0000-4000-8000-000000000101'), null, 'A sieht nichts von C');
select pg_temp.login('e');
select is(public.list_my_submissions(null, null, 50) -> 'items', '[]'::jsonb, 'auch die Redaktion bekommt hier nur Eigenes');
select pg_temp.login('c', true);
select throws_ok($$ select public.list_my_submissions() $$, '42501', 'registered account required', 'ein Gastkonto bekommt keine Liste');

-- 6. Was die App versprechen darf -------------------------------------------------------------
select pg_temp.login('a');
select is(public.get_story_terms() -> 'author_name', 'true'::jsonb, 'der Namensschalter ist da');
select is(jsonb_typeof(public.get_story_terms() -> 'approval_coins'), 'number', 'der Betrag kommt vom Server');
select pg_temp.login('a', true);
select throws_ok($$ select public.get_story_terms() $$, '42501', 'registered account required', 'nur mit Konto');
reset role;

-- 7. Rechte -------------------------------------------------------------------------------------
select results_eq($$ select p.oid::regprocedure::text collate "default", p.proowner::regrole::text collate "default", p.prosecdef, p.proconfig::text collate "default",
    has_function_privilege('anon', p.oid, 'execute'), has_function_privilege('authenticated', p.oid, 'execute'), has_function_privilege('service_role', p.oid, 'execute')
    from pg_proc p where p.pronamespace = 'private'::regnamespace and p.proname in ('my_story_ids', 'story_author_name', 'set_story_author_name', 'get_story_terms',
      'approve_new_fact_submission', 'save_submission', 'transition_submission', 'get_my_submission', 'get_my_archived_facts') order by 1 $$,
  $$ values ('private.approve_new_fact_submission(uuid,bigint,smallint,jsonb,jsonb,text,uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.approve_new_fact_submission(uuid,bigint,smallint,text,uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.get_my_archived_facts()', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.get_my_submission(uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.get_story_terms()', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.my_story_ids()', 'fact_runtime', true, '{"search_path=\"\""}', true, true, false),
            ('private.save_submission(uuid,bigint,bigint,jsonb,bigint,uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.set_story_author_name(bigint,boolean,uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false),
            ('private.story_author_name(bigint)', 'fact_runtime', true, '{"search_path=\"\""}', true, true, false),
            ('private.transition_submission(uuid,text,text,bigint,uuid)', 'fact_runtime', true, '{"search_path=\"\""}', false, true, false) $$,
  'Besitzer, DEFINER, leerer search_path und Rechte');
select is_empty($$ select p.oid::regprocedure, r from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r
  where p.pronamespace = 'private'::regnamespace and p.proname in ('require_submission_options', 'check_submission_corrections', 'submission_summary') and has_function_privilege(r, p.oid, 'execute') $$, 'die Prüfungen ruft niemand von außen auf');
select is_empty($$ select r, pr from unnest(array['anon', 'authenticated', 'service_role']) r, unnest(array['select', 'insert', 'update', 'delete']) pr
  where has_table_privilege(r, 'private.story_author_credits', pr) $$, 'keine API-Rolle hat ein Recht an den Zustimmungen');
select is((select reloptions::text from pg_class where oid = 'public.facts'::regclass), '{security_invoker=true}', 'public.facts läuft weiter mit den Rechten des Lesers');

select * from finish();
rollback;
