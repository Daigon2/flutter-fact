-- Medaillen mit vier Stufen (P23): Schwellen an den Grenzen, Vergabe nur aus
-- dem, was der Server weiß, nie doppelt, nie abwärts, Rechte, das Lesen des
-- eigenen Stands und das Löschen des Kontos.
--
-- Eine eigene Stadt mit 60 veröffentlichten Fakten entsteht direkt in den
-- Tabellen, der Wächter für Fakten ist dafür nur in dieser Transaktion aus.
-- Sammlungen und Rätselversuche stehen ebenso direkt in den Tabellen, so wie
-- collect_fact und submit_puzzle_answer sie schreiben. Alles verschwindet mit
-- dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(53);

select set_config('t.a', 'a2300000-0000-4000-8000-00000000000a', true),
       set_config('t.b', 'a2300000-0000-4000-8000-00000000000b', true),
       set_config('t.g', 'a2300000-0000-4000-8000-00000000000c', true);
insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), anonym, '{}', '{}'
  from (values (current_setting('t.a'), 'p23-a@test.local', false),
               (current_setting('t.b'), 'p23-b@test.local', false),
               (current_setting('t.g'), null, true)) u(id, mail, anonym);

create function pg_temp.login(p_user text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', case when p_user is null then '' else jsonb_build_object('sub', p_user,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text end, true)
$$;

-- Eine Stadt mit 60 veröffentlichten Fakten.
alter table app.facts disable trigger fact_guard;
insert into app.cities (slug, country_code, timezone, status) values ('p23-stadt', 'DE', 'Europe/Berlin', 'live')
returning set_config('t.city', id::text, true);
insert into app.city_texts (city_id, language_code, name)
values (current_setting('t.city')::uuid, 'de', 'Medaillenstadt'), (current_setting('t.city')::uuid, 'en', 'Medal Town');
insert into app.facts (city_id, category_id, origin, default_language, status, published_revision, published_at)
select current_setting('t.city')::uuid, 'hist', 'editorial', 'de', 'published', 1, now() from generate_series(1, 60);
insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot)
select id, 1, current_setting('t.a')::uuid, '{}' from app.facts where city_id = current_setting('t.city')::uuid;
set constraints all immediate;
set constraints all deferred;
alter table app.facts enable trigger fact_guard;

-- Fakt Nummer p_n (ab 1) einer Stadt, nach Kennung geordnet.
create function pg_temp.fact(p_slug text, p_n integer) returns bigint language sql as $$
  select f.id from app.facts f join app.cities c on c.id = f.city_id
  where c.slug = p_slug and f.status = 'published' order by f.id offset p_n - 1 limit 1
$$;
-- Sammelt die Fakten p_from bis p_to einer Stadt, bestätigt zur Zeit p_at.
create function pg_temp.collect(p_user text, p_slug text, p_from integer, p_to integer,
  p_at timestamptz default '2026-12-18 12:00 Europe/Berlin') returns void language sql as $$
  insert into app.collected_facts (user_id, fact_id, first_recorded_at, confirmed_at, origin)
  select p_user::uuid, pg_temp.fact(p_slug, n), p_at, p_at, 'online_discovery' from generate_series(p_from, p_to) n
$$;
create function pg_temp.tier(p_user text, p_key text) returns smallint language sql as $$
  select um.tier from app.user_medals um join app.medal_definitions d on d.id = um.medal_id
  where um.user_id = p_user::uuid and d.key = p_key
$$;
create function pg_temp.value(p_user text, p_metric text) returns bigint language sql as $$
  select value from private.medal_values(p_user::uuid) where metric = p_metric
$$;
create function pg_temp.try(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'ok'; exception when others then return sqlstate; end $$;

-- 1. Katalog -----------------------------------------------------------------------
select results_eq($$ select key, status, thresholds from app.medal_definitions where metric is not null order by display_order $$,
  $$ values ('collector', 'active', '{10,50,200,750}'::integer[]), ('globetrotter', 'active', '{2,3,5,10}'),
    ('riddler', 'active', '{5,25,100,400}'), ('walker', 'draft', '{10,50,250,1000}'), ('teamplayer', 'draft', '{1,5,20,75}'),
    ('earlybird', 'active', '{1,10,30,100}'), ('nightowl', 'active', '{1,10,30,100}') $$,
  'sieben Medaillen wie in medals.jsx, Fußgänger und Teamspieler als Entwurf');
select throws_ok($$ insert into app.medal_definitions (key, title, metric, thresholds) values ('p23_falsch', 'X', 'collected_facts', '{10,10,20,30}') $$,
  '23514', null, 'Schwellen müssen steigen');
select throws_ok($$ insert into app.medal_definitions (key, title, metric, thresholds) values ('p23_drei', 'X', 'collected_facts', '{1,2,3}') $$,
  '23514', null, 'und es sind genau vier');

-- 2. Stufen an den Grenzen ---------------------------------------------------------------
select results_eq($$ select private.medal_tier('{10,50,200,750}', v) from unnest(array[0, 9, 10, 49, 50, 199, 200, 749, 750, 100000]::bigint[]) with ordinality u(v, i) order by i $$,
  $$ values (-1::smallint), (-1::smallint), (0::smallint), (0::smallint), (1::smallint), (1::smallint), (2::smallint), (2::smallint), (3::smallint), (3::smallint) $$,
  'Geschichtensammler: 9 nichts, 10 Bronze, 50 Silber, 200 Gold, 750 Platin');
select results_eq($$ select private.medal_tier('{10,25,50,80}', v) from unnest(array[9, 10, 24, 25, 79, 80, 100]::bigint[]) with ordinality u(v, i) order by i $$,
  $$ values (-1::smallint), (0::smallint), (0::smallint), (1::smallint), (2::smallint), (3::smallint), (3::smallint) $$,
  'Stadtkenner: 79 Prozent Gold, 80 Platin');

-- 3. Rechte --------------------------------------------------------------------------------
select is(has_function_privilege('authenticated', 'private.sync_medals(uuid,boolean)', 'execute'), false, 'die App kann keine Vergabe anstoßen');
select is(has_function_privilege('authenticated', 'private.medal_values(uuid)', 'execute'), false, 'und keine fremden Zähler lesen');
select is(has_function_privilege('anon', 'public.get_my_medals()', 'execute'), false, 'ohne Konto gibt es keinen Medaillenstand');
select is(has_function_privilege('authenticated', 'public.get_my_medals()', 'execute'), true, 'mit Konto schon');
select is(has_table_privilege('authenticated', 'app.user_medals', 'insert'), false, 'die App schreibt keine Medaille selbst');
select is(has_table_privilege('authenticated', 'app.user_medals', 'update'), false, 'und stuft keine hoch');
select is(has_table_privilege('fact_runtime', 'app.user_medals', 'delete'), false, 'auch der Server nimmt im Spiel keine weg');
select pg_temp.login(current_setting('t.g'), true);
select throws_ok('select public.get_my_medals()', '42501', null, 'ein anonymes Konto bekommt keinen Stand');

-- 4. Vergabe beim Sammeln ------------------------------------------------------------------
select pg_temp.login(current_setting('t.a'));
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 1, 9);
select is(pg_temp.tier(current_setting('t.a'), 'collector'), null, 'neun Geschichten sind noch keine Medaille');
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 10, 10);
select is(pg_temp.tier(current_setting('t.a'), 'collector'), 0::smallint, 'die zehnte gibt Bronze');
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 11, 49);
select is(pg_temp.tier(current_setting('t.a'), 'collector'), 0::smallint, 'bei 49 bleibt es Bronze');
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 50, 50);
select is(pg_temp.tier(current_setting('t.a'), 'collector'), 1::smallint, 'die fünfzigste gibt Silber');
select is((select count(*) from app.user_medals where user_id = current_setting('t.a')::uuid), 1::bigint, 'und es gibt genau eine Zeile dafür');
select is(pg_temp.tier(current_setting('t.a'), 'globetrotter'), null, 'eine Stadt ist kein Weltenbummler');

-- Offline gemerkt zählt erst mit der Bestätigung.
insert into app.collected_facts (user_id, fact_id, first_recorded_at, origin) values (current_setting('t.a')::uuid, pg_temp.fact('p23-stadt', 51), '2026-12-18 11:00 Europe/Berlin', 'offline_note');
select is(pg_temp.value(current_setting('t.a'), 'collected_facts'), 50::bigint, 'eine offline gemerkte Geschichte zählt noch nicht');
update app.collected_facts set confirmed_at = '2026-12-18 12:00 Europe/Berlin', origin = 'online_discovery'
 where user_id = current_setting('t.a')::uuid and fact_id = pg_temp.fact('p23-stadt', 51);
select is(pg_temp.value(current_setting('t.a'), 'collected_facts'), 51::bigint, 'bestätigt zählt sie');

-- 5. Nie doppelt, nie abwärts ----------------------------------------------------------------
select is(private.sync_medals(current_setting('t.a')::uuid, false) -> 'raised', '[]'::jsonb, 'noch einmal nachrechnen vergibt nichts neu');
select set_config('t.reached', (select tier_reached_at::text from app.user_medals um join app.medal_definitions d on d.id = um.medal_id
  where um.user_id = current_setting('t.a')::uuid and d.key = 'collector'), true);
update app.collected_facts set version = version + 1 where user_id = current_setting('t.a')::uuid;
select is((select tier_reached_at::text from app.user_medals um join app.medal_definitions d on d.id = um.medal_id
  where um.user_id = current_setting('t.a')::uuid and d.key = 'collector'), current_setting('t.reached'), 'eine Änderung ohne neuen Stand lässt die Stufe, wie sie war');
delete from app.collected_facts where user_id = current_setting('t.a')::uuid and fact_id in (select pg_temp.fact('p23-stadt', n) from generate_series(30, 51) n);
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 52, 52);
select is(pg_temp.tier(current_setting('t.a'), 'collector'), 1::smallint, 'fällt der Zähler, bleibt die Stufe');

-- 6. Nur das eigene Konto --------------------------------------------------------------------
select pg_temp.login(current_setting('t.b'));
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 30, 30, '2026-12-18 06:30 Europe/Berlin');
select is(pg_temp.tier(current_setting('t.a'), 'earlybird'), null, 'was ein anderes Konto einträgt, vergibt nichts');
select pg_temp.login(current_setting('t.a'));
select pg_temp.collect(current_setting('t.a'), 'p23-stadt', 31, 31);
select is(pg_temp.tier(current_setting('t.a'), 'earlybird'), 0::smallint, 'der nächste eigene Schritt holt es nach');
select is((select count(*) from app.user_medals where user_id = current_setting('t.b')::uuid), 0::bigint, 'Bert hat nichts bekommen');

-- 7. Früh und spät, in der Zeit der Stadt ----------------------------------------------------
select pg_temp.login(null);
select pg_temp.collect(current_setting('t.b'), 'p23-stadt', 1, 1, '2026-12-18 07:59:59 Europe/Berlin');
select pg_temp.collect(current_setting('t.b'), 'p23-stadt', 2, 2, '2026-12-18 08:00 Europe/Berlin');
select pg_temp.collect(current_setting('t.b'), 'p23-stadt', 3, 3, '2026-12-18 21:59:59 Europe/Berlin');
select pg_temp.collect(current_setting('t.b'), 'p23-stadt', 4, 4, '2026-12-18 22:00 Europe/Berlin');
select pg_temp.collect(current_setting('t.b'), 'p23-stadt', 5, 5, '2026-12-18 23:30 UTC');
select is(pg_temp.value(current_setting('t.b'), 'early_collects'), 2::bigint, '7:59:59 ist früh, 8:00 nicht, 23:30 UTC ist in Berlin 0:30 und damit früh');
select is(pg_temp.value(current_setting('t.b'), 'late_collects'), 1::bigint, '22:00 ist spät, 21:59:59 nicht');
select is((select count(*) from app.user_medals where user_id = current_setting('t.b')::uuid), 0::bigint, 'ohne eigenes Handeln bekommt Bert nichts');

-- 8. Rätselfuchs -------------------------------------------------------------------------------
-- Sieben Rätsel an Fakten der Testsstadt, je eine veröffentlichte Fassung.
create function pg_temp.puzzle(p_n integer) returns uuid language plpgsql as $$
declare v_puzzle uuid; v_version uuid;
begin
  insert into app.puzzles (fact_id) values (pg_temp.fact('p23-stadt', p_n)) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Frage'), (v_version, 'en', 'Question');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts, explanation) values (v_version, 'de', '{ja}', 'E'), (v_version, 'en', '{yes}', 'E');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  perform set_config('t.puzzle' || p_n, v_puzzle::text, true);
  return v_version;
end $$;
select pg_temp.puzzle(n) from generate_series(1, 7) n;
create function pg_temp.solve(p_user text, p_n integer, p_correct boolean default true, p_at timestamptz default clock_timestamp()) returns void language sql as $$
  insert into app.puzzle_attempts (user_id, puzzle_id, attempt_no, puzzle_version_id, language_code, correct, attempted_at, operation_id)
  select p_user::uuid, p.id, coalesce((select max(attempt_no) from app.puzzle_attempts where user_id = p_user::uuid and puzzle_id = p.id), 0) + 1,
    p.current_version_id, 'de', p_correct, p_at, gen_random_uuid()
  from app.puzzles p where p.id = current_setting('t.puzzle' || p_n)::uuid
$$;
create function pg_temp.hint(p_user text, p_n integer, p_index integer, p_at timestamptz) returns void language sql as $$
  insert into app.puzzle_hint_purchases (user_id, puzzle_id, hint_index, puzzle_version_id, coins_paid, operation_id, bought_at)
  select p_user::uuid, p.id, p_index, p.current_version_id, 0, gen_random_uuid(), p_at from app.puzzles p where p.id = current_setting('t.puzzle' || p_n)::uuid
$$;
select pg_temp.login(current_setting('t.a'));
select pg_temp.hint(current_setting('t.a'), 1, 1, '2026-12-18 10:00Z');
select pg_temp.solve(current_setting('t.a'), 1, true, '2026-12-18 10:05Z');
select pg_temp.hint(current_setting('t.a'), 2, 2, '2026-12-18 10:00Z');
select pg_temp.solve(current_setting('t.a'), 2, true, '2026-12-18 10:05Z');
select pg_temp.solve(current_setting('t.a'), 3, true, '2026-12-18 10:05Z');
select pg_temp.hint(current_setting('t.a'), 3, 3, '2026-12-18 10:10Z');
select pg_temp.solve(current_setting('t.a'), 4, false);
select pg_temp.solve(current_setting('t.a'), n) from generate_series(5, 6) n;
select is(pg_temp.value(current_setting('t.a'), 'clean_puzzles'), 4::bigint,
  'Hinweis 1 zählt nicht, Hinweis 2 vorher schon, ein Hinweis danach nicht, falsch zählt nicht');
select is(pg_temp.tier(current_setting('t.a'), 'riddler'), null, 'vier Rätsel sind noch kein Rätselfuchs');
select pg_temp.solve(current_setting('t.a'), 4);
select is(pg_temp.tier(current_setting('t.a'), 'riddler'), 0::smallint, 'das fünfte gibt Bronze, auch nach einem Fehlversuch');

-- 9. Weltenbummler ---------------------------------------------------------------------------
select pg_temp.collect(current_setting('t.a'), 'goettingen', 1, 9);
select is(pg_temp.tier(current_setting('t.a'), 'globetrotter'), null, 'neun in der zweiten Stadt reichen nicht');
select pg_temp.collect(current_setting('t.a'), 'goettingen', 10, 10);
select is(pg_temp.tier(current_setting('t.a'), 'globetrotter'), 0::smallint, 'zehn in zwei Städten geben Bronze');

-- 10. Der eigene Stand ------------------------------------------------------------------------
select set_config('t.me', public.get_my_medals()::text, true);
select results_eq($$ select m ->> 'key', (m ->> 'tier')::integer from jsonb_array_elements(current_setting('t.me')::jsonb -> 'medals') m $$,
  $$ values ('collector', 1), ('globetrotter', 0), ('riddler', 0), ('earlybird', 0), ('nightowl', -1) $$,
  'fünf Medaillen in der Reihenfolge der PWA, Entwürfe fehlen (E-95)');
select is((select m ->> 'value' from jsonb_array_elements(current_setting('t.me')::jsonb -> 'medals') m where m ->> 'key' = 'collector'), '42',
  'der Zähler kommt mit');
select is((select m -> 'thresholds' from jsonb_array_elements(current_setting('t.me')::jsonb -> 'medals') m where m ->> 'key' = 'collector'), '[10, 50, 200, 750]'::jsonb,
  'die Schwellen auch');
select is(current_setting('t.me')::jsonb -> 'city_steps', '[10, 25, 50, 80]'::jsonb, 'die Stufen des Stadtkenners');
select results_eq($$ select c ->> 'slug', (c ->> 'have')::integer, (c ->> 'total')::integer, (c ->> 'pct')::integer, (c ->> 'tier')::integer, (c ->> 'sealed')::boolean
  from jsonb_array_elements(current_setting('t.me')::jsonb -> 'cities') c $$,
  $$ values ('goettingen', 10, 10, 100, 3, true), ('p23-stadt', 32, 60, 53, 2, false) $$,
  'Stadtkenner je Stadt mit veröffentlichten Fakten, abgerundet, ab 80 Prozent mit Siegel');
select is((select c ->> 'name_en' from jsonb_array_elements(current_setting('t.me')::jsonb -> 'cities') c where c ->> 'slug' = 'p23-stadt'), 'Medal Town', 'mit Namen');
-- Eine verdiente Medaille bleibt sichtbar, auch wenn sie Entwurf ist.
insert into app.user_medals (user_id, medal_id, tier) select current_setting('t.a')::uuid, id, 2 from app.medal_definitions where key = 'walker';
select is((select count(*) from jsonb_array_elements(public.get_my_medals() -> 'medals')), 6::bigint, 'eine schon verdiente Entwurfs-Medaille steht mit da');
select pg_temp.login(current_setting('t.b'));
select is((select m ->> 'tier' from jsonb_array_elements(public.get_my_medals() -> 'medals') m where m ->> 'key' = 'collector'), '-1',
  'Bert sieht seinen Stand, nicht den von Anna');
select is((select m ->> 'value' from jsonb_array_elements(public.get_my_medals() -> 'medals') m where m ->> 'key' = 'collector'), '5', 'mit seinem eigenen Zähler');

-- 11. Vitrine und die Teststadt -------------------------------------------------------------------
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.try(format('select public.set_showcase_medal(%L, true, 0, gen_random_uuid())',
  (select id from app.medal_definitions where key = 'globetrotter'))), 'ok', 'eine verdiente Medaille geht in die Vitrine');
select pg_temp.login(null);
delete from app.collected_facts where user_id = current_setting('t.a')::uuid and fact_id in (select id from app.facts where city_id = current_setting('t.city')::uuid);
select is(private.sync_medals(current_setting('t.a')::uuid, true) - 'raised', '{"lowered": 1, "removed": 2}'::jsonb,
  'genau nachgerechnet: Sammler sinkt, Weltenbummler und Frühaufsteher gehen, der Rätselfuchs bleibt');
select is(pg_temp.tier(current_setting('t.a'), 'collector'), 0::smallint, 'mit zehn Geschichten bleibt Bronze');
select is((select count(*) from app.user_medal_showcase where user_id = current_setting('t.a')::uuid), 0::bigint, 'und die Vitrine ist leer');
select is(pg_temp.tier(current_setting('t.a'), 'walker'), 2::smallint, 'eine Entwurfs-Medaille rechnet niemand nach');
select is(pg_temp.try($$ select private.sync_medals(null, false) $$), '22023', 'ohne Konto rechnet niemand');

-- 12. Konto löschen ----------------------------------------------------------------------------------
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.try('select public.delete_my_account()'), 'ok', 'Anna löscht ihr Konto');
select is((select count(*) from app.user_medals where user_id = current_setting('t.a')::uuid), 0::bigint, 'ihre Medaillen samt Stufen sind weg');
select is((select count(*) from app.medal_definitions where key in ('collector', 'walker')), 2::bigint, 'der Katalog bleibt');

select * from finish();
rollback;
