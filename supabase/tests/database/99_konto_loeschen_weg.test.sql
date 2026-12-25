-- Konto löschen (P79, Vertrag P105): schließen, leeren, Login weg. Gehört zu
-- 20261223119000_account_deletion.sql und fällt mit ihr weg.
--
-- Zwei Konten mit je einer Zeile in jeder Tabelle, die auf ein Konto zeigt. Vor
-- und nach jedem Schritt wird jede Zeile aus app, private, auth und storage
-- verglichen. Abschnitt 1 wird rot, sobald jemand eine Tabelle oder eine Spalte
-- mit einem Konto anlegt und hier nicht einträgt, was beim Löschen damit geschieht.
--
-- Den Login löscht in echt die Admin-API. Hier steht dafür ein delete, die echte
-- Schnittstelle prüft test/server_contract. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(144);

create function pg_temp.login(p_user text, p_anonymous boolean default false) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_user is null then '' else jsonb_build_object(
    'sub', current_setting('t.' || p_user), 'role', 'authenticated', 'is_anonymous', p_anonymous, 'session_id', md5(p_user)::uuid)::text end, true)
$$;
create function pg_temp.id(p_name text) returns uuid language sql as $$ select current_setting('t.' || p_name)::uuid $$;

-- 1. Was mit welcher Tabelle geschieht ---------------------------------------------------
-- Jede Tabelle aus app und private steht hier. „weg“: die Zeilen des Kontos gehen.
-- „bleibt“: die Zeile bleibt und nennt höchstens die leere Kontonummer. „hülle“: die
-- Zeile bleibt, ihr Inhalt geht. „ohne“: enthält nie etwas über eine Person.
-- Der letzte Block gehört zu den offenen Vorschlägen #119, #121 und #124 bis #127.
create temp table schicksal (tbl text primary key, fate text not null);
insert into schicksal
select tbl, 'weg' from unnest(array[
  'app.account_preferences', 'app.collected_facts', 'app.saved_facts', 'app.wallet_balances', 'app.progress_totals',
  'app.player_customizations', 'app.user_cosmetic_items', 'app.user_equipment', 'app.user_medals', 'app.user_medal_showcase',
  'app.puzzle_attempts', 'app.puzzle_hint_purchases', 'app.daily_answers', 'app.daily_account_settings', 'app.user_blocks',
  'private.wallet_entries', 'private.progress_entries', 'private.reward_claims', 'private.reward_cause_claims']) tbl
union all select tbl, 'bleibt' from unnest(array[
  -- Quittungen und Belohnungsanlässe nur, soweit eine Redakteurin damit fremde Geschichten freigegeben hat.
  'private.command_receipts', 'private.reward_sources', 'private.audit_log', 'private.user_roles', 'private.account_closures',
  'app.facts', 'private.fact_revisions', 'app.content_reports', 'app.media_assets',
  'app.daily_stories', 'app.daily_story_versions', 'app.daily_schedule']) tbl
union all select tbl, 'hülle' from unnest(array['app.profiles', 'app.fact_submissions']) tbl
-- Die Erlaubnis, den Namen zu zeigen. Sie hängt am Fakt und nennt kein Konto.
union all select 'private.story_author_credits', 'weg'
union all select tbl, 'ohne' from unnest(array[
  'app.categories', 'app.category_texts', 'app.cities', 'app.city_aliases', 'app.city_texts', 'app.city_zones',
  'app.cosmetic_items', 'app.cosmetic_slots', 'app.daily_story_option_texts', 'app.daily_story_options', 'app.daily_story_texts',
  'app.fact_external_ids', 'app.fact_media', 'app.fact_navigation_hints', 'app.fact_sources', 'app.fact_texts',
  'app.genre_texts', 'app.genres', 'app.medal_definitions', 'app.puzzle_choices', 'app.puzzle_texts', 'app.puzzle_versions', 'app.puzzles',
  'private.cosmetic_prices', 'private.daily_configuration', 'private.daily_story_solutions', 'private.hint_price_rules', 'private.levels',
  'private.puzzle_hints', 'private.puzzle_solutions', 'private.reward_cause_current', 'private.reward_cause_versions', 'private.reward_causes',
  'private.reward_config_commands', 'private.reward_rule_current', 'private.reward_rules', 'private.submission_rules',
  'private.username_blocked_terms']) tbl
-- Aus den offenen Vorschlägen. „gelöst“: die Zeile bleibt, der Verweis auf das Konto geht.
union all select tbl, 'weg' from unnest(array[
  'app.fact_comments', 'app.fact_likes', 'app.comment_news_seen',
  'private.rally_receipts', 'private.rally_wrong_codes', 'app.rally_round_results',
  'private.place_questions', 'private.place_question_purchases', 'private.place_answer_reports', 'app.account_consents']) tbl
union all select tbl, 'gelöst' from unnest(array[
  'app.rally_rounds', 'app.rally_members', 'app.rally_member_reports', 'app.submission_photos', 'app.submission_photo_reports']) tbl
union all select tbl, 'ohne' from unnest(array[
  -- Zeigt auf die Mitspielerin in der Runde, nicht auf ihr Konto.
  'app.rally_team_stations', 'app.rally_answers',
  'app.rally_round_codes', 'app.rally_round_stations', 'private.rally_settings', 'private.comment_settings', 'private.comment_review_terms',
  'app.media_texts', 'private.puzzle_regions', 'private.place_sheets', 'private.place_question_attempts', 'private.place_question_settings',
  'app.tour_routes', 'app.tour_route_stops', 'app.tour_route_texts', 'app.tour_starts', 'app.tour_start_texts']) tbl;
select is_empty($$ select n.nspname || '.' || c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname in ('app', 'private') and c.relkind in ('r', 'p') except select tbl from schicksal $$,
  'jede Tabelle hat eine Antwort auf die Frage, was beim Löschen eines Kontos mit ihr geschieht');

-- Jede Spalte mit einem Verweis auf ein Konto, auch über mehrere Tabellen.
create temp view account_columns as
with recursive refs as (
  select attrelid as rel, attnum as col from pg_attribute
   where (attrelid = 'auth.users'::regclass or attrelid = 'app.profiles'::regclass) and attname = 'id'
  union
  select c.conrelid, k.col from refs join pg_constraint c on c.contype = 'f' and c.confrelid = refs.rel
   cross join lateral unnest(c.conkey, c.confkey) k(col, refcol) where k.refcol = refs.col
)
select n.nspname || '.' || c.relname as tbl, a.attname::text as col, refs.rel
  from refs join pg_attribute a on a.attrelid = refs.rel and a.attnum = refs.col
  join pg_class c on c.oid = refs.rel join pg_namespace n on n.oid = c.relnamespace where n.nspname in ('app', 'private');
select is_empty($$ select tbl || '.' || col from account_columns join schicksal using (tbl) where fate = 'ohne' $$,
  'keine Tabelle ohne Personenbezug verweist auf ein Konto');
select is_empty($$ select n.nspname || '.' || c.relname || '.' || a.attname from pg_attribute a join pg_class c on c.oid = a.attrelid and c.relkind in ('r', 'p')
   join pg_namespace n on n.oid = c.relnamespace
  where n.nspname in ('app', 'private') and not a.attisdropped and a.attnum > 0
    and a.attname ~ '(user|account|actor|owner|author|reviewer|profile|creator|person|mail|phone|device|_by$)'
    and a.atttypid in ('uuid'::regtype, 'text'::regtype)
    and not exists (select 1 from pg_constraint k where k.contype = 'f' and k.conrelid = c.oid and a.attnum = any (k.conkey))
    and n.nspname || '.' || c.relname || '.' || a.attname <> 'app.profiles.username' $$,
  'keine Spalte hält ein Konto oder eine Adresse ohne Fremdschlüssel');
-- Was von einem Konto bleibt, bleibt in genau diesen Spalten.
select results_eq($$ select col from unnest(private.account_columns_kept()) col order by col collate "C" $$,
  $$ values ('app.content_reports.resolved_by'), ('app.daily_schedule.planned_by'), ('app.daily_stories.created_by'),
     ('app.daily_story_versions.created_by'), ('app.fact_submissions.author_id'), ('app.fact_submissions.reviewer_id'), ('app.facts.author_id'),
     ('app.media_assets.owner_id'), ('app.rally_member_reports.resolved_by'), ('private.account_closures.user_id'), ('private.audit_log.actor_id'), ('private.command_receipts.actor_id'),
     ('private.fact_revisions.published_by'), ('private.reward_sources.command_actor'), ('private.user_roles.granted_by'), ('private.user_roles.user_id') $$,
  'die Liste der Spalten, in denen die leere Kontonummer stehen bleiben darf');
-- Die leere Profilzeile und der Löscheintrag, Spalte für Spalte.
select results_eq($$ select (c.relname || '.' || a.attname)::text collate "default" from pg_attribute a join pg_class c on c.oid = a.attrelid
    where a.attrelid in ('app.profiles'::regclass, 'private.account_closures'::regclass) and a.attnum > 0 and not a.attisdropped order by 1 $$,
  $$ values ('account_closures.closed_at'), ('account_closures.erased_at'), ('account_closures.last_run_at'), ('account_closures.login_deleted_at'),
     ('account_closures.problem'), ('account_closures.remove_stories'), ('account_closures.requested_on'), ('account_closures.stories_read_on'),
     ('account_closures.user_id'), ('account_closures.via'),
     ('profiles.closed_at'), ('profiles.created_at'), ('profiles.id'), ('profiles.public_handle'), ('profiles.show_in_rankings'),
     ('profiles.updated_at'), ('profiles.username'), ('profiles.username_changed_at'), ('profiles.username_set_at'), ('profiles.version') $$,
  'Profil und Löscheintrag haben genau diese Spalten; eine neue braucht eine Entscheidung');

-- 2. Testdaten ---------------------------------------------------------------------------
select set_config('t.a', 'a1111111-1111-4111-8111-111111111111', true), set_config('t.b', 'b2222222-2222-4222-8222-222222222222', true),
       set_config('t.c', 'c3333333-3333-4333-8333-333333333333', true), set_config('t.d', 'd4444444-4444-4444-8444-444444444444', true),
       set_config('t.e', 'e5555555-5555-4555-8555-555555555555', true);
create function pg_temp.sign_up(p_user text, p_tag text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
  values ('00000000-0000-0000-0000-000000000000', pg_temp.id(p_user), 'authenticated', 'authenticated', p_tag || '@p79.test', 'x', now(), now(), false, '{}', '{}');
  -- Was der Anmeldedienst dazu schreibt: Sitzung, Protokoll und einen Anlauf zum neuen Passwort.
  insert into auth.sessions (id, user_id, created_at, updated_at, aal) values (md5(p_user)::uuid, pg_temp.id(p_user), now(), now(), 'aal1');
  insert into auth.audit_log_entries (id, payload, created_at) values
    (gen_random_uuid(), json_build_object('action', 'login', 'actor_id', pg_temp.id(p_user), 'actor_username', p_tag || '@p79.test'), now()),
    (gen_random_uuid(), json_build_object('action', 'user_deleted', 'actor_id', '00000000-0000-0000-0000-000000000000',
      'traits', json_build_object('user_id', pg_temp.id(p_user), 'user_email', p_tag || '@p79.test')), now());
  insert into auth.flow_state (id, user_id, provider_type, authentication_method) values (gen_random_uuid(), pg_temp.id(p_user), 'recovery', 'recovery');
$$;
select pg_temp.sign_up('a', 'p79anna'), pg_temp.sign_up('b', 'p79bert'), pg_temp.sign_up('d', 'p79dora');
insert into private.user_roles (user_id, role, granted_by)
values (pg_temp.id('a'), 'editor', pg_temp.id('b')), (pg_temp.id('b'), 'editor', pg_temp.id('a')), (pg_temp.id('b'), 'moderator', pg_temp.id('a')),
       (pg_temp.id('a'), 'moderator', pg_temp.id('b'));
insert into app.cosmetic_slots (id, label, public_safe, status) values ('p79_slot', 'Platz', true, 'active');
insert into app.cosmetic_items (key, slot_id, label, public_safe, status) values ('p79_item', 'p79_slot', 'Hut', true, 'active');
insert into app.medal_definitions (key, title, public_safe, status) values ('p79_medal', 'Medaille', true, 'active');
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');
select private.configure_puzzle_hint_prices(array[0,3]::bigint[], (select max(version) from private.hint_price_rules), 'P79-Test');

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

create function pg_temp.payload(p_title text) returns jsonb language sql as $$
  select jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist', 'latitude', 51.53, 'longitude', 9.93,
    'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'title', p_title, 'body', 'Text'),
      jsonb_build_object('language_code', 'en', 'title', p_title || ' (en)', 'body', 'Body')),
    'sources', jsonb_build_array(jsonb_build_object('position', 1, 'citation', 'Quelle')))
$$;
create function pg_temp.submission(p_user text, p_title text, p_submit boolean) returns uuid language plpgsql as $$
declare v_id uuid;
begin
  perform pg_temp.login(p_user);
  v_id := (public.save_submission(null, null, null, pg_temp.payload(p_title) || '{"show_author_name":true}', 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  if p_submit then perform public.transition_submission(v_id, 'submit', null, 1, gen_random_uuid()); end if;
  return v_id;
end $$;

-- Füllt jede Tabelle, die auf ein Konto zeigt, so weit es geht über den Vertrag.
create function pg_temp.populate(p_user text, p_peer text, p_tag text, p_days integer) returns void language plpgsql as $$
declare
  v_me uuid := pg_temp.id(p_user); v_item uuid; v_medal uuid; v_fact bigint; v_version uuid; v_purchase bigint; v_sub uuid;
  v_day date := (now() at time zone 'UTC')::date - p_days; r record;
begin
  perform pg_temp.login(p_user);
  perform public.set_username(p_tag, 1, gen_random_uuid());
  perform public.set_account_preferences('en', (select id from app.cities where slug = 'goettingen'), 1, gen_random_uuid());
  update app.account_preferences set hometown_city_id = null, hometown_text = 'Heimat von ' || p_tag where user_id = v_me;
  for r in select id, location::extensions.geometry g, row_number() over (order by id) n from app.facts
            where status = 'published' and location is not null and origin <> 'community' order by id limit 2 loop
    perform public.set_saved(r.id, true, gen_random_uuid());
    if r.n = 1 then perform public.collect_fact(r.id, extensions.st_y(r.g), extensions.st_x(r.g), 5, clock_timestamp(), gen_random_uuid());
    else perform public.record_offline_collection(r.id, gen_random_uuid()); end if;
  end loop;
  perform public.submit_puzzle_answer(pg_temp.id('puzzle'), 'de', 'blau', gen_random_uuid());
  perform public.buy_puzzle_hint(pg_temp.id('puzzle'), 'de', 1, 0, gen_random_uuid());
  perform public.buy_puzzle_hint(pg_temp.id('puzzle'), 'de', 2, 3, gen_random_uuid());
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta) values (v_me, 'purchase', 'p79-kauf', -5) returning id into v_purchase;
  insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reversal_of, reason) values (v_me, 'refund', 'p79-storno', 5, v_purchase, 'Test');

  select id into v_item from app.cosmetic_items where key = 'p79_item';
  select id into v_medal from app.medal_definitions where key = 'p79_medal';
  insert into app.user_cosmetic_items (user_id, item_id) values (v_me, v_item);
  insert into app.user_medals (user_id, medal_id) values (v_me, v_medal);
  perform public.set_equipment('p79_slot', v_item, 0, gen_random_uuid());
  perform public.set_showcase_medal(v_medal, true, 1, gen_random_uuid());

  -- Einreichungen in jedem Zustand. Die andere Person prüft sie, das zahlt Münzen.
  perform pg_temp.submission(p_user, p_tag || ' Entwurf', false);
  perform set_config('t.' || p_tag || '_waiting', pg_temp.submission(p_user, p_tag || ' eingereicht', true)::text, true);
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
      '{texts,1,translation_status}', '"draft"') || '{"payload_version":1}', gen_random_uuid());
  insert into app.facts (city_id, category_id, location, quality_score, origin, author_id, default_language)
  select city_id, category_id, location, 2, 'editorial', v_me, 'de' from app.facts where status = 'published' order by id limit 1 returning id into v_fact;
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
  insert into app.media_assets (owner_id, external_url) values (v_me, 'https://example.test/' || p_tag || '.jpg');
  insert into app.media_assets (owner_id, external_url) values (v_me, 'https://example.test/' || p_tag || '-am-fakt.jpg') returning id into v_version;
  insert into app.fact_media (fact_id, media_id, role, position)
  select max(id), v_version, 'illustration', 1 from app.facts where author_id = v_me and status = 'draft';
end $$;
select pg_temp.populate('a', 'b', 'p79anna', 1);
select pg_temp.populate('b', 'a', 'p79bert', 2);

-- Dasselbe für die Tabellen der offenen Vorschläge, soweit es sie schon gibt.
create function pg_temp.populate_drafts(p_user text, p_peer text, p_tag text) returns void language plpgsql as $$
declare
  v_me uuid := pg_temp.id(p_user); v_peer uuid := pg_temp.id(p_peer); v_fact bigint := current_setting('t.' || p_tag || '_fact')::bigint;
  v_round uuid := gen_random_uuid(); v_photo uuid := gen_random_uuid(); v_result uuid;
begin
  -- #119, Kommentare
  if to_regclass('app.fact_comments') is not null then
    execute $q$ update private.comment_settings set comments_enabled = true, likes_enabled = true, review_mode = 'all', write_rule = 'account' $q$;
    execute $q$ insert into app.fact_likes (user_id, fact_id) values ($1, $2) $q$ using v_me, v_fact;
    execute $q$ insert into app.comment_news_seen (user_id, fact_id, seen_at) values ($1, $2, now()) $q$ using v_me, v_fact;
    perform pg_temp.login(p_user);
    execute $q$ select public.post_comment($1, $2, 'de', gen_random_uuid()) $q$ using (select min(id) from app.facts where status = 'published' and origin <> 'community'), 'Kommentar von ' || p_tag;
    perform pg_temp.login(p_peer);
    -- Zahlt Münzen, und die Quittung dazu gehört der anderen Person.
    execute $q$ select public.decide_comment(c.id, 'approve', null, null, gen_random_uuid()) from app.fact_comments c where c.author_id = $1 $q$ using v_me;
  end if;
  -- #125, Fotos
  if to_regclass('app.submission_photos') is not null then
    execute $q$ insert into app.submission_photos (id, submission_id, owner_id, state, upload_sha256, upload_bytes, rights_version, width, height, byte_size, content_sha256, alt_texts, reviewed_by)
      values ($1, $2, $3, 'published', repeat('a', 64), 1000, '1', 800, 600, 900, repeat('b', 64), '{"de":"Tür","en":"Door"}', $4) $q$
      using v_photo, pg_temp.id(p_tag || '_sub'), v_me, v_peer;
    execute $q$ insert into app.submission_photo_reports (photo_id, reporter_id, reason) values ($1, $2, 'other') $q$ using v_photo, v_me;
  end if;
  -- #121, Rallye: eine bezahlte Runde und eine offene, die p_user leitet
  if to_regclass('app.rally_rounds') is not null then
    execute $q$ update private.rally_settings set enabled = true, guests_allowed = true $q$;
    execute $q$ insert into app.rally_rounds (id, city_id, opened_by, start_point, limit_minutes, team_count, state, started_at, closed_at, closed_because)
      select $1, id, $2, 'point(9.93 51.53)', 60, 1, 'finished', now() - interval '1 hour', now(), 'everyone_finished' from app.cities where slug = 'goettingen' $q$ using v_round, v_me;
    execute $q$ insert into app.rally_members (round_id, user_id, name, team_no, is_lead) values ($1, $2, $3, 1, true), ($1, $4, 'Mit', 1, false) $q$ using v_round, v_me, left(p_tag, 20), v_peer;
    execute $q$ insert into app.rally_round_results (user_id, round_id, day, finished_at, coins, paid_at) values ($1, $2, current_date, now(), 20, now()) returning id $q$ into v_result using v_me, v_round;
    execute $q$ insert into private.wallet_entries (user_id, kind, source_key, rally_result_id, coin_delta) values ($1, 'reward', 'rally:' || $2, $2, 20) $q$ using v_me, v_result;
    execute $q$ update app.wallet_balances set coin_balance = coin_balance + 20 where user_id = $1 $q$ using v_me;
    execute $q$ insert into app.rally_member_reports (round_id, reporter_id, reported_id, name, reason) values ($1, $2, $3, 'Mit', 'spam') $q$ using v_round, v_me, v_peer;
    execute $q$ insert into app.rally_member_reports (round_id, reporter_id, reported_id, name, reason, status, resolved_at, resolved_by, resolution_note)
      values ($1, $3, $2, $4, 'spam', 'dismissed', now(), $3, 'Nichts dran') $q$ using v_round, v_me, v_peer, left(p_tag, 20);
    execute $q$ insert into private.rally_receipts (user_id, operation_id, round_id, payload_hash, outcome) values ($1, gen_random_uuid(), $2, 'x', 'applied') $q$ using v_me, v_round;
    execute $q$ insert into private.rally_wrong_codes (user_id) values ($1) $q$ using v_me;
  end if;
  -- #126, Fragen zum Ort
  if to_regclass('private.place_questions') is not null then
    execute $q$ insert into private.place_questions (operation_id, user_id, fact_id, kind, state, attempt, week, started_at, sheet_language, sheet_version)
      values (gen_random_uuid(), $1, $2, 'free', 'answered', 1, now(), now(), 'de', 1) $q$ using v_me, v_fact;
    execute $q$ insert into private.place_question_purchases (user_id, questions, coins, questions_left) values ($1, 5, 300, 4) $q$ using v_me;
    execute $q$ insert into private.place_answer_reports (user_id, fact_id, question_id, sheet_language, sheet_version, question, answer, reason)
      values ($1, $2, gen_random_uuid(), 'de', 1, $3, 'Antwort', 'other') $q$ using v_me, v_fact, 'Frage von ' || p_tag;
    execute $q$ insert into app.account_consents (user_id, kind, version) values ($1, 'place_questions', 1) $q$ using v_me;
  end if;
end $$;
select pg_temp.populate_drafts('a', 'b', 'p79anna');
select pg_temp.populate_drafts('b', 'a', 'p79bert');

-- Meldungen und Blocks in alle Richtungen. D ist ein drittes Konto, das nichts mit A zu tun hat.
create function pg_temp.report(p_user text, p_type text, p_target text, p_details text) returns uuid language plpgsql as $$
begin
  perform pg_temp.login(p_user);
  return (public.report_content(p_type, p_target, 'other', p_details, gen_random_uuid()) #>> '{data,report_id}')::uuid;
end $$;
create function pg_temp.handle(p_user text) returns text language sql as $$ select public_handle::text from app.profiles where id = pg_temp.id(p_user) $$;
select set_config('t.handle_a', pg_temp.handle('a'), true);
select set_config('t.own_report', pg_temp.report('a', 'fact', current_setting('t.p79bert_fact'), 'gemeldet von p79anna')::text, true),
       set_config('t.on_player', pg_temp.report('d', 'player', pg_temp.handle('a'), 'p79anna ist gemein')::text, true),
       set_config('t.on_player_b', pg_temp.report('d', 'player', pg_temp.handle('b'), 'zu laut')::text, true),
       set_config('t.on_story', pg_temp.report('d', 'fact', current_setting('t.p79anna_fact'), 'stimmt nicht')::text, true);
select pg_temp.login('b');
select public.resolve_report(pg_temp.id('on_player'), 'resolved', 'Mit p79anna gesprochen', gen_random_uuid());
select pg_temp.login('a');
select public.resolve_report(pg_temp.id('on_player_b'), 'dismissed', 'Nichts dran', gen_random_uuid());
select public.block_user('player', pg_temp.handle('b'), gen_random_uuid());
select pg_temp.login('d');
select public.block_user('player', pg_temp.handle('a'), gen_random_uuid());
select public.block_user('player', pg_temp.handle('b'), gen_random_uuid());
select public.set_username('p79dora', 1, gen_random_uuid());
set constraints all immediate;
set constraints all deferred;

-- Jede Zeile der vier Schemata als Text.
create temp table snap (phase text, tbl text, line text);
create function pg_temp.snapshot(p_phase text) returns void language plpgsql as $$
declare t record;
begin
  delete from snap where phase = p_phase;
  for t in select n.nspname || '.' || c.relname as name from pg_class c join pg_namespace n on n.oid = c.relnamespace
            where n.nspname in ('app', 'private', 'auth', 'storage') and c.relkind in ('r', 'p') and has_table_privilege(c.oid, 'select') loop
    execute format('insert into snap select %L, %L, to_jsonb(x)::text from %s x', p_phase, t.name, t.name);
  end loop;
end $$;
create function pg_temp.diff(p_one text, p_two text) returns table (tbl text, line text) language sql as $$
  (select s.tbl, s.line from snap s where phase = p_one except all select s.tbl, s.line from snap s where phase = p_two)
  union all
  (select s.tbl, s.line from snap s where phase = p_two except all select s.tbl, s.line from snap s where phase = p_one)
$$;
create function pg_temp.names_a(p_line text) returns boolean language sql as $$ select p_line like '%' || current_setting('t.a') || '%' $$;
-- Spalten mit Verweis auf ein Konto, in denen dieses Konto nicht vorkommt.
create function pg_temp.columns_without(p_user text) returns setof text language plpgsql as $$
declare r record; hit boolean;
begin
  for r in select * from account_columns where tbl <> 'private.account_closures' loop
    execute format('select exists(select 1 from %s where %I::text = $1)', r.tbl, r.col) into hit using current_setting('t.' || p_user);
    if not hit then return next r.tbl || '.' || r.col; end if;
  end loop;
end $$;
select is_empty($$ select * from pg_temp.columns_without('a') $$, 'jede Spalte mit Verweis auf ein Konto kommt in den Testdaten vor');

-- 3. Wer darf ----------------------------------------------------------------------------
select ok(has_function_privilege('authenticated', 'public.close_my_account(uuid,boolean)', 'execute'), 'ein Konto darf sich selbst schließen');
select is_empty($$ select r, f from unnest(array['anon', 'service_role']) r, unnest(array['public', 'private']) s, format('%s.close_my_account(uuid,boolean)', s) f
  where has_function_privilege(r, f, 'execute') $$, 'sonst niemand über die API');
create temp table nur_server (f text);
insert into nur_server select s || '.' || f from unnest(array['public', 'private']) s,
  unnest(array['erase_closed_account(uuid)', 'finish_account_erasure(uuid)', 'list_open_erasures()', 'list_account_files(uuid)', 'note_erasure_problem(uuid,text)']) f;
select is_empty($$ select r, f from nur_server, unnest(array['anon', 'authenticated', 'fact_public_reader']) r where has_function_privilege(r, f, 'execute') $$,
  'die Schritte danach erreicht die App nicht');
select is_empty($$ select f from nur_server where not has_function_privilege('service_role', f, 'execute') $$, 'die Edge Function schon');
select is_empty($$ select r, f from unnest(array['anon', 'authenticated', 'service_role']) r,
    unnest(array['private.close_account(uuid,text,date,boolean)', 'private.erase_feature_data(uuid)', 'private.account_leftovers(uuid)',
      'private.is_fresh_session(uuid,uuid)', 'private.lock_login(uuid)', 'private.clear_sign_in_log(uuid)', 'private.story_is_removed(bigint)']) f where has_function_privilege(r, f, 'execute') $$,
  'den Weg von Hand und die Bausteine erreicht keine API-Rolle');
select is_empty($$ select r, p from unnest(array['anon', 'authenticated', 'service_role', 'fact_public_reader']) r, unnest(array['select', 'insert', 'update', 'delete']) p
  where has_table_privilege(r, 'private.account_closures', p) $$, 'die Löschliste liest keine API-Rolle');
select is_empty($$ select f from unnest(array['erase_account_comments', 'erase_photo_person', 'rally_erase_person', 'erase_account_place_questions']) f
  where to_regprocedure('private.' || f || '(uuid)') is not null and not has_function_privilege('postgres', 'private.' || f || '(uuid)', 'execute') $$,
  'was ein anderer Teil der App zum Leeren mitbringt, lässt sich auch ausführen');
select is_empty($$ select tbl from schicksal where to_regclass(tbl) is not null and has_table_privilege('service_role', to_regclass(tbl), 'select, insert, update, delete') $$,
  'der Serverschlüssel kommt an keine Tabelle in app oder private');

-- 4. Abgelehnt heißt unverändert -----------------------------------------------------------
select pg_temp.snapshot('vorher');
set local role anon;
select pg_temp.login(null);
select throws_ok('select public.close_my_account(gen_random_uuid())', '42501', null, 'ein Gast ohne Token schließt nichts');
reset role;
set local role authenticated;
select throws_ok('select public.close_my_account(gen_random_uuid())', '42501', 'account required', 'ohne Konto im Token auch nicht');
select pg_temp.login('a', true);
select throws_ok('select public.close_my_account(gen_random_uuid())', '42501', 'account required', 'ein anonymes Konto auch nicht');
select pg_temp.login('c');
select throws_ok('select public.close_my_account(gen_random_uuid())', '42501', 'account required', 'ein Konto, das es nicht gibt, auch nicht');
select pg_temp.login('d');
select throws_ok('select public.close_my_account(null)', '22023', 'operation_id required', 'ohne Kennung nicht');
select pg_temp.login('a');
select throws_ok('select public.close_my_account(gen_random_uuid())', '55000', 'active role must be revoked before account deletion', 'wer noch eine Rolle hat, gibt sie erst ab');
reset role;
select is(private.close_account(pg_temp.id('a')), 'active role', 'von Hand genauso');
select is(private.close_account(pg_temp.id('c')), 'no account', 'und ein falsches Konto wird benannt');
set local role service_role;
select throws_ok($$ select public.erase_closed_account(current_setting('t.a')::uuid) $$, '55000', 'account not closed', 'ein offenes Konto leert auch der Server nicht');
select throws_ok($$ select public.finish_account_erasure(current_setting('t.a')::uuid) $$, '55000', 'account data not erased', 'und schließt es nicht ab');
select throws_ok($$ select public.list_account_files(current_setting('t.a')::uuid) $$, '55000', 'account not closed', 'und nennt seine Dateien nicht');
select throws_ok($$ select public.erase_closed_account(null) $$, '55000', 'account not closed', 'ohne Konto geschieht nichts');
select is(public.list_open_erasures(), '[]'::jsonb, 'offen ist nichts');
reset role;
select throws_ok($$ delete from auth.users where id = current_setting('t.a')::uuid $$, '55000', 'close and erase the account first', 'den Login allein löscht auch das Dashboard nicht');
select pg_temp.snapshot('nachher');
select is_empty($$ select * from pg_temp.diff('vorher', 'nachher') $$, 'bis hierhin hat sich keine Zeile geändert');
-- Ein altes oder gestohlenes Token löscht kein Konto.
create function pg_temp.try_close(p_user text) returns text language plpgsql as $$
begin
  perform pg_temp.login(p_user);
  set local role authenticated;
  perform public.close_my_account(gen_random_uuid());
  return 'lief';
exception when others then return sqlstate || ' ' || sqlerrm;
end $$;
create function pg_temp.session(p_user text, p_change text) returns void language plpgsql as $$
begin execute format('update auth.sessions set %s where user_id = $1', p_change) using pg_temp.id(p_user); end $$;
select pg_temp.session('d', $$ created_at = now() - interval '11 minutes', updated_at = now(), refreshed_at = now() $$);
select is(pg_temp.try_close('d'), '42501 recent sign-in required', 'eine verlängerte, aber alte Sitzung genügt nicht');
select pg_temp.session('d', $$ created_at = now(), not_after = now() - interval '1 second' $$);
select is(pg_temp.try_close('d'), '42501 recent sign-in required', 'eine abgelaufene auch nicht');
select pg_temp.session('d', $$ not_after = null, id = md5('neu')::uuid $$);
select is(pg_temp.try_close('d'), '42501 recent sign-in required', 'und kein Token einer beendeten Sitzung, auch wenn eine neue läuft');
select pg_temp.session('d', $$ id = md5('d')::uuid $$);
select is(private.is_fresh_session(pg_temp.id('d'), md5('a')::uuid), false, 'die Sitzung einer anderen Person zählt nicht');
select is(private.is_fresh_session(pg_temp.id('d'), null), false, 'ein Token ohne Sitzung auch nicht');
select is_empty($$ select 1 from private.account_closures $$, 'geschlossen wurde dabei nichts');

-- 5. Schließen -----------------------------------------------------------------------------
update private.user_roles set revoked_at = clock_timestamp() where user_id = pg_temp.id('a');
select pg_temp.login(null);
select isnt(public.get_player_card(pg_temp.id('handle_a')), null, 'vorher hat A eine Spielerkarte');
select is((select author_name from public.facts where id = current_setting('t.p79anna_fact')::bigint), 'p79anna', 'und steht als Verfasserin an der Geschichte');
select pg_temp.snapshot('offen');
select pg_temp.login('a');
set local role authenticated;
select set_config('t.result', public.close_my_account('a0000000-0000-4000-8000-000000000001')::text, true);
select is(current_setting('t.result')::jsonb -> 'data', jsonb_build_object('account_id', pg_temp.id('a'), 'state', 'closed', 'run', true), 'geschlossen, die Function macht weiter');
select is(public.close_my_account('a0000000-0000-4000-8000-000000000001') -> 'data', jsonb_build_object('account_id', pg_temp.id('a'), 'state', 'closed', 'run', false),
  'sofort noch einmal: gleiche Antwort, aber kein zweiter Lauf daneben');
select pg_temp.login(null);
select is(public.get_player_card(pg_temp.id('handle_a')), null, 'die Spielerkarte ist sofort weg');
select unalike(public.get_leaderboard(100)::text, '%p79anna%', 'der Name in der Rangliste auch');
select unalike(public.get_ranking(null, 'all', 100)::text, '%p79anna%', 'auch in der je Stadt und Woche');
select is((select author_name from public.facts where id = current_setting('t.p79anna_fact')::bigint), null, 'und der an der Geschichte');
select is(public.check_username('p79anna'), false, 'der Name ist sofort wieder frei');
select pg_temp.login('b');
select is_empty($$ select 1 from jsonb_array_elements(public.list_open_submissions(null, null, 50) -> 'items') i where i ->> 'id' = current_setting('t.p79anna_waiting') $$,
  'die Redaktion sieht die wartende Geschichte nicht mehr');
select throws_ok($$ select public.approve_new_fact_submission(current_setting('t.p79anna_waiting')::uuid, 3, 2::smallint, 'Gut', gen_random_uuid()) $$, null, null,
  'und kann sie nicht mehr veröffentlichen');
reset role;
select pg_temp.snapshot('zu');
select results_eq($$ select tbl, count(*)::integer from pg_temp.diff('offen', 'zu') group by 1 order by 1 $$,
  $$ values ('app.fact_submissions', 2), ('app.profiles', 2), ('auth.sessions', 1), ('auth.users', 2), ('private.account_closures', 1) $$,
  'geändert haben sich nur Profil, wartende Einreichung und Login, dazu der Löscheintrag');
select is_empty($$ select 1 from auth.sessions where user_id = current_setting('t.a')::uuid $$, 'alle Sitzungen sind beendet');
select ok((select banned_until > now() + interval '90 years' from auth.users where id = pg_temp.id('a')), 'und anmelden kann sich niemand mehr');
select throws_ok($$ update app.profiles set username = 'wieder_da' where id = current_setting('t.a')::uuid $$, '55000', 'account closed', 'ein geschlossenes Konto bekommt keinen Namen mehr');

-- 6. Ein alter Token kann nichts mehr --------------------------------------------------------
-- Ruft jede schreibende Funktion der App mit leeren Argumenten auf. Neue sind von selbst dabei.
create function pg_temp.old_token() returns table (f text, code text) language plpgsql as $$
declare r record;
begin
  for r in select p.oid::regprocedure::text as sig, p.proname, (select string_agg('null::' || format_type(t, null), ',' order by n) from unnest(p.proargtypes) with ordinality a(t, n)) as args
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.provolatile = 'v' and p.proname <> 'close_my_account' and has_function_privilege('authenticated', p.oid, 'execute') loop
    f := r.sig; code := 'lief';
    begin execute format('select public.%I(%s)', r.proname, r.args); exception when others then code := sqlstate; end;
    return next;
  end loop;
end $$;
grant execute on all functions in schema pg_temp to authenticated;
select pg_temp.login('a');
set local role authenticated;
select is_empty($$ select * from pg_temp.old_token() where code <> '42501' and f !~ '^(public\.)?get_daily_(today|story|history|editor_version)\(' $$, 'jede schreibende Funktion lehnt den alten Token ab');
select ok((select count(*) from pg_temp.old_token()) >= 34, 'geprüft sind wirklich alle, nicht keine');
select throws_ok($$ select public.submit_daily_action((select id from app.daily_story_versions where state = 'published' limit 1), 'read', null, null, null, gen_random_uuid()) $$, '42501', null, 'das Daily, das auch Gäste kennen, nimmt nichts an');
select throws_ok($$ select public.set_username('wieder_da', 1, gen_random_uuid()) $$, '42501', null, 'einen neuen Namen gibt es nicht');
update public.profiles set username = 'wieder_da';
select is_empty('select * from public.profiles', 'das eigene Profil ist nicht mehr lesbar');
select is_empty('select * from public.wallet_balance', 'die Münzen auch nicht');
select lives_ok($$ select public.get_daily_today('de') $$, 'lesen wie ein Gast geht');
reset role;
select pg_temp.snapshot('nachher');
select is_empty($$ select * from pg_temp.diff('zu', 'nachher') $$, 'und nichts davon hat eine Zeile geändert');

-- 7. Dateien ----------------------------------------------------------------------------------
-- In der CI fehlt der Dateispeicher, dann bleibt die Liste leer.
create function pg_temp.files(p_names text[]) returns void language plpgsql as $$
begin
  if to_regclass('storage.objects') is not null then
    insert into storage.buckets (id, name) values ('p79', 'p79') on conflict do nothing;
    insert into storage.objects (bucket_id, name, owner_id) select 'p79', n, pg_temp.id('a')::text from unnest(p_names) n;
    insert into storage.objects (bucket_id, name, owner_id) values ('p79', 'fremd.jpg', pg_temp.id('b')::text) on conflict do nothing;
  end if;
end $$;
select pg_temp.files(array['eins.jpg', 'zwei.jpg']);
set local role service_role;
select is(public.list_account_files(current_setting('t.a')::uuid), case when to_regclass('storage.objects') is null then '{}' else '{"p79":["eins.jpg","zwei.jpg"]}' end::jsonb,
  'die Function erfährt genau die Dateien dieses Kontos');
reset role;

-- 8. Leeren -----------------------------------------------------------------------------------
select throws_ok($$ delete from auth.users where id = current_setting('t.a')::uuid $$, '55000', 'close and erase the account first', 'geschlossen allein reicht für den Login nicht');
select throws_ok($$ select private.finish_account_erasure(current_setting('t.a')::uuid) $$, '55000', 'account data not erased', 'und nicht für den Abschluss');
-- Ein Rest, den niemand löscht: dann ist nichts gelöscht, und der Fall bleibt offen.
create table app.p79_vergessen (user_id uuid not null references app.profiles on delete restrict);
insert into app.p79_vergessen values (pg_temp.id('a'));
select pg_temp.snapshot('vorher');
set local role service_role;
select throws_ok($$ select public.erase_closed_account(current_setting('t.a')::uuid) $$, '55000', 'account data left: app.p79_vergessen.user_id', 'eine vergessene Tabelle hält das Löschen laut auf');
reset role;
select pg_temp.snapshot('nachher');
select is_empty($$ select * from pg_temp.diff('vorher', 'nachher') $$, 'ganz oder gar nicht: danach ist alles noch da');
drop table app.p79_vergessen;
delete from snap where tbl = 'app.p79_vergessen';

set local role service_role;
select lives_ok($$ select public.erase_closed_account(current_setting('t.a')::uuid) $$, 'der Server leert das geschlossene Konto');
reset role;
set constraints all immediate;
set constraints all deferred;
select pg_temp.snapshot('leer');
select is_empty($$ select * from private.account_leftovers(current_setting('t.a')::uuid) $$, 'kein Verweis außerhalb der Liste');
select is_empty($$ select tbl from schicksal s where fate in ('weg', 'gelöst') and tbl not in (select regexp_replace(k, '\.[a-z_]+$', '') from unnest(private.account_columns_kept()) k) and exists (select 1 from snap where phase = 'leer' and snap.tbl = s.tbl and pg_temp.names_a(line)) $$,
  'in keiner Tabelle mit „weg“ oder „gelöst“ steht das Konto noch');
select is_empty($$ select tbl from schicksal s where fate in ('weg', 'gelöst') and tbl <> 'private.story_author_credits' and to_regclass(tbl) is not null
    and not exists (select 1 from snap where phase = 'vorher' and snap.tbl = s.tbl and pg_temp.names_a(line)) $$, 'und vorher stand in jeder etwas');
select is_empty($$ select tbl, line from snap where phase = 'leer' and line ~* 'p79anna'
    and tbl not in ('app.fact_texts', 'private.fact_revisions', 'app.media_assets', 'app.daily_stories') and not (tbl like 'auth.%') $$,
  'Name und eigene Texte stehen nur noch in dem, was veröffentlicht ist');
select is_empty($$ select tbl, line from snap where phase = 'leer' and line like '%' || current_setting('t.handle_a') || '%' $$, 'die alte Kennung der Spielerkarte steht nirgends mehr');
-- Was nicht zu A gehört, ist unverändert. A gehört auch die Meldung über A und ihr Eintrag im Protokoll.
select is_empty($$ select tbl, line from snap where phase = 'vorher' and not pg_temp.names_a(line) and tbl <> 'private.story_author_credits'
    and not (tbl = 'private.reward_sources' and line like '%' || current_setting('t.p79anna_sub') || '%')
    and tbl not in (select s.tbl from schicksal s where fate = 'gelöst')
  except all select tbl, line from snap where phase = 'leer' $$, 'jede Zeile ohne A ist unverändert');
select results_eq($$ select tbl, count(*)::integer from (select tbl, line from snap where phase = 'leer' except all select tbl, line from snap where phase = 'vorher') x
    where tbl not in (select s.tbl from schicksal s where fate = 'gelöst') group by 1 order by 1 $$,
  $$ values ('app.fact_submissions', 1), ('app.profiles', 1), ('private.account_closures', 1) $$, 'umgeschrieben werden nur Profil, freigegebene Einreichung und Löscheintrag, alles andere geht oder bleibt wörtlich');
select is((select to_jsonb(p) - 'id' - 'public_handle' - 'version' - 'updated_at' - 'closed_at' from app.profiles p where id = pg_temp.id('a')),
  jsonb_build_object('username', null, 'username_set_at', null, 'username_changed_at', null, 'show_in_rankings', false,
    'created_at', (select closed_at from app.profiles where id = pg_temp.id('a'))), 'das Profil ist eine leere Zeile, auch ohne den Tag der Anmeldung');
select results_eq($$ select state, draft_payload, review_note from app.fact_submissions where author_id = current_setting('t.a')::uuid $$,
  $$ values ('approved', '{}'::jsonb, null::text) $$, 'von den Einreichungen bleibt nur die Hülle der freigegebenen');
select is_empty($$ select 1 from app.content_reports where current_setting('t.a')::uuid in (reporter_id, player_id) $$, 'eigene Meldungen und die über A sind weg');
select is((select details from app.content_reports where id = pg_temp.id('on_story')), 'stimmt nicht', 'die Meldung über die Geschichte bleibt');
select is_empty($$ select 1 from private.audit_log where changes ->> 'player_id' = current_setting('t.a') $$, 'auch die Entscheidung über A steht nicht mehr im Protokoll');
select is((select count(*)::integer from app.user_blocks where blocker_id = pg_temp.id('d')), 1, 'D blockiert weiter B, aber nicht mehr A');
select results_eq($$ select distinct action from private.audit_log where actor_id = current_setting('t.a')::uuid and entity_type <> 'comment' order by 1 $$,
  $$ values ('approve'), ('daily_draft'), ('daily_plan'), ('daily_publish'), ('dismiss_report'), ('publish'), ('reject'), ('save_draft') $$,
  'vom Protokoll bleibt nur die Arbeit in der Redaktion');
select is((select count(*)::integer from private.command_receipts where actor_id = pg_temp.id('a') and command <> 'decide_comment'), 1, 'von den Quittungen nur die Freigabe, an der die Münzen von B hängen');
select is_empty($$ select 1 from private.story_author_credits where fact_id = current_setting('t.p79anna_fact')::bigint $$, 'die Erlaubnis, den Namen zu zeigen, ist weg');
select is((select sum(coin_delta) from private.wallet_entries where user_id = pg_temp.id('b')), (select coin_balance::numeric from app.wallet_balances where user_id = pg_temp.id('b')), 'das Journal von B geht weiter auf');

-- 9. Veröffentlichtes bleibt --------------------------------------------------------------------
select is((select titel || ':' || coalesce(author_name, 'ohne Namen') from public.facts where id = current_setting('t.p79anna_fact')::bigint), 'p79anna freigegeben:ohne Namen', 'die Geschichte bleibt lesbar, ohne Namen');
select is((select is_user_created from public.facts where id = current_setting('t.p79anna_fact')::bigint), true, 'und gilt weiter als Geschichte aus der Community');
select pg_temp.login('d');
set local role authenticated;
select lives_ok($$ select public.block_user('fact', current_setting('t.p79anna_fact'), gen_random_uuid()) $$, 'D kann Geschichten dieser gelöschten Person weiter ausblenden');
reset role;
delete from app.user_blocks where via_fact_id = current_setting('t.p79anna_fact')::bigint;

-- 10. Wiederholen, abbrechen, abschließen ----------------------------------------------------------
select pg_temp.snapshot('vorher');
set local role service_role;
select lives_ok($$ select public.erase_closed_account(current_setting('t.a')::uuid) $$, 'ein zweites Leeren schadet nicht');
select throws_ok($$ select public.finish_account_erasure(current_setting('t.a')::uuid) $$, '55000', 'login still exists', 'fertig ist es erst ohne Login');
reset role;
select pg_temp.snapshot('nachher');
select is_empty($$ select tbl from pg_temp.diff('vorher', 'nachher') where tbl not in ('app.profiles', 'private.account_closures') $$, 'das zweite Leeren ändert nichts mehr');
set local role service_role;
select is(public.list_open_erasures(), '[]'::jsonb, 'ein Lauf, der gerade erst war, wird nicht doppelt geholt');
reset role;
update private.account_closures set last_run_at = clock_timestamp() - interval '6 minutes';
set local role service_role;
select is(public.list_open_erasures(), jsonb_build_array(current_setting('t.a')), 'nach fünf Minuten holt ihn der nächste Lauf');
select is(public.list_open_erasures(), '[]'::jsonb, 'und nur einer von zweien, die zugleich laufen');
reset role;
select lives_ok($$ delete from auth.users where id = current_setting('t.a')::uuid $$, 'jetzt lässt sich der Login löschen');
select is_empty($$ select tbl from (select 'auth.identities' tbl from auth.identities where user_id = current_setting('t.a')::uuid union all select 'auth.sessions' from auth.sessions where user_id = current_setting('t.a')::uuid) x $$, 'mit ihm Anmeldewege und Sitzungen');
select case when to_regclass('storage.objects') is null then pass('ohne Dateispeicher keine Dateien') else
  throws_ok($$ select private.finish_account_erasure(current_setting('t.a')::uuid) $$, '55000', 'files left', 'mit Dateien ist es noch nicht fertig') end;
create function pg_temp.drop_files() returns void language plpgsql as $$
begin
  if to_regclass('storage.objects') is not null then
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects where owner_id = pg_temp.id('a')::text;
  end if;
end $$;
select pg_temp.drop_files();
set local role service_role;
select lives_ok($$ select public.note_erasure_problem(current_setting('t.a')::uuid, 'login') $$, 'woran es hing, steht im Löscheintrag');
select throws_ok($$ select public.note_erasure_problem(current_setting('t.a')::uuid, 'anna@p79.test') $$, '23514', null, 'aber nie ein freier Text');
select lives_ok($$ select public.finish_account_erasure(current_setting('t.a')::uuid) $$, 'ohne schon');
select lives_ok($$ select public.finish_account_erasure(current_setting('t.a')::uuid) $$, 'auch zweimal');
select is(public.list_open_erasures(), '[]'::jsonb, 'der Fall ist zu');
reset role;
select is((select problem from private.account_closures where user_id = pg_temp.id('a')), null, 'ohne offenes Problem');
select pg_temp.snapshot('fertig');
select is_empty($$ select tbl, line from snap where phase = 'fertig' and tbl like 'auth.%' and (pg_temp.names_a(line) or line like '%p79anna%') $$,
  'im Anmeldedienst stehen weder Nummer noch Adresse, auch nicht im Protokoll und nicht in einem Anlauf zum neuen Passwort');
select is((select count(*)::integer from auth.audit_log_entries where payload::text like '%p79bert%'), 2, 'das Protokoll der anderen bleibt');
update private.account_closures set last_run_at = null;
select is(private.list_open_erasures(), '[]'::jsonb, 'und bleibt es');
select pg_temp.login('a');
set local role authenticated;
select is(public.close_my_account(gen_random_uuid()) -> 'data', jsonb_build_object('account_id', pg_temp.id('a'), 'state', 'deleted', 'run', false), 'mit dem alten Token noch einmal: gelöscht');
reset role;

-- 11. Von Hand, neu anmelden, Wiederherstellung -------------------------------------------------------
-- D war nie in der Redaktion: ein unbenutztes Bild geht, eines an einem Fakt bleibt.
insert into app.media_assets (owner_id, external_url) values (pg_temp.id('d'), 'https://example.test/p79dora.jpg'), (pg_temp.id('d'), 'https://example.test/p79dora-am-fakt.jpg');
insert into app.fact_media (fact_id, media_id, role, position)
select (select max(fact_id) from app.fact_media join app.media_assets on id = media_id where owner_id = pg_temp.id('b')), id, 'illustration', 2 from app.media_assets where external_url like '%p79dora-am-fakt%';
select is(private.close_account(pg_temp.id('d'), 'request', '2026-12-20'), 'closed', 'ein Auftrag per E-Mail wird mit seinem Datum geschlossen');
select is(private.close_account(pg_temp.id('d'), 'request', '2026-12-20'), 'already closed', 'zweimal ist einmal');
select lives_ok($$ select private.erase_closed_account(current_setting('t.d')::uuid) $$, 'leeren geht von Hand');
select results_eq($$ select external_url from app.media_assets where owner_id = current_setting('t.d')::uuid $$, $$ values ('https://example.test/p79dora-am-fakt.jpg') $$, 'von den Bildern bleibt nur das verwendete');
select is((select count(*)::integer from app.media_assets where owner_id = pg_temp.id('a')), 2, 'die einer früheren Redakteurin bleiben beide');
delete from auth.users where id = pg_temp.id('d');
select lives_ok($$ select private.finish_account_erasure(current_setting('t.d')::uuid) $$, 'abschließen auch');
select is((select via || ' ' || requested_on || ' ' || (login_deleted_at is not null) from private.account_closures where user_id = pg_temp.id('d')), 'request 2026-12-20 true', 'und steht so in der Liste');
select pg_temp.sign_up('c', 'p79anna'), pg_temp.login('c');
set local role authenticated;
select lives_ok($$ select public.set_username('p79anna', 1, gen_random_uuid()) $$, 'ein neues Konto mit derselben Adresse nimmt den Namen');
select is((select coin_balance from public.wallet_balance), 0::bigint, 'und fängt bei null an');
reset role;
select throws_ok($$ select private.close_account(current_setting('t.c')::uuid, 'laune') $$, '23514', null, 'einen anderen Weg kennt die Liste nicht');

-- E nimmt ihre Geschichte mit. B hat sie gesammelt und behält, was daran hängt.
select pg_temp.sign_up('e', 'p79emma');
select set_config('t.p79emma_sub', pg_temp.submission('e', 'p79emma Geschichte', true)::text, true);
select pg_temp.login('b');
select set_config('t.p79emma_fact', public.approve_new_fact_submission(pg_temp.id('p79emma_sub'), 2, 2::smallint, 'Schön', gen_random_uuid()) #>> '{data,fact_id}', true);
insert into app.media_assets (id, owner_id, external_url) values (md5('p79emma')::uuid, pg_temp.id('e'), 'https://example.test/p79emma.jpg');
select public.collect_fact(current_setting('t.p79emma_fact')::bigint, 51.53, 9.93, 5, clock_timestamp(), gen_random_uuid());
create temp table coins as select coin_balance from app.wallet_balances where user_id = pg_temp.id('b');
select throws_ok($$ delete from app.fact_texts where fact_id = current_setting('t.p79emma_fact')::bigint $$, '55000', null, 'solange das Konto offen ist, löscht ihren Text niemand');
select pg_temp.login('e');
set local role authenticated;
select is(public.close_my_account(gen_random_uuid(), true) #>> '{data,state}', 'closed', 'E schließt ihr Konto und will auch die Geschichte entfernen');
select is(public.close_my_account(gen_random_uuid()) #>> '{data,state}', 'closed', 'ein zweiter Aufruf ohne den Wunsch nimmt ihn nicht zurück');
reset role;
select lives_ok($$ select private.erase_closed_account(current_setting('t.e')::uuid) $$, 'das Leeren kennt den Wunsch, auch wenn es erst später läuft');
select lives_ok($$ select private.erase_closed_account(current_setting('t.e')::uuid) $$, 'auch ein zweites Mal');
select is_empty($$ select 1 from public.facts where id = current_setting('t.p79emma_fact')::bigint $$, 'die Geschichte ist aus der App verschwunden');
select pg_temp.snapshot('ohne');
select is_empty($$ select tbl, line from snap where phase = 'ohne' and line ~ 'p79emma' and tbl not like 'auth.%' $$, 'und ihr Text steht nirgends mehr, auch nicht in früheren Fassungen');
select results_eq($$ select status, location is null from app.facts where id = current_setting('t.p79emma_fact')::bigint $$, $$ values ('archived', true) $$, 'es bleibt eine leere Nummer ohne Ort');
select pg_temp.login('b');
set local role authenticated;
select is((select count(*)::integer from public.collected_facts where fact_id = current_setting('t.p79emma_fact')::bigint), 1, 'B behält den Fund');
select is(public.get_my_archived_facts() @? '$[*] ? (@.titel like_regex "p79emma")', false, 'ohne den Text im Reisebuch');
reset role;
select results_eq($$ select coin_balance from app.wallet_balances where user_id = current_setting('t.b')::uuid $$, 'select * from coins', 'und die Münzen dafür');
select throws_ok($$ delete from app.fact_texts where fact_id = current_setting('t.p79anna_fact')::bigint $$, '55000', null, 'die Geschichte von A, die bleiben sollte, lässt sich weiter nicht löschen');
select throws_ok($$ update private.fact_revisions set snapshot = '{}' where fact_id = current_setting('t.p79anna_fact')::bigint $$, '55000', 'append-only record', 'ihre Fassung auch nicht leeren');
select throws_ok($$ update private.fact_revisions set snapshot = '{"titel":"neu"}' where fact_id = current_setting('t.p79emma_fact')::bigint $$, '55000', 'append-only record', 'und die von E nicht umschreiben');

-- 12. Für alle anderen bleibt Angehängtes unveränderlich --------------------------------------------------
select is((select count(*)::integer from pg_trigger where not tgisinternal and tgfoid in ('private.append_only'::regproc, 'private.guard_revision'::regproc, 'private.guard_reward_source'::regproc)), 17, 'siebzehn Tabellen nehmen nur neue Zeilen an');
create function pg_temp.still_mutable() returns setof text language plpgsql as $$
declare r record; v_count integer;
begin
  for r in select tgrelid::regclass::text tbl, (select attname from pg_attribute where attrelid = tgrelid and attnum = 2) col
             from pg_trigger where not tgisinternal and tgfoid in ('private.append_only'::regproc, 'private.guard_revision'::regproc, 'private.guard_reward_source'::regproc) loop
    begin execute format('delete from %s', r.tbl); return next r.tbl || ' delete'; exception when sqlstate '55000' or foreign_key_violation then null; end;
    begin execute format('update %s set %I = %I', r.tbl, r.col, r.col); return next r.tbl || ' update'; exception when sqlstate '55000' then null; end;
  end loop;
end $$;
select is_empty('select * from pg_temp.still_mutable()', 'auch postgres ändert und löscht dort nichts, solange ein offenes Konto dabei ist');
select throws_ok($$ update private.audit_log set reason = null where actor_id = current_setting('t.a')::uuid $$, '55000', 'append-only record', 'umschreiben lässt sich auch bei einem geschlossenen Konto nichts');
select throws_ok($$ delete from private.fact_revisions where fact_id = current_setting('t.p79anna_fact')::bigint $$, '55000', 'append-only record', 'Fassungen veröffentlichter Geschichten löscht niemand');
select throws_ok($$ delete from app.facts where id = current_setting('t.p79anna_fact')::bigint $$, '55000', null, 'die Geschichten selbst auch nicht');
set local role fact_runtime;
select throws_ok($$ delete from private.wallet_entries $$, '42501', null, 'die Laufzeitrolle darf im Journal weiterhin nicht löschen');
reset role;
select is_empty($$ select p.oid::regprocedure from pg_proc p where p.prosrc ~* 'insert\s+into\s+app\.profiles' and p.proname <> 'create_profile' $$,
  'Profile entstehen weiter nur aus einer Anmeldung, auch ohne den Fremdschlüssel');

-- 13. Der stündliche Nachlauf ------------------------------------------------------------------------------
select results_eq($$ select schedule, command, username, active from cron.job where jobname = 'delete-accounts' $$,
  $$ values ('17 * * * *', 'select private.request_deletion_sweep()', 'postgres', true) $$, 'der Nachlauf steht im Zeitplan');
create function pg_temp.keep(p_name text, p_value text) returns void language sql as $$
  delete from vault.secrets where name = p_name;
  select vault.create_secret(p_value, p_name) where p_value is not null;
$$;
select pg_temp.keep('project_url', null), pg_temp.keep('publishable_key', null);
create temp view outbox as select method::text, url, headers, convert_from(body, 'UTF8')::jsonb as body, timeout_milliseconds from net.http_request_queue where url like '%p79.test%';
select is(private.request_deletion_sweep(), 'not set up', 'ohne Adresse und Schlüssel tut er nichts');
select pg_temp.keep('project_url', 'https://p79.test/');
select is(private.request_deletion_sweep(), 'not set up', 'mit nur einem von beiden auch nicht');
select is_empty('select * from outbox', 'und schickt nichts');
select pg_temp.keep('publishable_key', 'sb_publishable_p79');
select is(private.request_deletion_sweep(), 'sent', 'mit beidem ruft er die Function');
select results_eq('select * from outbox', $$ values ('POST', 'https://p79.test/functions/v1/delete-account',
  '{"apikey": "sb_publishable_p79", "content-type": "application/json"}'::jsonb, '{"action": "sweep"}'::jsonb, 60000) $$,
  'mit dem öffentlichen Schlüssel und sonst keinem: die Warteschlange kann jede Datenbankrolle lesen');
select is_empty($$ select r from unnest(array['anon', 'authenticated', 'service_role', 'fact_runtime']) r where has_function_privilege(r, 'private.request_deletion_sweep()', 'execute') $$,
  'auslösen kann ihn nur, wer in der Datenbank arbeitet');

-- 14. Wiederherstellung ------------------------------------------------------------------------------------
-- Danach ist auch eine frühere Redakteurin wieder da, mit ihrer Rolle.
select is(private.close_account(pg_temp.id('b')), 'active role', 'sonst muss eine Rolle erst weg');
select is(private.close_account(pg_temp.id('b'), 'restore'), 'closed', 'nach einer Wiederherstellung schließt es trotzdem');
select is_empty($$ select 1 from private.user_roles where user_id = current_setting('t.b')::uuid and revoked_at is null $$, 'und nimmt die Rolle mit');

select * from finish();
rollback;
