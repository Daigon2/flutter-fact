-- Sammeln über collect_fact: Belohnung, Idempotenz, Messregeln, Rechte.
--
-- Braucht einen veröffentlichten Fakt mit Ort, den der Seed liefert. Zwei
-- Testkonten entstehen nur in dieser Transaktion und verschwinden mit dem
-- rollback am Ende.

begin;
create extension if not exists pgtap with schema extensions;
select plan(32);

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

-- Erst ohne Netz notiert, dann vor Ort gesammelt (P04b, Nr. 10). Konto B hat
-- hier noch keine Buchung.
create function pg_temp.collect(p_operation uuid) returns jsonb language sql as $$
  select public.collect_fact(current_setting('t.fact')::bigint, current_setting('t.lat')::float8,
    current_setting('t.lng')::float8, 10, clock_timestamp(), p_operation) -> 'data'
$$;
select is(
  public.record_offline_collection(current_setting('t.fact')::bigint,
    'bbbbbbbb-0000-4000-8000-000000000001') -> 'data' ->> 'rewarded',
  'false', 'die Notiz ohne Netz zahlt nichts'
);
select results_eq(
  $$ select origin, confirmed_at is null, (select coin_balance from public.wallet_balance) from public.collected_facts $$,
  $$ values ('offline_note'::text, true, 0::bigint) $$,
  'sie steht unbestätigt in der Sammlung, das Guthaben bleibt 0'
);
select set_config('t.b1', pg_temp.collect('bbbbbbbb-0000-4000-8000-000000000002')::text, true);
select results_eq(
  $$ select d ->> 'rewarded', (d ->> 'credited_coins')::int, (d ->> 'credited_xp')::int, (d ->> 'credited_score')::int
       from (select current_setting('t.b1')::jsonb d) x $$,
  $$ values ('true', 50, 10, 10) $$,
  'das Sammeln danach zahlt die ganze Belohnung'
);
select is(
  public.record_offline_collection(current_setting('t.fact')::bigint, gen_random_uuid()) #>> '{data,origin}',
  'online_discovery', 'eine verspätete zweite Notiz macht die Bestätigung nicht rückgängig'
);
select is(
  public.record_offline_collection(current_setting('t.fact')::bigint,
    'bbbbbbbb-0000-4000-8000-000000000001') -> 'data' ->> 'origin',
  'offline_note', 'die wiederholte erste Notiz bekommt ihre alte Antwort'
);
select is(
  pg_temp.collect(gen_random_uuid()) ->> 'credited_coins',
  '0', 'noch einmal sammeln zahlt nichts'
);
select results_eq(
  $$ select origin, confirmed_at is not null from public.collected_facts $$,
  $$ values ('online_discovery'::text, true) $$,
  'es bleibt bei einer Zeile, und die ist bestätigt'
);
select results_eq(
  $$ select coin_balance, xp, score from public.wallet_balance join public.progress_totals using (user_id) $$,
  $$ values (50::bigint, 10::bigint, 10::bigint) $$,
  'Münzen, XP und Punkte sind genau einmal gutgeschrieben'
);
reset role;
select results_eq(
  $$ select (select count(*) from private.reward_claims where user_id = u.id),
            (select count(*) from private.wallet_entries where user_id = u.id),
            (select count(*) from private.progress_entries where user_id = u.id)
       from (values ('22222222-2222-4222-8222-222222222222'::uuid)) u(id) $$,
  $$ values (1::bigint, 1::bigint, 1::bigint) $$,
  'ein Anspruch und je eine Buchung in beiden Journalen'
);

-- Merken (P04b, Nr. 11): nur, was öffentlich ist. Ein Entwurf in einer
-- öffentlichen Stadt und ein veröffentlichter Fakt in einer Entwurfsstadt.
with c as (
  insert into app.cities (slug, country_code, timezone, status)
  values ('pgtap-entwurf', 'AT', 'Europe/Vienna', 'live') returning id
), f as (
  insert into app.facts (city_id, category_id, location, quality_score, origin, default_language)
  select v.city_id, f.category_id, f.location, 2, 'editorial', 'de'
    from app.facts f, lateral (values (f.city_id), ((select id from c))) v(city_id)
   where f.id = current_setting('t.fact')::bigint
  returning id, city_id
)
select set_config(case when f.city_id = c.id then 't.draft_city' else 't.draft' end, f.id::text, true) from f, c;
insert into app.city_texts (city_id, language_code, name)
select id, l, 'Entwurfsstadt' from app.cities, unnest(array['de', 'en']) l where slug = 'pgtap-entwurf';
insert into app.fact_sources (fact_id, position, citation)
values (current_setting('t.draft_city')::bigint, 1, 'Testquelle');
insert into app.fact_texts (fact_id, language_code, title, body, translation_status)
select current_setting('t.draft_city')::bigint, l, 'Titel', 'Text', 'approved' from unnest(array['de', 'en']) l;
update app.facts set status = 'published', published_revision = 1, published_at = now()
 where id = current_setting('t.draft_city')::bigint;
update app.cities set status = 'draft' where slug = 'pgtap-entwurf';

set local role authenticated;
select throws_ok(
  $$ select public.set_saved(current_setting('t.draft')::bigint, true, gen_random_uuid()) $$,
  '22023', 'published fact required', 'einen Entwurf kann man nicht merken'
);
select throws_ok(
  $$ select public.set_saved(current_setting('t.draft_city')::bigint, true, gen_random_uuid()) $$,
  '22023', 'published fact required', 'einen Fakt in einer Entwurfsstadt auch nicht'
);
select throws_ok(
  $$ select public.set_saved(-1, true, gen_random_uuid()) $$,
  '22023', 'published fact required', 'ein unbekannter Fakt klingt genauso wie ein Entwurf'
);
select is((select count(*) from public.saved_facts), 0::bigint, 'nichts davon steht in der Merkliste');
select lives_ok(
  $$ select public.set_saved(current_setting('t.fact')::bigint, true, gen_random_uuid()) from generate_series(1, 2) $$,
  'einen öffentlichen Fakt merken geht, auch zweimal'
);
select is((select array_agg(fact_id) from public.saved_facts), array[current_setting('t.fact')::bigint],
  'er steht genau einmal da');
reset role;
update app.cities set status = 'archived'
 where id = (select city_id from app.facts where id = current_setting('t.fact')::bigint);
set local role authenticated;
select lives_ok(
  $$ select public.set_saved(current_setting('t.fact')::bigint, false, gen_random_uuid()) $$,
  'ist die Stadt später nicht mehr öffentlich, kann man ihn trotzdem loswerden'
);
select is((select count(*) from public.saved_facts), 0::bigint, 'und er ist weg');

reset role;
select * from finish();
rollback;
