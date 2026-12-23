-- Stammdaten aus der Migration 20261223110000 (P122): München und die elf
-- Kategorien. Ohne sie nimmt der Entwurfsvertrag keinen Fakt an.
--
-- Der Seed legt dieselben Zeilen mit `on conflict do nothing` noch einmal an.
-- Diese Datei hängt deshalb an keiner Zeile des Seeds und besteht auch nach
-- `supabase db reset --no-seed`. Den Unterschied zwischen beiden zeigt der
-- Mittelpunkt: der Seed trägt den Schwerpunkt der alten Fakten.
--
-- Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
values ('00000000-0000-0000-0000-000000000000', 'b1220000-0000-4000-8000-00000000000e', 'authenticated', 'authenticated', 'p122-e@test.local', now(), now(), false, '{}', '{}');
insert into private.user_roles (user_id, role, granted_by)
values ('b1220000-0000-4000-8000-00000000000e', 'editor', 'b1220000-0000-4000-8000-00000000000e');
-- Eine Stadt, die live ist und noch keinen einzigen Fakt hat. So steht München
-- nach der Migration in der Produktion.
insert into app.cities (slug, country_code, timezone, center, status)
values ('pgtap-leer', 'AT', 'Europe/Vienna', 'SRID=4326;POINT(13.0550 47.8095)'::extensions.geography, 'live');
insert into app.city_texts (city_id, language_code, name)
select id, l, 'Leere Stadt' from app.cities, unnest(array['de', 'en']) l where slug = 'pgtap-leer';

create function pg_temp.login() returns void language sql as $$
  select set_config('request.jwt.claims', '{"sub":"b1220000-0000-4000-8000-00000000000e","role":"authenticated","is_anonymous":false}', true)
$$;
create function pg_temp.city_id(p_slug text) returns text language sql as $$
  select id::text from public.cities where slug = p_slug
$$;
-- Legt einen Fakt in München an und veröffentlicht ihn, nur über die Verträge.
create function pg_temp.publish(p_category text) returns bigint language plpgsql as $$
declare r jsonb;
begin
  r := public.save_editor_fact_draft(null, 0, jsonb_build_object('payload_version', 1, 'city_id', pg_temp.city_id('muenchen'),
    'category_id', p_category, 'latitude', 48.1374, 'longitude', 11.5755, 'quality_score', 2,
    'texts', '[{"language_code":"de","title":"P122","body":"Text","translation_status":"approved"},
               {"language_code":"en","title":"P122","body":"Text","translation_status":"approved"}]'::jsonb,
    'sources', '[{"position":1,"citation":"Stadtarchiv"}]'::jsonb), gen_random_uuid());
  perform public.publish_fact((r #>> '{data,fact_id}')::bigint, (r ->> 'entity_version')::bigint, 'Test', gen_random_uuid());
  return (r #>> '{data,fact_id}')::bigint;
end $$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Kategorien -------------------------------------------------------------------
select results_eq(
  $$ select c.id, c.sort_order from app.categories c where c.sort_order between 1 and 11 order by c.sort_order $$,
  $$ values ('hist', 1), ('arch', 2), ('pers', 3), ('kult', 4), ('myth', 5), ('fun', 6), ('geo', 7), ('kirche', 8), ('dark', 9), ('kul', 10), ('heute', 11) $$,
  'elf Kategorien in fester Reihenfolge');
select results_eq(
  $$ select c.id, de.label, en.label from app.categories c
       join app.category_texts de on de.category_id = c.id and de.language_code = 'de'
       join app.category_texts en on en.category_id = c.id and en.language_code = 'en'
      where c.sort_order between 1 and 11 order by c.sort_order $$,
  $$ values ('hist', 'Geschichte', 'History'), ('arch', 'Architektur', 'Architecture'), ('pers', 'Persönlichkeiten', 'Historical Figures'),
            ('kult', 'Kultur', 'Culture'), ('myth', 'Mythen & Legenden', 'Myths & Legends'), ('fun', 'Fun-Fact', 'Fun Fact'),
            ('geo', 'Geografie & Natur', 'Geography & Nature'), ('kirche', 'Kirche & Glaube', 'Church & Faith'),
            ('dark', 'Dunkel & Kriminell', 'Dark & Criminal'), ('kul', 'Kulinarisch', 'Food & Drink'),
            ('heute', 'Stadt heute', 'City Today') $$,
  'jede mit deutschem und englischem Namen');
select is_empty(
  $$ select c.id, l from app.categories c, unnest(private.app_languages()) l
      where not exists (select 1 from app.category_texts t where t.category_id = c.id and t.language_code = l) $$,
  'keiner Kategorie fehlt eine Sprache der App');

-- 2. München ----------------------------------------------------------------------
select is_empty(
  $$ select l from unnest(private.app_languages()) l
      where not exists (select 1 from app.city_texts t join app.cities c on c.id = t.city_id where c.slug = 'muenchen' and t.language_code = l) $$,
  'München hat einen Namen in jeder Sprache der App');
select is((select timezone from app.cities where slug = 'muenchen'), 'Europe/Berlin', 'die Zeitzone für die Wochenrangliste');

set local role anon;
select is((select count(*)::int from public.cities where slug = 'muenchen'), 1, 'ein Gast sieht München, die Stadt ist live');
select is((select name || '/' || (_i18n #>> '{en,name}') || '/' || country_code from public.cities where slug = 'muenchen'),
  'München/Munich/DE', 'mit beiden Namen und dem Land');
select ok((select extensions.st_dwithin(extensions.st_setsrid(extensions.st_makepoint(lng, lat), 4326)::extensions.geography,
    'SRID=4326;POINT(11.5755 48.1374)'::extensions.geography, 100) from public.cities where slug = 'muenchen'),
  'der Mittelpunkt liegt am Marienplatz, nicht im Schwerpunkt der alten Fakten');

-- 3. Damit lassen sich Fakten anlegen und veröffentlichen ---------------------------
reset role;
set local role authenticated;
select pg_temp.login();
select isnt(pg_temp.city_id('muenchen'), null, 'die Redaktion findet die Stadt über public.cities');
select set_config('t.facts', (select jsonb_object_agg(c, pg_temp.publish(c))::text
  from unnest(array['hist', 'arch', 'pers', 'kult', 'myth', 'fun', 'geo', 'kirche', 'dark', 'kul', 'heute']) c), true);
select set_config('request.jwt.claims', '', true);
reset role;
set local role anon;
select results_eq(
  $$ select f.category_id, f.city_slug, f._i18n #>> '{en,kategorie}' from public.facts f
      where f.id in (select value::bigint from jsonb_each_text(current_setting('t.facts')::jsonb)) and f.category_id = 'kirche' $$,
  $$ values ('kirche', 'muenchen', 'Church & Faith') $$, 'ein Gast sieht den Fakt mit Stadt und englischer Kategorie');
select is((select count(*)::int from public.facts where id in (select value::bigint from jsonb_each_text(current_setting('t.facts')::jsonb))),
  11, 'in jeder der elf Kategorien');

-- 4. Live ohne Fakten stört niemanden (Entscheidung zum Status, P122) ----------------
select is((select count(*)::int from public.cities where slug = 'pgtap-leer'), 1, 'eine leere Stadt steht in der Städteliste');
select is((select count(*)::int from public.facts where city_slug = 'pgtap-leer'), 0, 'hat aber keinen Fakt');
reset role;
set local role authenticated;
select pg_temp.login();
select lives_ok($$ select public.get_ranking(pg_temp.city_id('pgtap-leer')::uuid, 'week', 10) $$, 'ihre Wochenrangliste ist leer und kein Fehler');
select lives_ok($$ select public.get_ranking(pg_temp.city_id('pgtap-leer')::uuid, 'all', 10) $$, 'ihre Gesamtrangliste auch');
select is_empty($$ select 1 from jsonb_path_query(public.get_my_medals(), '$.** ? (@ == "pgtap-leer")') $$,
  'eine Stadt ohne Fakten verspricht keine Medaille');

-- 5. Im Entwurf ginge nichts davon --------------------------------------------------
reset role;
update app.cities set status = 'draft' where slug = 'pgtap-leer';
select set_config('t.leer', (select id::text from app.cities where slug = 'pgtap-leer'), true);
set local role authenticated;
select is(pg_temp.city_id('pgtap-leer'), null, 'eine Stadt im Entwurf findet auch die Redaktion nicht');
select throws_ok($$ select public.get_ranking(current_setting('t.leer')::uuid, 'week', 10) $$, '22023', 'ranking city must be live',
  'und ihre Rangliste ist ein Fehler');
select set_config('t.d', public.save_editor_fact_draft(null, 0, jsonb_build_object('payload_version', 1, 'city_id', current_setting('t.leer'),
  'category_id', 'hist', 'latitude', 47.8, 'longitude', 13.05, 'quality_score', 2,
  'texts', '[{"language_code":"de","title":"E","body":"T","translation_status":"approved"},{"language_code":"en","title":"E","body":"T","translation_status":"approved"}]'::jsonb,
  'sources', '[{"position":1,"citation":"Q"}]'::jsonb), gen_random_uuid())::text, true);
select throws_ok($$ select public.publish_fact((current_setting('t.d')::jsonb #>> '{data,fact_id}')::bigint, 1, 'Test', gen_random_uuid()) $$,
  '23514', 'publication requires live city', 'in einer Stadt im Entwurf lässt sich nichts veröffentlichen');

select * from finish();
rollback;
