-- set_account_preferences (P04b, Nr. 16): nur das eigene Konto, nur gültige
-- Werte, nur mit Konto. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a1600000-0000-4000-8000-00000000000a', 'p04b-a@test.local'),
               ('a1600000-0000-4000-8000-00000000000b', 'p04b-b@test.local')) u(id, mail);
with c as (
  insert into app.cities (slug, country_code, timezone, status)
  values ('pgtap-live', 'AT', 'Europe/Vienna', 'live'), ('pgtap-entwurf', 'AT', 'Europe/Vienna', 'draft')
  returning id, status
)
select set_config('t.' || status, id::text, true) from c;

create function pg_temp.login(p_user text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role',
    'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
create function pg_temp.save(p_language text, p_city text, p_version bigint, p_operation uuid default gen_random_uuid())
returns jsonb language sql as $$
  select public.set_account_preferences(p_language, p_city::uuid, p_version, p_operation)
$$;
create function pg_temp.prefs(p_language text, p_city text, p_version bigint) returns jsonb language sql as $$
  select jsonb_build_object('content_language', p_language, 'hometown_city_id', p_city, 'version', p_version)
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- Ohne Konto -------------------------------------------------------------------
set local role anon;
select throws_ok($$ select pg_temp.save('en', null, 1) $$, '42501', null, 'anon speichert keine Einstellungen');
select throws_ok($$ select public.get_account_preferences() $$, '42501', null, 'anon liest keine');
reset role;
set local role authenticated;
select pg_temp.login('a1600000-0000-4000-8000-00000000000a', true);
select throws_ok($$ select pg_temp.save('en', null, 1) $$, '42501', 'registered account required', 'ein Gastkonto speichert keine');

-- Das eigene Konto ---------------------------------------------------------------
select pg_temp.login('a1600000-0000-4000-8000-00000000000a');
select is(public.get_account_preferences(), pg_temp.prefs(null, null, 1), 'ein neues Konto hat noch nichts gewählt');
select set_config('t.first', pg_temp.save('en', current_setting('t.live'), 1, 'a1600000-0000-4000-8000-000000000001')::text, true);
select is(current_setting('t.first')::jsonb ->> 'entity_version', '2', 'Speichern meldet die neue Version');
select is(public.get_account_preferences(), pg_temp.prefs('en', current_setting('t.live'), 2), 'Sprache und Stadt stehen da');
select is(pg_temp.save('en', current_setting('t.live'), 1, 'a1600000-0000-4000-8000-000000000001')::text,
  current_setting('t.first'), 'die wiederholte Operation bekommt dieselbe Antwort');
select throws_ok(
  $$ select pg_temp.save('de', current_setting('t.live'), 1, 'a1600000-0000-4000-8000-000000000001') $$,
  '22023', 'operation_id payload conflict', 'dieselbe Operation mit anderen Werten nicht');

-- Ungültige Werte ------------------------------------------------------------------
select throws_ok(format('select pg_temp.save(%L, null, 2)', l), '22023', 'supported language or NULL required',
    format('Sprache „%s“ wird abgelehnt', l))
  from unnest(array['it', 'DE', '']) l;
select throws_ok($$ select pg_temp.save('de', current_setting('t.draft'), 2) $$, '22023', 'selectable city or NULL required',
  'eine Entwurfsstadt ist nicht wählbar');
select throws_ok($$ select pg_temp.save('de', gen_random_uuid()::text, 2) $$, '22023', 'selectable city or NULL required',
  'eine unbekannte Stadt klingt genauso');
select throws_ok($$ select pg_temp.save('de', null, 1) $$, '40001', null, 'eine veraltete Version überschreibt nichts');
select throws_ok($$ select pg_temp.save('de', null, null) $$, '40001', null, 'eine fehlende auch nicht');
select throws_ok($$ select pg_temp.save('de', null, 2, null) $$, '22023', 'operation_id required', 'ohne Operation geht nichts');
select throws_ok($$ update app.account_preferences set content_language = 'de' $$, '42501', null, 'an der Funktion vorbei schreibt niemand');
select is(public.get_account_preferences(), pg_temp.prefs('en', current_setting('t.live'), 2), 'nach allen Ablehnungen steht alles wie vorher');

-- Ein anderes Konto ------------------------------------------------------------------
select pg_temp.login('a1600000-0000-4000-8000-00000000000b');
select is(public.get_account_preferences(), pg_temp.prefs(null, null, 1), 'B sieht die Einstellungen von A nicht');
select is((select array_agg(user_id::text) from app.account_preferences), array['a1600000-0000-4000-8000-00000000000b'],
  'auch in der Tabelle sieht B nur die eigene Zeile');
select lives_ok($$ select pg_temp.save('de', null, 1) $$, 'B speichert die eigenen');
select is(public.get_account_preferences(), pg_temp.prefs('de', null, 2), 'und bekommt sie zurück');
select pg_temp.login('a1600000-0000-4000-8000-00000000000a');
select is(public.get_account_preferences(), pg_temp.prefs('en', current_setting('t.live'), 2), 'die von A sind unverändert');
select pg_temp.save(null, null, 2);
select is(public.get_account_preferences(), pg_temp.prefs(null, null, 3), 'null nimmt eine Wahl wieder zurück');

reset role;
select * from finish();
rollback;
