-- delete_my_account (P14): vollständig, nur das eigene Konto, ganz oder gar nicht.
--
-- Zwei Konten mit je einer Zeile in jeder Tabelle, die auf ein Konto zeigt. Vor
-- und nach dem Löschen wird jede Zeile aus app, private, auth und storage
-- verglichen. Eine neue Tabelle mit Verweis auf ein Konto macht erst Abschnitt 2
-- rot (die Testdaten kennen sie nicht) und danach das Löschen selbst.
--
-- Vom Seed braucht es nur zwei veröffentlichte Fakten mit Ort. Alles
-- verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(56);

create function pg_temp.login(p_user uuid, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', case when p_user is null then '' else jsonb_build_object(
    'sub', p_user, 'role', 'authenticated', 'is_anonymous', p_anonymous)::text end, true)
$$;

-- Testdaten ------------------------------------------------------------------
select set_config('t.a', 'a1111111-1111-4111-8111-111111111111', true),
       set_config('t.b', 'b2222222-2222-4222-8222-222222222222', true),
       set_config('t.c', 'c3333333-3333-4333-8333-333333333333', true);

create function pg_temp.sign_up(p_user uuid, p_tag text) returns void language plpgsql as $$
begin
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at,
    updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
  values ('00000000-0000-0000-0000-000000000000', p_user, 'authenticated', 'authenticated',
    p_tag || '@p14.test', 'x', now(), now(), false, '{}', jsonb_build_object('name', p_tag));
end $$;
select pg_temp.sign_up(current_setting('t.a')::uuid, 'p14anna'),
       pg_temp.sign_up(current_setting('t.b')::uuid, 'p14bert');

insert into private.user_roles (user_id, role, granted_by)
values (current_setting('t.a')::uuid, 'editor', current_setting('t.b')::uuid),
       (current_setting('t.b')::uuid, 'editor', current_setting('t.a')::uuid);
insert into app.cosmetic_slots (id, label, public_safe, status) values ('p14_slot', 'Platz', true, 'active');
insert into app.cosmetic_items (key, slot_id, label, public_safe, status) values ('p14_item', 'p14_slot', 'Hut', true, 'active');
insert into app.medal_definitions (key, title, public_safe, status) values ('p14_medal', 'Medaille', true, 'active');
select private.configure_puzzle_reward_rule(10, 5, 5, 1, 'P14-Test', gen_random_uuid());
select private.configure_puzzle_hint_prices(array[0,3]::bigint[], 1, 'P15-Test');

-- Ein Rätsel mit der Lösung „blau“ am ersten Fakt, mit zwei Hinweisen.
create function pg_temp.make_puzzle() returns uuid language plpgsql as $$
declare v_puzzle uuid; v_version uuid;
begin
  insert into app.puzzles (fact_id) select min(id) from app.facts where status = 'published' returning id into v_puzzle;
  insert into app.puzzle_versions (puzzle_id, revision_no, presentation_type, evaluation_type, difficulty)
  values (v_puzzle, 1, 'vor-ort', 'text', 'mittel') returning id into v_version;
  insert into app.puzzle_texts (puzzle_version_id, language_code, question) values (v_version, 'de', 'Farbe?'), (v_version, 'en', 'Colour?');
  insert into private.puzzle_solutions (puzzle_version_id, language_code, accepted_texts) values (v_version, 'de', array['blau']), (v_version, 'en', array['blue']);
  insert into private.puzzle_hints (puzzle_version_id, language_code, hint_index, text)
  select v_version, l, n, 'Hinweis' from unnest(array['de', 'en']) l, generate_series(1, 2) n;
  update app.puzzle_versions set state = 'published' where id = v_version;
  update app.puzzles set current_version_id = v_version where id = v_puzzle;
  return v_version;
end $$;
select set_config('t.puzzle', pg_temp.make_puzzle()::text, true);

-- Text und Quelle, wie Einreichung und Redaktion sie brauchen.
create function pg_temp.payload(p_title text) returns jsonb language sql as $$
  select jsonb_build_object('city_id', f.city_id, 'category_id', f.category_id, 'latitude', 48.1, 'longitude', 11.5,
    'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'title', p_title, 'body', 'Text'),
      jsonb_build_object('language_code', 'en', 'title', p_title || ' (en)', 'body', 'Body')),
    'sources', jsonb_build_array(jsonb_build_object('position', 1, 'citation', 'Quelle')))
    from app.facts f where status = 'published' order by id limit 1
$$;
create function pg_temp.submission(p_user uuid, p_title text, p_submit boolean) returns uuid language plpgsql as $$
declare v_id uuid;
begin
  perform pg_temp.login(p_user);
  v_id := (public.save_submission(null, null, null, pg_temp.payload(p_title), 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  if p_submit then perform public.transition_submission(v_id, 'submit', null, 1, gen_random_uuid()); end if;
  return v_id;
end $$;

-- Füllt jede Tabelle, die auf ein Konto zeigt, so weit es geht über den Vertrag.
create function pg_temp.populate(p_user uuid, p_peer uuid, p_tag text, p_days integer) returns void language plpgsql as $$
declare
  v_session uuid := gen_random_uuid(); v_item uuid; v_medal uuid; v_fact bigint; v_version uuid; v_purchase bigint;
  v_sub uuid; v_day date := (now() at time zone 'UTC')::date - p_days; r record;
begin
  perform pg_temp.login(p_user);
  perform public.set_username(p_tag, 1, gen_random_uuid());
  perform public.set_account_preferences('en', (select id from app.cities where status = 'live' order by id limit 1), 1, gen_random_uuid());
  for r in select id, location::extensions.geometry g, row_number() over (order by id) n from app.facts
            where status = 'published' and location is not null order by id limit 2 loop
    perform public.set_saved(r.id, true, gen_random_uuid());
    if r.n = 1 then perform public.collect_fact(r.id, extensions.st_y(r.g), extensions.st_x(r.g), 5, clock_timestamp(), gen_random_uuid());
    else perform public.record_offline_collection(r.id, gen_random_uuid()); end if;
  end loop;
  perform public.submit_puzzle_answer(current_setting('t.puzzle')::uuid, 'de', 'blau', gen_random_uuid());
  -- Ein kostenloser Hinweis und ein bezahlter.
  perform public.buy_puzzle_hint(current_setting('t.puzzle')::uuid, 'de', 1, 0, gen_random_uuid());
  perform public.buy_puzzle_hint(current_setting('t.puzzle')::uuid, 'de', 2, 3, gen_random_uuid());
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta) values (p_user, 'purchase', 'p14-kauf', -5) returning id into v_purchase;
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reversal_of, reason) values (p_user, 'refund', 'p14-storno', 5, v_purchase, 'Test');

  select id into v_item from app.cosmetic_items where key = 'p14_item';
  select id into v_medal from app.medal_definitions where key = 'p14_medal';
  insert into app.user_cosmetic_items (user_id, item_id) values (p_user, v_item);
  insert into app.user_medals (user_id, medal_id) values (p_user, v_medal);
  perform public.set_equipment('p14_slot', v_item, 0, gen_random_uuid());
  perform public.set_showcase_medal(v_medal, true, 1, gen_random_uuid());

  -- Einreichungen in jedem Zustand. Die andere Person prüft sie.
  perform pg_temp.submission(p_user, p_tag || ' Entwurf', false);
  perform pg_temp.submission(p_user, p_tag || ' eingereicht', true);
  v_sub := pg_temp.submission(p_user, p_tag || ' abgelehnt', true);
  perform pg_temp.login(p_peer);
  perform public.transition_submission(v_sub, 'reject', 'Zu kurz', 2, gen_random_uuid());
  v_sub := pg_temp.submission(p_user, p_tag || ' freigegeben', true);
  perform set_config('t.' || p_tag || '_sub', v_sub::text, true);
  perform pg_temp.login(p_peer);
  perform set_config('t.' || p_tag || '_fact', public.approve_new_fact_submission(v_sub, 2, 2::smallint, 'Schön', gen_random_uuid()) #>> '{data,fact_id}', true);

  -- Redaktion: ein Entwurf, ein veröffentlichter Fakt, ein Daily.
  perform pg_temp.login(p_user);
  perform public.save_editor_fact_draft(null, 0, jsonb_set(jsonb_set(pg_temp.payload(p_tag || ' Redaktionsentwurf'), '{texts,0,translation_status}', '"draft"'),
      '{texts,1,translation_status}', '"draft"')
    || '{"payload_version":1}', gen_random_uuid());
  insert into app.facts (city_id, category_id, location, quality_score, origin, author_id, default_language)
  select city_id, category_id, location, 2, 'editorial', p_user, 'de' from app.facts where status = 'published' order by id limit 1 returning id into v_fact;
  insert into app.fact_texts (fact_id, language_code, title, body, translation_status) values (v_fact, 'de', p_tag || ' Titel', 'Text', 'approved'), (v_fact, 'en', p_tag || ' Title', 'Body', 'approved');
  insert into app.fact_sources (fact_id, position, citation) values (v_fact, 1, 'Quelle');
  perform public.publish_fact(v_fact, 1, 'Fertig', gen_random_uuid());
  v_version := (public.save_daily_draft('daily-' || p_tag, 0, '{"format":"truefalse","texts":[
      {"language":"de","teaser":"t","question":"q","title":"T","body":"b","source":"s"},
      {"language":"en","teaser":"t","question":"q","title":"T","body":"b","source":"s"}],
    "options":[{"id":"ja","position":1,"de":"Ja","en":"Yes"},{"id":"nein","position":2,"de":"Nein","en":"No"}],
    "solution":{"correct_choice_id":"ja"}}', 'Entwurf', gen_random_uuid()) #>> '{data,version_id}')::uuid;
  perform public.publish_daily_version(v_version, 1, 'Fertig', gen_random_uuid());
  perform public.plan_daily_issue(v_day, v_version, 0, 'Plan', gen_random_uuid());
  perform public.set_daily_timezone('Europe/Vienna', 0, gen_random_uuid());
  perform public.submit_daily_action(v_version, 'answer', 'nein', null, null, gen_random_uuid());
  insert into app.media_assets (owner_id, external_url) values (p_user, 'https://example.test/' || p_tag || '.jpg');
  insert into app.media_assets (owner_id, external_url) values (p_user, 'https://example.test/' || p_tag || '-am-fakt.jpg') returning id into v_version;
  insert into app.fact_media (fact_id, media_id, role, position)
  select max(id), v_version, 'illustration', 1 from app.facts where author_id = p_user and status = 'draft';

  -- Anmeldung.
  insert into auth.identities (provider_id, user_id, identity_data, provider)
  values (p_user::text, p_user, jsonb_build_object('sub', p_user, 'email', p_tag || '@p14.test'), 'email');
  insert into auth.sessions (id, user_id, created_at, user_agent) values (v_session, p_user, now(), p_tag);
  insert into auth.mfa_amr_claims (id, session_id, created_at, updated_at, authentication_method) values (gen_random_uuid(), v_session, now(), now(), 'password');
  insert into auth.refresh_tokens (token, user_id, session_id) values (p_tag || '-neu', p_user::text, v_session), (p_tag || '-alt', p_user::text, null);
  insert into auth.one_time_tokens (id, user_id, token_type, token_hash, relates_to) values (gen_random_uuid(), p_user, 'recovery_token', p_tag || '-hash', p_tag || '@p14.test');
  insert into auth.flow_state (id, user_id, provider_type, authentication_method) values (gen_random_uuid(), p_user, 'recovery', 'recovery');
  insert into auth.audit_log_entries (id, payload) values
    (gen_random_uuid(), json_build_object('action', 'login', 'actor_id', p_user, 'actor_username', p_tag || '@p14.test')),
    (gen_random_uuid(), json_build_object('action', 'user_modified', 'actor_id', '00000000-0000-0000-0000-000000000000',
      'traits', json_build_object('user_id', p_user, 'user_email', p_tag || '@p14.test')));
  perform set_config('t.' || p_tag || '_session', v_session::text, true);
end $$;
select pg_temp.populate(current_setting('t.a')::uuid, current_setting('t.b')::uuid, 'p14anna', 1);
select pg_temp.populate(current_setting('t.b')::uuid, current_setting('t.a')::uuid, 'p14bert', 2);
set constraints all immediate;
set constraints all deferred;

-- Jede Zeile der vier Schemata als Text.
create temp table snap (phase text, tbl text, line text);
create function pg_temp.snapshot(p_phase text) returns void language plpgsql as $$
declare t record;
begin
  delete from snap where phase = p_phase;
  for t in select c.oid::regclass::text as name from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname in ('app', 'private', 'auth', 'storage') and c.relkind in ('r', 'p')
              and has_table_privilege(c.oid, 'select') loop
    execute format('insert into snap select %L, %L, to_jsonb(x)::text from %s x', p_phase, t.name, t.name);
  end loop;
end $$;
-- Unterschiede zwischen zwei Ständen, in beide Richtungen.
create function pg_temp.diff(p_one text, p_two text) returns table (tbl text, line text) language sql as $$
  (select s.tbl, s.line from snap s where phase = p_one except all select s.tbl, s.line from snap s where phase = p_two)
  union all
  (select s.tbl, s.line from snap s where phase = p_two except all select s.tbl, s.line from snap s where phase = p_one)
$$;
-- Ob eine Zeile zu Konto A gehört oder es erwähnt.
create function pg_temp.about_a(p_line text) returns boolean language sql as $$
  select p_line like any (array['%' || current_setting('t.a') || '%', '%p14anna@p14.test%', '%"p14anna"%',
    '%' || current_setting('t.p14anna_session') || '%'])
$$;

-- Jede Spalte, die über Fremdschlüssel auf ein Konto zurückgeht, auch
-- zusammengesetzt oder über mehrere Tabellen.
create temp view account_columns as
with recursive refs as (
  select attrelid as rel, attnum as col from pg_attribute where attrelid = 'auth.users'::regclass and attname = 'id'
  union
  select c.conrelid, k.col from refs join pg_constraint c on c.contype = 'f' and c.confrelid = refs.rel
   cross join lateral unnest(c.conkey, c.confkey) k(col, refcol) where k.refcol = refs.col
)
select refs.rel::regclass::text as tbl, a.attname::text as col, n.nspname::text as schema, refs.rel
  from refs join pg_attribute a on a.attrelid = refs.rel and a.attnum = refs.col
  join pg_class c on c.oid = refs.rel join pg_namespace n on n.oid = c.relnamespace;
create function pg_temp.columns_without(p_user uuid) returns setof text language plpgsql as $$
declare r record; hit boolean;
begin
  for r in select * from account_columns where schema in ('app', 'private') loop
    execute format('select exists(select 1 from %s where %I = $1)', r.tbl, r.col) into hit using p_user;
    if not hit then return next r.tbl || '.' || r.col; end if;
  end loop;
end $$;

-- 1. Wer darf ---------------------------------------------------------------
select is((select pronargs::integer from pg_proc where oid = 'public.delete_my_account'::regproc), 0,
  'die Funktion nimmt kein Konto als Argument');
select is_empty($$ select r from unnest(array['anon', 'service_role', 'fact_runtime', 'fact_public_reader']) r
  where has_function_privilege(r, 'public.delete_my_account()', 'execute')
     or has_function_privilege(r, 'private.delete_my_account()', 'execute')
     or has_function_privilege(r, 'private.erase_auth_account()', 'execute') $$, 'nur angemeldete Konten erreichen das Löschen');

-- 2. Decken die Testdaten alles ab ------------------------------------------
select is_empty($$ select * from pg_temp.columns_without(current_setting('t.a')::uuid) $$,
  'jede Spalte mit Verweis auf ein Konto kommt in den Testdaten vor');
select is_empty($$ select * from pg_temp.columns_without(current_setting('t.b')::uuid) $$, 'auch für das zweite Konto');
select is_empty($$ select c.oid::regclass || '.' || a.attname from pg_attribute a join pg_class c on c.oid = a.attrelid and c.relkind in ('r', 'p')
   join pg_namespace n on n.oid = c.relnamespace
  where n.nspname in ('app', 'private') and a.atttypid = 'uuid'::regtype and not a.attisdropped
    and a.attname ~ '(user|account|actor|owner|author|reviewer|profile|creator|_by$)'
    and not exists (select 1 from account_columns r where r.rel = c.oid and r.col = a.attname) $$,
  'keine Spalte hält ein Konto ohne Fremdschlüssel');
select is_empty($$ select conrelid::regclass || ' ' || conname from pg_constraint join pg_class c on c.oid = conrelid
  where contype = 'f' and confrelid = 'auth.users'::regclass and c.relnamespace = 'auth'::regnamespace and confdeltype <> 'c' $$,
  'in auth räumt jeder Fremdschlüssel mit auf');
select is_empty('select id from storage.buckets',
  'es gibt keinen Dateispeicher; wer einen anlegt, muss Dateien beim Löschen mitnehmen');

-- 3. Abgelehnt heißt unverändert ---------------------------------------------
select pg_temp.snapshot('vorher');
set local role anon;
select pg_temp.login(null);
select throws_ok('select public.delete_my_account()', '42501', null, 'anon löscht nichts');
reset role;
set local role authenticated;
select throws_ok('select public.delete_my_account()', '42501', null, 'ohne Konto im Token wird nichts gelöscht');
select pg_temp.login(current_setting('t.a')::uuid, true);
select throws_ok('select public.delete_my_account()', '42501', null, 'ein Gast-Token löscht nichts');
select pg_temp.login(current_setting('t.a')::uuid);
select throws_ok('select public.delete_my_account()', '55000', 'active role must be revoked before account deletion',
  'wer noch eine Rolle hat, gibt sie erst ab');
select throws_ok('select private.erase_auth_account()', '42501', null, 'der auth-Teil lässt sich nicht einzeln aufrufen');
reset role;
select pg_temp.snapshot('nachher');
select is_empty($$ select * from pg_temp.diff('vorher', 'nachher') $$, 'abgelehnte Aufrufe ändern keine Zeile');

update private.user_roles set revoked_at = clock_timestamp() where user_id = current_setting('t.a')::uuid;

-- Ganz oder gar nicht: die Prüfung auf Dateien kommt nach allen Schritten in
-- app und private. Scheitert sie, muss alles wieder da sein.
insert into storage.buckets (id, name) values ('p14', 'p14');
insert into storage.objects (bucket_id, name, owner_id) values ('p14', 'a.jpg', current_setting('t.a'));
select pg_temp.snapshot('vorher');
set local role authenticated;
select throws_ok('select public.delete_my_account()', '0A000', 'account owns stored files', 'eigene Dateien halten das Löschen auf');
reset role;
select pg_temp.snapshot('nachher');
select is_empty($$ select * from pg_temp.diff('vorher', 'nachher') $$, 'ein Abbruch kurz vor Schluss lässt alles stehen');
update storage.objects set owner_id = current_setting('t.b') where bucket_id = 'p14';

-- 4. Löschen ------------------------------------------------------------------
select set_config('t.handle', public_handle::text, true) from app.profiles where id = current_setting('t.a')::uuid;
select isnt(public.get_player_card(current_setting('t.handle')::uuid), null, 'vorher steht Konto A in der Rangliste');
select pg_temp.snapshot('vorher');
set local role authenticated;
select set_config('t.result', public.delete_my_account()::text, true);
reset role;
set constraints all immediate;
set constraints all deferred;
select pg_temp.snapshot('nachher');

select is(current_setting('t.result')::jsonb - 'server_time', '{"api_version":1,"data":{"deleted":true,"already_deleted":false}}'::jsonb, 'die Antwort bestätigt das Löschen');
select is_empty($$ select tbl, line from snap where phase = 'nachher' and pg_temp.about_a(line) $$,
  'keine Zeile in app, private, auth und storage nennt Konto, Adresse oder Namen');
select is_empty($$ select tbl, line from snap where phase = 'vorher' and not pg_temp.about_a(line)
  except all select tbl, line from snap where phase = 'nachher' $$, 'jede Zeile, die nicht zu A gehört, ist unverändert');
-- Zeilen, die bleiben, verlieren nur den Verweis: gleiche Zeile, „A“ durch null
-- ersetzt, in der Fassung zusätzlich die gelöschte Einreichung.
select is_empty($$ select tbl, line from snap where phase = 'nachher'
  except all (select tbl, line from snap where phase = 'vorher' and not pg_temp.about_a(line)
  union all select tbl, replace(replace(line, '"' || current_setting('t.a') || '"', 'null'), '"' || current_setting('t.p14anna_sub') || '"', 'null')
    from snap where phase = 'vorher' and pg_temp.about_a(line)) $$, 'an bleibenden Zeilen ändert sich nur der Verweis auf A');
select results_eq($$ select tbl, count(*)::integer from snap where phase = 'nachher' and (tbl, line) not in (select tbl, line from snap where phase = 'vorher') group by 1 order by tbl collate "C" $$,
  $$ values ('app.daily_schedule', 1), ('app.daily_stories', 1), ('app.daily_story_versions', 1), ('app.fact_submissions', 2), ('app.facts', 3),
            ('app.media_assets', 1), ('private.audit_log', 7), ('private.fact_revisions', 3), ('private.user_roles', 1) $$,
  'anonymisiert werden genau diese Zeilen, alles andere ist gelöscht oder unberührt');
select results_eq($$ select * from pg_temp.columns_without(current_setting('t.b')::uuid) order by 1 $$,
  $$ values ('app.fact_submissions.reviewer_id'), ('private.user_roles.granted_by') $$,
  'von Konto B fehlt nur, was an Zeilen von A hing');

-- 5. Veröffentlichtes bleibt ---------------------------------------------------
select is((select status || ':' || coalesce(author_id::text, 'ohne') from app.facts where id = current_setting('t.p14anna_fact')::bigint), 'published:ohne', 'die freigegebene Geschichte bleibt, ohne Verfasser');
select is((select titel from public.facts where id = current_setting('t.p14anna_fact')::bigint), 'p14anna freigegeben', 'und ist weiter lesbar');
select is((select count(*)::integer from private.fact_revisions where submission_id is null and published_by = current_setting('t.b')::uuid and fact_id = current_setting('t.p14anna_fact')::bigint), 1, 'wer sie freigegeben hat, steht weiter da');

-- 6. Wiederholen, alter Token, Name ---------------------------------------------
set local role authenticated;
select is((public.delete_my_account() -> 'data'), '{"deleted":true,"already_deleted":true}'::jsonb, 'ein zweiter Aufruf bestätigt nur');
select throws_ok($$ select public.set_username('wieder_da', 1, gen_random_uuid()) $$, '42501', null, 'alter Token: kein Name');
select throws_ok($$ select public.set_account_preferences('de', null, 1, gen_random_uuid()) $$, '42501', null, 'alter Token: keine Einstellungen');
select throws_ok($$ select public.set_saved(1, true, gen_random_uuid()) $$, '42501', null, 'alter Token: nichts merken');
select throws_ok($$ select public.record_offline_collection(1, gen_random_uuid()) $$, '42501', null, 'alter Token: nichts nachtragen');
select throws_ok($$ select public.collect_fact(1, 48, 11, 5, clock_timestamp(), gen_random_uuid()) $$, '42501', null, 'alter Token: nichts sammeln');
select throws_ok($$ select public.submit_puzzle_answer(current_setting('t.puzzle')::uuid, 'de', 'blau', gen_random_uuid()) $$, '42501', null, 'alter Token: kein Rätsel');
select throws_ok($$ select public.buy_puzzle_hint(current_setting('t.puzzle')::uuid, 'de', 1, 0, gen_random_uuid()) $$, '42501', null, 'alter Token: kein Hinweis');
select throws_ok($$ select public.get_puzzle_hints(current_setting('t.puzzle')::uuid, 'de') $$, '42501', null, 'alter Token: auch keiner, der schon bezahlt war');
select throws_ok($$ select public.save_submission(null, null, null, '{}', 0, gen_random_uuid()) $$, '42501', null, 'alter Token: keine Einreichung');
select throws_ok($$ select public.set_daily_timezone('Europe/Berlin', 0, gen_random_uuid()) $$, '42501', null, 'alter Token: keine Zeitzone');
select throws_ok($$ select public.set_rankings_visibility(true, 1, gen_random_uuid()) $$, '42501', null, 'alter Token: keine Rangliste');
select throws_ok($$ select public.set_equipment('p14_slot', null, 0, gen_random_uuid()) $$, '42501', null, 'alter Token: keine Ausrüstung');
select lives_ok($$ update public.profiles set username = 'wieder_da' $$, 'alter Token: die View nimmt nichts an, ohne Fehler');
select is_empty('select * from public.profiles', 'alter Token: kein Profil zu lesen');
select is(public.check_username('p14anna'), false, 'der Name ist wieder frei');
select is(public.get_player_card(current_setting('t.handle')::uuid), null, 'die Spielerkarte ist weg');
reset role;
select pg_temp.snapshot('danach');
select is_empty($$ select * from pg_temp.diff('nachher', 'danach') $$, 'Wiederholen und alter Token ändern keine Zeile');
select pg_temp.sign_up(current_setting('t.c')::uuid, 'p14anna');
select pg_temp.login(current_setting('t.c')::uuid);
set local role authenticated;
select lives_ok($$ select public.set_username('p14anna', 1, gen_random_uuid()) $$, 'ein neues Konto mit derselben Adresse nimmt den Namen');
select is((select coin_balance from public.wallet_balance), 0::bigint, 'und fängt bei null an');
reset role;

-- 7. Für alle anderen bleibt Angehängtes unveränderlich ---------------------------
create temp table frozen as
select distinct tgrelid::regclass::text as tbl from pg_trigger where tgfoid = 'private.append_only'::regproc and not tgisinternal;
create function pg_temp.still_mutable() returns setof text language plpgsql as $$
declare t text; col text;
begin
  for t in select tbl from frozen loop
    select attname into col from pg_attribute where attrelid = t::regclass and attnum = 2;
    begin execute format('delete from %s', t); return next t || ' delete'; exception when sqlstate '55000' then null; end;
    begin execute format('update %s set %I = %I', t, col, col); return next t || ' update'; exception when sqlstate '55000' then null; end;
  end loop;
end $$;
select is((select count(*)::integer from frozen), 16, 'sechzehn Tabellen nehmen nur neue Zeilen an');
select is_empty('select * from pg_temp.still_mutable()', 'auch postgres ändert und löscht dort nichts');
select throws_ok($$ delete from app.facts where status = 'published' $$, '55000', null, 'veröffentlichte Fakten löscht weiter niemand');
select throws_ok($$ update app.facts set author_id = null where author_id is not null and status = 'published' $$, '55000', null, 'und niemand sonst nimmt den Verfasser weg');
select throws_ok($$ delete from app.daily_schedule $$, '55000', null, 'der Daily-Plan bleibt fest');
set local role fact_runtime;
select throws_ok($$ delete from private.wallet_entries $$, '42501', null, 'die Laufzeitrolle darf im Journal nicht löschen');
reset role;

-- Die Ausnahme ist eine Rolle, und die kann nur das eine.
select results_eq($$ select oid::regprocedure::text from pg_proc where proowner = 'fact_eraser'::regrole $$,
  $$ values ('private.delete_my_account()') $$, 'unter der Löschrolle läuft genau eine Funktion');
select is_empty($$ select 1 from pg_auth_members where roleid = 'fact_eraser'::regrole and (member <> 'postgres'::regrole or inherit_option) $$,
  'nur postgres kann sie annehmen, und erbt nichts von ihr');
select is_empty($$ select 1 from pg_roles where rolname = 'fact_eraser' and (rolcanlogin or rolsuper or rolbypassrls or rolinherit) $$, 'ohne Anmeldung, ohne Umgehung der Zeilenregeln');
select is_empty($$ select c.oid::regclass from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname in ('app', 'private', 'auth', 'storage') and c.relkind = 'r' and (has_table_privilege('fact_eraser', c.oid, 'insert') or has_table_privilege('fact_eraser', c.oid, 'truncate')
   or (n.nspname in ('auth', 'storage') and has_table_privilege('fact_eraser', c.oid, 'select, update, delete'))) $$, 'sie legt nichts an und fasst auth nicht an');
-- Selbst ein Löschen ohne jede Bedingung trifft nur das Konto im Token.
create function pg_temp.erase_everything() returns void language plpgsql as $$
declare t text;
begin
  for t in select c.oid::regclass from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname in ('app', 'private') and c.relkind = 'r' and has_table_privilege('fact_eraser', c.oid, 'delete') loop
    execute format('delete from %s', t);
  end loop;
  update app.facts set author_id = null;
  update private.fact_revisions set published_by = null;
end $$;
select pg_temp.snapshot('vorher');
select pg_temp.login(gen_random_uuid());
set local role fact_eraser;
select pg_temp.erase_everything();
reset role;
select pg_temp.snapshot('nachher');
select is_empty($$ select * from pg_temp.diff('vorher', 'nachher') $$, 'die Löschrolle mit fremdem Token trifft keine einzige Zeile');

select * from finish();
rollback;
