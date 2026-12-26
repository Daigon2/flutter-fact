-- Rallye (P126, D42 bis D45, D51). Den Ablauf einer Runde prüft der Vertrag der
-- App (test/server_contract/rally_server_contract.dart), mit jeder Zeile aus 1.5
-- der Fälle. Hier steht, was ein Handy nicht sieht: Rechte, Angriffe, der
-- Auslieferungszustand, Aufräumen, Löschen und das Münzjournal.
-- Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(108);

-- Leute, eine Stadt und zwölf Stationen ---------------------------------------------
create temp table who (name text primary key, id uuid not null default gen_random_uuid(), guest boolean not null);
insert into who (name, guest)
values ('anna', false), ('bert', false), ('cleo', false), ('dora', false), ('emil', false), ('fred', false), ('mod', false),
       ('gast', true), ('gina', true), ('gabi', true);
insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id, 'authenticated', 'authenticated', case when not guest then 'p126-' || name || '@test.local' end, now(), now(), guest, '{}', '{}' from who;
insert into private.user_roles (user_id, role) select id, 'moderator' from who where name = 'mod';

create temp table station (no integer primary key, version uuid not null default gen_random_uuid(), fact bigint);
insert into station (no) select generate_series(1, 12);
insert into app.cities (id, slug, country_code, timezone, center, status)
values ('a1260000-0000-4000-8000-000000000001', 'p126', 'DE', 'Europe/Berlin', 'SRID=4326;POINT(9.93 51.53)', 'live');
insert into app.city_texts (city_id, language_code, name) select 'a1260000-0000-4000-8000-000000000001', l, 'Teststadt' from unnest(array['de', 'en']) l;
insert into app.categories (id, sort_order) values ('p126', 99);
insert into app.category_texts (category_id, language_code, label) select 'p126', l, 'Test' from unnest(array['de', 'en']) l;
do $$
declare s record; v_fact bigint; v_puzzle uuid;
begin
  for s in select * from station order by no loop
    insert into app.facts (city_id, category_id, location, quality_score, origin, author_id, default_language)
    values ('a1260000-0000-4000-8000-000000000001', 'p126', extensions.st_setsrid(extensions.st_makepoint(9.93, 51.53 + s.no * 0.00135), 4326)::extensions.geography, 2, 'editorial', (select id from who where name = 'mod'), 'de') returning id into v_fact;
    update station set fact = v_fact where no = s.no;
    insert into app.fact_texts (fact_id, language_code, title, body, place, translation_status)
    values (v_fact, 'de', 'Geschichte ' || s.no, 'Text', 'Platz ' || s.no || ', Altstadt', 'approved'), (v_fact, 'en', 'Story ' || s.no, 'Text', 'Square ' || s.no, 'approved');
    insert into app.fact_sources (fact_id, position, citation) values (v_fact, 1, 'Quelle');
    insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, (select id from who where name = 'mod'), '{}');
    update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
    insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
    insert into app.puzzle_versions (id, puzzle_id, revision_no, presentation_type, evaluation_type, difficulty) values (s.version, v_puzzle, 1, 'inschrift', 'text', 'mittel');
    insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (s.version, 'de', 'Was steht hier?'), (s.version, 'en', 'What is here?');
    insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts, explanation)
    select s.version, l, array['geheim' || s.no], 'erklaert' || s.no from unnest(array['de', 'en']) l;
    insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text) select s.version, l, 1, 'tipp' || s.no from unnest(array['de', 'en']) l;
    update app.puzzle_versions set state = 'published' where id = s.version;
    update app.puzzles set current_version_id = s.version where id = v_puzzle;
  end loop;
end $$;

-- Helfer: als eine Person über den Vertrag der App rufen ------------------------------
create function pg_temp.id(p_who text) returns uuid language sql stable as $$ select id from who where name = p_who $$;
create function pg_temp.login(p_who text) returns void language sql as $$
  select set_config('request.jwt.claims', coalesce((select jsonb_build_object('sub', id, 'role', 'authenticated', 'is_anonymous', guest)::text from who where name = p_who), ''), true)
$$;
create function pg_temp.call(p_who text, p_sql text) returns jsonb language plpgsql as $$
declare v jsonb;
begin
  perform pg_temp.login(p_who);
  set local role authenticated;
  execute 'select to_jsonb(' || p_sql || ')' into v;
  reset role;
  return v;
end $$;
-- „ok“ oder Code und Meldung.
create function pg_temp.try(p_who text, p_sql text) returns text language plpgsql as $$
begin perform pg_temp.call(p_who, p_sql); return 'ok'; exception when others then return sqlstate || ' ' || sqlerrm; end $$;
create function pg_temp.try_sql(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'ok'; exception when others then return sqlstate || ' ' || sqlerrm; end $$;
create function pg_temp.open_sql(p_teams integer default 1, p_stations integer default 3) returns text language sql as $$
  select format('public.rally_open_quick(%L, %L::text[], 51.53, 9.93, 60, %s, %L, %L, gen_random_uuid())', 'a1260000-0000-4000-8000-000000000001',
    (select array_agg(version::text order by no) from station where no <= p_stations), p_teams, 'Lea', 'de')
$$;
create function pg_temp.open(p_who text, p_teams integer default 1, p_stations integer default 3) returns jsonb language sql as $$
  select pg_temp.call(p_who, pg_temp.open_sql(p_teams, p_stations))
$$;
create function pg_temp.join_sql(p_code text, p_name text default 'Mia') returns text language sql as $$
  select format('public.rally_join(%L, %L, false, %L, gen_random_uuid())', p_code, p_name, 'de')
$$;
create function pg_temp.act_sql(p_round uuid, p_action text, p_args jsonb default '{}') returns text language sql as $$
  select format('public.rally_act(%L, %L, %L, %L, gen_random_uuid())', p_round, p_action, p_args, 'de')
$$;
create function pg_temp.act(p_who text, p_round uuid, p_action text, p_args jsonb default '{}') returns jsonb language sql as $$
  select pg_temp.call(p_who, pg_temp.act_sql(p_round, p_action, p_args))
$$;
create function pg_temp.answer(p_no integer, p_answer text, p_attempt integer default 1) returns jsonb language sql as $$
  select jsonb_build_object('station', p_no, 'attempt', p_attempt, 'language', 'de', 'answer', p_answer)
$$;
-- Ankommen und richtig antworten.
create function pg_temp.solve(p_who text, p_round uuid, p_no integer) returns void language plpgsql as $$
begin
  perform pg_temp.act(p_who, p_round, 'arrive', jsonb_build_object('station', p_no, 'kind', 'located'));
  perform pg_temp.act(p_who, p_round, 'answer', pg_temp.answer(p_no, 'geheim' || p_no));
end $$;
-- Eine ganze Runde mit einem Team, beide bekommen am Ende einen Bonus angeboten.
create function pg_temp.play(p_one text, p_two text) returns uuid language plpgsql as $$
declare r jsonb := pg_temp.open(p_one); v uuid := (r ->> 'id')::uuid;
begin
  perform pg_temp.call(p_two, pg_temp.join_sql(r ->> 'code'));
  perform pg_temp.act(p_one, v, 'start');
  perform pg_temp.solve(p_one, v, n) from generate_series(1, 3) n;
  return v;
end $$;

-- 1. Rechte (T87) ------------------------------------------------------------------------
create temp view rally_table as select c.oid, c.oid::regclass::text as name, c.relrowsecurity from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname in ('app', 'private') and c.relkind = 'r' and c.relname like 'rally\_%';
select is((select count(*) from rally_table), 11::bigint, 'elf Tabellen');
select is_empty($$ select name from rally_table where not relrowsecurity $$, 'jede mit RLS');
select is_empty($$ select name, r, p from rally_table, unnest(array['anon', 'authenticated', 'service_role']) r, unnest(array['select', 'insert', 'update', 'delete', 'truncate']) p where has_table_privilege(r, oid, p) $$,
  'keine Tabelle ist für eine Rolle der API offen');
select is_empty($$ select c.name, a.attname from rally_table c join pg_attribute a on a.attrelid = c.oid and a.attnum > 0, unnest(array['anon', 'authenticated']) r where has_column_privilege(r, c.oid, a.attnum, 'select, insert, update') $$, 'auch keine Spalte');
select is_empty($$ select t.name, p.polname from rally_table t join pg_policy p on p.polrelid = t.oid where p.polroles <> array['fact_runtime'::regrole::oid] $$, 'jede Regel gilt nur fact_runtime');
create temp view rally_function as select p.oid, n.nspname, p.proname, p.prosecdef, p.proowner::regrole::text as owner, p.proconfig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'private') and p.proname like 'rally\_%';
select is_empty($$ select nspname, proname, r from rally_function, unnest(array['anon', 'service_role']) r where has_function_privilege(r, oid, 'execute') $$, 'ohne Anmeldung ist keine Funktion erreichbar');
select set_eq($$ select proname from rally_function where nspname = 'public' $$,
  array['rally_preview', 'rally_open_quick', 'rally_join', 'rally_current', 'rally_get_round', 'rally_act', 'rally_list_reports', 'rally_resolve_report'], 'acht Funktionen im Vertrag');
select set_eq($$ select proname from rally_function where nspname = 'private' and has_function_privilege('authenticated', oid, 'execute') $$,
  array['rally_preview', 'rally_open_quick', 'rally_join', 'rally_current', 'rally_get_round', 'rally_act', 'rally_list_reports', 'rally_resolve_report', 'rally_may_listen'],
  'von den Bausteinen ist keiner von außen aufrufbar');
select is_empty($$ select proname from rally_function where (prosecdef and owner <> 'fact_runtime' and proname <> 'rally_signal') or proconfig is distinct from array['search_path=""'] $$, 'fremde Rechte nur als fact_runtime, search_path überall leer');

-- 2. So wird ausgeliefert: aus ---------------------------------------------------------------
select is(pg_temp.try('anna', $$ public.rally_preview('AAAAA') $$), '55000 rally disabled', 'ausgeliefert ist die Rallye aus');
select is(pg_temp.try('anna', pg_temp.open_sql()), '55000 rally disabled', 'auch das Anlegen');
select is(pg_temp.try('gast', $$ public.rally_current('de') $$), '55000 rally disabled', 'auch für Gäste');
update private.rally_settings set enabled = true;
select is(pg_temp.try('gast', $$ public.rally_preview('AAAAA') $$), '42501 registered account required', 'D42 abgelehnt oder offen: Gäste bleiben draußen');
select is(pg_temp.try('gast', pg_temp.join_sql('AAAAA')), '42501 registered account required', 'auch beim Beitreten');
select is(pg_temp.try('anna', $$ public.rally_preview('AAAAA') $$), 'ok', 'Konten spielen trotzdem');
select is(pg_temp.try(null, $$ public.rally_preview('AAAAA') $$), '42501 registered account required', 'ohne Person geht nichts');
update private.rally_settings set guests_allowed = true;
select is(pg_temp.try('gast', $$ public.rally_preview('AAAAA') $$), 'ok', 'mit dem zweiten Schalter dürfen Gäste');
select is(pg_temp.try('gast', pg_temp.open_sql()), '42501 registered account required', 'aber nie eine Runde anlegen');

-- 3. Gäste und der Rest der App (T90) -----------------------------------------------------------
-- Jede Funktion, die Angemeldete rufen dürfen und Fremde nicht, weist ein anonymes
-- Konto ab. Kommt eine dazu, die das vergisst, wird dieser Test rot.
create function pg_temp.with_nulls(p_function oid) returns text language sql stable as $$
  select format('%s(%s)', p.oid::regproc, (select coalesce(string_agg('null::' || format_type(t, null), ',' order by o), '') from unnest(p.proargtypes::oid[]) with ordinality a(t, o))) from pg_proc p where p.oid = p_function
$$;
select is_empty($$ select f, said from (select p.oid::regprocedure::text as f, pg_temp.try('gast', pg_temp.with_nulls(p.oid)) as said from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f' and p.proname !~ '^rally_' and p.proname not in ('get_kiosk', 'get_my_ranking')
      and has_function_privilege('authenticated', p.oid, 'execute') and not has_function_privilege('anon', p.oid, 'execute')
      and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')) x where said !~ '^42501' $$, 'jede andere Funktion weist einen Gast ab');
select is(pg_temp.call('gast', $$ public.get_my_ranking(null, 'all') $$), null, 'und in der Rangliste steht er nicht');
select is(pg_temp.call('gast', 'array(select id from public.profiles)'), '[]'::jsonb, 'ein Gast hat kein Profil und sieht keines');

-- 4. Namen (T6) ---------------------------------------------------------------------------------
select is(private.round_name_clean(n), want, 'Name: ' || said) from (values
  (U&'  Lea \00A0 Marie ', 'Lea Marie', 'Leerraum'), ('Thomas Pastor', 'Thomas Pastor', 'kein Wort über die Wortgrenze'),
  (U&'Mia \+01F469\200D\+01F680', U&'Mia \+01F469\200D\+01F680', 'Emoji mit Verbinder'), (repeat('b', 21), null, 'zu lang'), ('...', null, 'kein Buchstabe'),
  (U&'Lea\202EaeL', null, 'Umkehrzeichen'), (U&'L\200Dea', null, 'Verbinder zwischen Buchstaben'), ('h1tler', null, 'mit Ziffern'), ('f u c k', null, 'in Einzelbuchstaben'),
  (U&'\+01D41F\+01D42E\+01D41C\+01D424', null, 'in Zierschrift')) c(n, want, said);

-- 5. Was wer sieht -------------------------------------------------------------------------------
select set_config('t.duel', r ->> 'id', true), set_config('t.code', r ->> 'code', true) from (select pg_temp.open('anna', 2) as r) x;
select is(pg_temp.call('gast', format('public.rally_preview(%L)', current_setting('t.code'))) #> '{preview,member_count}', '1'::jsonb, 'die Vorschau nennt eine Zahl');
select unalike(pg_temp.call('gast', format('public.rally_preview(%L)', current_setting('t.code')))::text, '%Lea%', 'und keinen Namen');
select is(pg_temp.try('dora', format('public.rally_get_round(%L, %L)', current_setting('t.duel'), 'de')), 'P0002 round not found', 'Fremde bekommen die Runde nicht');
select is(pg_temp.try('dora', format('public.rally_get_round(%L, %L)', gen_random_uuid(), 'de')), 'P0002 round not found', 'und dieselbe Antwort wie bei einer, die es nicht gibt');
select is(pg_temp.try('dora', pg_temp.act_sql(current_setting('t.duel')::uuid, 'start')), 'P0002 round not found', 'handeln können sie auch nicht');
select is(pg_temp.call('gast', pg_temp.join_sql(current_setting('t.code'), 'lea')) #>> '{round,members,1,name}', 'lea 2', 'ein doppelter Name bekommt eine Nummer');
select is(pg_temp.try('gast', pg_temp.act_sql(current_setting('t.duel')::uuid, 'start')), '42501 lead required', 'ein Gast startet nicht neben dem Gastgeber');
select is(pg_temp.act('anna', current_setting('t.duel')::uuid, 'start') ->> 'outcome', 'applied', 'die Runde läuft');
select set_config('t.team', (select team_no::text from app.rally_members where round_id = current_setting('t.duel')::uuid and user_id = pg_temp.id('anna')), true);
select set_config('t.mine', (select station_no::text from app.rally_team_stations where round_id = current_setting('t.duel')::uuid and position = 1 and team_no = current_setting('t.team')::integer), true),
       set_config('t.theirs', (select station_no::text from app.rally_team_stations where round_id = current_setting('t.duel')::uuid and position = 1 and team_no <> current_setting('t.team')::integer), true);
create function pg_temp.seen(p_who text) returns text language sql as $$ select pg_temp.call(p_who, format('public.rally_get_round(%L, %L)', current_setting('t.duel'), 'de'))::text $$;
select unalike(pg_temp.seen('anna'), '%geheim%', 'im Stand steht keine Lösung');
select unalike(pg_temp.seen('anna'), '%erklaert%', 'keine Erklärung');
select unalike(pg_temp.seen('anna'), '%tipp%', 'und kein Hinweis, nur dass es einen gibt');
select pg_temp.solve('gast', current_setting('t.duel')::uuid, current_setting('t.theirs')::integer);
select unalike(pg_temp.seen('anna'), '%geheim%', 'die Antwort des anderen Teams auch nicht');
select alike(pg_temp.seen('gast'), '%erklaert%', 'das eigene Team liest nach der richtigen Antwort die Erklärung');
select is((select t ->> 'done' from jsonb_array_elements(pg_temp.seen('anna')::jsonb -> 'teams') t where t ->> 'no' <> current_setting('t.team')), '1', 'vom anderen Team sieht man, wie weit es ist');
select is(pg_temp.try('anna', pg_temp.act_sql(current_setting('t.duel')::uuid, 'answer', pg_temp.answer(current_setting('t.theirs')::integer, 'x'))), '55000 not the current station',
  'für das andere Team antworten geht nicht: die Station meint immer die des eigenen');
select is(pg_temp.try('anna', pg_temp.act_sql(current_setting('t.duel')::uuid, 'hint', jsonb_build_object('station', current_setting('t.mine')::integer))), '55000 not the current station', 'vor der Ankunft gibt es keinen Hinweis');
select is(pg_temp.try('anna', pg_temp.act_sql(current_setting('t.duel')::uuid, 'answer', pg_temp.answer(current_setting('t.mine')::integer, 'x'))), '55000 not the current station', 'und keine Antwort');
select pg_temp.act('anna', current_setting('t.duel')::uuid, 'arrive', jsonb_build_object('station', current_setting('t.mine')::integer, 'kind', 'located'));
select is(pg_temp.try('anna', pg_temp.act_sql(current_setting('t.duel')::uuid, 'answer', pg_temp.answer(current_setting('t.mine')::integer, repeat('x', 1001)))), '22023 answer does not fit', 'eine überlange Antwort kostet keinen Versuch');
select is((select count(*) from app.rally_answers where round_id = current_setting('t.duel')::uuid and team_no = current_setting('t.team')::integer), 0::bigint, 'es steht keine in der Tabelle');
select is(pg_temp.try('anna', pg_temp.act_sql(current_setting('t.duel')::uuid, 'boost')), '0A000 unknown action', 'eine unbekannte Aktion');

-- 6. Codes raten und Sperren ------------------------------------------------------------------------
select is((select count(*) from generate_series(1, 9) n where pg_temp.call('emil', $$ public.rally_preview('ZZZZZ') $$) = '{"found": false}'), 9::bigint, 'neun falsche Codes: nicht gefunden');
insert into app.user_blocks (blocker_id, blocked_id, scope) values (pg_temp.id('anna'), pg_temp.id('emil'), 'player');
select is(pg_temp.call('emil', format('public.rally_preview(%L)', current_setting('t.code'))), '{"found": false}'::jsonb, 'eine Sperre sieht aus wie ein falscher Code');
select is(pg_temp.try('emil', format('public.rally_preview(%L)', current_setting('t.code'))), '54000 too many attempts', 'und zählt wie einer: beim elften ist Schluss');
select is(pg_temp.try('emil', pg_temp.join_sql(current_setting('t.code'))), '54000 too many attempts', 'auch beim Beitreten');
insert into app.user_blocks (blocker_id, blocked_id, scope) values (pg_temp.id('fred'), pg_temp.id('anna'), 'player');
select is(pg_temp.call('fred', format('public.rally_preview(%L)', current_setting('t.code'))), '{"found": false}'::jsonb, 'sie gilt in beide Richtungen');
select pg_temp.act('anna', current_setting('t.duel')::uuid, 'remove', jsonb_build_object('member', (select id from app.rally_members where user_id = pg_temp.id('gast'))));
select is(pg_temp.try('gast', format('public.rally_get_round(%L, %L)', current_setting('t.duel'), 'de')), '42501 removed from round', 'wer entfernt ist, liest nichts mehr');
select is(pg_temp.try('gast', pg_temp.join_sql(current_setting('t.code'))), '42501 removed from round', 'und kommt nicht zurück');

-- 7. Das Signal -------------------------------------------------------------------------------------
select ok(private.rally_may_listen(t), 'hören darf ' || w) from (select pg_temp.login('anna'), 'rally:' || current_setting('t.duel') as t, 'wer dabei ist' as w) x;
select ok(not private.rally_may_listen(t), 'nicht hören darf ' || w) from (select pg_temp.login('gast'), 'rally:' || current_setting('t.duel') as t, 'wer entfernt ist' as w) x;
select ok(not private.rally_may_listen(t), 'nicht hören darf ' || w) from (select pg_temp.login('dora'), 'rally:' || current_setting('t.duel') as t, 'eine Fremde' as w) x;
create function pg_temp.realtime(p_sql text, p_else text) returns text language plpgsql as $$
declare v text; begin if to_regclass('realtime.messages') is null then return p_else; end if; execute p_sql into v; return v; end $$;
select is(pg_temp.realtime($$ select count(*) from pg_policy where polrelid = 'realtime.messages'::regclass and polcmd <> 'r' and 'authenticated'::regrole = any(polroles) $$, '0'), '0', 'senden darf niemand');
select is(pg_temp.realtime($$ select count(*) from realtime.messages where topic = 'rally:' || current_setting('t.duel') and (not private or payload - 'version' - 'id' <> '{}') $$, '0'), '0', 'im Signal steht nur die Version');

-- 8. Vorbei ist vorbei --------------------------------------------------------------------------------
select is(pg_temp.act('anna', current_setting('t.duel')::uuid, 'end') ->> 'outcome', 'applied', 'die Gastgeberin beendet');
select is(pg_temp.act('anna', current_setting('t.duel')::uuid, 'answer', pg_temp.answer(current_setting('t.mine')::integer, 'geheim')) ->> 'outcome', 'too_late', 'eine Antwort danach zählt nicht');
select is(pg_temp.try('anna', pg_temp.act_sql(current_setting('t.duel')::uuid, 'renew_code')), '55000 round is over', 'ein neuer Code öffnet sie nicht wieder');
select is(pg_temp.call('bert', format('public.rally_preview(%L)', current_setting('t.code'))), '{"found": false}'::jsonb, 'der alte Code ist tot');
select is(pg_temp.act('anna', current_setting('t.duel')::uuid, 'claim') ->> 'outcome', 'superseded', 'allein übrig: kein Bonus');
select is((select count(*) from private.wallet_entries where user_id = pg_temp.id('anna')), 0::bigint, 'und nichts im Journal');

-- 9. Coins ----------------------------------------------------------------------------------------------
create function pg_temp.purse(p_who text) returns text language sql as $$
  select concat_ws('/', coalesce((select coin_balance from app.wallet_balances where user_id = pg_temp.id(p_who)), 0), (select coalesce(sum(coin_delta), 0) from private.wallet_entries where user_id = pg_temp.id(p_who)))
$$;
select set_config('t.first', pg_temp.play('bert', 'cleo')::text, true);
select is((select state || ' ' || closed_because from app.rally_rounds where id = current_setting('t.first')::uuid), 'finished everyone_finished', 'zu Ende, sobald alle fertig sind');
select is(pg_temp.purse('bert'), '0/0', 'von selbst wird nichts gebucht');
select is(pg_temp.act('bert', current_setting('t.first')::uuid, 'claim') #> '{round,reward}', '{"state": "paid", "coins": 20}'::jsonb, 'der Abruf bucht den Bonus');
select is(pg_temp.act('bert', current_setting('t.first')::uuid, 'claim') ->> 'outcome', 'superseded', 'der zweite, mit neuer Kennung, nicht');
select is(pg_temp.purse('bert'), '20/20', 'Guthaben und Journal stimmen überein');
select set_config('t.second', pg_temp.play('bert', 'cleo')::text, true);
select is(pg_temp.act('bert', current_setting('t.second')::uuid, 'claim') #> '{round,reward}', '{"state": "refused", "reason": "already_today"}'::jsonb, 'die zweite Runde am selben Tag bringt keinen');
select is(pg_temp.purse('bert'), '20/20', 'es bleibt bei 20');
select is(pg_temp.act('cleo', current_setting('t.second')::uuid, 'claim') #> '{round,reward,state}', '"paid"'::jsonb, 'wer noch keinen hatte, bekommt ihn auch aus der zweiten');
select is(pg_temp.try_sql(format('update app.rally_round_results set paid_at = now() where user_id = %L', pg_temp.id('bert'))), '23505 duplicate key value violates unique constraint "rally_one_payment_a_day"', 'zwei am Tag verhindert auch der Index');
select alike(pg_temp.try_sql(format($$ insert into private.wallet_entries (user_id, kind, source_key, rally_result_id, coin_delta) select user_id, 'reward', 'x', id, 999 from app.rally_round_results where user_id = %L and paid_at is null $$, pg_temp.id('bert'))),
  '23514%', 'das Journal nimmt nur einen bezahlten Bonus in seiner Höhe');
select is((select value from private.medal_values(pg_temp.id('bert')) where metric = 'group_rounds'), 1::bigint, 'für die Medaille zählt nur die bezahlte Runde');

-- 10. Dieselbe Millisekunde (S16) -------------------------------------------------------------------------
select set_config('t.tie', r ->> 'id', true), set_config('t.tie_code', r ->> 'code', true) from (select pg_temp.open('dora', 2) as r) x;
select pg_temp.call('fred', pg_temp.join_sql(current_setting('t.tie_code')));
select pg_temp.act('dora', current_setting('t.tie')::uuid, 'start');
update app.rally_rounds set started_at = started_at - interval '50 minutes', created_at = created_at - interval '50 minutes' where id = current_setting('t.tie')::uuid;
update app.rally_team_stations set state = 'right', points = 100, settled_at = date_trunc('milliseconds', now()) + (team_no * 300) * interval '1 microsecond' where round_id = current_setting('t.tie')::uuid;
select results_eq($$ select team_no::integer, answers, speed, place from private.rally_ranking(current_setting('t.tie')::uuid) order by 1 $$, $$ values (1, 300, 50, 1), (2, 300, 50, 1) $$, 'gleiche Punkte in derselben Millisekunde: beide Platz 1');

-- 11. Meldungen ----------------------------------------------------------------------------------------------
select is(pg_temp.act('fred', current_setting('t.tie')::uuid, 'report', jsonb_build_object('member', (select id from app.rally_members where round_id = current_setting('t.tie')::uuid and user_id = pg_temp.id('dora')), 'reason', 'offensive')) ->> 'outcome', 'applied', 'einen Namen melden');
select is(pg_temp.try('fred', 'public.rally_list_reports(10)'), '42501 moderator role required', 'die Liste liest nur die Moderation');
select is((select r ->> 'name' from jsonb_array_elements(pg_temp.call('mod', 'public.rally_list_reports(200)')) r where r ->> 'player_handle' = (select public_handle::text from app.profiles where id = pg_temp.id('dora'))), 'Lea', 'mit dem Namen von damals');
select is(pg_temp.try('mod', format('public.rally_resolve_report(%L, %L, %L, gen_random_uuid())', (select id from app.rally_member_reports where reported_id = pg_temp.id('dora')), 'resolved', 'erledigt')), 'ok', 'und schließt sie');

-- 12. Vom Gast zum Konto (T91, E-404) ----------------------------------------------------------------------------
select pg_temp.call('gina', pg_temp.join_sql(pg_temp.open('bert') ->> 'code'));
update auth.users set is_anonymous = false, email = 'p126-gina@test.local' where id = pg_temp.id('gina');
update who set guest = false where name = 'gina';
select isnt((select public_handle from app.profiles where id = pg_temp.id('gina')), null, 'ein umgewandelter Gast bekommt ein Profil');
select is(pg_temp.call('gina', $$ public.rally_current('de') $$) #>> '{members,1,is_me}', 'true', 'und behält den Platz in der Runde');

-- 13. Konto löschen --------------------------------------------------------------------------------------------------
select private.rally_erase_person(pg_temp.id('bert'));
select is((select count(*) from app.rally_members where user_id = pg_temp.id('bert')), 0::bigint, 'nach dem Löschen hängt kein Platz mehr an der Person');
select is((select count(*) from app.rally_members where round_id = current_setting('t.first')::uuid and name is null and left_at is null), 1::bigint, 'in der fertigen Runde bleibt ein Platz ohne Namen');
select is((select count(*) from app.rally_answers where round_id = current_setting('t.first')::uuid), 3::bigint, 'und die Antworten bleiben beim Team');
select is(pg_temp.call('gina', $$ public.rally_current('de') $$) #>> '{members,1,is_lead}', 'true', 'aus der offenen Runde ist sie gegangen, die Leitung wandert');
select private.rally_erase_person(pg_temp.id('fred'));
delete from app.user_blocks where pg_temp.id('fred') in (blocker_id, blocked_id);
delete from app.account_preferences where user_id = pg_temp.id('fred');
delete from app.profiles where id = pg_temp.id('fred');
select is(pg_temp.try_sql(format('delete from auth.users where id = %L', pg_temp.id('fred'))), 'ok', 'danach hält kein Fremdschlüssel der Rallye das Konto fest');

-- 14. Liegengeblieben (T89) ------------------------------------------------------------------------------------------------
select set_config('t.left', r ->> 'id', true) from (select pg_temp.open('emil') as r) x;
update app.rally_rounds set created_at = created_at - interval '4 hours' where id = current_setting('t.left')::uuid;
update app.rally_rounds set closed_at = closed_at - interval '30 days' where id = current_setting('t.first')::uuid;
update auth.users set created_at = created_at - interval '31 days' where id in (pg_temp.id('gast'), pg_temp.id('gabi'));
select is(private.rally_sweep() ->> 'deleted', '1', 'der Putzlauf löscht die 30 Tage alte Runde');
select is((select closed_because from app.rally_rounds where id = current_setting('t.left')::uuid), 'expired', 'und schließt die vergessene');
select is((select count(*) from app.rally_answers where round_id = current_setting('t.first')::uuid), 0::bigint, 'Antworten und Namen sind weg');
select is((select count(*) from app.rally_round_results where round_id = current_setting('t.first')::uuid and user_id = pg_temp.id('cleo')), 1::bigint, 'die Ergebniszeile überlebt sie');
select is((select array_agg(name order by name) from who w where exists (select 1 from auth.users u where u.id = w.id and u.is_anonymous)), array['gast'], 'ein anonymes Konto ohne Runde geht, eines mit Runde bleibt');
select is(pg_temp.try('emil', format('public.rally_get_round(%L, %L)', current_setting('t.first'), 'de')), 'P0002 round not found', 'die Runde gibt es nicht mehr');

-- 15. Konto löschen über den ganzen Weg (P79) ----------------------------------------------------------------
-- Cleo hat gespielt und Münzen bekommen, Dora leitet eine offene Runde und wurde gemeldet.
select set_config('t.offen', r ->> 'id', true) from (select pg_temp.open('dora') as r) x;
delete from private.rally_wrong_codes where user_id = pg_temp.id('emil');
select pg_temp.call('emil', pg_temp.join_sql((select code from app.rally_round_codes where round_id = current_setting('t.offen')::uuid)));
create function pg_temp.traces(p_who text) returns integer language sql as $$
  select ((select count(*) from app.rally_members where user_id = pg_temp.id(p_who)) + (select count(*) from app.rally_rounds where opened_by = pg_temp.id(p_who))
    + (select count(*) from app.rally_round_results where user_id = pg_temp.id(p_who)) + (select count(*) from private.wallet_entries where user_id = pg_temp.id(p_who) and rally_result_id is not null)
    + (select count(*) from app.rally_member_reports where pg_temp.id(p_who) in (reporter_id, reported_id))
    + (select count(*) from private.rally_receipts where user_id = pg_temp.id(p_who)) + (select count(*) from private.rally_wrong_codes where user_id = pg_temp.id(p_who)))::integer
$$;
select cmp_ok((select count(*) from private.wallet_entries where user_id = pg_temp.id('cleo') and rally_result_id is not null), '>', 0::bigint, 'P79: Cleo hat Münzen aus einer Runde');
select cmp_ok(pg_temp.traces('dora'), '>', 3, 'P79: Dora steht als Leitung, Mitglied, Gemeldete und in Quittungen');
select private.close_account(pg_temp.id('cleo')), private.close_account(pg_temp.id('dora'));
select is(pg_temp.try_sql(format('select private.erase_closed_account(%L)', pg_temp.id(w))), 'ok', 'P79: das Konto lässt sich leeren: ' || w) from unnest(array['cleo', 'dora']) w;
select is((select count(*) from unnest(array['cleo', 'dora']) w, lateral private.account_leftovers(pg_temp.id(w))), 0::bigint, 'P79: nichts zeigt mehr auf die beiden');
select is(array[pg_temp.traces('cleo'), pg_temp.traces('dora')], array[0, 0], 'P79: auch in der Rallye nicht');
select is(pg_temp.call('emil', $$ public.rally_current('de') $$) ->> 'id', current_setting('t.offen'), 'P79: die offene Runde läuft für Emil weiter');
delete from auth.users where id in (pg_temp.id('cleo'), pg_temp.id('dora'));
select is(pg_temp.try_sql(format('select private.finish_account_erasure(%L)', pg_temp.id(w))), 'ok', 'P79: mit dem Login ist der Fall abgeschlossen: ' || w) from unnest(array['cleo', 'dora']) w;
select is((select count(*) from private.account_closures where user_id in (pg_temp.id('cleo'), pg_temp.id('dora')) and login_deleted_at is not null), 2::bigint, 'P79: und steht als fertig im Löscheintrag');

select * from finish();
rollback;
