-- Prüft laden.sql und entfernen.sql (P45) an einer LOKALEN Datenbank.
-- Gestartet von pruefen.sh. Alles läuft in einer Transaktion und verschwindet
-- mit dem rollback.
--
-- Neben der Teststadt steht eine echte Stadt mit Fakten, Rätseln, Redaktion und
-- Konten. Verglichen wird jede Zeile aus app, private, auth und storage vor dem
-- Laden und nach dem Entfernen. Läuft mit und ohne Seed.
\set ON_ERROR_STOP on
\set laden `cat /tmp/teststadt/laden.sql`
\set entfernen `cat /tmp/teststadt/entfernen.sql`
\set QUIET on
\pset format unaligned
\pset tuples_only on
\pset pager off

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(66);

create function pg_temp.login(p_user uuid) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
-- Meldung eines Fehlers, sonst „ok“. Was der Aufruf tat, ist nach einem Fehler weg.
create function pg_temp.try(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'ok'; exception when others then return sqlstate || ' ' || sqlerrm; end $$;
-- Führt erst eine Störung aus, dann das Skript, und nimmt beides zurück.
create function pg_temp.try_after(p_before text, p_sql text) returns text language plpgsql as $$
declare v text;
begin
  execute p_before;
  v := pg_temp.try(p_sql);
  raise exception using errcode = 'P0777', message = v;
exception when sqlstate 'P0777' then return sqlerrm;
end $$;

-- Stadt gleichen Namens aus dem Seed: laden.sql verweigert, solange sie live ist.
select case when exists (select 1 from app.cities where slug = 'goettingen' and status = 'live')
  then is(pg_temp.try(:'laden'), 'P0001 Abbruch: dort gibt es schon eine echte Stadt (im Umkreis von 30 km).', 'neben dem echten Göttingen lädt nichts')
  else pass('kein echtes Göttingen in dieser Datenbank') end;
update app.cities set status = 'draft' where slug = 'goettingen';

-- Echter Inhalt ------------------------------------------------------------------
create function pg_temp.sign_up(p_tag text) returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
  values ('00000000-0000-0000-0000-000000000000', v, 'authenticated', 'authenticated', p_tag || '@p45.test', now(), now(), false, '{}', '{}');
  perform set_config('t.' || p_tag, v::text, true);
  return v;
end $$;
select pg_temp.sign_up(t) from unnest(array['redaktion', 'anna', 'bert', 'clara', 'dora', 'emil']) t;
insert into private.user_roles (user_id, role) values (current_setting('t.redaktion')::uuid, 'editor');

-- „pers“ gibt es schon, mit eigener Beschriftung. Die Teststadt benutzt sie mit.
insert into app.categories (id, sort_order) values ('pers', 3), ('eigen', 99) on conflict do nothing;
insert into app.category_texts (category_id, language_code, label)
values ('pers', 'de', 'Menschen'), ('pers', 'en', 'People'), ('eigen', 'de', 'Eigenes'), ('eigen', 'en', 'Own')
on conflict (category_id, language_code) do update set label = excluded.label;

create function pg_temp.real_fact(p_city uuid, p_category text, p_title text, p_lng float8) returns bigint language plpgsql as $$
declare v_fact bigint; v_puzzle uuid; v_version uuid;
begin
  insert into app.facts (city_id, category_id, location, quality_score, origin, author_id, default_language)
  values (p_city, p_category, extensions.st_setsrid(extensions.st_makepoint(p_lng, 48.2), 4326)::extensions.geography, 2, 'editorial', current_setting('t.redaktion')::uuid, 'de') returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, translation_status)
  values (v_fact, 'de', p_title, 'Text', 'approved'), (v_fact, 'en', p_title || ' (en)', 'Body', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values (v_fact, 1, 'Quelle');
  insert into app.fact_external_ids (source_system, external_id, fact_id) values ('redaktion', p_title, v_fact);
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_fact, 1, current_setting('t.redaktion')::uuid, '{}');
  update app.facts set status = 'published', published_revision = 1, published_at = now() where id = v_fact;
  insert into app.puzzles (fact_id) values (v_fact) returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty) values (v_puzzle, 1, 'mcq', 'choice', 'mittel') returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Was?'), (v_version, 'en', 'What?');
  insert into app.puzzle_choices (puzzle_version_id, language_code, choice_id, position, label)
  select v_version, l, 'c' || n, n, 'Wahl ' || n from unnest(array['de', 'en']) l, generate_series(1, 3) n;
  insert into private.puzzle_solutions (puzzle_version_id, language_code, correct_choice_id) values (v_version, 'de', 'c2'), (v_version, 'en', 'c2');
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text)
  select v_version, l, n, 'Hinweis' from unnest(array['de', 'en']) l, generate_series(1, 2) n;
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  return v_fact;
end $$;
insert into app.cities (slug, country_code, timezone, center, status)
values ('echtstadt', 'AT', 'Europe/Vienna', 'SRID=4326;POINT(16.37 48.2)', 'live') returning set_config('t.echt', id::text, true);
insert into app.city_texts (city_id, language_code, name) values (current_setting('t.echt')::uuid, 'de', 'Echtstadt'), (current_setting('t.echt')::uuid, 'en', 'Realtown');
select pg_temp.real_fact(current_setting('t.echt')::uuid, c, t, 16.37 + n / 100.0)
  from (values ('pers', 'Echt 1', 1), ('eigen', 'Echt 2', 2), ('pers', 'Echt 3', 3)) v(c, t, n);
set constraints all immediate; set constraints all deferred;

-- Spielen, immer über den Vertrag der App -------------------------------------------
create view pg_temp.spiel as
  select f.id as fact, c.slug, row_number() over (partition by c.slug order by f.id) as n,
    extensions.st_y(f.location::extensions.geometry) as lat, extensions.st_x(f.location::extensions.geometry) as lng
  from app.facts f join app.cities c on c.id = f.city_id where f.status = 'published';
create function pg_temp.collect(p_user text, p_city text, p_n bigint) returns jsonb language plpgsql as $$
declare s record;
begin
  perform pg_temp.login(current_setting('t.' || p_user)::uuid);
  select * into strict s from pg_temp.spiel where slug = p_city and n = p_n;
  return public.collect_fact(s.fact, s.lat, s.lng, 5, clock_timestamp(), gen_random_uuid()) -> 'data';
end $$;
-- Das n-te Rätsel der Stadt mit Auswahl oder freiem Text und zwei Hinweisen.
create function pg_temp.puzzle(p_city text, p_n bigint) returns uuid language sql as $$
  select v from (select p.current_version_id as v, row_number() over (order by p.fact_id, p.id) as n
    from app.puzzles p join app.facts f on f.id = p.fact_id join app.cities c on c.id = f.city_id
    join app.puzzle_versions pv on pv.id = p.current_version_id
    where c.slug = p_city and pv.evaluation_type in ('choice', 'text')
      and (select count(*) from private.puzzle_hints h where h.puzzle_version_id = pv.id and h.language_code = 'de') >= 2) x where n = p_n
$$;
create function pg_temp.solve(p_user text, p_city text, p_n bigint, p_right boolean default true) returns jsonb language plpgsql as $$
declare v uuid := pg_temp.puzzle(p_city, p_n); c text;
begin
  perform pg_temp.login(current_setting('t.' || p_user)::uuid);
  select coalesce(correct_choice_id, accepted_texts[1]) into strict c from private.puzzle_solutions where puzzle_version_id = v and language_code = 'de';
  if not p_right then c := coalesce((select choice_id from app.puzzle_choices where puzzle_version_id = v and language_code = 'de' and choice_id <> c limit 1), 'ganz falsch'); end if;
  return public.submit_puzzle_answer(v, 'de', c, gen_random_uuid()) -> 'data';
end $$;
create function pg_temp.hint(p_user text, p_city text, p_n bigint, p_number integer, p_price bigint) returns jsonb language plpgsql as $$
begin
  perform pg_temp.login(current_setting('t.' || p_user)::uuid);
  return public.buy_puzzle_hint(pg_temp.puzzle(p_city, p_n), 'de', p_number, p_price, gen_random_uuid()) -> 'data';
end $$;
-- Guthaben, Journalsumme, XP, XP-Journal, Punkte, Punkte-Journal.
create function pg_temp.stand(p_user text) returns text language sql as $$
  select concat_ws('/', (select coin_balance from app.wallet_balances where user_id = u), (select coalesce(sum(coin_delta), 0) from private.wallet_entries where user_id = u),
    (select xp from app.progress_totals where user_id = u), (select coalesce(sum(xp_delta), 0) from private.progress_entries where user_id = u),
    (select score from app.progress_totals where user_id = u), (select coalesce(sum(score_delta), 0) from private.progress_entries where user_id = u))
  from (select current_setting('t.' || p_user)::uuid as u) x
$$;
create temp table snap (phase text, tbl text, line jsonb);
create function pg_temp.snapshot(p_phase text) returns void language plpgsql as $$
declare t record;
begin
  delete from snap where phase = p_phase;
  for t in select c.oid::regclass::text as name from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname in ('app', 'private', 'auth', 'storage') and c.relkind in ('r', 'p') and has_table_privilege(c.oid, 'select') loop
    execute format('insert into snap select %L, %L, to_jsonb(x) from %s x', p_phase, t.name, t.name);
  end loop;
  insert into snap select p_phase, 'trigger', jsonb_build_array(tgrelid, tgname, tgenabled) from pg_trigger where not tgisinternal;
end $$;
create function pg_temp.weg(p_one text, p_two text) returns table (tbl text, line jsonb) language sql as $$
  select tbl, line from snap where phase = p_one except all select tbl, line from snap where phase = p_two
$$;

select private.configure_puzzle_hint_prices(array[0, 30]::bigint[], (select version from private.hint_price_rules order by version desc limit 1), 'P45-Test');
do $$ begin
  -- Alle vier spielen vorher in der echten Stadt.
  perform pg_temp.collect(u, 'echtstadt', 1) from unnest(array['anna', 'bert', 'dora', 'emil']) u;
  perform pg_temp.solve(u, 'echtstadt', 1) from unnest(array['anna', 'bert', 'dora', 'emil']) u;
  perform pg_temp.hint('anna', 'echtstadt', 2, 1, 0); perform pg_temp.hint('anna', 'echtstadt', 2, 2, 30);
  perform public.set_saved((select fact from pg_temp.spiel where slug = 'echtstadt' and n = 2), true, gen_random_uuid());
  perform pg_temp.login(current_setting('t.bert')::uuid);
  perform public.set_account_preferences('en', current_setting('t.echt')::uuid, 1, gen_random_uuid());
end $$;
select is(pg_temp.stand('anna'), '30/30/10/10/10/10', 'Ausgangslage: Anna hat in der echten Stadt 30 Münzen übrig');

-- 1. Weigerungen vor dem Laden ---------------------------------------------------------
select pg_temp.snapshot('vorher');
select is(pg_temp.try(:'entfernen'), 'ok', 'entfernen ohne Teststadt läuft durch');
select pg_temp.snapshot('leer');
select is_empty($$ select * from pg_temp.weg('vorher', 'leer') union all select * from pg_temp.weg('leer', 'vorher') $$, 'und ändert keine Zeile');
select is(pg_temp.try_after('set local role fact_runtime; drop function private.require_puzzle_languages() cascade; reset role', :'laden'),
  'P0001 Abbruch: diese Migrationen fehlen noch: 20261216140000_base_languages.', 'laden nennt eine fehlende Migration');
select is(pg_temp.try_after('drop view public.cities', :'laden'),
  'P0001 Abbruch: diese Migrationen fehlen noch: 20261216100000_public_cities.', 'und eine andere');
select is(pg_temp.try_after($$ alter table private.reward_config_commands disable trigger all; delete from private.reward_config_commands where operation_id = '70000000-0000-4000-8000-000000000047' $$, :'laden'),
  'P0001 Abbruch: diese Migrationen fehlen noch: 20261216150000_puzzle_reward.', 'auch die mit den 10 Münzen');
select is(pg_temp.try_after('alter function public.delete_my_account() rename to weg', :'entfernen'),
  'P0001 Abbruch: diese Migrationen fehlen noch: 20261216120000_delete_account.', 'entfernen prüft das ebenfalls');
select is(pg_temp.try_after('set local role service_role', :'laden'), 'P0001 Abbruch: bitte als Rolle postgres ausführen, nicht als service_role.', 'laden nur als postgres');
select is(pg_temp.try_after('set local role service_role', :'entfernen'), 'P0001 Abbruch: bitte als Rolle postgres ausführen, nicht als service_role.', 'entfernen auch');
select is(pg_temp.try_after($$ insert into app.cities (slug, country_code, timezone, center, status) values ('nachbar', 'DE', 'Europe/Berlin', 'SRID=4326;POINT(10.1 51.6)', 'live') $$, :'laden'),
  'P0001 Abbruch: dort gibt es schon eine echte Stadt (im Umkreis von 30 km).', 'neben einer echten Stadt lädt nichts');
select is(pg_temp.try_after($$ insert into app.cities (slug, country_code, timezone, status) values ('teststadt-goettingen', 'DE', 'Europe/Berlin', 'live') $$, :'laden'),
  'P0001 Abbruch: die Stadt teststadt-goettingen gibt es schon, aber nicht aus diesem Skript.', 'eine fremde Stadt mit dem Namen wird nicht gefüllt');
select is(pg_temp.try_after($$ insert into app.cities (slug, country_code, timezone, status) values ('teststadt-goettingen', 'DE', 'Europe/Berlin', 'live') $$, :'entfernen'),
  'P0001 Abbruch: die Stadt teststadt-goettingen stammt nicht aus laden.sql.', 'und nicht gelöscht');

-- 2. Laden, zweimal -----------------------------------------------------------------------
select is(pg_temp.try(:'laden'), 'ok', 'laden läuft durch');
set constraints all immediate; set constraints all deferred;
select pg_temp.snapshot('geladen');
select is(pg_temp.try(:'laden'), 'ok', 'laden zum zweiten Mal läuft durch');
select pg_temp.snapshot('geladen2');
select is_empty($$ select * from pg_temp.weg('geladen', 'geladen2') union all select * from pg_temp.weg('geladen2', 'geladen') $$, 'und ändert keine Zeile');
select is_empty($$ select * from pg_temp.weg('vorher', 'geladen') $$, 'laden verändert keine vorhandene Zeile');
select is_empty($$ select tbl from pg_temp.weg('geladen', 'vorher') where tbl ~ '^(auth|storage)\.' or tbl in ('app.profiles', 'private.user_roles', 'trigger') $$, 'kein Konto, keine Rolle, kein Wächter');
select set_config('t.teststadt', id::text, true) from app.cities where slug = 'teststadt-goettingen';
select results_eq($$ select count(*), count(distinct x.external_id) from app.facts f join app.fact_external_ids x on x.fact_id = f.id and x.source_system = 'fact_teststadt'
    where f.city_id = current_setting('t.teststadt')::uuid and f.status = 'published' and f.author_id is null $$, $$ values (10::bigint, 10::bigint) $$, 'zehn Fakten, ohne Verfasser');
select is((select count(*) from app.puzzles p join app.facts f on f.id = p.fact_id where f.city_id = current_setting('t.teststadt')::uuid), 28::bigint, '28 Rätsel');
select is_empty($$ select p.id from app.puzzles p join app.facts f on f.id = p.fact_id where f.city_id = current_setting('t.teststadt')::uuid
    and (p.current_version_id is null or (select count(*) from app.puzzle_texts t where t.puzzle_version_id = p.current_version_id and t.language_code in ('de', 'en')) <> 2) $$, 'jedes veröffentlicht und zweisprachig');
select is_empty($$ select t.question from app.puzzle_texts t join app.puzzle_versions v on v.id = t.puzzle_version_id join app.puzzles p on p.id = v.puzzle_id join app.facts f on f.id = p.fact_id
      join private.puzzle_solutions s on s.puzzle_version_id = v.id and s.language_code = t.language_code
    where f.city_id = current_setting('t.teststadt')::uuid and v.evaluation_type <> 'choice'
      and (t.question ~ 'ANTWORT' or exists (select 1 from unnest(coalesce(s.accepted_texts, array[trim_scale(s.expected_number)::text])) a where t.question ~* ('\m' || regexp_replace(a, '([^[:alnum:] ])', '\\\1', 'g') || '\M'))) $$,
  'in keiner Frage mit freier Antwort steht die Lösung (E-101)');
select is((select name from public.cities where slug = 'teststadt-goettingen'), 'Teststadt Göttingen', 'die App sieht „Teststadt Göttingen“');
select is((select count(*) from public.facts where city_slug = 'teststadt-goettingen'), 10::bigint, 'und ihre Fakten');
select is((select label from app.category_texts where category_id = 'pers' and language_code = 'de'), 'Menschen', 'eine vorhandene Kategorie behält ihren Namen');

-- 3. Spielen in der Teststadt -----------------------------------------------------------
do $$ declare v_kauf bigint; begin
  perform pg_temp.collect('anna', 'teststadt-goettingen', 1);
  perform pg_temp.collect('anna', 'teststadt-goettingen', 2);
  perform public.record_offline_collection((select fact from pg_temp.spiel where slug = 'teststadt-goettingen' and n = 3), gen_random_uuid());
  perform public.set_saved((select fact from pg_temp.spiel where slug = 'teststadt-goettingen' and n = 4), true, gen_random_uuid());
  perform public.set_account_preferences('de', current_setting('t.teststadt')::uuid, 1, gen_random_uuid());
  perform pg_temp.solve('anna', 'teststadt-goettingen', 1);
  perform pg_temp.solve('anna', 'teststadt-goettingen', 2);
  perform pg_temp.solve('anna', 'teststadt-goettingen', 3, false);
  perform pg_temp.hint('anna', 'teststadt-goettingen', 3, 1, 0); perform pg_temp.hint('anna', 'teststadt-goettingen', 3, 2, 30);
  perform pg_temp.hint('anna', 'teststadt-goettingen', 4, 1, 0); perform pg_temp.hint('anna', 'teststadt-goettingen', 4, 2, 30);
  -- Einer davon wurde ihr erstattet.
  select max(wallet_entry_id) into v_kauf from app.puzzle_hint_purchases where user_id = current_setting('t.anna')::uuid;
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reversal_of, reason) values (current_setting('t.anna')::uuid, 'refund', 'p45-storno', 30, v_kauf, 'Test');
  update app.wallet_balances set coin_balance = coin_balance + 30 where user_id = current_setting('t.anna')::uuid;
  perform pg_temp.collect(u, 'teststadt-goettingen', 1) from unnest(array['dora', 'emil']) u;
  perform pg_temp.solve(u, 'teststadt-goettingen', 1) from unnest(array['dora', 'emil']) u;
  perform pg_temp.hint('emil', 'teststadt-goettingen', 3, 1, 0); perform pg_temp.hint('emil', 'teststadt-goettingen', 3, 2, 30);
end $$;
set constraints all immediate; set constraints all deferred;
select is(pg_temp.stand('anna'), '120/120/30/30/30/30', 'Anna hat in der Teststadt verdient und ausgegeben');
-- Eine Medaille, die nur aus der Teststadt stammt (P23). Von Hand gesetzt, fünf
-- Rätsel ohne große Hinweise würden den Test nur länger machen. Ohne die Teststadt
-- hat Anna drei solche Rätsel, die Medaille muss beim Entfernen also gehen.
insert into app.user_medals (user_id, medal_id, tier) select current_setting('t.anna')::uuid, id, 1 from app.medal_definitions where key = 'riddler';

-- P14 vor dem Entfernen.
select pg_temp.login(current_setting('t.dora')::uuid);
select is(pg_temp.try('select public.delete_my_account()'), 'ok', 'ein Konto mit Teststadt-Spielstand lässt sich vorher löschen');
select is((select count(*) from app.puzzle_attempts where user_id = current_setting('t.dora')::uuid) + (select count(*) from private.reward_claims where user_id = current_setting('t.dora')::uuid)
  + (select count(*) from auth.users where id = current_setting('t.dora')::uuid), 0::bigint, 'und es bleibt nichts davon');

-- 4. Abbruch mitten im Löschen lässt nichts Halbes -------------------------------------------
select pg_temp.snapshot('bespielt');
create table app.p45_neu (puzzle_id uuid references app.puzzles on delete restrict);
insert into app.p45_neu values ((select puzzle_id from app.puzzle_versions where id = pg_temp.puzzle('teststadt-goettingen', 1)));
select matches(pg_temp.try(:'entfernen'), '^(23503|23001) .*p45_neu', 'zeigt eine unbekannte Tabelle auf die Teststadt, bricht es ab');
drop table app.p45_neu;
select pg_temp.snapshot('abgebrochen');
select is_empty($$ select * from pg_temp.weg('bespielt', 'abgebrochen') union all select * from pg_temp.weg('abgebrochen', 'bespielt') $$, 'keine Zeile fehlt und jeder Wächter steht');

-- 5. Fremder Inhalt an der Teststadt ------------------------------------------------------------
select is(pg_temp.try_after(format('select pg_temp.real_fact(%L, ''pers'', ''Fremd'', 9.94)', current_setting('t.teststadt')), :'entfernen'),
  'P0001 Abbruch: an der Teststadt hängt fremder Inhalt: 1 Fakten, die nicht aus laden.sql stammen. Bitte mit Dairen klären.', 'ein eigener Fakt der Redaktion wird nicht mitgelöscht');
select is(pg_temp.try_after(format($$ insert into app.medal_definitions (key, title, public_safe, status, city_id) values ('p45', 'Medaille', false, 'draft', %L) $$, current_setting('t.teststadt')), :'entfernen'),
  'P0001 Abbruch: an der Teststadt hängt fremder Inhalt: 1 Medaillen. Bitte mit Dairen klären.', 'eine Medaille auch nicht');
select is(pg_temp.try_after(format($$ insert into app.fact_submissions (author_id, payload_version, draft_payload) values (%L, 1, jsonb_build_object('city_id', %L)) $$, current_setting('t.bert'), current_setting('t.teststadt')), :'entfernen'),
  'P0001 Abbruch: an der Teststadt hängt fremder Inhalt: 1 Einreichungen. Bitte mit Dairen klären.', 'und keine Einreichung');
select is(pg_temp.try_after(format($$ insert into app.daily_stories (story_key, city_id, created_by) values ('p45', %L, %L) $$, current_setting('t.teststadt'), current_setting('t.redaktion')), :'entfernen'),
  'P0001 Abbruch: an der Teststadt hängt fremder Inhalt: 1 Tagesgeschichten. Bitte mit Dairen klären.', 'und keine Tagesgeschichte');

-- 6. Entfernen, zweimal ------------------------------------------------------------------------
select is(pg_temp.try(:'entfernen'), 'ok', 'entfernen läuft durch');
set constraints all immediate; set constraints all deferred;
select pg_temp.snapshot('entfernt');
select is(pg_temp.try(:'entfernen'), 'ok', 'entfernen zum zweiten Mal läuft durch');
select pg_temp.snapshot('entfernt2');
select is_empty($$ select * from pg_temp.weg('entfernt', 'entfernt2') union all select * from pg_temp.weg('entfernt2', 'entfernt') $$, 'und ändert keine Zeile');

-- Der Kern: gegen den Stand vor dem Laden. Erwartet sind nur zwei Protokollzeilen,
-- neue Kategorien, Zähler und Zeitstempel bei Anna und Emil, und Doras Löschung.
select is_empty($$ select tbl, line from pg_temp.weg('vorher', 'entfernt')
    where line::text !~ current_setting('t.dora')
      and not (tbl in ('app.wallet_balances', 'app.progress_totals') and line ->> 'user_id' in (current_setting('t.anna'), current_setting('t.emil')))
      and not (tbl = 'app.account_preferences' and line ->> 'user_id' = current_setting('t.anna')) $$,
  'keine Zeile der echten Stadt und ihrer Konten fehlt oder ist anders');
select is_empty($$ select tbl, line from pg_temp.weg('entfernt', 'vorher')
    where not (tbl = 'private.audit_log' and line ->> 'action' in ('test_city_loaded', 'test_city_removed', 'set_preferences'))
      and not (tbl in ('app.categories', 'app.category_texts') and coalesce(line ->> 'category_id', line ->> 'id') in ('fun', 'hist'))
      and not (tbl in ('app.wallet_balances', 'app.progress_totals', 'app.account_preferences') and line ->> 'user_id' in (current_setting('t.anna'), current_setting('t.emil')))
      and not (tbl = 'private.command_receipts' and line ->> 'command' = 'set_account_preferences') $$,
  'und es ist nichts übrig, was vorher nicht da war');
select is_empty($$ select tbl, line from snap where phase = 'entfernt' and tbl <> 'private.audit_log'
    and (line::text ~ current_setting('t.teststadt') or line::text ~ 'teststadt-goettingen|fact_teststadt') $$, 'nirgends außerhalb des Protokolls steht die Teststadt noch');
select is_empty($$ select line from snap where phase = 'vorher' and tbl = 'trigger' except select line from snap where phase = 'entfernt' and tbl = 'trigger' $$, 'jeder Wächter steht wie vorher');
select is(pg_temp.stand('anna'), '30/30/10/10/10/10', 'Anna steht wieder bei dem, was sie in der echten Stadt hat');
select is((select count(*) from app.user_medals um join app.medal_definitions d on d.id = um.medal_id
  where um.user_id = current_setting('t.anna')::uuid and d.key = 'riddler'), 0::bigint, 'ihr Rätselfuchs aus der Teststadt ist wieder weg');
select is(pg_temp.stand('emil'), '60/60/10/10/10/10', 'Emil bekommt den dort bezahlten Hinweis zurück');
select results_eq(format('select hometown_city_id::text, content_language::text, version from app.account_preferences where user_id = %L', current_setting('t.anna')),
  $$ values (null::text, 'de'::text, 3::bigint) $$, 'Annas Heimatort ist leer, ihre Sprache nicht');
select is((select changes from private.audit_log where action = 'test_city_removed'),
  '{"fakten":10,"raetsel":28,"konten":2,"gesammelt":4,"geloest":3,"konten_auf_null_gesetzt":0}'::jsonb, 'das Protokoll nennt, was weg ist');
-- Die Wächter wirken auch wieder.
select throws_ok('delete from private.wallet_entries', '55000', null, 'das Münzjournal ist wieder nur zum Anhängen');
select throws_ok('delete from private.command_receipts', '55000', null, 'die Quittungen auch');
select throws_ok($$ delete from app.facts where status = 'published' $$, null, null, 'Veröffentlichtes lässt sich nicht löschen');
select throws_ok('delete from app.puzzles', null, null, 'Rätsel auch nicht');
select throws_ok($$ update app.fact_texts set title = 'x' where fact_id = (select min(fact) from pg_temp.spiel where slug = 'echtstadt') $$, null, null, 'und sein Text nicht ändern');
-- Die App spielt danach normal weiter.
select is(pg_temp.collect('anna', 'echtstadt', 2) ->> 'coin_balance', '80', 'Anna sammelt in der echten Stadt weiter');
-- P14 nach dem Entfernen.
select pg_temp.login(current_setting('t.emil')::uuid);
select is(pg_temp.try('select public.delete_my_account()'), 'ok', 'ein Konto mit früherem Teststadt-Spielstand lässt sich danach löschen');
select is((select count(*) from private.wallet_entries where user_id = current_setting('t.emil')::uuid) + (select count(*) from auth.users where id = current_setting('t.emil')::uuid), 0::bigint, 'und es bleibt nichts davon');

-- 7. Noch einmal laden, und Münzen von dort woanders ausgeben --------------------------------------
select is(pg_temp.try(:'laden'), 'ok', 'nach dem Entfernen lässt sich die Teststadt wieder laden');
select is((select count(*) from public.facts where city_slug = 'teststadt-goettingen'), 10::bigint, 'mit zehn Fakten');
do $$ begin
  perform pg_temp.collect('clara', 'teststadt-goettingen', 5);
  perform pg_temp.hint('clara', 'echtstadt', 1, 1, 0); perform pg_temp.hint('clara', 'echtstadt', 1, 2, 30);
end $$;
select is(pg_temp.stand('clara'), '20/20/10/10/10/10', 'Clara hat 50 Münzen aus der Teststadt, 30 davon in der echten Stadt ausgegeben');
-- Echter Inhalt benutzt jetzt eine Kategorie, die erst das Skript angelegt hat.
select set_config('t.neu', pg_temp.real_fact(current_setting('t.echt')::uuid, 'fun', 'Echt 4', 16.41)::text, true);
set constraints all immediate; set constraints all deferred;
select pg_temp.snapshot('runde2');
select is(pg_temp.try(:'entfernen'), 'ok', 'entfernen läuft durch');
set constraints all immediate; set constraints all deferred;
select is(pg_temp.stand('clara'), '0/0/0/0/0/0', 'Clara steht bei null statt bei minus 30, und das Journal sagt dasselbe');
select results_eq(format('select kind::text, coin_delta, reason from private.wallet_entries where user_id = %L order by id', current_setting('t.clara')),
  $$ values ('purchase'::text, -30::bigint, null::text), ('adjustment', 30, 'Teststadt entfernt: Münzen von dort waren schon ausgegeben') $$, 'ihr Kauf bleibt, der Ausgleich steht daneben');
select is((select count(*) from app.puzzle_hint_purchases where user_id = current_setting('t.clara')::uuid), 2::bigint, 'und sie behält ihre Hinweise');
select is((select changes ->> 'konten_auf_null_gesetzt' from private.audit_log where action = 'test_city_removed' order by id desc limit 1), '1', 'das Protokoll nennt den Ausgleich');
select is((select status from app.facts where id = current_setting('t.neu')::bigint), 'published', 'der echte Fakt mit der mitbenutzten Kategorie steht noch');
select pg_temp.snapshot('entfernt3');
select is_empty($$ select tbl, line from pg_temp.weg('runde2', 'entfernt3') where line::text ~ current_setting('t.bert')
    or line ->> 'city_id' = current_setting('t.echt') or line ->> 'fact_id' in (select id::text from app.facts) $$, 'Bert und die echte Stadt sind unverändert');
select pg_temp.login(current_setting('t.clara')::uuid);
select is(pg_temp.try('select public.delete_my_account()'), 'ok', 'auch Claras Konto mit der Korrekturbuchung lässt sich löschen');
-- Berts Zeilen waren die ganze Zeit dieselben.
select pg_temp.snapshot('ende');
select is_empty($$ select * from pg_temp.weg('vorher', 'ende') where line::text ~ current_setting('t.bert') $$, 'Berts Konto ist Zeile für Zeile wie am Anfang');
set constraints all immediate;

select * from finish();
rollback;
