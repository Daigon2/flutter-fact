-- Katalog-Zusicherungen: die Form des Vertrags zwischen App und Datenbank.
--
-- Diese Tests lesen nur den Katalog. Sie halten fest, was am 15.12.2026 live
-- gemessen wurde (Projekt ulnhwlynoecztcykbqtj, nur lesend abgefragt), damit
-- eine spätere Migration es nicht unbemerkt aufweicht. Wer bewusst eine
-- Funktion für anon freigibt, ergänzt die Positivliste hier im selben PR.

begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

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
  $$ values ('check_username'), ('get_daily_story'), ('get_daily_today'),
            ('get_fact_puzzles'), ('get_fact_text'), ('get_leaderboard'),
            ('get_player_card') $$,
  'anon führt genau die sieben öffentlichen Lesefunktionen aus'
);

-- 5. anon liest in public genau die Fakten und die Städteliste.
select results_eq(
  $$ select c.relname::text collate "default"
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public'
        and c.relkind in ('r', 'v', 'm')
        and has_table_privilege('anon', c.oid, 'select')
      order by 1 $$,
  $$ values ('cities'), ('facts') $$,
  'anon liest in public nur cities und facts'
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

select * from finish();
rollback;
