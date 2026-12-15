-- Sammeln über collect_fact: Belohnung, Idempotenz, Messregeln, Rechte.
--
-- Braucht einen veröffentlichten Fakt mit Ort, den der Seed liefert. Zwei
-- Testkonten entstehen nur in dieser Transaktion und verschwinden mit dem
-- rollback am Ende.

begin;
create extension if not exists pgtap with schema extensions;
select plan(15);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
values
  ('00000000-0000-0000-0000-000000000000',
   '11111111-1111-4111-8111-111111111111', 'authenticated', 'authenticated',
   'a@test.local', now(), now(), false, '{}', '{}'),
  ('00000000-0000-0000-0000-000000000000',
   '22222222-2222-4222-8222-222222222222', 'authenticated', 'authenticated',
   'b@test.local', now(), now(), false, '{}', '{}');

select set_config('t.fact', id::text, true),
       set_config('t.lat', extensions.st_y(location::extensions.geometry)::text, true),
       set_config('t.lng', extensions.st_x(location::extensions.geometry)::text, true)
  from app.facts
 where status = 'published' and location is not null
 order by id
 limit 1;

-- anon darf nicht sammeln.
set local role anon;
select throws_ok(
  $$ select public.collect_fact(current_setting('t.fact')::bigint,
       current_setting('t.lat')::float8, current_setting('t.lng')::float8,
       10, now(), gen_random_uuid()) $$,
  '42501', null, 'anon kann collect_fact nicht ausführen'
);
reset role;

-- Ein anonymes Konto (Gast) sammelt nicht auf dem Server.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated","is_anonymous":true}', true);
select throws_ok(
  $$ select public.collect_fact(current_setting('t.fact')::bigint,
       current_setting('t.lat')::float8, current_setting('t.lng')::float8,
       10, now(), gen_random_uuid()) $$,
  '42501', null, 'ein Gastkonto sammelt nicht auf dem Server'
);

-- Registriertes Konto A.
select set_config('request.jwt.claims',
  '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated","is_anonymous":false}', true);

select throws_ok(
  $$ select public.collect_fact(current_setting('t.fact')::bigint,
       current_setting('t.lat')::float8 + 52.0 / 111320,
       current_setting('t.lng')::float8, 10, now(), gen_random_uuid()) $$,
  '22023', null, 'aus 52 m wird nicht gesammelt'
);
select throws_ok(
  $$ select public.collect_fact(current_setting('t.fact')::bigint,
       current_setting('t.lat')::float8, current_setting('t.lng')::float8,
       31, now(), gen_random_uuid()) $$,
  '22023', null, 'GPS-Genauigkeit 31 m reicht nicht'
);
select throws_ok(
  $$ select public.collect_fact(current_setting('t.fact')::bigint,
       current_setting('t.lat')::float8, current_setting('t.lng')::float8,
       10, now() - interval '31 seconds', gen_random_uuid()) $$,
  '22023', null, 'eine 31 Sekunden alte Messung reicht nicht'
);

select set_config('t.first',
  public.collect_fact(current_setting('t.fact')::bigint,
    current_setting('t.lat')::float8 + 40.0 / 111320,
    current_setting('t.lng')::float8, 10, now(),
    'aaaaaaaa-0000-4000-8000-000000000001')::text, true);

select is((current_setting('t.first')::jsonb #>> '{data,rewarded}')::boolean,
  true, 'das erste Sammeln aus 40 m wird belohnt');
select is((current_setting('t.first')::jsonb #>> '{data,credited_coins}')::int,
  50, 'die Belohnung kommt aus der Regel: 50 Münzen');

select is(
  public.collect_fact(current_setting('t.fact')::bigint,
    current_setting('t.lat')::float8 + 40.0 / 111320,
    current_setting('t.lng')::float8, 10,
    (current_setting('t.first')::jsonb #>> '{data,confirmed_at}')::timestamptz,
    'aaaaaaaa-0000-4000-8000-000000000099') #>> '{data,already_claimed}',
  'true', 'ein zweites Sammeln desselben Fakts zahlt nicht noch einmal'
);

select throws_ok(
  $$ select public.collect_fact(current_setting('t.fact')::bigint,
       current_setting('t.lat')::float8, current_setting('t.lng')::float8,
       5, now(), 'aaaaaaaa-0000-4000-8000-000000000001') $$,
  '22023', null, 'dieselbe Operation mit anderer Nutzlast wird abgelehnt'
);

select is(
  (select coin_balance from public.wallet_balance),
  50::bigint, 'der Kontostand steht nach zwei Versuchen bei 50'
);

select is(
  (select count(*) from public.collected_facts),
  1::bigint, 'Konto A sieht genau seinen einen gesammelten Fakt'
);

-- Konto B sieht nichts von A.
select set_config('request.jwt.claims',
  '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated","is_anonymous":false}', true);
select is(
  (select count(*) from public.collected_facts),
  0::bigint, 'Konto B sieht die Sammlung von A nicht'
);
-- Die View ist profiles left join wallet_balances: jedes Konto sieht immer
-- genau seine eigene Zeile, ohne Buchung mit 0.
select results_eq(
  $$ select user_id::text, coin_balance from public.wallet_balance $$,
  $$ values ('22222222-2222-4222-8222-222222222222', 0::bigint) $$,
  'Konto B sieht nur den eigenen Kontostand, und der steht bei 0'
);

-- Direkt schreiben geht an keiner Stelle.
select throws_ok(
  $$ insert into app.collected_facts (user_id, fact_id, first_recorded_at,
       confirmed_at, origin)
     values ('22222222-2222-4222-8222-222222222222',
       current_setting('t.fact')::bigint, now(), now(), 'online_discovery') $$,
  '42501', null, 'authenticated schreibt nicht direkt in app.collected_facts'
);
select throws_ok(
  $$ select * from private.reward_claims $$,
  '42501', null, 'authenticated liest das Belohnungsjournal nicht'
);

reset role;
select * from finish();
rollback;
