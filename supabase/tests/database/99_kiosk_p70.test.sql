-- Kiosk-Prüfung P70: die Lücken, die der unabhängige Prüfer in
-- 99_kiosk.test.sql gefunden hat, und die Sperre aus Migration
-- 20261219100000. Gleichzeitigkeit selbst lässt sich mit pgTAP nicht prüfen;
-- hier steht nur, dass die Schleife die Regel gesperrt liest.
--
-- A kauft, D steigt über den Insert-Pfad des Triggers auf, E erlebt ein
-- Level, das aus- und wieder eingeschaltet wird, F steigt über collect_fact
-- auf. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a7000000-0000-4000-8000-000000000001', 'p70a@test.local'),
               ('a7000000-0000-4000-8000-000000000004', 'p70d@test.local'),
               ('a7000000-0000-4000-8000-000000000005', 'p70e@test.local'),
               ('a7000000-0000-4000-8000-000000000006', 'p70f@test.local')) u(id, mail);
select set_config('t.a', 'a7000000-0000-4000-8000-000000000001', true),
       set_config('t.d', 'a7000000-0000-4000-8000-000000000004', true),
       set_config('t.e', 'a7000000-0000-4000-8000-000000000005', true),
       set_config('t.f', 'a7000000-0000-4000-8000-000000000006', true);

create temp table t_facts as
select row_number() over (order by f.id) as n, f.id,
       extensions.st_y(f.location::extensions.geometry) as lat, extensions.st_x(f.location::extensions.geometry) as lng
  from app.facts f join app.cities c on c.id = f.city_id
 where f.status = 'published' and f.location is not null and c.status = 'live'
 order by f.id limit 8;
grant select on t_facts to authenticated;

create function pg_temp.login(p_user text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role',
    'authenticated', 'is_anonymous', false)::text, true)
$$;
select set_config('t.navy', (select id from app.cosmetic_items where key = 'shirt_navy')::text, true),
       set_config('t.sticker', (select id from app.cosmetic_items where key = 'sticker_muc')::text, true);
create function pg_temp.buy(p_item uuid, p_price bigint) returns jsonb language sql as $$
  select public.buy_cosmetic_item(p_item, p_price, gen_random_uuid()) -> 'data'
$$;
create function pg_temp.collect(p_n integer) returns jsonb language sql as $$
  select public.collect_fact(id, lat, lng, 10, now(), gen_random_uuid()) -> 'data' from t_facts where n = p_n
$$;
create function pg_temp.refusal(p_sql text) returns text language plpgsql as $$
declare m text; d text;
begin
  execute p_sql; return 'kein Fehler';
exception when others then
  get stacked diagnostics m = message_text, d = pg_exception_detail;
  return sqlstate || ' ' || m || ' ' || coalesce(d, '');
end $$;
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
create function pg_temp.kiosk_has(p_key text) returns boolean language sql as $$
  select exists(select 1 from jsonb_array_elements(public.get_kiosk() -> 'items') e where e ->> 'item_key' = p_key)
$$;
create function pg_temp.level_rule(p_level smallint, p_coins bigint) returns jsonb language sql as $$
  select private.configure_level_reward_rule(p_level, p_coins,
    (select version from private.reward_cause_current where cause_code = 'level_' || p_level::text),
    'P70-Test', gen_random_uuid())
$$;
grant execute on all functions in schema pg_temp to authenticated, fact_runtime;

-- 1. Die Regel wird gesperrt gelesen (Befund 3) ----------------------------------
select ok(pg_get_functiondef('private.pay_level_rewards(uuid)'::regprocedure) ~* 'order by l\.level\s+for share of c',
  'pay_level_rewards liest die Regel mit for share, wie der Claim-Trigger sie prüft');
select is((select prosecdef from pg_proc where oid = 'private.pay_level_rewards(uuid)'::regprocedure), false,
  'weiter security invoker, wie in 20261219090000');
select is((select proconfig from pg_proc where oid = 'private.pay_level_rewards(uuid)'::regprocedure), array['search_path=""'],
  'weiter mit leerem search_path');
select results_eq(
  $$ select r.role, has_function_privilege(r.role, 'private.pay_level_rewards(uuid)'::regprocedure, 'execute')
       from unnest(array['anon', 'authenticated', 'service_role', 'fact_runtime']) r(role) order by 1 $$,
  $$ values ('anon', false), ('authenticated', false), ('fact_runtime', true), ('service_role', false) $$,
  'ausführen darf sie nur die Laufzeitrolle');

-- 2. Der Insert-Pfad des Triggers zahlt -------------------------------------------
-- Über collect_fact kommt ein neues Konto mit 10 XP nie direkt auf Level 2;
-- der erste Eintrag mit genug XP zahlt trotzdem.
set local role fact_runtime;
select pg_temp.login(current_setting('t.d'));
insert into app.progress_totals (user_id, xp, score) values (current_setting('t.d')::uuid, 60, 0);
reset role;
select is(pg_temp.level_entries(current_setting('t.d')), 'level_up:2=50', 'der erste Eintrag mit 60 XP zahlt Level 2');
select is(pg_temp.balance(current_setting('t.d')), 50::bigint, 'und nur das');

-- 3. Guthaben in der Antwort von collect_fact beim Aufstieg ------------------------
-- Die App liest nach einem Aufstieg neu, weil die Antwort das Guthaben vor
-- der Level-Zahlung meldet (p44-kiosk.md). Dieser Vertrag steht hier fest.
insert into app.progress_totals (user_id, xp, score) values (current_setting('t.f')::uuid, 40, 40);
set local role authenticated;
select pg_temp.login(current_setting('t.f'));
select set_config('t.answer', pg_temp.collect(1)::text, true);
reset role;
select results_eq(
  $$ select (current_setting('t.answer')::jsonb ->> 'xp')::bigint, (current_setting('t.answer')::jsonb ->> 'coin_balance')::bigint $$,
  $$ values (50::bigint, 50::bigint) $$, 'collect_fact meldet 50 XP und das Guthaben ohne die Level-Münzen');
select is(pg_temp.balance(current_setting('t.f')), 100::bigint, 'im Konto stehen die 50 Münzen für Level 2 schon');

-- 4. Ein Level aus und wieder an ---------------------------------------------------
-- Übersprungene bekommen das Level beim nächsten XP-Zuwachs nachgezahlt
-- (p44-kiosk.md, Abschnitt „Level aus und wieder an“).
insert into app.progress_totals (user_id, xp, score) values (current_setting('t.e')::uuid, 110, 110);
select is(private.pay_level_rewards(current_setting('t.e')::uuid), 50::bigint, 'E steht auf Level 2 und hat es bekommen');
select is((pg_temp.level_rule(3::smallint, 0) ->> 'active')::boolean, false, 'Level 3 zahlt nichts mehr');
set local role authenticated;
select pg_temp.login(current_setting('t.e'));
select pg_temp.collect(1);
reset role;
select is(pg_temp.level_entries(current_setting('t.e')), 'level_up:2=50', 'mit 120 XP auf Level 3, aber ohne Zahlung');
select is((pg_temp.level_rule(3::smallint, 100) ->> 'active')::boolean, true, 'Level 3 zahlt wieder');
select is(pg_temp.level_entries(current_setting('t.e')), 'level_up:2=50', 'das Einschalten allein zahlt nichts');
set local role authenticated;
select pg_temp.login(current_setting('t.e'));
select pg_temp.collect(2);
reset role;
select is(pg_temp.level_entries(current_setting('t.e')), 'level_up:2=50,level_up:3=100',
  'der nächste XP-Zuwachs zahlt das übersprungene Level nach');

-- 5. Ein aktives Teil auf einem Platz im Entwurf ----------------------------------
update app.cosmetic_items set status = 'active' where key = 'sticker_muc';
select pg_temp.credit(current_setting('t.a')::uuid, 200);
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.kiosk_has('sticker_muc'), false, 'ein aktives Teil auf einem Entwurfs-Platz steht nicht im Kiosk');
select is(pg_temp.refusal(format('select pg_temp.buy(%L, 100)', current_setting('t.sticker'))), '22023 item not for sale ',
  'und ist nicht zu kaufen');

-- 6. Schon im Besitz, Preis inzwischen anders --------------------------------------
select is(pg_temp.buy(current_setting('t.navy')::uuid, 100) ->> 'paid_coins', '100', 'A kauft das T-Shirt für 100');
reset role;
update private.cosmetic_prices set coins = 150 where item_id = current_setting('t.navy')::uuid;
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select results_eq(format('select (d ->> %L)::boolean, (d ->> %L)::bigint, (d ->> %L)::bigint from pg_temp.buy(%L, 100) d',
  'already_owned', 'paid_coins', 'coin_balance', current_setting('t.navy')::uuid),
  $$ values (true, 0::bigint, 100::bigint) $$, 'wer das Teil hat, bekommt bei neuem Preis keinen 40001 und zahlt nichts');

-- 7. Besitz bleibt, wenn das Teil auf Entwurf zurückgeht (Befund 4) -----------------
reset role;
update app.cosmetic_items set status = 'draft' where key = 'shirt_navy';
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.kiosk_has('shirt_navy'), false, 'der Kiosk zeigt den Entwurf nicht mehr');
select ok((public.get_my_customization() -> 'owned_items') @> '[{"item_key": "shirt_navy"}]'::jsonb,
  'get_my_customization führt ihn weiter als Besitz; daraus liest die App');
reset role;

-- 8. Bilanz --------------------------------------------------------------------
select is_empty(
  $$ select user_id from app.wallet_balances b
       full join (select user_id, sum(coin_delta) coins from private.wallet_entries group by 1) j using (user_id)
      where user_id in (current_setting('t.a')::uuid, current_setting('t.d')::uuid, current_setting('t.e')::uuid, current_setting('t.f')::uuid)
        and coalesce(b.coin_balance, 0) <> coalesce(j.coins, 0) $$,
  'jedes Testkonto hat genau die Münzen seines Journals');

select * from finish();
rollback;
