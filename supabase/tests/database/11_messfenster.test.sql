-- Das Messfenster von collect_fact, an seinen Grenzen (P77, D13).
--
-- Der Vertrag bleibt p_measured_at, die Zeit des Fix selbst
-- (docs/rebuild/p77-messalter.md). Geprüft wird die Regel, die
-- collect_fact mit der Serveruhr als Eingangszeit aufruft:
-- private.check_collection_measurement. Mit fester Eingangszeit lassen sich
-- die Grenzen auf die Millisekunde prüfen, ohne dass etwas gebucht wird.
-- 10_sammeln.test.sql prüft daneben den Weg über collect_fact (31 s alt).

begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

select set_config('t.received', '2026-12-22 12:00:00+00', true);

-- Die Regel ist für jede Rolle gesperrt, auch für postgres; aufrufen darf
-- sie nur ihr Eigentümer, unter dem auch collect_fact läuft.
set local role fact_runtime;

select lives_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       current_setting('t.received')::timestamptz,
       current_setting('t.received')::timestamptz) $$,
  'eine Messung im Moment des Eingangs gilt'
);
select lives_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       current_setting('t.received')::timestamptz - interval '30 seconds',
       current_setting('t.received')::timestamptz) $$,
  'genau 30 Sekunden alt gilt noch'
);
select throws_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       current_setting('t.received')::timestamptz - interval '30.001 seconds',
       current_setting('t.received')::timestamptz) $$,
  '22023', null, '30,001 Sekunden alt gilt nicht mehr'
);
select lives_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       current_setting('t.received')::timestamptz + interval '5 seconds',
       current_setting('t.received')::timestamptz) $$,
  '5 Sekunden in der Zukunft gelten noch (Uhrenabweichung)'
);
select throws_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       current_setting('t.received')::timestamptz + interval '5.001 seconds',
       current_setting('t.received')::timestamptz) $$,
  '22023', null, '5,001 Sekunden in der Zukunft gelten nicht'
);
select throws_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       current_setting('t.received')::timestamptz - interval '1 minute',
       current_setting('t.received')::timestamptz) $$,
  '22023', null, 'eine Minute alt (Uhr eine Minute vor) gilt nicht'
);
select throws_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10, null,
       current_setting('t.received')::timestamptz) $$,
  '22023', null, 'ohne Messzeit gilt eine Messung nie als frisch'
);
select throws_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       'infinity'::timestamptz, current_setting('t.received')::timestamptz) $$,
  '22023', null, 'eine unendliche Messzeit gilt nicht'
);
select throws_ok(
  $$ select private.check_collection_measurement(48.1, 11.5, 10,
       '-infinity'::timestamptz, current_setting('t.received')::timestamptz) $$,
  '22023', null, 'eine minus unendliche Messzeit gilt nicht'
);
reset role;

-- Ein Client, der keine Messzeit schickt, findet keine Fassung von
-- collect_fact, die ohne sie auskommt: kein Standardwert, keine Überladung.
select is(
  (select count(*)::int from pg_catalog.pg_proc p
     join pg_catalog.pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'collect_fact'
      and (p.pronargdefaults > 0
           or not ('p_measured_at' = any(coalesce(p.proargnames, '{}'::text[]))))),
  0, 'jede Fassung von public.collect_fact verlangt p_measured_at ohne Standardwert'
);

select * from finish();
rollback;
