-- Invariante (P04b, Nr. 22): der angezeigte Stand ist immer die Summe der
-- Journale, für Münzen, XP und Punkte, nach einer Mischung aller Befehle, die
-- buchen können, samt Wiederholungen und Ablehnungen.
--
-- 50 und 70 prüfen das je für Rätsel und für Hinweise. Hier laufen Sammeln,
-- Rätsel und Hinweise durcheinander über zwei Konten. Den Stand liest das Konto
-- selbst, das Journal liest der Eigentümer. Beträge sind erfunden.

begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a2200000-0000-4000-8000-00000000000a', 'p04b-a@test.local'),
               ('a2200000-0000-4000-8000-00000000000b', 'p04b-b@test.local')) u(id, mail);
select private.configure_puzzle_reward_rule(7, 3, 2, 2, 'P04b-Test', gen_random_uuid());
select private.configure_puzzle_hint_prices(array[0, 11, 40]::bigint[], 1, 'P04b-Test');

-- Zwei Rätsel mit der Lösung „Blau“ und drei Hinweisen.
create function pg_temp.make_puzzle(p_name text) returns void language plpgsql as $$
declare v_puzzle uuid; v_version uuid;
begin
  insert into app.puzzles (fact_id) select min(id) from app.facts where status = 'published' returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) select v_version, l, 'Frage' from unnest(array['de', 'en']) l;
  insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) select v_version, l, array['Blau'] from unnest(array['de', 'en']) l;
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text)
  select v_version, l, n, 'Hinweis' from unnest(array['de', 'en']) l, generate_series(1, 3) n;
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  perform set_config('t.' || p_name, v_version::text, true);
end $$;
select pg_temp.make_puzzle('r1'), pg_temp.make_puzzle('r2');
select set_config('t.f' || n, jsonb_build_object('id', id, 'lat', extensions.st_y(g), 'lng', extensions.st_x(g))::text, true)
  from (select id, location::extensions.geometry g, row_number() over (order by id) n from app.facts
         where status = 'published' and location is not null) f where n <= 3;

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'a2200000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
create function pg_temp.collect(p_fact text, p_accuracy float8 default 5, p_operation uuid default gen_random_uuid())
returns jsonb language sql as $$
  select public.collect_fact((f ->> 'id')::bigint, (f ->> 'lat')::float8, (f ->> 'lng')::float8, p_accuracy,
    clock_timestamp(), p_operation) -> 'data'
    from (select current_setting('t.' || p_fact)::jsonb f) x
$$;
create function pg_temp.note(p_fact text) returns jsonb language sql as $$
  select public.record_offline_collection((current_setting('t.' || p_fact)::jsonb ->> 'id')::bigint, gen_random_uuid())
$$;
create function pg_temp.answer(p_name text, p_answer text, p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.submit_puzzle_answer(current_setting('t.' || p_name)::uuid, 'de', p_answer, p_operation) -> 'data'
$$;
create function pg_temp.hint(p_name text, p_number integer, p_price bigint, p_operation uuid default gen_random_uuid())
returns jsonb language sql as $$
  select public.buy_puzzle_hint(current_setting('t.' || p_name)::uuid, 'de', p_number, p_price, p_operation) -> 'data'
$$;
-- Was das angemeldete Konto selbst sieht.
create function pg_temp.shown() returns jsonb language sql as $$
  select jsonb_build_array(coin_balance, xp, score) from public.wallet_balance join public.progress_totals using (user_id)
$$;
-- Was die Journale ergeben.
create function pg_temp.booked(p_tag text) returns jsonb language sql as $$
  select jsonb_build_array(
    (select coalesce(sum(coin_delta), 0) from private.wallet_entries where user_id = u.id),
    (select coalesce(sum(xp_delta), 0) from private.progress_entries where user_id = u.id),
    (select coalesce(sum(score_delta), 0) from private.progress_entries where user_id = u.id))
    from (select ('a2200000-0000-4000-8000-00000000000' || p_tag)::uuid id) u
$$;
grant execute on all functions in schema pg_temp to authenticated;

set local role authenticated;
select pg_temp.login('a');
select is(pg_temp.shown(), '[0,0,0]'::jsonb, 'A fängt bei null an');

-- Konto A: alles, was gutschreibt oder abzieht, jeweils mit Wiederholung.
select pg_temp.note('f1');
select pg_temp.collect('f1');
select pg_temp.collect('f1');
select pg_temp.collect('f2');
select throws_ok($$ select pg_temp.collect('f3', 31) $$, '22023', null, 'abgelehntes Sammeln');
select pg_temp.answer('r1', 'Rot');
select pg_temp.answer('r1', 'Blau', 'a2200000-0000-4000-8000-000000000001');
select pg_temp.answer('r1', 'Blau', 'a2200000-0000-4000-8000-000000000001');
select pg_temp.answer('r1', 'Blau');
select pg_temp.hint('r2', 1, 0);
select pg_temp.hint('r2', 2, 11, 'a2200000-0000-4000-8000-000000000002');
select pg_temp.hint('r2', 2, 11, 'a2200000-0000-4000-8000-000000000002');
select pg_temp.hint('r2', 2, 11);
select throws_ok($$ select pg_temp.hint('r2', 3, 1) $$, '40001', null, 'abgelehnter Kauf: falscher Preis');

-- Konto B: dieselben Fakten und Rätsel, dazu zu wenig Guthaben.
select pg_temp.login('b');
select pg_temp.answer('r2', 'Blau');
select pg_temp.hint('r1', 1, 0);
select throws_ok($$ select pg_temp.hint('r1', 2, 11) $$, '55000', 'not enough coins', 'abgelehnter Kauf: 7 Münzen reichen nicht für 11');
select pg_temp.note('f2');
select pg_temp.collect('f1');
select pg_temp.hint('r1', 2, 11);
select pg_temp.hint('r1', 3, 40);
select set_config('t.shown_b', pg_temp.shown()::text, true);
select pg_temp.login('a');
select pg_temp.hint('r2', 3, 40);
select pg_temp.answer('r2', 'Blau');
select set_config('t.shown_a', pg_temp.shown()::text, true);

-- Von Hand gerechnet. A: 2x sammeln, 2x lösen, Hinweise für 11 und 40.
-- B: 1x sammeln, 1x lösen, dieselben Hinweise.
-- A löst r2 nach drei Hinweisen: 7 - 3 * 3 wäre negativ, es bleibt 1 (J30, P91).
select is(current_setting('t.shown_a')::jsonb, '[57,26,24]'::jsonb, 'A: 100 + 7 + 1 - 51 Münzen, 20 + 6 XP, 20 + 4 Punkte');
select is(current_setting('t.shown_b')::jsonb, '[6,13,12]'::jsonb, 'B: 50 + 7 - 51 Münzen, 10 + 3 XP, 10 + 2 Punkte');
select throws_ok($$ select * from private.wallet_entries $$, '42501', null, 'das Münzjournal selbst bleibt zu');
select throws_ok($$ select * from private.progress_entries $$, '42501', null, 'das XP-Journal auch');
select throws_ok($$ update app.wallet_balances set coin_balance = 999 $$, '42501', null, 'den Stand ändert kein Konto direkt');
select throws_ok($$ update app.progress_totals set xp = 999 $$, '42501', null, 'XP und Punkte auch nicht');
reset role;

select is(current_setting('t.shown_a')::jsonb, pg_temp.booked('a'), 'A: was dasteht, ist die Summe der Journale');
select is(current_setting('t.shown_b')::jsonb, pg_temp.booked('b'), 'B: was dasteht, ist die Summe der Journale');
-- Für jedes Konto der Datenbank, auch für eines, dem die Zeile auf einer Seite fehlt.
select is_empty(
  $$ select user_id, b.coin_balance, j.coins from app.wallet_balances b
       full join (select user_id, sum(coin_delta) coins from private.wallet_entries group by 1) j using (user_id)
      where coalesce(b.coin_balance, 0) <> coalesce(j.coins, 0) $$,
  'kein Konto hat andere Münzen als sein Journal');
select is_empty(
  $$ select user_id, t.xp, t.score, j.xp, j.score from app.progress_totals t
       full join (select user_id, sum(xp_delta) xp, sum(score_delta) score from private.progress_entries group by 1) j using (user_id)
      where (coalesce(t.xp, 0), coalesce(t.score, 0)) <> (coalesce(j.xp, 0), coalesce(j.score, 0)) $$,
  'und keins andere XP oder Punkte');

select * from finish();
rollback;
