-- Melden und Blockieren (P84): Pflicht in beiden Stores für nutzererstellte
-- Inhalte. Melden an Geschichte und Spielerkarte mit Grund aus fester Liste,
-- eine offene Meldung je Konto und Ziel, höchstens zehn am Tag. Blockieren
-- einer Spielerin (Rangliste und Karte) oder der Verfasserin einer Geschichte
-- (ihre Geschichten), beides getrennt, damit kein Block verrät, wer eine
-- Geschichte geschrieben hat. Die Moderation liest offene Meldungen und
-- schließt sie mit Protokoll. Ein Filter hält verbotene Benutzernamen fern.
-- Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(82);

select set_config('t.a', 'a8400000-0000-4000-8000-00000000000a', true),
       set_config('t.b', 'a8400000-0000-4000-8000-00000000000b', true),
       set_config('t.c', 'a8400000-0000-4000-8000-00000000000c', true),
       set_config('t.m', 'a8400000-0000-4000-8000-00000000000d', true),
       set_config('t.e', 'a8400000-0000-4000-8000-00000000000e', true),
       set_config('t.g', 'a8400000-0000-4000-8000-00000000000f', true),
       set_config('t.n', 'a8400000-0000-4000-8000-000000000010', true);
insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), anonym, '{}', '{}'
  from (values (current_setting('t.a'), 'p84-a@test.local', false),
               (current_setting('t.b'), 'p84-b@test.local', false),
               (current_setting('t.c'), 'p84-c@test.local', false),
               (current_setting('t.m'), 'p84-m@test.local', false),
               (current_setting('t.e'), 'p84-e@test.local', false),
               (current_setting('t.n'), 'p84-n@test.local', false),
               (current_setting('t.g'), null, true)) u(id, mail, anonym);
insert into private.user_roles (user_id, role, granted_by)
values (current_setting('t.m')::uuid, 'moderator', current_setting('t.m')::uuid),
       (current_setting('t.e')::uuid, 'editor', current_setting('t.m')::uuid);

create function pg_temp.login(p_user text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', case when p_user is null then '' else jsonb_build_object('sub', p_user,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text end, true)
$$;
create function pg_temp.try(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'ok'; exception when others then return sqlstate; end $$;
create function pg_temp.report(p_type text, p_target text, p_reason text default 'offensive',
  p_details text default null, p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.report_content(p_type, p_target, p_reason, p_details, p_operation)
$$;
create function pg_temp.block(p_type text, p_target text, p_operation uuid default gen_random_uuid()) returns jsonb language sql as $$
  select public.block_user(p_type, p_target, p_operation)
$$;
create function pg_temp.board_names() returns text[] language sql as $$
  select coalesce(array_agg(e->>'username' order by e->>'username'), '{}')
    from jsonb_array_elements(public.get_ranking(null, 'all', 100)) e where e->>'username' like 'p84_%'
$$;
create function pg_temp.old_board_names() returns text[] language sql as $$
  select coalesce(array_agg(e->>'username' order by e->>'username'), '{}')
    from jsonb_array_elements(public.get_leaderboard(100)) e where e->>'username' like 'p84_%'
$$;
create function pg_temp.board_rank(p_name text) returns bigint language sql as $$
  select (e->>'rank')::bigint from jsonb_array_elements(public.get_ranking(null, 'all', 100)) e where e->>'username' = p_name
$$;
create function pg_temp.sees_fact(p_fact text) returns boolean language sql as $$
  select exists(select 1 from public.facts where id = p_fact::bigint)
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- Namen über den Vertrag. Nora bekommt keinen.
select pg_temp.login(current_setting('t.a')), public.set_username('p84_anna', 1, gen_random_uuid());
select pg_temp.login(current_setting('t.b')), public.set_username('p84_bert', 1, gen_random_uuid());
select pg_temp.login(current_setting('t.c')), public.set_username('p84_cara', 1, gen_random_uuid());
select pg_temp.login(null);
insert into app.progress_totals (user_id, xp, score)
values (current_setting('t.a')::uuid, 10, 10), (current_setting('t.b')::uuid, 10, 30), (current_setting('t.c')::uuid, 10, 20);
select set_config('t.bert', (select public_handle::text from app.profiles where id = current_setting('t.b')::uuid), true),
       set_config('t.anna', (select public_handle::text from app.profiles where id = current_setting('t.a')::uuid), true),
       set_config('t.nora', (select public_handle::text from app.profiles where id = current_setting('t.n')::uuid), true),
       set_config('t.cara', (select public_handle::text from app.profiles where id = current_setting('t.c')::uuid), true);

-- Eine veröffentlichte Geschichte von Bert in einer Stadt des Seeds, daneben
-- ein redaktioneller Fakt derselben Stadt.
select set_config('t.editorial', min(f.id)::text, true) from app.facts f where f.status = 'published' and f.origin = 'editorial';
alter table app.facts disable trigger fact_guard;
alter table app.fact_texts disable trigger fact_text_guard;
insert into app.facts (city_id, category_id, location, quality_score, origin, author_id, default_language, status, published_revision, published_at)
select f.city_id, f.category_id, f.location, 2, 'community', current_setting('t.b')::uuid, 'de', 'published', 1, now()
  from app.facts f where f.id = current_setting('t.editorial')::bigint
returning set_config('t.story', id::text, true);
insert into app.fact_texts (fact_id, language_code, title, body, translation_status)
values (current_setting('t.story')::bigint, 'de', 'Berts Geschichte', 'Text', 'approved'),
       (current_setting('t.story')::bigint, 'en', 'Bert''s story', 'Text', 'approved');
insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot)
values (current_setting('t.story')::bigint, 1, current_setting('t.m')::uuid, '{}');
set constraints all immediate;
set constraints all deferred;
alter table app.facts enable trigger fact_guard;
alter table app.fact_texts enable trigger fact_text_guard;

-- 1. Tabellen und Rechte ------------------------------------------------------------------------
select has_table('app', 'content_reports', 'Meldungen haben eine Tabelle');
select has_table('app', 'user_blocks', 'Blocks haben eine Tabelle');
select has_table('private', 'username_blocked_terms', 'die verbotenen Namensteile stehen in einer Tabelle');
select is_empty($$ select c.relname from pg_class c where c.oid in ('app.content_reports'::regclass, 'app.user_blocks'::regclass,
  'private.username_blocked_terms'::regclass) and not c.relrowsecurity $$, 'alle drei unter RLS');
select is_empty($$ select t || ':' || r || ':' || p from unnest(array['app.content_reports', 'app.user_blocks', 'private.username_blocked_terms']) t,
  unnest(array['anon', 'authenticated', 'service_role']) r, unnest(array['select', 'insert', 'update', 'delete']) p
  where has_table_privilege(r, t, p) $$, 'keine Rolle der API liest oder schreibt sie direkt');
select is_empty($$ select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname in ('report_content', 'block_user', 'unblock_user', 'get_my_blocks', 'list_open_reports', 'resolve_report')
    and has_function_privilege('anon', p.oid, 'execute') $$, 'anon ruft keine der neuen Funktionen auf');
select is((select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname in ('report_content', 'block_user', 'unblock_user', 'get_my_blocks', 'list_open_reports', 'resolve_report')
    and has_function_privilege('authenticated', p.oid, 'execute') and not p.prosecdef), 6, 'Konten rufen alle sechs, jede als INVOKER');

-- 2. Melden: nur mit Konto, Grund aus der Liste -------------------------------------------------
set local role authenticated;
select pg_temp.login(null);
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'fact', current_setting('t.story'))), '42501', 'ohne Anmeldung kein Melden');
select pg_temp.login(current_setting('t.g'), true);
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'fact', current_setting('t.story'))), '42501', 'ein Gast ohne Konto meldet nicht');
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.try(format('select pg_temp.report(%L, %L, %L)', 'fact', current_setting('t.story'), 'boring')), '22023', 'unbekannter Grund');
select is(pg_temp.try(format('select pg_temp.report(%L, %L, null)', 'fact', current_setting('t.story'))), '22023', 'ohne Grund');
select is(pg_temp.try(format('select pg_temp.report(%L, %L, %L, %L)', 'fact', current_setting('t.story'), 'other', repeat('x', 501))), '22023',
  'mehr als 500 Zeichen Begründung');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'tour', current_setting('t.story'))), '22023', 'unbekannte Zielart');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'fact', '999999999')), '22023', 'unbekannter Fakt');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'fact', 'abc')), '22023', 'keine Zahl');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'player', current_setting('t.anna'))), '22023', 'sich selbst meldet niemand');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'player', current_setting('t.nora'))), '22023', 'ein Konto ohne Namen hat keine Karte');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'player', gen_random_uuid())), '22023', 'unbekannte Kennung');

-- 3. Eine offene Meldung je Ziel, Wiederholung derselben Anfrage ----------------------------------
select set_config('t.op1', gen_random_uuid()::text, true);
select set_config('t.r1', pg_temp.report('fact', current_setting('t.story'), 'offensive', '  beleidigt  ', current_setting('t.op1')::uuid)::text, true);
select is(current_setting('t.r1')::jsonb #>> '{data,duplicate}', 'false', 'die erste Meldung ist neu');
select is(current_setting('t.r1')::jsonb #>> '{data,status}', 'open', 'und offen');
select is(pg_temp.report('fact', current_setting('t.story'), 'offensive', '  beleidigt  ', current_setting('t.op1')::uuid),
  current_setting('t.r1')::jsonb, 'dieselbe Anfrage noch einmal liefert dieselbe Antwort');
select is(pg_temp.report('fact', current_setting('t.story'), 'spam') #>> '{data,report_id}', current_setting('t.r1')::jsonb #>> '{data,report_id}',
  'eine zweite Meldung zum selben Ziel landet auf der offenen');
select is(pg_temp.report('fact', current_setting('t.story'), 'spam') #>> '{data,duplicate}', 'true', 'und sagt das');
select set_config('t.r2', pg_temp.report('player', current_setting('t.bert'), 'impersonation')::text, true);
select is(current_setting('t.r2')::jsonb #>> '{data,duplicate}', 'false', 'Bert als Spieler zu melden ist ein eigenes Ziel');
reset role;
select is((select count(*)::int from app.content_reports where reporter_id = current_setting('t.a')::uuid), 2, 'zwei Zeilen, keine Kopie');
select is((select details from app.content_reports where id = (current_setting('t.r1')::jsonb #>> '{data,report_id}')::uuid), 'beleidigt',
  'die Begründung steht ohne Ränder da');
select is((select player_id::text from app.content_reports where id = (current_setting('t.r2')::jsonb #>> '{data,report_id}')::uuid),
  current_setting('t.b'), 'gemeldet ist das Konto hinter der Kennung');

-- 4. Höchstens zehn neue Meldungen in 24 Stunden ------------------------------------------------
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select is((select count(*)::int from (select pg_temp.report('fact', f.id::text, 'other')
  from (select id from public.facts where id <> current_setting('t.story')::bigint order by id limit 8) f) x), 8, 'acht weitere gehen durch');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'player', current_setting('t.bert'))), 'ok',
  'die offene noch einmal zu melden zählt nicht');
select is(pg_temp.try(format('select pg_temp.report(%L, %L)', 'player', current_setting('t.cara'))),
  '54000', 'die elfte am Tag wird abgelehnt');
select pg_temp.login(current_setting('t.c'));
select is(pg_temp.report('fact', current_setting('t.story'), 'sexual') #>> '{data,duplicate}', 'false', 'Cara meldet dieselbe Geschichte für sich');

-- 5. Moderation -----------------------------------------------------------------------------------
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.try('select public.list_open_reports(50)'), '42501', 'eine Spielerin liest keine Meldungen');
select pg_temp.login(current_setting('t.e'));
select is(pg_temp.try('select public.list_open_reports(50)'), '42501', 'die Redaktion auch nicht');
select pg_temp.login(current_setting('t.m'));
select is(pg_temp.try('select public.list_open_reports(0)'), '22023', 'Grenze 1 bis 200');
select is((select count(*)::int from jsonb_array_elements(public.list_open_reports(200)) r
  where r->>'fact_id' = current_setting('t.story')), 2, 'die Moderation sieht beide offenen Meldungen zur Geschichte');
select is((select r->>'open_on_target' from jsonb_array_elements(public.list_open_reports(200)) r
  where r->>'report_id' = current_setting('t.r1')::jsonb #>> '{data,report_id}'), '2', 'mit der Zahl offener Meldungen am selben Ziel');
select is((select r->>'player_username' from jsonb_array_elements(public.list_open_reports(200)) r
  where r->>'report_id' = current_setting('t.r2')::jsonb #>> '{data,report_id}'), 'p84_bert', 'eine Spielermeldung nennt den Namen');
select ok(not exists(select 1 from jsonb_array_elements(public.list_open_reports(200)) r where r ? 'reporter_id'),
  'wer gemeldet hat, steht nicht in der Liste');
select is(pg_temp.try(format('select public.resolve_report(%L, %L, %L, gen_random_uuid())',
  current_setting('t.r1')::jsonb #>> '{data,report_id}', 'resolved', '')), '22023', 'Schließen braucht eine Notiz');
select is(pg_temp.try(format('select public.resolve_report(%L, %L, %L, gen_random_uuid())',
  current_setting('t.r1')::jsonb #>> '{data,report_id}', 'deleted', 'x')), '22023', 'nur erledigt oder verworfen');
select is(public.resolve_report((current_setting('t.r1')::jsonb #>> '{data,report_id}')::uuid, 'dismissed', 'kein Verstoß', gen_random_uuid())
  #>> '{data,status}', 'dismissed', 'die Moderation verwirft eine Meldung');
select is(pg_temp.try(format('select public.resolve_report(%L, %L, %L, gen_random_uuid())',
  current_setting('t.r1')::jsonb #>> '{data,report_id}', 'resolved', 'x')), '40001', 'eine geschlossene schließt niemand zweimal');
select pg_temp.login(current_setting('t.e'));
select is(pg_temp.try(format('select public.resolve_report(%L, %L, %L, gen_random_uuid())',
  current_setting('t.r2')::jsonb #>> '{data,report_id}', 'resolved', 'x')), '42501', 'die Redaktion schließt keine');
reset role;
select is((select (action, entity_type, reason)::text from private.audit_log
  where entity_id = current_setting('t.r1')::jsonb #>> '{data,report_id}'), '(dismiss_report,content_report,"kein Verstoß")', 'mit Protokollzeile');
set local role authenticated;
select pg_temp.login(current_setting('t.c'));
select is(pg_temp.report('fact', current_setting('t.story'), 'sexual') #>> '{data,duplicate}', 'true', 'Caras Meldung bleibt offen');

-- 6. Spieler blockieren: Rangliste und Karte --------------------------------------------------------
select pg_temp.login(current_setting('t.a'));
select is(pg_temp.board_names(), array['p84_anna', 'p84_bert', 'p84_cara'], 'vorher sieht Anna alle drei');
select set_config('t.cara_rank', pg_temp.board_rank('p84_cara')::text, true);
select is(pg_temp.try(format('select pg_temp.block(%L, %L)', 'player', current_setting('t.anna'))), '22023', 'sich selbst blockiert niemand');
select is(pg_temp.try(format('select pg_temp.block(%L, %L)', 'player', gen_random_uuid())), '22023', 'unbekannte Kennung');
select is(pg_temp.try(format('select pg_temp.block(%L, %L)', 'fact', current_setting('t.editorial'))), '22023',
  'ein redaktioneller Fakt hat niemanden zum Blockieren');
select set_config('t.k1', pg_temp.block('player', current_setting('t.bert'))::text, true);
select is(current_setting('t.k1')::jsonb #>> '{data,scope}', 'player', 'Anna blockiert Bert als Spieler');
select is(pg_temp.block('player', current_setting('t.bert')) #>> '{data,block_id}', current_setting('t.k1')::jsonb #>> '{data,block_id}',
  'noch einmal blockieren ändert nichts');
select is(pg_temp.board_names(), array['p84_anna', 'p84_cara'], 'Bert fehlt in Annas Rangliste');
select is(pg_temp.board_rank('p84_cara'), current_setting('t.cara_rank')::bigint,
  'die Plätze bleiben die echten: Cara steht weiter hinter Bert');
select is(pg_temp.old_board_names(), array['p84_anna', 'p84_cara'], 'auch in der alten Liste');
select is(public.get_player_card(current_setting('t.bert')::uuid), null, 'Berts Karte ist für Anna leer');
select ok(pg_temp.sees_fact(current_setting('t.story')), 'seine Geschichte sieht Anna weiter: der Spieler-Block verrät nichts über Verfasser');
select pg_temp.login(current_setting('t.c'));
select is(pg_temp.board_names(), array['p84_anna', 'p84_bert', 'p84_cara'], 'Cara sieht alle drei');
select isnt(public.get_player_card(current_setting('t.bert')::uuid), null, 'und Berts Karte');
reset role;
set local role anon;
select pg_temp.login(null);
select is(pg_temp.board_names(), array['p84_anna', 'p84_bert', 'p84_cara'], 'Gäste auch');
reset role;

-- 7. Verfasser einer Geschichte blockieren ---------------------------------------------------------
set local role authenticated;
select pg_temp.login(current_setting('t.b'));
select is(pg_temp.try(format('select pg_temp.block(%L, %L)', 'fact', current_setting('t.story'))), '22023', 'die eigene Geschichte blockiert niemand');
select pg_temp.login(current_setting('t.c'));
select set_config('t.k2', pg_temp.block('fact', current_setting('t.story'))::text, true);
select is(current_setting('t.k2')::jsonb #>> '{data,scope}', 'stories', 'Cara blockiert die Verfasserin der Geschichte');
select ok(not pg_temp.sees_fact(current_setting('t.story')), 'die Geschichte fehlt danach in Caras Karte');
select ok(pg_temp.sees_fact(current_setting('t.editorial')), 'redaktionelle Fakten bleiben');
select is(pg_temp.board_names(), array['p84_anna', 'p84_bert', 'p84_cara'], 'Bert bleibt in Caras Rangliste: kein Rückschluss auf den Namen');
select is((select jsonb_agg(b - 'block_id' - 'created_at') from jsonb_array_elements(public.get_my_blocks()) b),
  jsonb_build_array(jsonb_build_object('scope', 'stories', 'username', null, 'fact_id', current_setting('t.story')::bigint,
    'fact_titles', jsonb_build_object('de', 'Berts Geschichte', 'en', 'Bert''s story'))),
  'Caras Liste nennt die Geschichte und keinen Namen');
select pg_temp.login(current_setting('t.a'));
select ok(pg_temp.sees_fact(current_setting('t.story')), 'Anna sieht die Geschichte weiter');
select is((select b->>'username' from jsonb_array_elements(public.get_my_blocks()) b), 'p84_bert', 'Annas Liste nennt den Namen');
reset role;
set local role anon;
select pg_temp.login(null);
select ok(pg_temp.sees_fact(current_setting('t.story')), 'Gäste sehen die Geschichte');
reset role;

-- 8. Entblocken ---------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.login(current_setting('t.a'));
select is(public.unblock_user((current_setting('t.k2')::jsonb #>> '{data,block_id}')::uuid, gen_random_uuid()) #>> '{data,removed}', 'false',
  'Anna hebt Caras Block nicht auf');
select pg_temp.login(current_setting('t.c'));
select ok(not pg_temp.sees_fact(current_setting('t.story')), 'Caras Block steht noch');
select is(public.unblock_user((current_setting('t.k2')::jsonb #>> '{data,block_id}')::uuid, gen_random_uuid()) #>> '{data,removed}', 'true',
  'Cara hebt ihn auf');
select ok(pg_temp.sees_fact(current_setting('t.story')), 'die Geschichte ist zurück');
select is(public.get_my_blocks(), '[]'::jsonb, 'Caras Liste ist leer');
select pg_temp.login(current_setting('t.a'));
select is(public.unblock_user((current_setting('t.k1')::jsonb #>> '{data,block_id}')::uuid, gen_random_uuid()) #>> '{data,removed}', 'true',
  'Anna hebt ihren auf');
select is(pg_temp.board_names(), array['p84_anna', 'p84_bert', 'p84_cara'], 'Bert ist zurück in Annas Liste');
reset role;

-- 9. Namensfilter ------------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.login(current_setting('t.n'));
select is(pg_temp.try($$ select public.set_username('fact_admin', 1, gen_random_uuid()) $$), '23514', 'kein Name, der nach Team aussieht');
select is(pg_temp.try($$ select public.set_username('h1tler_88', 1, gen_random_uuid()) $$), '23514', 'Ziffern statt Buchstaben helfen nicht');
select is(pg_temp.try($$ update public.profiles set username = 'super_fick' where id = auth.uid() $$), '23514',
  'auch nicht über das direkte Schreiben der App');
select is(pg_temp.try($$ select public.check_username('Fotze123') $$), '23514', 'die Prüfung vor dem Absenden sagt es schon');
select is(public.check_username('badminton_fan'), false, 'ein ganzes Wort trifft nicht mitten im Namen');
select is(public.check_username('grapefruit'), false, 'kurze Wörter nur als ganzes Wort');
select is(public.set_username('p84_nora', 1, gen_random_uuid()) #>> '{data,username}', 'p84_nora', 'ein normaler Name geht durch');
reset role;

select * from finish();
rollback;
