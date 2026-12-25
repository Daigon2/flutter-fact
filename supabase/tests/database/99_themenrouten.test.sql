-- Startpunkte und Themenrouten für den Rundgang (P125, Vorschlag D40). Die Nummern R1
-- bis R6 stehen in docs/rebuild/nv1-rundgang-faelle.md. R2 (schon gesammelte Stopps)
-- entscheidet die App, siehe test/features/tours. Zwei Verbindungen im selben Moment:
-- docs/rebuild/p125-vorschlag-themenrouten.md. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(172);

-- Helfer ------------------------------------------------------------------------------------------
create function pg_temp.id(p_tag text) returns uuid language sql immutable as $$ select md5('p125 ' || p_tag)::uuid $$;
create function pg_temp.fact(p_tag text) returns bigint language sql as $$ select current_setting('t.' || p_tag)::bigint $$;
create function pg_temp.kept(p_tag text) returns uuid language sql as $$ select current_setting('t.' || p_tag)::uuid $$;
create function pg_temp.person(p_tag text) returns void language sql security definer as $$
  insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
  values ('00000000-0000-0000-0000-000000000000', pg_temp.id(p_tag), 'authenticated', 'authenticated', 'p125-' || p_tag || '@test.local', now(), now(), false, '{}', '{}')
$$;
-- Ein Aufruf der App: das ganze Ergebnis oder „Code Meldung Detail“. p_tag null ist ein Gast.
create function pg_temp.call(p_tag text, p_sql text) returns jsonb language plpgsql as $$
declare v jsonb; v_detail text;
begin
  perform set_config('request.jwt.claims', case when p_tag is null then '' else jsonb_build_object('sub', pg_temp.id(p_tag), 'role', 'authenticated', 'is_anonymous', false)::text end, true);
  perform set_config('role', case when p_tag is null then 'anon' else 'authenticated' end, true);
  execute 'select to_jsonb(' || p_sql || ')' into v;
  perform set_config('role', 'none', true);
  return v;
exception when others then get stacked diagnostics v_detail = pg_exception_detail; return to_jsonb(trim(sqlstate || ' ' || sqlerrm || ' ' || v_detail));
end $$;
-- „Zustand Version“ und die Kennung unter t.<p_keep>.
create function pg_temp.short(v jsonb, p_keep text default null) returns text language sql as $$
  select case when jsonb_typeof(v) = 'object' then (v #>> '{data,state}') || ' ' || (v ->> 'entity_version') || left(set_config('t.' || coalesce(p_keep, 'x'),
    coalesce(v #>> '{data,tour_start_id}', v #>> '{data,route_id}'), true), 0) else v #>> '{}' end
$$;
create function pg_temp.start_payload(p_slug text, p_extra jsonb default '{}', p_city text default 'stadt') returns jsonb language sql as $$
  select jsonb_build_object('payload_version', 1, 'city_id', pg_temp.kept(p_city), 'slug', p_slug, 'latitude', 48.1373, 'longitude', 11.5755, 'texts',
    jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', 'Platz ' || p_slug), jsonb_build_object('language_code', 'en', 'name', 'Square ' || p_slug))) || p_extra
$$;
create function pg_temp.route_payload(p_slug text, p_facts text[], p_extra jsonb default '{}', p_start text default 's1', p_city text default 'stadt') returns jsonb language sql as $$
  select jsonb_build_object('payload_version', 1, 'city_id', pg_temp.kept(p_city), 'slug', p_slug, 'tour_start_id', pg_temp.kept(p_start), 'fact_ids', (select coalesce(jsonb_agg(pg_temp.fact(f) order by n), '[]') from unnest(p_facts) with ordinality x(f, n)),
    'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', 'Bier und Brauer', 'description', 'Wo gebraut wurde.'),
      jsonb_build_object('language_code', 'en', 'name', 'Beer and brewers', 'description', 'Where they brewed.'))) || p_extra
$$;
create function pg_temp.save_start(p_keep text, p_id uuid, p_version bigint, p_payload jsonb, p_op uuid default gen_random_uuid(), p_tag text default 'red') returns text language sql as $$
  select pg_temp.short(pg_temp.call(p_tag, format('public.save_editor_tour_start(%L, %L, %L, %L)', p_id, p_version, p_payload, p_op)), p_keep)
$$;
create function pg_temp.save_route(p_keep text, p_id uuid, p_version bigint, p_payload jsonb, p_op uuid default gen_random_uuid(), p_tag text default 'red') returns text language sql as $$
  select pg_temp.short(pg_temp.call(p_tag, format('public.save_editor_tour_route(%L, %L, %L, %L)', p_id, p_version, p_payload, p_op)), p_keep)
$$;
-- p_what: publish_tour_start, archive_tour_route …
create function pg_temp.move(p_what text, p_id uuid, p_version bigint, p_op uuid default gen_random_uuid(), p_tag text default 'red', p_reason text default 'Geprüft') returns text language sql as $$
  select pg_temp.short(pg_temp.call(p_tag, format('public.%I(%L, %L, %L, %L)', p_what, p_id, p_version, p_reason, p_op)))
$$;
-- Was ein Gast und jemand mit Konto lesen, in der Reihenfolge der Liste.
create function pg_temp.starts(p_tag text default null) returns text language sql as $$
  select coalesce(pg_temp.call(p_tag, '(select string_agg(slug, '','' order by sort_order, slug) from public.tour_starts where slug like ''tt-%'')') #>> '{}', '')
$$;
create function pg_temp.routes(p_tag text default null) returns text language sql as $$
  select coalesce(pg_temp.call(p_tag, '(select string_agg(slug || '':'' || cardinality(fact_ids), '','' order by sort_order, slug) from public.tour_routes where slug like ''tt-%'')') #>> '{}', '')
$$;
create function pg_temp.audits(p_action text, p_keep text) returns integer language sql security definer as $$
  select count(*)::integer from private.audit_log where action = p_action and entity_id = current_setting('t.' || p_keep) and actor_id = pg_temp.id('red')
$$;

select pg_temp.person(t) from unnest(array['red', 'mod', 'vera']) t;
insert into private.user_roles (user_id, role, granted_by) values (pg_temp.id('red'), 'editor', pg_temp.id('red')), (pg_temp.id('mod'), 'moderator', pg_temp.id('red'));
with c as (insert into app.cities (slug, country_code, timezone, status) values ('tt-stadt', 'DE', 'Europe/Berlin', 'live'), ('tt-fern', 'IT', 'Europe/Rome', 'live') returning id, slug)
select set_config('t.' || substr(slug, 4), id::text, true) from c;
-- f1 bis f24 in der einen Stadt, g1 in der anderen, ohne Ort: h1.
create function pg_temp.new_fact(p_tag text, p_city text, p_location boolean default true) returns void language sql security definer as $$
  with f as (insert into app.facts (city_id, category_id, location, origin, author_id, default_language, status, published_revision, published_at)
    select pg_temp.kept(p_city), (select min(id) from app.categories), case when p_location then 'SRID=4326;POINT(11.57 48.13)'::extensions.geography end, 'editorial', pg_temp.id('red'), 'de', 'published', 1, now() returning id)
  select set_config('t.' || p_tag, id::text, true) from f
$$;
alter table app.facts disable trigger user;
select pg_temp.new_fact('f' || n, 'stadt') from generate_series(1, 24) n;
select pg_temp.new_fact('g1', 'fern'), pg_temp.new_fact('h1', 'stadt', false);
create function pg_temp.withdraw(p_tag text, p_status text default 'archived') returns void language sql security definer as $$
  update app.facts set status = p_status where id = pg_temp.fact(p_tag)
$$;
grant execute on all functions in schema pg_temp to anon, authenticated, fact_runtime;

-- Rechte und Form --------------------------------------------------------------------------------------
create temporary view new_tables as select c.oid, c.relname::text as name, c.relrowsecurity from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'app' and c.relkind = 'r' and c.relname like 'tour\_%';
create temporary view new_functions as select p.oid, n.nspname::text, p.proname::text, p.prosecdef, p.proconfig, r.rolname from pg_proc p join pg_namespace n on n.oid = p.pronamespace join pg_roles r on r.oid = p.proowner
  where n.nspname in ('public', 'private') and p.proname ~ 'tour';
select is((select string_agg(name, ' ' order by name) from new_tables where relrowsecurity), 'tour_route_stops tour_route_texts tour_routes tour_start_texts tour_starts', 'fünf Tabellen, alle unter RLS');
select is_empty($$ select name, r, p from new_tables, unnest(array['anon', 'authenticated', 'service_role']) r, unnest(array['insert', 'update', 'delete', 'truncate']) p where has_table_privilege(r, oid, p) $$,
  'R3: keine Rolle der Schnittstelle schreibt an den Funktionen vorbei');
select is_empty($$ select name from new_tables where has_table_privilege('service_role', oid, 'select') $$, 'service_role liest hier nichts');
select is_empty($$ select v from unnest(array['tour_starts', 'tour_routes']) v, unnest(array['insert', 'update', 'delete']) p, unnest(array['anon', 'authenticated', 'service_role']) r where has_table_privilege(r, 'public.' || v, p) $$, 'die Views sind nur zum Lesen');
select is((select count(*)::int from pg_class where oid in ('public.tour_starts'::regclass, 'public.tour_routes'::regclass) and 'security_invoker=true' = any(reloptions)), 2, 'R6: beide Views gelten mit den Rechten des Lesers');
select results_eq($$ select table_name::text collate "default" || ':' || string_agg(column_name::text collate "default" || ' ' || data_type::text collate "default", ', ' order by ordinal_position) from information_schema.columns where table_schema = 'public' and table_name in ('tour_starts', 'tour_routes') group by table_name order by 1 $$,
  $$ values ('tour_routes:id uuid, slug text, city_slug text, start_slug text, sort_order smallint, fact_ids ARRAY, _i18n jsonb'),
            ('tour_starts:id uuid, slug text, city_slug text, lat double precision, lng double precision, sort_order smallint, _i18n jsonb') $$, 'die Spalten, die die App liest');
select is_empty($$ select proname from new_functions where has_function_privilege('anon', oid, 'execute') or has_function_privilege('service_role', oid, 'execute') $$, 'Gäste und service_role führen keine davon aus');
select is((select string_agg(proname, ' ' order by proname) from new_functions where nspname = 'public' and has_function_privilege('authenticated', oid, 'execute')),
  'archive_tour_route archive_tour_start get_editor_tour_content publish_tour_route publish_tour_start save_editor_tour_route save_editor_tour_start', 'sieben Funktionen für die Redaktion');
select is_empty($$ select a.proname from new_functions a where a.nspname = 'private' and has_function_privilege('authenticated', a.oid, 'execute') and not exists (select 1 from new_functions b where b.nspname = 'public' and b.proname = a.proname) $$, 'keine Hilfsfunktion von außen');
select is_empty($$ select proname from new_functions where proconfig is distinct from array['search_path=""'] or (nspname = 'private' and rolname <> 'fact_runtime') or (nspname = 'public' and prosecdef) $$, 'leerer search_path, private als fact_runtime, public ohne eigene Rechte');
select is(has_schema_privilege('fact_runtime', 'private', 'create'), false, 'fact_runtime legt nachher nichts mehr an');

-- Rollen (R3) ---------------------------------------------------------------------------------------------
select is(pg_temp.save_start('s1', null, 0, pg_temp.start_payload('tt-platz')), 'draft 1', 'die Redaktion legt einen Startpunkt an');
select is(pg_temp.save_start('x', null, 0, pg_temp.start_payload('tt-x'), p_tag => t), '42501 editor role required', 'R3: Startpunkt speichern als ' || t) from unnest(array['mod', 'vera']) t;
select is(pg_temp.save_route('x', null, 0, pg_temp.route_payload('tt-x', array['f1']), p_tag => t), '42501 editor role required', 'R3: Route speichern als ' || t) from unnest(array['mod', 'vera']) t;
select is(pg_temp.move(f, pg_temp.kept('s1'), 1, p_tag => 'vera'), '42501 editor role required', 'R3: ' || f) from unnest(array['publish_tour_start', 'publish_tour_route', 'archive_tour_start', 'archive_tour_route']) f;
select is(pg_temp.call('vera', format('public.get_editor_tour_content(%L)', pg_temp.kept('stadt'))) #>> '{}', '42501 editor role required', 'R3: Entwürfe lesen');
select matches(pg_temp.save_start('x', null, 0, pg_temp.start_payload('tt-x'), p_tag => null), '^42501 permission denied', 'R3: ein Gast kommt nicht bis zur Funktion');
select is(pg_temp.starts(), '', 'R3: ein Entwurf ist nicht zu lesen');
select is((select count(*)::int from public.tour_starts where slug = 'tt-platz'), 0, 'R3: auch nicht mit vollen Rechten, die View filtert selbst');

select is(pg_temp.call(null, '(select count(*) from app.tour_starts)'), '0'::jsonb, 'R3: auch nicht in der Tabelle darunter');

-- Startpunkte ----------------------------------------------------------------------------------------------
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s1'), 1, pg_temp.id('op 1')), 'published 2', 'veröffentlicht');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s1'), 1, pg_temp.id('op 1')), 'published 2', 'R4: dieselbe Kennung noch einmal gibt dieselbe Antwort');
select is(pg_temp.audits('publish', 's1'), 1, 'R4: ein Eintrag im Protokoll');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s1'), 2, pg_temp.id('op 1')), '22023 operation_id payload conflict', 'R4: dieselbe Kennung für etwas anderes');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s1'), 2), '40001 tour start state/version conflict', 'was veröffentlicht ist, wird es nicht noch einmal');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s1'), 1, null), '22023 operation_id required', 'ohne Kennung geht nichts');
select is(pg_temp.starts(), 'tt-platz', 'R6: ein Gast liest ihn');
select is(pg_temp.starts('vera'), 'tt-platz', 'R6: mit Konto auch');
select is((select to_jsonb(s) - 'id' from public.tour_starts s where slug = 'tt-platz'),
  '{"slug": "tt-platz", "city_slug": "tt-stadt", "lat": 48.1373, "lng": 11.5755, "sort_order": 0, "_i18n": {"de": {"name": "Platz tt-platz"}, "en": {"name": "Square tt-platz"}}}'::jsonb, 'die Zeile, wie die App sie liest');
update app.cities set status = 'draft' where slug = 'tt-stadt';
select is(pg_temp.starts() || pg_temp.starts('vera'), '', 'R3: eine Stadt, die nicht live ist, hat keine');
select is((select count(*)::int from public.tour_starts where slug like 'tt-%'), 0, 'R3: auch mit vollen Rechten nicht');
select is(pg_temp.call(null, '(select count(*) from app.tour_starts)'), '0'::jsonb, 'R3: und nicht in der Tabelle');
update app.cities set status = 'live' where slug = 'tt-stadt';

select is(pg_temp.save_start('s2', null, 0, pg_temp.start_payload('tt-zwei', '{"sort_order": -1}')), 'draft 1', 'ein zweiter, weiter vorn');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s2'), 1), 'published 2', 'veröffentlicht');
select is(pg_temp.starts(), 'tt-zwei,tt-platz', 'die Reihenfolge der Redaktion');
select is(pg_temp.save_start('x', pg_temp.kept('s2'), 1, pg_temp.start_payload('tt-zwei')), '40001 tour start state/version conflict', 'eine alte Version überschreibt nichts');
select is(pg_temp.save_start('x', null, 1, pg_temp.start_payload('tt-neu')), '40001 new tour start requires expected_version 0', 'neu nur mit Version 0');
select is(pg_temp.save_start('x', pg_temp.kept('s2'), 2, pg_temp.start_payload('tt-anders')), '22023 slug cannot change', 'die Kennung bleibt, gespeicherte Rundgänge merken sie sich');
select is(pg_temp.save_start('x', null, 0, pg_temp.start_payload('tt-platz')), '23505 slug already used', 'jede Kennung nur einmal');
select is(pg_temp.save_start('x', null, 0, pg_temp.start_payload('tt-platz', p_city => 'fern')), '23505 slug already used', 'auch über Städte hinweg');
select is(pg_temp.save_start('x', pg_temp.kept('s2'), 2, pg_temp.start_payload('tt-zwei', '{"latitude": 48.2, "texts": [{"language_code": "de", "name": " Neuer Name "}]}')), 'draft 3', 'eine Änderung macht wieder einen Entwurf');
select is(pg_temp.starts(), 'tt-platz', 'der ist nicht mehr zu sehen');
select results_eq($$ select language_code::text, name from app.tour_start_texts where tour_start_id = pg_temp.kept('s2') $$, $$ values ('de', 'Neuer Name') $$, 'die Texte sind ersetzt, ohne Leerzeichen am Rand');
select is((select round(extensions.st_y(location::extensions.geometry)::numeric, 4) from app.tour_starts where slug = 'tt-zwei'), 48.2000, 'und der Ort auch');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s2'), 2), '40001 tour start state/version conflict', 'niemand gibt eine Fassung frei, die er nicht gesehen hat');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s2'), 3), '23514 approved complete text required in every app language', 'ohne englischen Namen keine Freigabe');
select is((select status || version from app.tour_starts where slug = 'tt-zwei'), 'draft3', 'und nichts davon bleibt stehen');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s2'), 3, p_reason => ' '), '22023 publication reason required', 'Freigabe mit Grund');

select is(pg_temp.save_start('x', null, 0, pg_temp.start_payload('tt-x', extra)), wanted, 'abgewiesen: ' || what) from (values
  ('Kennung', '{"slug": "Tt Platz"}'::jsonb, '22023 slug of a-z, 0-9 and hyphens required, at most 60 characters'),
  ('Kennung mit Zeilenende', '{"slug": "tt-x\n"}', '22023 slug of a-z, 0-9 and hyphens required, at most 60 characters'),
  ('Kennung zu lang', jsonb_build_object('slug', repeat('a', 61)), '22023 slug of a-z, 0-9 and hyphens required, at most 60 characters'),
  ('Kennung fehlt', '{"slug": null}', '22023 slug of a-z, 0-9 and hyphens required, at most 60 characters'),
  ('Breite', '{"latitude": 90.1}', '22023 invalid coordinates'), ('Länge', '{"longitude": -180.1}', '22023 invalid coordinates'),
  ('Breite fehlt', '{"latitude": null}', '22023 invalid coordinates'), ('Breite als Text', '{"latitude": "48"}', '22023 invalid coordinates'), ('Länge als Text', '{"longitude": "11"}', '22023 invalid coordinates'),
  ('Stadt fehlt', '{"city_id": null}', '22023 invalid typed tour value'), ('Stadt ist keine Kennung', '{"city_id": "muc"}', '22023 invalid typed tour value'),
  ('Stadt unbekannt', jsonb_build_object('city_id', gen_random_uuid()), '22023 city does not exist or start has routes in its city'),
  ('andere Fassung', '{"payload_version": 2}', '22023 bounded tour payload v1 required'),
  ('zu groß', jsonb_build_object('sort_order', repeat('9', 17000)), '22023 bounded tour payload v1 required'),
  ('Texte sind keine Liste', '{"texts": {}}', '22023 texts must be an array'),
  ('Sprache doppelt', '{"texts": [{"language_code": "de", "name": "A"}, {"language_code": "de", "name": "B"}]}', '22023 unique app-language texts required'),
  ('fremde Sprache', '{"texts": [{"language_code": "fr", "name": "A"}]}', '22023 unique app-language texts required'),
  ('Sprache fehlt', '{"texts": [{"language_code": null, "name": "A"}]}', '22023 unique app-language texts required'),
  ('Name leer', '{"texts": [{"language_code": "de", "name": "  "}]}', '22023 name must be 1 to 60 characters'),
  ('Name fehlt', '{"texts": [{"language_code": "de", "name": null}]}', '22023 name must be 1 to 60 characters'),
  ('Name zu lang', jsonb_build_object('texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', repeat('ä', 61)))), '22023 name must be 1 to 60 characters'),
  ('Name über zwei Zeilen', '{"texts": [{"language_code": "de", "name": "A\nB"}]}', '22023 texts on one line required')) x(what, extra, wanted);
select matches(pg_temp.save_start('x', null, 0, pg_temp.start_payload('tt-x', extra)), '^22023 ', 'ein unbekanntes Feld wird nicht still übergangen: ' || what) from (values
  ('Zustand', '{"status": "published"}'::jsonb), ('Zeichen, das wählt die App (P140)', '{"emoji": "🏰"}')) x(what, extra);
select is(pg_temp.save_start('s3', null, 0, pg_temp.start_payload('tt-lang', jsonb_build_object('slug', 'tt-' || repeat('a', 57), 'latitude', -90, 'longitude', 180, 'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', repeat('ä', 60)))))), 'draft 1', 'alles genau an der Grenze geht');

-- Routen --------------------------------------------------------------------------------------------------------
select is(pg_temp.save_route('r1', null, 0, pg_temp.route_payload('tt-bier', array['f3', 'f1', 'f2', 'f4'])), 'draft 1', 'eine Route mit vier Stopps');
select is(pg_temp.routes() || pg_temp.routes('vera'), '', 'R3: der Entwurf ist nicht zu lesen');
select is((select count(*)::int from public.tour_routes where slug = 'tt-bier'), 0, 'R3: auch nicht mit vollen Rechten');
select is(pg_temp.call(null, '(select count(*) from app.tour_routes, app.tour_route_stops, app.tour_route_texts)'), '0'::jsonb, 'R3: und nicht in den Tabellen');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r1'), 1, pg_temp.id('op 2')), 'published 2', 'veröffentlicht');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r1'), 1, pg_temp.id('op 2')), 'published 2', 'R4: zweimal gesendet');
select is(pg_temp.audits('publish', 'r1'), 1, 'R4: ein Eintrag');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r1'), 2), '40001 tour route state/version conflict', 'nicht noch einmal');
select is(pg_temp.routes() || ' ' || pg_temp.routes('vera'), 'tt-bier:4 tt-bier:4', 'R6: Gast und Konto lesen sie');
select is((select to_jsonb(r) - 'id' from public.tour_routes r where slug = 'tt-bier'), jsonb_build_object('slug', 'tt-bier', 'city_slug', 'tt-stadt', 'start_slug', 'tt-platz', 'sort_order', 0,
  'fact_ids', jsonb_build_array(pg_temp.fact('f3'), pg_temp.fact('f1'), pg_temp.fact('f2'), pg_temp.fact('f4')),
  '_i18n', '{"de": {"name": "Bier und Brauer", "description": "Wo gebraut wurde."}, "en": {"name": "Beer and brewers", "description": "Where they brewed."}}'::jsonb), 'die Zeile, mit den Stopps in Gehreihenfolge');
update app.cities set status = 'archived' where slug = 'tt-stadt';
select is(pg_temp.routes(), '', 'R3: eine Stadt, die nicht live ist, hat keine Routen');
select is((select count(*)::int from public.tour_routes where slug like 'tt-%'), 0, 'R3: auch mit vollen Rechten nicht');
update app.cities set status = 'live' where slug = 'tt-stadt';

-- R1 und R5: ein Fakt verschwindet.
select pg_temp.withdraw('f1');
select is((select fact_ids from public.tour_routes where slug = 'tt-bier'), array[pg_temp.fact('f3'), pg_temp.fact('f2'), pg_temp.fact('f4')], 'R1: die Route kommt ohne den zurückgezogenen Fakt, auch mit vollen Rechten gelesen');
select is(pg_temp.routes(), 'tt-bier:3', 'R1: und für Gäste');
select pg_temp.withdraw('f2');
select is(pg_temp.routes(), '', 'R1: unter drei gibt es sie nicht mehr');
select is(pg_temp.call('red', format('public.get_editor_tour_content(%L)', pg_temp.kept('stadt'))) #> '{routes,0}' #- '{texts}', jsonb_build_object('route_id', pg_temp.kept('r1'), 'slug', 'tt-bier', 'tour_start_id', pg_temp.kept('s1'),
  'sort_order', 0, 'state', 'published', 'version', 2, 'fact_ids', jsonb_build_array(pg_temp.fact('f3'), pg_temp.fact('f1'), pg_temp.fact('f2'), pg_temp.fact('f4')), 'shown_stops', 2, 'visible', false), 'die Redaktion sieht, dass die App sie nicht mehr zeigt');
select is(pg_temp.save_route('r0', null, 0, pg_temp.route_payload('tt-weg', array['f1', 'f3', 'f4', 'f5'])), 'draft 1', 'ein zurückgezogener Fakt im Entwurf');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r0'), 1), '23514 route needs 3 to 20 published facts of its city 3 of 4', 'verhindert die Freigabe');
select pg_temp.withdraw('f1', 'published'), pg_temp.withdraw('f2', 'published');
select throws_ok(format('delete from app.facts where id = %s', pg_temp.fact('f1')), '23503', null, 'R5: einen Fakt aus einer Route löscht niemand nebenbei');

-- Start und Route hängen aneinander.
select is(pg_temp.move('archive_tour_start', pg_temp.kept('s1'), 2), '23514 a published route begins here', 'ein Startpunkt mit Route bleibt');
select is((select status from app.tour_starts where slug = 'tt-platz'), 'published', 'und zwar ganz');
select is(pg_temp.save_start('s1', pg_temp.kept('s1'), 2, pg_temp.start_payload('tt-platz')), 'draft 3', 'ändern geht');
select is(pg_temp.routes(), '', 'so lange fehlt auch die Route');
select is(pg_temp.call('red', format('public.get_editor_tour_content(%L)', pg_temp.kept('stadt'))) #> '{routes,0,visible}', 'false'::jsonb, 'das steht bei der Redaktion');
select is(pg_temp.save_start('x', pg_temp.kept('s1'), 3, pg_temp.start_payload('tt-platz', p_city => 'fern')), '22023 city does not exist or start has routes in its city', 'ein Startpunkt mit Route zieht nicht in eine andere Stadt');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s1'), 3), 'published 4', 'mit der Freigabe');
select is(pg_temp.routes(), 'tt-bier:4', 'ist auch die Route wieder da');
select is(pg_temp.call('red', format('public.get_editor_tour_content(%L)', pg_temp.kept('stadt'))) #> '{routes,0,visible}', 'true'::jsonb, 'und die Redaktion sieht es');

-- Freigabe einer Route (23514).
select is(pg_temp.save_route('r2', null, 0, pg_temp.route_payload('tt-zwei-stopps', array['f1', 'f2'])), 'draft 1', 'ein Entwurf darf zu kurz sein');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 1), '23514 route needs 3 to 20 published facts of its city 2 of 2', 'eine Route nicht');
select is(pg_temp.save_route('x', pg_temp.kept('r2'), 1, pg_temp.route_payload('tt-zwei-stopps', array['f1', 'f2', 'f3', 'g1'])), 'draft 2', 'mit einem Fakt aus einer anderen Stadt');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 2), '23514 route needs 3 to 20 published facts of its city 3 of 4', 'wird sie nicht frei');
select is(pg_temp.save_route('x', pg_temp.kept('r2'), 2, pg_temp.route_payload('tt-zwei-stopps', array['f1', 'f2', 'f3', 'h1'])), 'draft 3', 'mit einem Fakt ohne Ort');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 3), '23514 route needs 3 to 20 published facts of its city 3 of 4', 'auch nicht');
select is(pg_temp.save_route('x', pg_temp.kept('r2'), 3, pg_temp.route_payload('tt-zwei-stopps', array['f1', 'f2', 'f3'], '{"texts": [{"language_code": "en", "name": "A", "description": "B"}]}')), 'draft 4', 'nur auf Englisch');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 4), '23514 approved complete text required in every app language', 'auch nicht');
select is(pg_temp.save_route('x', pg_temp.kept('r2'), 4, pg_temp.route_payload('tt-zwei-stopps', array['f1', 'f2', 'f3'], p_start => 's2')), 'draft 5', 'mit einem Startpunkt im Entwurf');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 5), '23514 route needs a published start', 'auch nicht');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 4), '40001 tour route state/version conflict', 'niemand gibt eine Fassung frei, die er nicht gesehen hat');
select is(pg_temp.save_route('x', pg_temp.kept('r2'), 5, pg_temp.route_payload('tt-zwei-stopps', array(select 'f' || n from generate_series(1, 20) n), '{"sort_order": -5}')), 'draft 6', 'zwanzig Stopps, weiter vorn');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 6), 'published 7', 'gehen');
select is(pg_temp.routes(), 'tt-zwei-stopps:20,tt-bier:4', 'in der Reihenfolge der Redaktion');
select is(pg_temp.save_route('x', null, 0, pg_temp.route_payload('tt-grenze', array['f1'], jsonb_build_object('texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', repeat('ä', 60), 'description', repeat('ä', 300)))))), 'draft 1', 'genau 300 Zeichen Beschreibung gehen');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r2'), 7, p_reason => null), '22023 publication reason required', 'Freigabe mit Grund');

select is(pg_temp.save_route('x', null, 0, pg_temp.route_payload('tt-x', array['f1', 'f2', 'f3'], extra)), wanted, 'abgewiesen: ' || what) from (values
  ('einundzwanzig Stopps', jsonb_build_object('fact_ids', (select jsonb_agg(n) from generate_series(1, 21) n)), '22023 at most 20 fact ids required'),
  ('Stopps sind keine Liste', '{"fact_ids": 5}'::jsonb, '22023 at most 20 fact ids required'), ('Nummer als Text', '{"fact_ids": ["5"]}', '22023 at most 20 fact ids required'),
  ('halbe Nummer', '{"fact_ids": [1.5]}', '22023 at most 20 fact ids required'), ('null', '{"fact_ids": [null]}', '22023 at most 20 fact ids required'),
  ('zu große Nummer', '{"fact_ids": [9999999999999999999]}', '22023 at most 20 fact ids required'),
  ('zweimal derselbe', jsonb_build_object('fact_ids', jsonb_build_array(pg_temp.fact('f1'), pg_temp.fact('f1'))), '22023 every fact only once'),
  ('unbekannter Fakt', '{"fact_ids": [999999999999]}', '22023 start of the same city and existing facts required'),
  ('Startpunkt fehlt', '{"tour_start_id": null}', '22023 invalid typed tour value'),
  ('unbekannter Startpunkt', jsonb_build_object('tour_start_id', gen_random_uuid()), '22023 start of the same city and existing facts required'),
  ('Startpunkt einer anderen Stadt', jsonb_build_object('city_id', pg_temp.kept('fern')), '22023 start of the same city and existing facts required'),
  ('Kennung vergeben', '{"slug": "tt-bier"}', '23505 slug already used'),
  ('Beschreibung leer', '{"texts": [{"language_code": "de", "name": "A", "description": ""}]}', '22023 description must be 1 to 300 characters'),
  ('Beschreibung zu lang', jsonb_build_object('texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', 'A', 'description', repeat('a', 301)))), '22023 description must be 1 to 300 characters')) x(what, extra, wanted);
select matches(pg_temp.save_route('x', null, 0, pg_temp.route_payload('tt-x', array['f1'], '{"texts": [{"language_code": "de", "name": "A"}]}')), '^22023 ', 'ohne Beschreibung');
select is(pg_temp.save_route('x', null, 3, pg_temp.route_payload('tt-x', array['f1'])), '40001 new tour route requires expected_version 0', 'neu nur mit Version 0');
select is(pg_temp.save_route('x', pg_temp.kept('r1'), 1, pg_temp.route_payload('tt-bier', array['f1'])), '40001 tour route state/version conflict', 'eine alte Version überschreibt nichts');
select is(pg_temp.save_route('x', pg_temp.kept('r1'), 2, pg_temp.route_payload('tt-wein', array['f1'])), '22023 slug cannot change', 'die Kennung bleibt');

-- Zweimal gespeichert, geändert, archiviert.
select is(pg_temp.save_route('r1', pg_temp.kept('r1'), 2, pg_temp.route_payload('tt-bier', array['f5', 'f3', 'f6']), pg_temp.id('op 3')), 'draft 3', 'eine Änderung');
select is(pg_temp.save_route('r1', pg_temp.kept('r1'), 2, pg_temp.route_payload('tt-bier', array['f5', 'f3', 'f6']), pg_temp.id('op 3')), 'draft 3', 'R4: dieselbe Kennung ändert nichts mehr');
select results_eq($$ select position::int, fact_id from app.tour_route_stops where route_id = pg_temp.kept('r1') order by 1 $$, $$ values (1, pg_temp.fact('f5')), (2, pg_temp.fact('f3')), (3, pg_temp.fact('f6')) $$, 'die Stopps sind ersetzt');
select is(pg_temp.routes(), 'tt-zwei-stopps:20', 'bis zur Freigabe ist sie weg');
select is(pg_temp.audits('save_draft', 'r1'), 2, 'anlegen und ändern stehen im Protokoll');
select is(pg_temp.move('archive_tour_route', pg_temp.kept('r2'), 7, p_reason => ''), '22023 archive reason required', 'Archivieren mit Grund');
select is(pg_temp.move('archive_tour_route', pg_temp.kept('r2'), 6), '40001 tour route state/version conflict', 'und der richtigen Version');
select is(pg_temp.move('archive_tour_route', pg_temp.kept('r2'), 7, pg_temp.id('op 4')), 'archived 8', 'archiviert');
select is(pg_temp.move('archive_tour_route', pg_temp.kept('r2'), 7, pg_temp.id('op 4')), 'archived 8', 'R4: zweimal gesendet');
select is(pg_temp.move('archive_tour_route', pg_temp.kept('r2'), 8), '40001 tour route state/version conflict', 'einmal reicht');
select is(pg_temp.routes(), '', 'sie ist nicht mehr zu lesen');
select is(pg_temp.move('archive_tour_start', pg_temp.kept('s1'), 4, p_reason => null), '22023 archive reason required', 'Startpunkt archivieren mit Grund');
select is(pg_temp.move('archive_tour_start', pg_temp.kept('s1'), 3), '40001 tour start state/version conflict', 'und der richtigen Version');
select is(pg_temp.move('archive_tour_start', pg_temp.kept('s1'), 4), 'archived 5', 'jetzt geht der Startpunkt, nur ein Entwurf beginnt noch dort');
select is(pg_temp.move('archive_tour_start', pg_temp.kept('s1'), 5), '40001 tour start state/version conflict', 'einmal reicht');
select is(pg_temp.starts(), '', 'und ist nicht mehr zu lesen');
select is(pg_temp.audits('archive', 's1') + pg_temp.audits('archive', 'r2'), 2, 'beides steht im Protokoll');
select is(pg_temp.save_route('r2', pg_temp.kept('r2'), 8, pg_temp.route_payload('tt-zwei-stopps', array['f1', 'f2', 'f3'])), 'draft 9', 'Archiviertes lässt sich wieder aufnehmen');
select is(jsonb_array_length(pg_temp.call('red', format('public.get_editor_tour_content(%L)', pg_temp.kept('stadt'))) -> 'starts'), 3, 'die Redaktion sieht alle drei Startpunkte');
select is(pg_temp.call('red', format('public.get_editor_tour_content(%L)', pg_temp.kept('fern'))), '{"starts": [], "routes": []}'::jsonb, 'und in der anderen Stadt nichts');
select is(pg_temp.call('red', format('public.get_editor_tour_content(%L)', pg_temp.kept('stadt'))) #> '{starts,0}', jsonb_build_object('tour_start_id', pg_temp.kept('s3'), 'slug', 'tt-' || repeat('a', 57), 'latitude', -90, 'longitude', 180,
  'sort_order', 0, 'state', 'draft', 'version', 1, 'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'name', repeat('ä', 60)))), 'mit allem, was zum Ändern nötig ist');

-- Konto löschen (P79) ---------------------------------------------------------------------------------------
-- Hier steht nichts über eine Person. Aber eine Geschichte von Vera ist Stopp einer Route, und Red hat die Route
-- angelegt. Beide sollen ihr Konto trotzdem löschen können, und die Route soll bleiben.
update app.facts set origin = 'community', author_id = pg_temp.id('vera') where id = pg_temp.fact('f4');
select is(pg_temp.save_start('s9', null, 0, pg_temp.start_payload('tt-ende')), 'draft 1', 'P79: ein Startpunkt');
select is(pg_temp.move('publish_tour_start', pg_temp.kept('s9'), 1), 'published 2', 'P79: freigegeben');
select is(pg_temp.save_route('r9', null, 0, pg_temp.route_payload('tt-abschied', array['f1', 'f2', 'f3', 'f4'], p_start => 's9')), 'draft 1', 'P79: eine Route über Veras Geschichte');
select is(pg_temp.move('publish_tour_route', pg_temp.kept('r9'), 1), 'published 2', 'P79: freigegeben');
select is(pg_temp.routes(), 'tt-abschied:4', 'P79: vier Stopps');
-- Jeder veröffentlichte Fakt braucht seine Fassung, sonst gehen die Wächter nicht wieder an.
insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) select f.id, 1, pg_temp.id('red'), '{"titel":"Test"}' from app.facts f
 where f.published_revision = 1 and not exists (select 1 from private.fact_revisions r where r.fact_id = f.id);
set constraints all immediate;
alter table app.facts enable trigger user;
select private.close_account(pg_temp.id('vera'), 'request', null, true);
select lives_ok($$ select private.erase_closed_account(pg_temp.id('vera')) $$, 'P79: Vera löscht ihr Konto samt Geschichten');
select is(pg_temp.routes(), 'tt-abschied:3', 'P79: die Route bleibt ohne ihren Stopp');
update private.user_roles set revoked_at = now() where user_id = pg_temp.id('red');
select private.close_account(pg_temp.id('red'));
select lives_ok($$ select private.erase_closed_account(pg_temp.id('red')) $$, 'P79: auch die Redakteurin, die sie angelegt hat');
select is((select count(*)::int from unnest(array['vera', 'red']) w, lateral private.account_leftovers(pg_temp.id(w))), 0, 'P79: nichts zeigt mehr auf die beiden');
delete from auth.users where id in (pg_temp.id('vera'), pg_temp.id('red'));
select lives_ok($$ select private.finish_account_erasure(pg_temp.id(w)) from unnest(array['vera', 'red']) w $$, 'P79: mit dem Login sind beide Fälle abgeschlossen');
select is(pg_temp.routes(), 'tt-abschied:3', 'P79: die Route steht weiter da');

select * from finish();
rollback;
