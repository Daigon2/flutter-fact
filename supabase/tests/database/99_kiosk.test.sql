-- Kiosk und Level-Münzen (P44a): get_kiosk, buy_cosmetic_item,
-- get_my_level_rewards und die Zahlung beim Aufstieg. Rechte, Serverpreis,
-- Guthaben, einmal zahlen, Wiederholung, fremde Konten, Nachzahlung.
--
-- Konto A kauft und steigt über collect_fact auf, B ist das fremde Konto,
-- C war schon vor der Migration oben (Nachzahlung). Alles verschwindet mit
-- dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(71);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a4444444-4444-4444-8444-444444444441', 'p44a@test.local'),
               ('a4444444-4444-4444-8444-444444444442', 'p44b@test.local'),
               ('a4444444-4444-4444-8444-444444444443', 'p44c@test.local')) u(id, mail);
select set_config('t.a', 'a4444444-4444-4444-8444-444444444441', true),
       set_config('t.b', 'a4444444-4444-4444-8444-444444444442', true),
       set_config('t.c', 'a4444444-4444-4444-8444-444444444443', true);

-- Sammelbare Fakten mit ihrem Ort, damit collect_fact XP bucht wie in der App.
create temp table t_facts as
select row_number() over (order by f.id) as n, f.id,
       extensions.st_y(f.location::extensions.geometry) as lat, extensions.st_x(f.location::extensions.geometry) as lng
  from app.facts f join app.cities c on c.id = f.city_id
 where f.status = 'published' and f.location is not null and c.status = 'live'
 order by f.id limit 8;
grant select on t_facts to authenticated;

create function pg_temp.login(p_user text, p_anonymous boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role',
    'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
create function pg_temp.item(p_key text) returns uuid language sql as $$
  select (e ->> 'item_id')::uuid from jsonb_array_elements(public.get_kiosk() -> 'items') e where e ->> 'item_key' = p_key
$$;
create function pg_temp.buy(p_item uuid, p_price bigint, p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.buy_cosmetic_item(p_item, p_price, p_operation) -> 'data'
$$;
create function pg_temp.collect(p_n integer) returns jsonb language sql as $$
  select public.collect_fact(id, lat, lng, 10, now(), gen_random_uuid()) -> 'data' from t_facts where n = p_n
$$;
-- Meldung und Detail, denn Preis, Level und Guthaben stehen im Detail.
create function pg_temp.refusal(p_sql text) returns text language plpgsql as $$
declare m text; d text;
begin
  execute p_sql; return 'kein Fehler';
exception when others then
  get stacked diagnostics m = message_text, d = pg_exception_detail;
  return sqlstate || ' ' || m || ' ' || coalesce(d, '');
end $$;
-- Guthaben als Korrekturbuchung, Journal und Stand zusammen.
create function pg_temp.credit(p_user uuid, p_coins bigint) returns void language plpgsql as $$
begin
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reason)
  values (p_user, 'adjustment', gen_random_uuid()::text, p_coins, 'Test');
  insert into app.wallet_balances (user_id, coin_balance) values (p_user, p_coins)
  on conflict (user_id) do update set coin_balance = wallet_balances.coin_balance + excluded.coin_balance;
end $$;
create function pg_temp.balance(p_user text) returns bigint language sql as $$
  select coalesce((select coin_balance from app.wallet_balances where user_id = p_user::uuid), 0)
$$;
create function pg_temp.level_entries(p_user text) returns text language sql as $$
  select coalesce(string_agg(source_key || '=' || coin_delta, ',' order by id), '')
    from private.wallet_entries where user_id = p_user::uuid and source_key like 'level_up:%'
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Rechte -------------------------------------------------------------------
set local role anon;
select throws_ok($$ select public.get_kiosk() $$, '42501', null, 'anon sieht den Kiosk nicht');
select throws_ok($$ select public.buy_cosmetic_item(gen_random_uuid(), 100, gen_random_uuid()) $$, '42501', null, 'anon kauft nichts');
select throws_ok($$ select public.get_my_level_rewards() $$, '42501', null, 'anon hat keine Level-Münzen');
reset role;
set local role authenticated;
select pg_temp.login(current_setting('t.a'), true);
select is(jsonb_array_length(public.get_kiosk() -> 'items'), 28, 'ein Gastkonto sieht den Katalog');
select is(public.get_kiosk() -> 'coin_balance', 'null'::jsonb, 'aber kein Guthaben');
select throws_ok(format('select public.buy_cosmetic_item(%L, 100, gen_random_uuid())', pg_temp.item('shirt_navy')),
  '42501', null, 'ein Gastkonto kauft nichts');
select throws_ok($$ select public.get_my_level_rewards() $$, '42501', null, 'ein Gastkonto hat keine Level-Münzen');
select pg_temp.login(current_setting('t.a'));
select throws_ok($$ select * from private.cosmetic_prices $$, '42501', null, 'die Preise liest niemand direkt');
select throws_ok($$ select * from private.levels $$, '42501', null, 'die Levelkurve auch nicht');
select throws_ok($$ select * from app.user_cosmetic_items $$, '42501', null, 'den Besitz liest niemand direkt');
select throws_ok(format('insert into app.user_cosmetic_items (user_id, item_id) values (%L, %L)', current_setting('t.a'), pg_temp.item('shirt_gold')),
  '42501', null, 'niemand trägt sich ein Teil ein');
select throws_ok($$ select private.pay_level_rewards(auth.uid()) $$, '42501', null, 'niemand löst eine Level-Zahlung selbst aus');
select throws_ok($$ select private.configure_level_reward_rule(2::smallint, 5000, 1, 'mehr', gen_random_uuid()) $$, '42501', null, 'und niemand ändert ihren Betrag');
reset role;
select is_empty(
  $$ select p.oid::regprocedure::text, r.role from pg_proc p join pg_namespace n on n.oid = p.pronamespace,
       unnest(array['anon', 'service_role', 'public']) r(role)
      where n.nspname in ('public', 'private')
        and p.proname in ('get_kiosk', 'buy_cosmetic_item', 'get_my_level_rewards', 'pay_level_rewards', 'progress_level_rewards',
                          'configure_level_reward_rule', 'level_for_xp', 'is_level_cause')
        and has_function_privilege(r.role, p.oid, 'execute') $$,
  'weder anon noch service_role führen etwas davon aus');
select is((select pg_get_function_identity_arguments('public.buy_cosmetic_item'::regproc)),
  'p_item_id uuid, p_shown_price bigint, p_operation uuid', 'der Preis ist nur der angezeigte, kein Konto im Aufruf');

-- 2. Katalog -----------------------------------------------------------------
select is((select count(*) from private.cosmetic_prices), 41::bigint, '41 Teile mit Preis aus der PWA');
select results_eq($$ select min(coins), max(coins) from private.cosmetic_prices $$, $$ values (100::bigint, 2500::bigint) $$, 'von 100 bis 2500 Münzen');
select is((select count(*) from app.cosmetic_items where status = 'active'), 28::bigint, '28 davon sind zu kaufen');
select is_empty($$ select key from app.cosmetic_items where status = 'active' and (key like 'sticker_%' or key in ('head_tracht', 'head_laurel', 'head_skipper', 'head_tricorn', 'head_straw')) $$,
  'Teile, die eine Stadt verraten, warten auf D28');
select set_config('t.sticker', (select id from app.cosmetic_items where key = 'sticker_muc')::text, true),
       set_config('t.tracht', (select id from app.cosmetic_items where key = 'head_tracht')::text, true);
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select results_eq(
  $$ select e ->> 'item_key', (e ->> 'price')::bigint, (e ->> 'min_level')::integer from jsonb_array_elements(public.get_kiosk() -> 'items') e
      where e ->> 'item_key' in ('shirt_navy', 'eyes_sun', 'coat_explorer', 'cover_gilded', 'title_legende', 'trail_gold') order by 1 $$,
  $$ values ('coat_explorer', 2500::bigint, 5), ('cover_gilded', 2000::bigint, 5), ('eyes_sun', 250::bigint, null), ('shirt_navy', 100::bigint, null), ('title_legende', 2500::bigint, 6), ('trail_gold', 2000::bigint, 5) $$,
  'Preise wie in kiosk.jsx, die Mindestlevel nach P144');
select is(public.get_kiosk() -> 'level', '1'::jsonb, 'ein neues Konto steht auf Level 1');

-- 3. Kaufen ------------------------------------------------------------------
select set_config('t.navy', pg_temp.item('shirt_navy')::text, true), set_config('t.gold', pg_temp.item('shirt_gold')::text, true),
       set_config('t.coat', pg_temp.item('coat_explorer')::text, true);
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 100)', current_setting('t.navy'))), '55000 not enough coins 0', 'ohne Münzen kein Kauf');
reset role;
select pg_temp.credit(current_setting('t.a')::uuid, 120);
set local role authenticated;
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 1)', current_setting('t.navy'))), '40001 item price changed 100',
  'ein anderer Preis aus der App wird abgelehnt, der Server nennt seinen');
select is(pg_temp.balance(current_setting('t.a')), 120::bigint, 'und nichts wird abgebucht');
select is((public.get_kiosk() -> 'items') @> jsonb_build_array(jsonb_build_object('item_key', 'shirt_navy', 'owned', false)), true, 'und nichts gehört dem Konto');
select set_config('t.op', gen_random_uuid()::text, true);
select set_config('t.first', pg_temp.buy(current_setting('t.navy')::uuid, 100, current_setting('t.op')::uuid)::text, true);
select results_eq($$ select (current_setting('t.first')::jsonb ->> 'paid_coins')::bigint, (current_setting('t.first')::jsonb ->> 'coin_balance')::bigint,
  (current_setting('t.first')::jsonb ->> 'already_owned')::boolean $$, $$ values (100::bigint, 20::bigint, false) $$, 'gekauft zum Serverpreis: 120 minus 100');
select is(pg_temp.buy(current_setting('t.navy')::uuid, 100, current_setting('t.op')::uuid), current_setting('t.first')::jsonb,
  'dieselbe Operation noch einmal liefert dieselbe Antwort');
select is(pg_temp.balance(current_setting('t.a')), 20::bigint, 'und bucht nicht noch einmal ab');
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 1500, %L)', current_setting('t.gold'), current_setting('t.op'))),
  '22023 operation_id payload conflict ', 'dieselbe Operation für ein anderes Teil wird abgelehnt');
select results_eq(format('select (d ->> %L)::boolean, (d ->> %L)::bigint, (d ->> %L)::bigint from pg_temp.buy(%L, 100) d',
  'already_owned', 'paid_coins', 'coin_balance', current_setting('t.navy')),
  $$ values (true, 0::bigint, 20::bigint) $$, 'ein zweiter Kauf desselben Teils kostet nichts');
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 1500)', current_setting('t.gold'))), '55000 not enough coins 20', 'zu wenig Münzen');
select is(pg_temp.balance(current_setting('t.a')), 20::bigint, 'das Guthaben geht nie unter null');
select is((public.get_kiosk() -> 'items') @> jsonb_build_array(jsonb_build_object('item_key', 'shirt_navy', 'owned', true)), true, 'das Teil gehört jetzt A');
select is(public.set_equipment('shirt', current_setting('t.navy')::uuid, 0, gen_random_uuid()) -> 'data' ->> 'item_id', current_setting('t.navy'),
  'und lässt sich anziehen');
reset role;
select pg_temp.credit(current_setting('t.a')::uuid, 3000);
set local role authenticated;
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 2500)', current_setting('t.coat'))), '55000 level required 5', 'der Mantel braucht Level 5');
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 100)', current_setting('t.sticker'))),
  '22023 item not for sale ', 'ein Entwurf ist nicht zu kaufen');
select is(pg_temp.refusal('select pg_temp.buy(gen_random_uuid(), 100)'), '22023 item not for sale ', 'ein unbekanntes Teil auch nicht');
reset role;
update app.cosmetic_items set status = 'active' where key = 'head_tracht';
set local role authenticated;
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 800)', current_setting('t.tracht'))),
  '55000 city stories required 10', 'ein Stadt-Teil braucht zehn Geschichten in der Stadt');
reset role;
select is((select count(*) from private.wallet_entries where user_id = current_setting('t.a')::uuid and kind = 'purchase'), 1::bigint,
  'genau eine Kaufbuchung im Journal');

-- 4. Fremde Konten -----------------------------------------------------------
set local role authenticated;
select pg_temp.login(current_setting('t.b'));
select is((public.get_kiosk() -> 'items') @> jsonb_build_array(jsonb_build_object('item_key', 'shirt_navy', 'owned', false)), true, 'B sieht A''s Kauf nicht als seinen');
select is(public.get_kiosk() -> 'coin_balance', '0'::jsonb, 'und nicht A''s Guthaben');
select is(public.get_my_customization() -> 'owned_items', '[]'::jsonb, 'B besitzt nichts');
select is(pg_temp.refusal(format('select public.set_equipment(%L, %L, 0, gen_random_uuid())', 'shirt', current_setting('t.navy'))),
  '42501 owned approved item in matching approved slot required ', 'und zieht A''s Teil nicht an');
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 100, %L)', current_setting('t.navy'), current_setting('t.op'))), '55000 not enough coins 0',
  'A''s Operation liefert B nicht A''s Antwort, B zahlt selbst');
reset role;
select is(pg_temp.balance(current_setting('t.b')), 0::bigint, 'B hat weiter nichts');
set local role fact_runtime;
select pg_temp.login(current_setting('t.b'));
select is_empty($$ select 1 from private.wallet_entries where user_id = current_setting('t.a')::uuid $$, 'die Laufzeitrolle sieht im Namen von B kein Journal von A');
select is_empty($$ select 1 from private.reward_sources where command_actor = current_setting('t.a')::uuid $$, 'und keinen Anlass von A');
reset role;

-- 5. Level-Münzen beim Aufstieg ------------------------------------------------
select set_config('t.before', pg_temp.balance(current_setting('t.a'))::text, true);
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select pg_temp.collect(n) from generate_series(1, 4) n;
reset role;
select is(pg_temp.level_entries(current_setting('t.a')), '', 'mit 40 XP noch kein Aufstieg');
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select pg_temp.collect(5);
reset role;
select is(pg_temp.level_entries(current_setting('t.a')), 'level_up:2=50', 'mit 50 XP zahlt Level 2 einmal 50 Münzen');
select is(pg_temp.balance(current_setting('t.a')), current_setting('t.before')::bigint + 5 * 50 + 50, 'Guthaben: fünf Geschichten und der Aufstieg');
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select pg_temp.collect(5);
select pg_temp.collect(6);
reset role;
select is(pg_temp.level_entries(current_setting('t.a')), 'level_up:2=50', 'weitere XP im selben Level zahlen nichts nach');
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select results_eq(
  $$ select (e ->> 'level')::integer, (e ->> 'coins')::bigint, (e ->> 'paid_coins')::bigint
       from jsonb_array_elements(public.get_my_level_rewards() -> 'levels') e where (e ->> 'level')::integer between 1 and 3 order by 1 $$,
  $$ values (1, 0::bigint, null::bigint), (2, 50::bigint, 50::bigint), (3, 100::bigint, null::bigint) $$,
  'get_my_level_rewards: Level 2 gezahlt, Level 3 bringt 100');
select results_eq($$ select (r ->> 'xp')::bigint, (r ->> 'level')::integer from public.get_my_level_rewards() r $$,
  $$ values (60::bigint, 2) $$, 'mit 60 XP Level 2');
reset role;

-- 6. Nachzahlung ---------------------------------------------------------------
-- C war vor der Migration schon auf Level 3. Wie in der Migration zahlt
-- pay_level_rewards als postgres nach, und das genau einmal.
insert into app.progress_totals (user_id, xp, score) values (current_setting('t.c')::uuid, 130, 130);
select is(pg_temp.level_entries(current_setting('t.c')), '', 'eine Änderung von Hand zahlt nicht sofort');
select is(private.pay_level_rewards(current_setting('t.c')::uuid), 150::bigint, 'die Nachzahlung zahlt Level 2 und 3: 50 und 100');
select is(private.pay_level_rewards(current_setting('t.c')::uuid), 0::bigint, 'ein zweiter Lauf zahlt nichts');
select is(pg_temp.level_entries(current_setting('t.c')), 'level_up:2=50,level_up:3=100', 'jedes Level steht einmal im Journal');
update app.progress_totals set xp = 215 where user_id = current_setting('t.c')::uuid;
set local role authenticated;
select pg_temp.login(current_setting('t.c'));
select pg_temp.collect(1);
reset role;
select is(pg_temp.level_entries(current_setting('t.c')), 'level_up:2=50,level_up:3=100,level_up:4=150',
  'der nächste Zuwachs über den Server zahlt nur das neue Level');
select is(pg_temp.balance(current_setting('t.c')), 50 + 150 + 150::bigint, 'Guthaben: eine Geschichte und drei Level');

-- 7. Die Regeln halten auch gegen direkte Schreibversuche -----------------------
set local role fact_runtime;
select pg_temp.login(current_setting('t.b'));
select throws_ok(format('insert into private.reward_sources (cause_code, source_kind, level, command_name, command_actor) values (%L, %L, 5, %L, %L)',
  'level_5', 'level', 'reach_level', current_setting('t.b')), '23514', null, 'kein Anlass für ein Level, das das Konto nicht erreicht hat');
select throws_ok(format('insert into private.reward_sources (cause_code, source_kind, level, command_name, command_actor) values (%L, %L, 2, %L, %L)',
  'level_2', 'level', 'reach_level', current_setting('t.a')), '23514', null, 'und keiner für ein fremdes Konto, dessen XP die Rolle nicht sieht');
reset role;
select throws_ok(format('insert into private.reward_sources (cause_code, source_kind, level, command_name, command_actor) values (%L, %L, 2, %L, %L)',
  'level_2', 'level', 'reach_level', current_setting('t.c')), '23505', null, 'je Konto und Level nur ein Anlass');
select throws_ok(format('insert into private.reward_sources (cause_code, source_kind, level, command_name, command_actor) values (%L, %L, 3, %L, %L)',
  'level_2', 'level', 'reach_level', current_setting('t.c')), '23514', null, 'ein Anlass nennt sein eigenes Level');
select throws_ok($$ insert into private.reward_cause_versions (cause_code, version, coins, xp, score) values ('level_2', 99, 50, 10, 0) $$,
  '23514', null, 'ein Level zahlt keine XP, sonst löste es das nächste aus');
select throws_ok($$ select private.configure_level_reward_rule(1::smallint, 10, 0, 'Start', gen_random_uuid()) $$, '22023', null, 'Level 1 zahlt nichts');
select throws_ok(format('insert into private.wallet_entries (user_id, kind, source_key, cause_claim_id, coin_delta) select user_id, %L, %L, id, 5000 from private.reward_cause_claims where user_id = %L limit 1',
  'reward', 'level_up:x', current_setting('t.c')), '23514', null, 'der Betrag steht in der Regel, nicht im Aufruf');
select is((select count(*) from private.reward_causes where source_kind = 'level' and enabled), 9::bigint, 'neun Level-Anlässe, 2 bis 10');
select results_eq($$ select string_agg(r.coins::text, ',' order by r.cause_code::text collate "C") from private.reward_cause_current c join private.reward_cause_versions r on r.id = c.rule_version_id where c.cause_code like 'level_%' $$,
  $$ values ('1000,50,100,150,200,300,400,500,750') $$, 'Beträge aus FACT_LEVEL_REWARDS (level_10 sortiert vorn)');
select is_empty($$ select 1 from private.levels a join private.levels b on b.level = a.level + 1 where b.min_xp <= a.min_xp $$, 'die Kurve steigt');

-- 8. Bilanz --------------------------------------------------------------------
select is_empty(
  $$ select user_id from app.wallet_balances b
       full join (select user_id, sum(coin_delta) coins from private.wallet_entries group by 1) j using (user_id)
      where user_id in (current_setting('t.a')::uuid, current_setting('t.b')::uuid) and coalesce(b.coin_balance, 0) <> coalesce(j.coins, 0) $$,
  'A und B haben genau die Münzen ihres Journals');
select is_empty($$ select 1 from app.wallet_balances where coin_balance < 0 $$, 'kein Konto im Minus');

select * from finish();
rollback;
