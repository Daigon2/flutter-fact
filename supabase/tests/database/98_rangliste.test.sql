-- Rangliste je Stadt und Woche (P24): Wochengrenzen in der Zeitzone der Stadt,
-- auch über die Zeitumstellung, Gleichstand, Grenzen, ausgeblendete Konten,
-- der eigene Platz außerhalb der Liste, Rechte und das Löschen eines Kontos.
--
-- Zwei Städte (Berlin-Zeit und New-York-Zeit) entstehen direkt in den
-- Tabellen. Punkte stehen als Anspruch und Journalzeile mit gewählter Zeit da,
-- so wie collect_fact sie schreibt, nur mit festem Zeitpunkt. Ein gelöstes
-- Rätsel läuft über submit_puzzle_answer. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(49);

select set_config('t.a', 'a2400000-0000-4000-8000-00000000000a', true),
       set_config('t.b', 'a2400000-0000-4000-8000-00000000000b', true),
       set_config('t.c', 'a2400000-0000-4000-8000-00000000000c', true),
       set_config('t.d', 'a2400000-0000-4000-8000-00000000000d', true),
       set_config('t.e', 'a2400000-0000-4000-8000-00000000000e', true),
       set_config('t.g', 'a2400000-0000-4000-8000-00000000000f', true);
insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), anonym, '{}', '{}'
  from (values (current_setting('t.a'), 'p24-a@test.local', false),
               (current_setting('t.b'), 'p24-b@test.local', false),
               (current_setting('t.c'), 'p24-c@test.local', false),
               (current_setting('t.d'), 'p24-d@test.local', false),
               (current_setting('t.e'), 'p24-e@test.local', false),
               (current_setting('t.g'), null, true)) u(id, mail, anonym);

create function pg_temp.login(p_user text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', case when p_user is null then '' else jsonb_build_object('sub', p_user,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text end, true)
$$;
create function pg_temp.try(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'ok'; exception when others then return sqlstate; end $$;

-- Namen über den Vertrag. Cara blendet sich aus, Dora hat keinen Namen.
select pg_temp.login(current_setting('t.a')), public.set_username('p24_anna', 1, gen_random_uuid());
select pg_temp.login(current_setting('t.b')), public.set_username('p24_bert', 1, gen_random_uuid());
select pg_temp.login(current_setting('t.c')), public.set_username('p24_cara', 1, gen_random_uuid());
select pg_temp.login(current_setting('t.c')), public.set_rankings_visibility(false, 2, gen_random_uuid());
select pg_temp.login(current_setting('t.e')), public.set_username('p24_emil', 1, gen_random_uuid());

-- Drei Städte: Berlin-Zeit, New-York-Zeit und ein Entwurf, je 20 Fakten.
alter table app.facts disable trigger fact_guard;
insert into app.cities (slug, country_code, timezone, status)
values ('p24-berlin', 'DE', 'Europe/Berlin', 'live'), ('p24-newyork', 'US', 'America/New_York', 'live'),
       ('p24-entwurf', 'DE', 'Europe/Berlin', 'draft');
select set_config('t.berlin', (select id::text from app.cities where slug = 'p24-berlin'), true),
       set_config('t.ny', (select id::text from app.cities where slug = 'p24-newyork'), true),
       set_config('t.draft', (select id::text from app.cities where slug = 'p24-entwurf'), true);
insert into app.facts (city_id, category_id, origin, default_language, status, published_revision, published_at)
select c.id, 'hist', 'editorial', 'de', 'published', 1, now()
  from app.cities c, generate_series(1, 20) where c.slug like 'p24-%';
insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot)
select f.id, 1, current_setting('t.a')::uuid, '{}' from app.facts f join app.cities c on c.id = f.city_id where c.slug like 'p24-%';
set constraints all immediate;
set constraints all deferred;
alter table app.facts enable trigger fact_guard;

create function pg_temp.fact(p_slug text, p_n integer) returns bigint language sql as $$
  select f.id from app.facts f join app.cities c on c.id = f.city_id
  where c.slug = p_slug order by f.id offset p_n - 1 limit 1
$$;
-- Ein Fund mit p_score Punkten zur Zeit p_at, Anspruch, Journal und Summe wie
-- collect_fact sie schreibt.
create function pg_temp.earn(p_user text, p_slug text, p_n integer, p_score bigint, p_at timestamptz)
returns void language plpgsql as $$
declare v_claim uuid;
begin
  perform pg_temp.login(p_user);
  insert into private.reward_claims (user_id, fact_id, reason, reward_rule_id)
  select p_user::uuid, pg_temp.fact(p_slug, p_n), 'discover', reward_rule_id
    from private.reward_rule_current where reason = 'discover'
  returning id into v_claim;
  insert into private.progress_entries (user_id, claim_id, xp_delta, score_delta, created_at)
  values (p_user::uuid, v_claim, 10, p_score, p_at);
  insert into app.progress_totals (user_id, xp, score) values (p_user::uuid, 10, p_score)
  on conflict (user_id) do update set xp = progress_totals.xp + 10, score = progress_totals.score + excluded.score;
end $$;

-- Woche W: Montag, 16.11.2026. In Berlin beginnt sie am 15.11. um 23:00 UTC,
-- in New York am 16.11. um 05:00 UTC.
select pg_temp.earn(current_setting('t.a'), 'p24-berlin', 1, 10, '2026-11-15 23:30+00'); -- Mo 00:30 Berlin: drin
select pg_temp.earn(current_setting('t.a'), 'p24-berlin', 2, 10, '2026-11-15 22:30+00'); -- So 23:30 Berlin: Vorwoche
select pg_temp.earn(current_setting('t.b'), 'p24-berlin', 3, 10, '2026-11-18 12:00+00');
select pg_temp.earn(current_setting('t.b'), 'p24-newyork', 1, 10, '2026-11-16 03:00+00'); -- So 22:00 New York: Vorwoche
select pg_temp.earn(current_setting('t.b'), 'p24-newyork', 2, 10, '2026-11-16 06:00+00'); -- Mo 01:00 New York: drin
select pg_temp.earn(current_setting('t.e'), 'p24-berlin', 4, 10, '2026-11-17 10:00+00');
select pg_temp.earn(current_setting('t.e'), 'p24-berlin', 5, 10, '2026-11-21 10:00+00');
select pg_temp.earn(current_setting('t.e'), 'p24-berlin', 6, 10, '2026-11-22 23:30+00'); -- Mo 00:30 Berlin: Folgewoche
select pg_temp.earn(current_setting('t.c'), 'p24-berlin', 7, 30, '2026-11-18 09:00+00'); -- ausgeblendet
select pg_temp.earn(current_setting('t.d'), 'p24-berlin', 8, 40, '2026-11-18 09:00+00'); -- ohne Namen
select set_config('t.w', '2026-11-19 12:00+00', true);

-- Ein Rätsel in Berlin, gelöst jetzt, zahlt 3 Punkte.
select private.configure_puzzle_reward_rule(10, 0, 3,
  (select version from private.reward_cause_current where cause_code = 'puzzle_solved'), 'P24-Test', gen_random_uuid());
do $$
declare v_puzzle uuid; v_version uuid;
begin
  insert into app.puzzles (fact_id) values (pg_temp.fact('p24-berlin', 9)) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question)
  values (v_version, 'de', 'Frage'), (v_version, 'en', 'Question');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts, explanation)
  values (v_version, 'de', array['Blau'], 'Erklärung'), (v_version, 'en', array['Blue'], 'Explanation');
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  perform set_config('t.puzzle', v_version::text, true);
end $$;
select pg_temp.login(current_setting('t.b'));
select is(public.submit_puzzle_answer(current_setting('t.puzzle')::uuid, 'de', 'Blau', gen_random_uuid()) #>> '{data,correct}',
  'true', 'Bert löst das Rätsel');

-- Namen und Plätze einer Liste.
create function pg_temp.board(p_city text, p_period text, p_limit integer default 100, p_at text default null)
returns table(username text, score bigint, rank bigint) language sql as $$
  select e->>'username', (e->>'score')::bigint, (e->>'rank')::bigint
    from jsonb_array_elements(private.ranking_board(p_city::uuid, p_period, p_limit,
         coalesce(p_at, current_setting('t.w'))::timestamptz)) with ordinality x(e, n) order by n
$$;

-- 1. Die Woche liegt in der Zeitzone der Stadt ------------------------------------------
select is(private.ranking_week('Europe/Berlin', '2026-11-19 12:00+00'),
  tstzrange('2026-11-15 23:00+00', '2026-11-22 23:00+00'), 'Berliner Woche: Montag 0 Uhr bis Montag 0 Uhr Ortszeit');
select is(private.ranking_week('Europe/Berlin', '2026-10-21 12:00+00'),
  tstzrange('2026-10-18 22:00+00', '2026-10-25 23:00+00'), 'die Woche der Zeitumstellung hat 169 Stunden');
select is(private.ranking_week('America/New_York', '2026-11-04 12:00+00'),
  tstzrange('2026-11-02 05:00+00', '2026-11-09 05:00+00'), 'New Yorker Woche nach der Umstellung');
select is(private.ranking_week('Europe/Berlin', '2026-11-15 23:00+00'),
  tstzrange('2026-11-15 23:00+00', '2026-11-22 23:00+00'), 'Montag 0 Uhr gehört schon zur neuen Woche');

-- 2. Wochenliste je Stadt ------------------------------------------------------------------
select results_eq($$ select * from pg_temp.board(current_setting('t.berlin'), 'week') $$,
  $$ values ('p24_emil', 20::bigint, 1::bigint), ('p24_anna', 10, 2), ('p24_bert', 10, 2) $$,
  'Berlin, Woche W: Montag 0:30 zählt, Sonntag 23:30 und der nächste Montag nicht; Gleichstand nach Name');
select results_eq($$ select * from pg_temp.board(current_setting('t.ny'), 'week') $$,
  $$ values ('p24_bert', 10::bigint, 1::bigint) $$,
  'New York, Woche W: Sonntag 22 Uhr Ortszeit zählt nicht, obwohl in Berlin schon Montag war');
select results_eq($$ select * from pg_temp.board(null, 'week') $$,
  $$ values ('p24_bert', 20::bigint, 1::bigint), ('p24_emil', 20, 1), ('p24_anna', 10, 3) $$,
  'Global, Woche W: jede Stadt in ihrer eigenen Woche');
select results_eq($$ select * from pg_temp.board(current_setting('t.berlin'), 'week', 100, '2026-11-26 12:00+00') $$,
  $$ values ('p24_emil', 10::bigint, 1::bigint) $$,
  'die Folgewoche fängt bei null an');
select is_empty($$ select * from pg_temp.board(current_setting('t.ny'), 'week', 100, '2026-12-30 12:00+00') $$,
  'eine Woche ohne Punkte ist leer');

-- 3. Gesamt je Stadt und global ----------------------------------------------------------------
select results_eq($$ select * from pg_temp.board(current_setting('t.berlin'), 'all') $$,
  $$ values ('p24_emil', 30::bigint, 1::bigint), ('p24_anna', 20, 2), ('p24_bert', 13, 3) $$,
  'Berlin gesamt, mit dem Rätsel von Bert');
select results_eq($$ select * from pg_temp.board(current_setting('t.ny'), 'all') $$,
  $$ values ('p24_bert', 20::bigint, 1::bigint) $$, 'New York gesamt');
select results_eq($$ select username, score, rank from pg_temp.board(null, 'all') where username like 'p24_%' $$,
  $$ values ('p24_bert', 33::bigint, 1::bigint), ('p24_emil', 30, 2), ('p24_anna', 20, 3) $$,
  'global gesamt: Cara und Dora fehlen und zählen für keinen Platz');
select results_eq($$ select * from pg_temp.board(current_setting('t.berlin'), 'week', 100, now()::text) $$,
  $$ values ('p24_bert', 3::bigint, 1::bigint) $$, 'diese Woche: nur das Rätsel von eben');
select is((select count(*) from pg_temp.board(null, 'all') where score <= 0), 0::bigint, 'niemand ohne Punkte');

-- 4. Form und Grenzen ---------------------------------------------------------------------------
select results_eq($$ select * from pg_temp.board(current_setting('t.berlin'), 'week', 1) $$,
  $$ values ('p24_emil', 20::bigint, 1::bigint) $$, 'höchstens p_limit Zeilen');
select is((select array_agg(k order by k) from jsonb_object_keys(private.ranking_board(current_setting('t.berlin')::uuid, 'week', 1,
  current_setting('t.w')::timestamptz) -> 0) k),
  array['equipment', 'medals', 'public_handle', 'rank', 'score', 'username'],
  'eine Zeile hat genau die Felder von get_leaderboard, keine Konto-ID');
select is(pg_temp.try($$ select public.get_ranking(null, 'month', 10) $$), '22023', 'unbekannter Zeitraum');
select is(pg_temp.try($$ select public.get_ranking(null, null, 10) $$), '22023', 'kein Zeitraum');
select is(pg_temp.try($$ select public.get_ranking(null, 'week', 0) $$), '22023', 'p_limit 0');
select is(pg_temp.try($$ select public.get_ranking(null, 'week', 101) $$), '22023', 'p_limit 101');
select is(pg_temp.try($$ select public.get_ranking(null, 'week', null) $$), '22023', 'p_limit null');
select is(pg_temp.try($$ select public.get_ranking(gen_random_uuid(), 'week', 10) $$), '22023', 'unbekannte Stadt');
select is(pg_temp.try(format('select public.get_ranking(%L, %L, 10)', current_setting('t.draft'), 'all')), '22023',
  'eine Stadt im Entwurf hat keine Rangliste');

-- 5. Der eigene Platz -----------------------------------------------------------------------------
select pg_temp.login(current_setting('t.a'));
select is((select (r->>'rank', r->>'score', r->>'username')::text
  from private.ranking_own(current_setting('t.berlin')::uuid, 'week', current_setting('t.w')::timestamptz) r),
  '(2,10,p24_anna)', 'Anna steht auf Platz 2, auch wenn die Liste nur einen zeigt');
select is(private.ranking_own(current_setting('t.ny')::uuid, 'week', current_setting('t.w')::timestamptz), null,
  'ohne Punkte in New York kein Platz');
select is(public.get_my_ranking(current_setting('t.berlin')::uuid, 'week'), null, 'diese Woche hat Anna keine Punkte');
select pg_temp.login(current_setting('t.b'));
select is((select (r->>'rank', r->>'score')::text from public.get_my_ranking(current_setting('t.berlin')::uuid, 'week') r),
  '(1,3)', 'Bert sieht seinen Platz dieser Woche');
select is((select (r->>'rank', r->>'score')::text from public.get_my_ranking(null, 'all') r),
  '(1,33)', 'und global gesamt');
select pg_temp.login(current_setting('t.c'));
select is(private.ranking_own(current_setting('t.berlin')::uuid, 'week', current_setting('t.w')::timestamptz), null,
  'ausgeblendet: kein eigener Platz');
select pg_temp.login(current_setting('t.d'));
select is(private.ranking_own(current_setting('t.berlin')::uuid, 'week', current_setting('t.w')::timestamptz), null,
  'ohne Namen: kein eigener Platz');
select pg_temp.login(current_setting('t.g'), true);
select is(public.get_my_ranking(null, 'all'), null, 'ein anonymes Konto hat keinen Platz');
select pg_temp.login(null);
select is(public.get_my_ranking(null, 'all'), null, 'ohne Token auch nicht');
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.try($$ select public.get_my_ranking(null, 'month') $$), '22023', 'eigener Platz prüft den Zeitraum');
select is(pg_temp.try(format('select public.get_my_ranking(%L, %L)', current_setting('t.draft'), 'week')), '22023',
  'und die Stadt');

-- 6. Rechte -----------------------------------------------------------------------------------------
select ok(has_function_privilege('anon', 'public.get_ranking(uuid,text,integer)', 'execute'), 'anon liest die Liste');
select ok(has_function_privilege('authenticated', 'public.get_ranking(uuid,text,integer)', 'execute'), 'Konten auch');
select ok(not has_function_privilege('anon', 'public.get_my_ranking(uuid,text)', 'execute'), 'anon hat keinen eigenen Platz');
select ok(has_function_privilege('authenticated', 'public.get_my_ranking(uuid,text)', 'execute'), 'Konten fragen ihren Platz');
select is((select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'private' and p.proname in ('ranking_week', 'ranking_check', 'ranking_scores', 'ranking_row')
    and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'))),
  0::bigint, 'die Bausteine sind von außen nicht aufrufbar');
select ok(not has_function_privilege('anon', 'private.ranking_own(uuid,text,timestamptz)', 'execute'),
  'ranking_own nur für Konten, weil get_my_ranking es aufruft');
set local role anon;
select throws_ok($$ select public.get_my_ranking(null, 'all') $$, '42501', null, 'anon: eigener Platz verweigert');
select is(jsonb_typeof(public.get_ranking(null, 'all', 10)), 'array', 'anon: die Liste kommt');
select throws_ok($$ select count(*) from private.progress_entries $$, '42501', null, 'anon liest das Journal nicht');
reset role;
set local role fact_public_reader;
select set_config('t.hidden_rows', (select count(*)::text from private.progress_entries
         where user_id in (current_setting('t.c')::uuid, current_setting('t.d')::uuid)), true),
       set_config('t.anna_rows', (select count(*)::text from private.progress_entries
         where user_id = current_setting('t.a')::uuid), true);
reset role;
select is(current_setting('t.hidden_rows'), '0', 'die Leserolle sieht keine Journalzeile von Ausgeblendeten und Namenlosen');
select is(current_setting('t.anna_rows'), '2', 'wohl die von Gelisteten');

-- 7. Ein gelöschtes Konto verschwindet ---------------------------------------------------------------
select pg_temp.login(current_setting('t.e'));
select is(pg_temp.try('select public.delete_my_account()'), 'ok', 'Emil löscht sein Konto');
select results_eq($$ select * from pg_temp.board(current_setting('t.berlin'), 'week') $$,
  $$ values ('p24_anna', 10::bigint, 1::bigint), ('p24_bert', 10, 1) $$,
  'Emil ist aus der Woche verschwunden, die anderen rücken auf');
select is((select count(*) from pg_temp.board(null, 'all') where username = 'p24_emil'), 0::bigint, 'und aus der Gesamtliste');

select * from finish();
rollback;
