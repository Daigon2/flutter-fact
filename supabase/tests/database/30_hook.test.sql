-- Hook des Ballon-Tipps (P28): Spalte, Längenregel, View und Lesegrenzen.
--
-- Die Obergrenze kommt aus dem Linter der Faktenpipeline
-- (`04_Datenpipeline/scripts/lint_facts.py`, HOOK_MAX_CHARS 60 als Fehler,
-- HOOK_MIN_CHARS 25 nur als Warnung, gemessen nach `strip()`). Die
-- Datenbank prüft 1 bis 60; die endgültige Länge ist laut J8 offen.
-- Zwei Testfakten entstehen nur in dieser Transaktion und verschwinden mit
-- dem rollback am Ende. Stadt und Kategorie liefert der Seed.

begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

-- Fakt A: Deutsch und Englisch freigegeben, beide mit Hook.
-- Fakt B: Deutsch und Englisch freigegeben, Italienisch nur Entwurf.
with f as (
  insert into app.facts (city_id, category_id, location, quality_score, origin, default_language)
  values ((select id from app.cities where slug = 'muenchen'), 'hist',
          'SRID=4326;POINT(11.5800 48.1400)'::extensions.geography, 2, 'editorial', 'de')
  returning id
)
select set_config('t.a', id::text, true) from f;
with f as (
  insert into app.facts (city_id, category_id, location, quality_score, origin, default_language)
  values ((select id from app.cities where slug = 'muenchen'), 'hist',
          'SRID=4326;POINT(11.5810 48.1410)'::extensions.geography, 2, 'editorial', 'de')
  returning id
)
select set_config('t.b', id::text, true) from f;
insert into app.fact_sources (fact_id, position, citation)
values (current_setting('t.a')::bigint, 1, 'Testquelle A'),
       (current_setting('t.b')::bigint, 1, 'Testquelle B');

-- 1 bis 3: die Spalte gibt es, als Text, und sie darf leer bleiben.
select has_column('app', 'fact_texts', 'hook', 'app.fact_texts hat eine Spalte hook');
select col_type_is('app', 'fact_texts', 'hook', 'text', 'hook ist text');
select col_is_null('app', 'fact_texts', 'hook', 'hook ist nullable, Fakten ohne Hook bleiben gültig');

-- 4 bis 9: die Datenbank ist die harte Grenze, 1 bis 60 Zeichen nach dem
-- Trimmen. Unter 25 warnt der Linter nur, also scheitert so ein Hook hier
-- nicht (die endgültige Länge ist laut J8 offen).
select throws_ok(
  format($$ insert into app.fact_texts (fact_id, language_code, title, body, hook, translation_status)
            values (%s, 'de', 'Titel', 'Text', repeat('a', 61), 'approved') $$, current_setting('t.a')),
  '23514', null, 'ein Hook mit 61 Zeichen ist zu lang'
);
select throws_ok(
  format($$ insert into app.fact_texts (fact_id, language_code, title, body, hook, translation_status)
            values (%s, 'de', 'Titel', 'Text', '', 'approved') $$, current_setting('t.a')),
  '23514', null, 'ein leerer Hook ist kein Hook, dafür gibt es null'
);
select throws_ok(
  format($$ insert into app.fact_texts (fact_id, language_code, title, body, hook, translation_status)
            values (%s, 'de', 'Titel', 'Text', E'  \t\n ', 'approved') $$, current_setting('t.a')),
  '23514', null, 'ein Hook nur aus Leerraum ist kein Hook, wie strip() im Linter'
);
select lives_ok(
  format($$ insert into app.fact_texts (fact_id, language_code, title, body, hook, translation_status)
            values (%s, 'de', 'Titel', 'Text', repeat('a', 24), 'approved') $$, current_setting('t.a')),
  'ein Hook mit 24 Zeichen geht durch, der Linter warnt da nur'
);
-- 60 Umlaute sind 120 Bytes: gezählt werden Zeichen, nicht Bytes.
select lives_ok(
  format($$ insert into app.fact_texts (fact_id, language_code, title, body, hook, translation_status)
            values (%s, 'en', 'Title', 'Body', repeat('ü', 60), 'approved') $$, current_setting('t.a')),
  'ein Hook mit genau 60 Umlauten geht durch'
);
select throws_ok(
  format($$ update app.fact_texts set hook = repeat('ü', 61)
             where fact_id = %s and language_code = 'en' $$, current_setting('t.a')),
  '23514', null, '61 Umlaute sind zu lang'
);

update app.fact_texts set hook = 'Hier stand einst das höchste Bierzelt der Stadt.'
 where fact_id = current_setting('t.a')::bigint and language_code = 'de';
update app.fact_texts set hook = 'The tallest beer tent in town once stood right here.'
 where fact_id = current_setting('t.a')::bigint and language_code = 'en';

-- 10: Dairens Regel in validate_fact gilt auch für den Hook. Hat Deutsch
-- einen, muss eine freigegebene Übersetzung auch einen haben.
update app.fact_texts set hook = null
 where fact_id = current_setting('t.a')::bigint and language_code = 'en';
select throws_ok(
  format($$ update app.facts set status = 'published', published_revision = 1, published_at = now()
             where id = %s $$, current_setting('t.a')),
  '23514', 'approved translation must cover all populated German base fields',
  'deutscher Hook ohne englischen Hook blockiert die Veröffentlichung'
);
update app.fact_texts set hook = 'The tallest beer tent in town once stood right here.'
 where fact_id = current_setting('t.a')::bigint and language_code = 'en';

-- 11 und 12: die View hängt hook hinten an, die 28 alten Spalten stehen
-- unverändert an ihrer Stelle, und sie läuft weiter mit den Rechten des Lesers.
select results_eq(
  $$ select column_name::text collate "default"
       from information_schema.columns
      where table_schema = 'public' and table_name = 'facts'
      order by ordinal_position $$,
  $$ values ('id'), ('titel'), ('text'), ('text2'), ('text3'), ('text4'), ('ort'),
            ('kategorie'), ('quelle'), ('caption'), ('city'), ('city_slug'), ('city_id'),
            ('category_id'), ('genre'), ('zone'), ('lat'), ('lng'), ('quality_score'),
            ('hero'), ('is_user_created'), ('is_approved'), ('version'), ('published_at'),
            ('content_language'), ('is_language_fallback'), ('_i18n'), ('puzzle_fit'),
            ('hook'), ('next_hints'), ('is_mine'), ('author_name'), ('hint_media') $$,
  'public.facts: 28 alte Spalten in alter Reihenfolge, hook als 29., next_hints als 30. (P52), is_mine und author_name dahinter (P108), hint_media am Ende (P128)'
);
select ok(
  (select coalesce('security_invoker=true' = any(c.reloptions), false)
     from pg_class c where c.oid = 'public.facts'::regclass),
  'public.facts bleibt security_invoker'
);

-- 13: lesen dürfen weiter genau anon und authenticated.
select ok(
  has_table_privilege('anon', 'public.facts', 'select')
  and has_table_privilege('authenticated', 'public.facts', 'select'),
  'anon und authenticated lesen public.facts weiter'
);

-- 14 und 15: ein Entwurf bleibt samt Hook unsichtbar.
set local role anon;
select is(
  (select count(*)::int from public.facts where id = current_setting('t.a')::bigint),
  0, 'anon sieht den Entwurf nicht'
);
reset role;
set local role authenticated;
select is(
  (select count(*)::int from public.facts where id = current_setting('t.a')::bigint),
  0, 'authenticated sieht den Entwurf nicht'
);
reset role;

-- 16: veröffentlichen geht, wenn beide Sprachen ihren Hook haben.
select lives_ok(
  format($$ update app.facts set status = 'published', published_revision = 1, published_at = now()
             where id = %s $$, current_setting('t.a')),
  'mit Hook in beiden Sprachen lässt sich der Fakt veröffentlichen'
);

-- Fakt B: beide Grundsprachen freigegeben (E8), Italienisch nur Entwurf.
insert into app.fact_texts (fact_id, language_code, title, body, hook, translation_status)
values (current_setting('t.b')::bigint, 'de', 'Titel B', 'Text B',
        'Unter diesem Pflaster liegt ein vergessener Bach.', 'approved'),
       (current_setting('t.b')::bigint, 'en', 'Title B', 'Body B',
        'A forgotten stream runs beneath these cobbles.', 'approved'),
       (current_setting('t.b')::bigint, 'it', 'Titolo B', 'Testo B',
        'Sotto queste pietre scorre un ruscello dimenticato.', 'draft');
update app.facts set status = 'published', published_revision = 1, published_at = now()
 where id = current_setting('t.b')::bigint;

-- 17 bis 19: anon liest den Hook flach (Deutsch) und in _i18n (Englisch),
-- eine Übersetzung im Entwurf aber nicht.
set local role anon;
select is(
  (select hook from public.facts where id = current_setting('t.a')::bigint),
  'Hier stand einst das höchste Bierzelt der Stadt.',
  'public.facts.hook trägt den deutschen Hook'
);
select is(
  (select _i18n -> 'en' ->> 'hook' from public.facts where id = current_setting('t.a')::bigint),
  'The tallest beer tent in town once stood right here.',
  '_i18n.en.hook trägt den englischen Hook'
);
select is(
  (select _i18n ? 'it' from public.facts where id = current_setting('t.b')::bigint),
  false,
  'eine Übersetzung im Entwurf erscheint auch mit Hook nicht in _i18n'
);

-- 20: anon liest weiter genau die veröffentlichten Fakten, nicht mehr.
reset role;
select set_config('t.published',
  (select count(*) from app.facts f join app.cities c on c.id = f.city_id and c.status = 'live'
    where f.status = 'published')::text, true);
set local role anon;
select is(
  (select count(*)::int from public.facts),
  current_setting('t.published')::int,
  'anon liest genau die veröffentlichten Fakten'
);
reset role;

select * from finish();
rollback;
