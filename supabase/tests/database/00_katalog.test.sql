-- Katalog-Zusicherungen: die Form des Vertrags zwischen App und Datenbank.
--
-- Diese Tests lesen nur den Katalog. Sie halten fest, was am 15.12.2026 live
-- gemessen wurde (Projekt ulnhwlynoecztcykbqtj, nur lesend abgefragt), damit
-- eine spätere Migration es nicht unbemerkt aufweicht. Wer bewusst eine
-- Funktion für anon freigibt, ergänzt die Positivliste hier im selben PR.

begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

-- 1. Jede Tabelle in app und private steht unter RLS.
select is_empty(
  $$ select n.nspname || '.' || c.relname
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname in ('app', 'private')
        and c.relkind = 'r'
        and not c.relrowsecurity $$,
  'jede Tabelle in app und private hat RLS'
);

-- 2. In public liegen keine Tabellen, nur Views und Funktionen als Vertrag.
select is_empty(
  $$ select c.relname
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind = 'r' $$,
  'public enthält keine Tabellen'
);

-- 3. Keine Funktion in public läuft mit den Rechten ihres Besitzers.
select is_empty(
  $$ select p.proname
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.prosecdef $$,
  'keine SECURITY-DEFINER-Funktion in public'
);

-- 4. anon darf genau diese Funktionen in public ausführen.
select results_eq(
  $$ select distinct p.proname::text collate "default"
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public'
        and has_function_privilege('anon', p.oid, 'execute')
      order by 1 $$,
  $$ values ('check_username'), ('get_daily_feed'), ('get_daily_story'), ('get_daily_today'),
            ('get_fact_media'), ('get_fact_picture_puzzles'), ('get_fact_puzzles'), ('get_fact_text'), ('get_leaderboard'),
            ('get_player_card'), ('get_ranking'), ('reveal_daily_guess') $$,
  'anon führt genau die zwölf öffentlichen Lesefunktionen aus (P22: Daily-Feed und Raten als Gast, P24: Rangliste je Stadt und Woche, P128: Bilder und Bildrätsel)'
);

-- 5. anon liest in public genau die Fakten, die Städteliste und die Vorlagen für Rundgänge.
select results_eq(
  $$ select c.relname::text collate "default"
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public'
        and c.relkind in ('r', 'v', 'm')
        and has_table_privilege('anon', c.oid, 'select')
      order by 1 $$,
  $$ values ('cities'), ('facts'), ('tour_routes'), ('tour_starts') $$,
  'anon liest in public nur cities, facts und die Vorlagen für Rundgänge (P125)'
);

-- 6. authenticated schreibt auf keine Relation in public ganzer Zeile nach.
--    (Spaltenrechte wie profiles.username zählen hier bewusst nicht.)
select is_empty(
  $$ select c.relname || ':' || pr
       from pg_class c
       join pg_namespace n on n.oid = c.relnamespace,
            unnest(array['insert', 'update', 'delete']) pr
      where n.nspname = 'public'
        and c.relkind in ('r', 'v')
        and has_table_privilege('authenticated', c.oid, pr) $$,
  'authenticated hat in public kein Tabellen-Schreibrecht'
);

-- 7. public.facts: genau diese Spalten, in dieser Reihenfolge, mit diesen Typen.
--    Der Mapper der App liest sie. Neue Spalten gehören ans Ende und hier dazu.
--    Gelesen als anon: information_schema zeigt nur, was der Leser sehen darf.
set local role anon;
select results_eq(
  $$ select c.column_name::text collate "default",
            format_type(a.atttypid, a.atttypmod) collate "default"
       from information_schema.columns c
       join pg_attribute a on a.attrelid = 'public.facts'::regclass and a.attname = c.column_name
      where c.table_schema = 'public' and c.table_name = 'facts'
      order by c.ordinal_position $$,
  $$ values ('id', 'bigint'), ('titel', 'text'), ('text', 'text'), ('text2', 'text'),
            ('text3', 'text'), ('text4', 'text'), ('ort', 'text'), ('kategorie', 'text'),
            ('quelle', 'text'), ('caption', 'text'), ('city', 'text'), ('city_slug', 'text'),
            ('city_id', 'uuid'), ('category_id', 'text'), ('genre', 'text'), ('zone', 'integer'),
            ('lat', 'double precision'), ('lng', 'double precision'), ('quality_score', 'smallint'),
            ('hero', 'text[]'), ('is_user_created', 'boolean'), ('is_approved', 'boolean'),
            ('version', 'bigint'), ('published_at', 'timestamp with time zone'),
            ('content_language', 'text'), ('is_language_fallback', 'boolean'), ('_i18n', 'jsonb'),
            ('puzzle_fit', 'jsonb'), ('hook', 'text'), ('next_hints', 'text[]'),
            ('is_mine', 'boolean'), ('author_name', 'text'), ('hint_media', 'jsonb') $$,
  'public.facts: genau dreiunddreißig Spalten in fester Reihenfolge'
);
reset role;

select * from finish();
rollback;
