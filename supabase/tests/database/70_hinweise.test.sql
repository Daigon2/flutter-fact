-- get_puzzle_hints und buy_puzzle_hint (P15): Rechte, Preis, Guthaben, einmal
-- zahlen, Sprache, Unveröffentlichtes. Löschen des Kontos steht in 60.
--
-- Die Rätsel entstehen hier selbst, an zwei veröffentlichten Fakten des Seeds.
-- Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(79);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('71111111-1111-4111-8111-111111111111', 'p15a@test.local'),
               ('72222222-2222-4222-8222-222222222222', 'p15b@test.local')) u(id, mail);

select set_config('t.fact', min(id)::text, true),
       set_config('t.fact2', max(id)::text, true)
  from app.facts where status = 'published';

-- Eine Fassung mit p_hints Hinweisen je Sprache, „<Name> de 1“ und so weiter.
create function pg_temp.make_version(p_name text, p_puzzle uuid, p_revision integer, p_hints integer)
returns uuid language plpgsql as $$
declare v_version uuid; l text;
begin
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (p_puzzle, p_revision, 'vor-ort', 'text', 'mittel') returning id into v_version;
  foreach l in array array['de', 'en'] loop
    insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, l, 'Frage ' || l);
    insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) values (v_version, l, array['Blau']);
    insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text)
    select v_version, l, n, p_name || ' ' || l || ' ' || n from generate_series(1, p_hints) n;
  end loop;
  perform set_config('t.' || p_name, v_version::text, true);
  return v_version;
end $$;
create function pg_temp.publish(p_version uuid) returns void language plpgsql as $$
begin
  update app.puzzle_versions set state = 'published' where id = p_version;
  update app.puzzles p set current_version_id = p_version from app.puzzle_versions v where v.id = p_version and p.id = v.puzzle_id;
end $$;
create function pg_temp.make_puzzle(p_name text, p_hints integer, p_fact text default null)
returns void language plpgsql as $$
declare v_puzzle uuid;
begin
  insert into app.puzzles (fact_id) values (coalesce(p_fact, current_setting('t.fact'))::bigint) returning id into v_puzzle;
  perform pg_temp.publish(pg_temp.make_version(p_name, v_puzzle, 1, p_hints));
end $$;
select pg_temp.make_puzzle('turm', 3), pg_temp.make_puzzle('tor', 3), pg_temp.make_puzzle('ohne', 0),
       pg_temp.make_puzzle('anderswo', 1, current_setting('t.fact2'));
select pg_temp.make_version('entwurf', (select puzzle_id from app.puzzle_versions where id = current_setting('t.tor')::uuid), 2, 2);

create function pg_temp.hints(p_name text, p_language text default 'de') returns jsonb language sql as $$
  select public.get_puzzle_hints(current_setting('t.' || p_name)::uuid, p_language)
$$;
create function pg_temp.buy(p_name text, p_number integer, p_price bigint, p_language text default 'de',
  p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.buy_puzzle_hint(current_setting('t.' || p_name)::uuid, p_language, p_number, p_price, p_operation) -> 'data'
$$;
-- Meldung und Detail, denn der Preis und das Guthaben stehen im Detail.
create function pg_temp.refusal(p_sql text) returns text language plpgsql as $$
declare m text; d text;
begin
  execute p_sql; return 'kein Fehler';
exception when others then
  get stacked diagnostics m = message_text, d = pg_exception_detail;
  return sqlstate || ' ' || m || ' ' || d;
end $$;
create function pg_temp.login(p_user text, p_anonymous boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role',
    'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
-- Guthaben als Korrekturbuchung, Journal und Stand zusammen.
create function pg_temp.credit(p_user uuid, p_coins bigint) returns void language plpgsql as $$
begin
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reason)
  values (p_user, 'adjustment', gen_random_uuid()::text, p_coins, 'Test');
  insert into app.wallet_balances (user_id, coin_balance) values (p_user, p_coins)
  on conflict (user_id) do update set coin_balance = wallet_balances.coin_balance + excluded.coin_balance;
end $$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- 1. Rechte ------------------------------------------------------------------
set local role anon;
select throws_ok($$ select pg_temp.hints('turm') $$, '42501', null, 'anon sieht keine Hinweisliste');
select throws_ok($$ select pg_temp.buy('turm', 1, 0) $$, '42501', null, 'anon deckt nichts auf');
select ok(public.get_fact_puzzles(current_setting('t.fact')::bigint, 'de')::text !~ 'turm de|"hints?"', 'get_fact_puzzles verrät keinen Hinweis');
select is_empty($$ select id from public.facts f where to_jsonb(f)::text ~ 'turm (de|en)' $$, 'public.facts auch nicht');
reset role;
set local role authenticated;
select pg_temp.login('71111111-1111-4111-8111-111111111111', true);
select throws_ok($$ select pg_temp.hints('turm') $$, '42501', null, 'ein Gastkonto sieht keine Hinweisliste');
select throws_ok($$ select pg_temp.buy('turm', 1, 0) $$, '42501', null, 'ein Gastkonto deckt nichts auf');
select pg_temp.login('71111111-1111-4111-8111-111111111111');
select throws_ok($$ select * from private.puzzle_hints $$, '42501', null, 'niemand liest die Hinweise direkt');
select throws_ok($$ select * from app.puzzle_hint_purchases $$, '42501', null, 'niemand liest die Käufe direkt');
select throws_ok($$ insert into app.puzzle_hint_purchases default values $$, '42501', null, 'niemand trägt sich einen Kauf ein');
select throws_ok($$ select * from private.hint_price_rules $$, '42501', null, 'die Preisregel ist intern');
select throws_ok($$ select private.configure_puzzle_hint_prices(array[0]::bigint[], 1, 'gratis') $$, '42501', null, 'authenticated ändert keinen Preis');
select throws_ok($$ select private.puzzle_hint_price(1) $$, '42501', null, 'der Preis steht nur in der Liste');
reset role;
select is_empty(
  $$ select p.oid::regprocedure::text, r.role from pg_proc p join pg_namespace n on n.oid = p.pronamespace,
       unnest(array['anon', 'service_role']) r(role)
      where n.nspname in ('public', 'private') and p.proname ~ 'puzzle_hint'
        and has_function_privilege(r.role, p.oid, 'execute') $$,
  'weder anon noch service_role führen etwas davon aus');
set local role authenticated;

-- 2. Ausgeliefert kostenlos ---------------------------------------------------
select is(pg_temp.hints('turm'),
  '[{"number":1,"price":0,"bought":false,"text":null},{"number":2,"price":0,"bought":false,"text":null},{"number":3,"price":0,"bought":false,"text":null}]'::jsonb,
  'die Liste nennt Nummer, Preis und Besitz, aber keinen Text');
select is(pg_temp.hints('ohne'), '[]'::jsonb, 'ohne Hinweise eine leere Liste');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 2, 0) $$), '55000 previous hint required ', 'Hinweis 2 erst nach Hinweis 1');
select set_config('t.r1', pg_temp.buy('turm', 1, 0)::text, true);
select is(current_setting('t.r1')::jsonb - 'puzzle_id' - 'puzzle_version_id',
  '{"language":"de","number":1,"text":"turm de 1","already_bought":false,"paid_coins":0,"coin_balance":0}'::jsonb, 'aufgedeckt, ohne Münzen');
select is(pg_temp.hints('turm') -> 0, '{"number":1,"price":0,"bought":true,"text":"turm de 1"}'::jsonb, 'danach steht der Text in der Liste');
select is(pg_temp.hints('turm') -> 1 ->> 'text', null, 'der nächste bleibt zu');
reset role;
select is((select count(*) from private.wallet_entries where user_id = '71111111-1111-4111-8111-111111111111'), 0::bigint, 'kostenlos heißt: keine Buchung');

-- 3. Preise, hier die Treppe der PWA für Weghinweise --------------------------
select throws_ok($$ select private.configure_puzzle_hint_prices(array[0,20,30]::bigint[], 0, 'Test') $$, '40001', null, 'umstellen mit veralteter Version');
select throws_ok($$ select private.configure_puzzle_hint_prices(array[0,-1]::bigint[], 1, 'Test') $$, '23514', null, 'kein negativer Preis');
select throws_ok($$ select private.configure_puzzle_hint_prices(array[0,null]::bigint[], 1, 'Test') $$, '23514', null, 'kein fehlender Preis');
select throws_ok($$ select private.configure_puzzle_hint_prices(array[]::bigint[], 1, 'Test') $$, '23514', null, 'keine leere Preisliste');
select throws_ok($$ select private.configure_puzzle_hint_prices(array[5]::bigint[], 1, ' ') $$, '22023', null, 'nicht ohne Begründung');
select is(private.configure_puzzle_hint_prices(array[0,20,30]::bigint[], 1, 'Test'), 2::bigint, 'der Eigentümer stellt per SQL um');
select is((select changes -> 'prices' from private.audit_log where action = 'configure_hint_prices' and entity_id = '2'), '[0,20,30]'::jsonb, 'und es steht im Protokoll');
select pg_temp.credit('71111111-1111-4111-8111-111111111111', 19);
set local role authenticated;
select is((select jsonb_agg(h -> 'price') from jsonb_array_elements(pg_temp.hints('turm')) h), '[0,20,30]'::jsonb, 'die Liste nennt die Preise der Regel');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 2, 20) $$), '55000 not enough coins 19', 'eine Münze zu wenig');
select is(pg_temp.hints('turm') -> 1 ->> 'bought', 'false', 'und nichts ist gekauft');
select is((select coin_balance from public.wallet_balance), 19::bigint, 'das Guthaben ist unberührt');
reset role;
select pg_temp.credit('71111111-1111-4111-8111-111111111111', 1);
set local role authenticated;
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 2, 0) $$), '40001 hint price changed 20', 'wer noch „kostenlos“ sah, wird nicht belastet');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 2, 25) $$), '40001 hint price changed 20', 'ein niedrigerer Preis auch nicht ungefragt');
select throws_ok($$ select pg_temp.buy('turm', 2, null) $$, '22023', null, 'ohne angezeigten Preis');
select is((select coin_balance from public.wallet_balance), 20::bigint, 'nichts davon hat gebucht');
select set_config('t.r2', pg_temp.buy('turm', 2, 20, 'de', 'a1500000-0000-4000-8000-000000000001')::text, true);
select is(current_setting('t.r2')::jsonb - 'puzzle_id' - 'puzzle_version_id',
  '{"language":"de","number":2,"text":"turm de 2","already_bought":false,"paid_coins":20,"coin_balance":0}'::jsonb, 'genau genug Münzen reichen, danach steht null da');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 3, 30) $$), '55000 not enough coins 0', 'mit null Münzen geht nichts mehr');
select is(pg_temp.buy('turm', 2, 20, 'de', 'a1500000-0000-4000-8000-000000000001')::text, current_setting('t.r2'), 'dieselbe Operation liefert dieselbe Antwort');
select throws_ok($$ select pg_temp.buy('turm', 3, 20, 'de', 'a1500000-0000-4000-8000-000000000001') $$, '22023', 'operation_id payload conflict', 'mit anderem Hinweis wird sie abgelehnt');
reset role;
select results_eq($$ select kind::text, coin_delta from private.wallet_entries where user_id = '71111111-1111-4111-8111-111111111111' and kind <> 'adjustment' $$,
  $$ values ('purchase'::text, -20::bigint) $$, 'genau eine Kaufbuchung');
select results_eq($$ select b.coins_paid, -w.coin_delta from app.puzzle_hint_purchases b join private.wallet_entries w on w.id = b.wallet_entry_id and w.user_id = b.user_id $$,
  $$ values (20::bigint, 20::bigint) $$, 'der Kauf zeigt auf seine Buchung, mit demselben Betrag');

-- Einmal bezahlt heißt: nie wieder bezahlt.
select pg_temp.credit('71111111-1111-4111-8111-111111111111', 100);
set local role authenticated;
select set_config('t.r3', pg_temp.buy('turm', 2, 20)::text, true);
select is(current_setting('t.r3')::jsonb - 'puzzle_id' - 'puzzle_version_id',
  '{"language":"de","number":2,"text":"turm de 2","already_bought":true,"paid_coins":0,"coin_balance":100}'::jsonb, 'ein zweiter Kauf mit neuer Operation kostet nichts');
select is(pg_temp.buy('turm', 2, 999) ->> 'paid_coins', '0', 'dann zählt auch der angezeigte Preis nicht mehr');
select is(pg_temp.hints('turm') -> 1, '{"number":2,"price":0,"bought":true,"text":"turm de 2"}'::jsonb, 'gekauft: Preis null, Text da');
select is(pg_temp.hints('turm', 'en') -> 1, '{"number":2,"price":0,"bought":true,"text":"turm en 2"}'::jsonb, 'auf Englisch ist derselbe Hinweis offen, mit englischem Text');
select is(pg_temp.buy('turm', 2, 20, 'en') ->> 'text', 'turm en 2', 'die Antwort kommt in der gefragten Sprache');
select is(pg_temp.buy('turm', 1, 0, 'en') ->> 'already_bought', 'true', 'auch was kostenlos war, bleibt offen');
select is(pg_temp.buy('tor', 1, 0) ->> 'already_bought', 'false', 'ein anderes Rätsel fängt von vorn an');
select is((select coin_balance from public.wallet_balance), 100::bigint, 'bis hierhin keine weitere Münze');
select pg_temp.login('72222222-2222-4222-8222-222222222222');
select is((select count(*) from jsonb_array_elements(pg_temp.hints('turm')) h where (h ->> 'bought')::boolean or h ->> 'text' is not null), 0::bigint, 'Konto B sieht nichts von den Käufen von A');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 2, 20) $$), '55000 previous hint required ', 'und muss selbst bei Hinweis 1 anfangen');
select is(pg_temp.buy('turm', 1, 0) ->> 'already_bought', 'false', 'Konto B deckt Hinweis 1 für sich auf');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 2, 20) $$), '55000 not enough coins 0', 'ein Konto ohne jede Buchung hat null Münzen');
reset role;

-- Ein neuer Preis gilt für Neues, der letzte für alle weiteren Nummern.
select set_config('t.rule', private.configure_puzzle_hint_prices(array[0,5]::bigint[], 2, 'Test')::text, true);
set local role authenticated;
select pg_temp.login('71111111-1111-4111-8111-111111111111');
select is((select jsonb_agg(h -> 'price') from jsonb_array_elements(pg_temp.hints('turm')) h), '[0,0,5]'::jsonb, 'Hinweis 3 kostet den letzten Preis, Gekauftes nichts');
select is(pg_temp.refusal($$ select pg_temp.buy('turm', 3, 30) $$), '40001 hint price changed 5', 'der alte Preis gilt nicht mehr');
select is(pg_temp.buy('turm', 3, 5) ->> 'coin_balance', '95', 'der neue schon');
reset role;
select is((select sum(coin_delta)::bigint from private.wallet_entries where user_id = '71111111-1111-4111-8111-111111111111'),
  (select coin_balance from app.wallet_balances where user_id = '71111111-1111-4111-8111-111111111111'), 'Journal und Stand stimmen überein');

-- Auch an der Funktion vorbei kein zweiter Kauf und kein Minus.
select throws_ok($$ insert into app.puzzle_hint_purchases (user_id, puzzle_id, hint_index, puzzle_version_id, coins_paid, operation_id)
  select user_id, puzzle_id, hint_index, puzzle_version_id, 0, gen_random_uuid() from app.puzzle_hint_purchases where coins_paid = 20 $$, '23505', null, 'ein zweiter Kauf scheitert an der Tabelle');
select throws_ok($$ insert into private.wallet_entries (user_id, kind, source_key, coin_delta)
  select user_id, kind, source_key, coin_delta from private.wallet_entries where kind = 'purchase' limit 1 $$, '23505', null, 'eine zweite Buchung auch');
select throws_ok($$ insert into app.puzzle_hint_purchases (user_id, puzzle_id, hint_index, puzzle_version_id, coins_paid, operation_id)
  select '72222222-2222-4222-8222-222222222222', puzzle_id, 2, puzzle_version_id, 20, gen_random_uuid() from app.puzzle_hint_purchases where coins_paid = 20 $$, '23514', null, 'bezahlt ohne Buchung gibt es nicht');
select throws_ok($$ update app.wallet_balances set coin_balance = -1 $$, '23514', null, 'das Guthaben wird nie negativ');
select throws_ok($$ update app.puzzle_hint_purchases set coins_paid = 0 $$, '55000', null, 'Käufe sind unveränderlich');
select throws_ok($$ delete from private.hint_price_rules $$, '55000', null, 'Preisregeln auch');

-- 4. Sprache und unbekannte Nummern --------------------------------------------
set local role authenticated;
select throws_ok($$ select pg_temp.hints('turm', 'it') $$, '22023', 'puzzle not available in this language', 'kein Ersatz durch Deutsch in der Liste');
select throws_ok($$ select pg_temp.buy('turm', 1, 0, 'it') $$, '22023', 'puzzle not available in this language', 'und keiner beim Aufdecken');
select throws_ok($$ select pg_temp.buy('turm', 4, 5) $$, '22023', 'hint not available', 'eine Nummer, die es nicht gibt');
select throws_ok($$ select pg_temp.hints('turm', null) $$, '22023', null, 'ohne Sprache');
select throws_ok($$ select pg_temp.buy('turm', 1, 0, 'de', null) $$, '22023', null, 'ohne Operationskennung');

-- 5. Nicht veröffentlicht -------------------------------------------------------
select is(pg_temp.buy('anderswo', 1, 0) ->> 'text', 'anderswo de 1', 'vorher offen');
select throws_ok($$ select pg_temp.hints('entwurf') $$, '22023', 'published puzzle required', 'ein Entwurf klingt wie ein unbekanntes Rätsel');
select throws_ok($$ select pg_temp.buy('entwurf', 1, 0) $$, '22023', 'published puzzle required', 'und gibt nichts her');
reset role;
-- Neue Fassung mit geändertem Text: gekauft bleibt gekauft.
select pg_temp.publish(current_setting('t.entwurf')::uuid);
update app.facts set status = 'archived' where id = current_setting('t.fact2')::bigint;
set local role authenticated;
select throws_ok($$ select pg_temp.hints('tor') $$, '40001', 'puzzle version is no longer current', 'überholte Fassung: neu laden');
select throws_ok($$ select pg_temp.buy('tor', 2, 5) $$, '40001', 'puzzle version is no longer current', 'überholte Fassung: kein Kauf');
select is(pg_temp.hints('entwurf') -> 0, '{"number":1,"price":0,"bought":true,"text":"entwurf de 1"}'::jsonb, 'Hinweis 1 bleibt in der neuen Fassung offen');
select throws_ok($$ select pg_temp.hints('anderswo') $$, '22023', 'published puzzle required', 'archivierter Fakt: auch Gekauftes ist weg');
select throws_ok($$ select pg_temp.buy('anderswo', 1, 0) $$, '22023', 'published puzzle required', 'archivierter Fakt: kein Aufdecken');
reset role;
update app.puzzles set archived_at = now() where id = (select puzzle_id from app.puzzle_versions where id = current_setting('t.ohne')::uuid);
set local role authenticated;
select throws_ok($$ select pg_temp.hints('ohne') $$, '22023', 'published puzzle required', 'archiviertes Rätsel');
reset role;
update app.cities set status = 'draft';
set local role authenticated;
select throws_ok($$ select pg_temp.hints('turm') $$, '22023', 'published puzzle required', 'Stadt nicht mehr freigeschaltet: keine Liste');
select throws_ok($$ select pg_temp.buy('turm', 1, 0) $$, '22023', 'published puzzle required', 'Stadt nicht mehr freigeschaltet: kein Kauf');

reset role;
select * from finish();
rollback;
