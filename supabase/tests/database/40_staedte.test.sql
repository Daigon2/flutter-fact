-- Öffentliche Städteliste public.cities (P12): Form, Leser, Sichtbarkeit,
-- Koordinaten und Namensrückfall.
--
-- Die Teststädte entstehen nur in dieser Transaktion und verschwinden mit dem
-- rollback am Ende. Ihre Slugs beginnen mit "pgtap-", damit sie nie mit dem
-- Seed kollidieren.

begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

insert into app.cities (slug, country_code, timezone, center, status) values
  ('pgtap-live', 'IT', 'Europe/Rome', 'SRID=4326;POINT(12.4822 41.8960)'::extensions.geography, 'live'),
  ('pgtap-nur-en', 'IT', 'Europe/Rome', 'SRID=4326;POINT(11.3426 44.4938)'::extensions.geography, 'live'),
  ('pgtap-ohne-namen', 'AT', 'Europe/Vienna', null, 'live'),
  ('pgtap-entwurf', 'AT', 'Europe/Vienna', 'SRID=4326;POINT(13.0550 47.8095)'::extensions.geography, 'draft'),
  ('pgtap-archiv', 'AT', 'Europe/Vienna', 'SRID=4326;POINT(16.3738 48.2082)'::extensions.geography, 'archived');
insert into app.city_texts (city_id, language_code, name)
select c.id, v.lang, v.name
  from (values ('pgtap-live', 'de', 'Teststadt Süd'), ('pgtap-live', 'en', 'Test City South'),
               ('pgtap-nur-en', 'en', 'English Only'),
               ('pgtap-entwurf', 'de', 'Entwurfsstadt'), ('pgtap-archiv', 'de', 'Archivstadt')) v(slug, lang, name)
  join app.cities c on c.slug = v.slug;

-- 1 und 2: Spalten in fester Reihenfolge, gelesen mit den Rechten des Lesers.
select results_eq(
  $$ select column_name::text collate "default" || ':' || data_type::text collate "default"
       from information_schema.columns
      where table_schema = 'public' and table_name = 'cities'
      order by ordinal_position $$,
  $$ values ('id:uuid'), ('slug:text'), ('name:text'), ('country_code:text'),
            ('lat:double precision'), ('lng:double precision'), ('_i18n:jsonb') $$,
  'public.cities: genau sieben Spalten in fester Reihenfolge'
);
select ok(
  (select coalesce('security_invoker=true' = any(c.reloptions), false)
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relname = 'cities'),
  'public.cities ist security_invoker'
);

-- 3 bis 5: anon und authenticated lesen, niemand von beiden schreibt.
select ok(has_table_privilege('anon', 'public.cities', 'select'), 'anon liest public.cities');
select ok(has_table_privilege('authenticated', 'public.cities', 'select'), 'authenticated liest public.cities');
select is_empty(
  $$ select r || ':' || p
       from unnest(array['anon', 'authenticated']) r,
            unnest(array['insert', 'update', 'delete', 'truncate']) p
      where has_table_privilege(r, 'public.cities', p) $$,
  'weder anon noch authenticated hat ein Schreibrecht auf public.cities'
);

-- 6: auch ohne RLS (Besitzer) zeigt die View nur live, wie public.facts.
select is(
  (select count(*)::int from public.cities where slug in ('pgtap-entwurf', 'pgtap-archiv')),
  0, 'die View filtert selbst auf live, nicht nur die Policy'
);

set local role anon;
-- 7 und 8: sichtbar ist nur, was live ist.
select results_eq(
  $$ select slug collate "default" from public.cities where slug like 'pgtap-%' order by slug collate "C" $$,
  $$ values ('pgtap-live'), ('pgtap-nur-en'), ('pgtap-ohne-namen') $$,
  'anon sieht genau die Städte mit Status live'
);
select is(
  (select count(*)::int from public.cities where slug in ('pgtap-entwurf', 'pgtap-archiv')),
  0, 'anon sieht weder Entwurf noch Archiv'
);

-- 9 bis 13: Werte. Breite und Länge dürfen nicht vertauscht sein.
select is((select name from public.cities where slug = 'pgtap-live'), 'Teststadt Süd', 'name ist der deutsche Name');
select is(
  (select _i18n from public.cities where slug = 'pgtap-live'),
  '{"de": {"name": "Teststadt Süd"}, "en": {"name": "Test City South"}}'::jsonb,
  '_i18n trägt jede Sprache, in der Form von public.facts'
);
select is((select lat from public.cities where slug = 'pgtap-live'), 41.8960::double precision, 'lat ist die Breite');
select is((select lng from public.cities where slug = 'pgtap-live'), 12.4822::double precision, 'lng ist die Länge');
select is((select country_code from public.cities where slug = 'pgtap-live'), 'IT', 'country_code kommt mit');

-- 14 bis 16: Namensrückfall. Eine live geschaltete Stadt verschwindet nicht,
-- nur weil ein Text fehlt, und name ist nie null.
select is((select name from public.cities where slug = 'pgtap-nur-en'), 'English Only', 'ohne deutschen Namen gilt der englische');
select is((select name from public.cities where slug = 'pgtap-ohne-namen'), 'pgtap-ohne-namen', 'ohne jeden Namen gilt der Slug');
select is((select _i18n from public.cities where slug = 'pgtap-ohne-namen'), '{}'::jsonb, 'ohne Texte ist _i18n leer und nicht null');

-- 17: eine Stadt ohne Mittelpunkt bleibt in der Liste, ohne erfundene Null.
select ok(
  (select lat is null and lng is null from public.cities where slug = 'pgtap-ohne-namen'),
  'ohne Mittelpunkt sind lat und lng null'
);

-- 18: schreiben scheitert an den Rechten.
select throws_ok(
  $$ update public.cities set name = 'X' where slug = 'pgtap-live' $$,
  null, null, 'anon kann über die View nicht schreiben'
);
reset role;

-- 19 und 20: ein angemeldeter Nutzer sieht dasselbe.
set local role authenticated;
select is(
  (select count(*)::int from public.cities where slug in ('pgtap-entwurf', 'pgtap-archiv')),
  0, 'authenticated sieht weder Entwurf noch Archiv'
);
select is(
  (select count(*)::int from public.cities where slug like 'pgtap-%'),
  3, 'authenticated sieht die drei live geschalteten Städte'
);
reset role;

-- 21: jede Stadt, auf die public.facts zeigt, steht in public.cities. Daran
-- hängt die App: sie findet zu city_id eines Fakts den Namen in der Liste.
select is_empty(
  $$ select f.city_id from public.facts f
      where not exists (select 1 from public.cities c where c.id = f.city_id) $$,
  'jeder veröffentlichte Fakt findet seine Stadt in public.cities'
);

select * from finish();
rollback;
