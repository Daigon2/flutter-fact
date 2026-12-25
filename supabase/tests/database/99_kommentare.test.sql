-- Kommentare und Herzen (P129f, Vorschlag D48). Die Nummern F0 bis F23 stehen in
-- docs/rebuild/nv1-kommentare-faelle.md, Abschnitt F. Hier nicht dabei: zwei
-- Geräte im selben Moment (F7, F9, F16), dafür braucht es zwei Verbindungen
-- (test/server_contract, Gate 5e). Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(162);

-- Helfer ------------------------------------------------------------------------------------------
create function pg_temp.id(p_tag text) returns uuid language sql immutable as $$ select md5('p129f ' || p_tag)::uuid $$;
create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_tag is null then '' else jsonb_build_object('sub', pg_temp.id(p_tag),
    'role', 'authenticated', 'is_anonymous', p_tag = 'gast')::text end, true)
$$;
-- Als Eigentümer, mitten im Test: Zeit verschieben, nachsehen, was kein Konto sieht.
create function pg_temp.run(p_sql text) returns void language plpgsql security definer as $$ begin execute p_sql; end $$;
create function pg_temp.val(p_sql text) returns text language plpgsql security definer as $$ declare v text; begin execute p_sql into v; return v; end $$;
create function pg_temp.person(p_tag text, p_named boolean default true) returns void language plpgsql security definer as $$
begin
  insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
  values ('00000000-0000-0000-0000-000000000000', pg_temp.id(p_tag), 'authenticated', 'authenticated',
    case when p_tag <> 'gast' then 'p129f-' || p_tag || '@test.local' end, now(), now(), p_tag = 'gast', '{}', '{}');
  if p_named then
    perform pg_temp.login(p_tag);
    perform public.set_username('p129_' || p_tag, 1, gen_random_uuid());
  end if;
end $$;
create function pg_temp.fact(p_tag text) returns bigint language sql as $$ select current_setting('t.' || p_tag)::bigint $$;
create function pg_temp.collected(p_tag text, p_fact text, p_on_site boolean default true) returns void language sql security definer as $$
  insert into app.collected_facts (user_id, fact_id, first_recorded_at, confirmed_at, origin)
  values (pg_temp.id(p_tag), pg_temp.fact(p_fact), clock_timestamp(), case when p_on_site then clock_timestamp() + interval '1 second' end,
    case when p_on_site then 'online_discovery' else 'offline_note' end)
$$;
-- Ein Kommentar im gewünschten Zustand, an der Tür vorbei.
create function pg_temp.put(p_tag text, p_fact text, p_state text, p_age interval default '100 days', p_approved boolean default false,
  p_reason text default null, p_body text default 'Ein Satz', p_slot boolean default false) returns uuid language sql security definer as $$
  insert into app.fact_comments (fact_id, author_id, language_code, body, state, coin_slot, created_at, visible_at, approved_at, refused_at, decision_reason)
  values (pg_temp.fact(p_fact), pg_temp.id(p_tag), 'de', case when p_state <> 'deleted' then p_body end, p_state, p_slot, now() - p_age,
    case when p_state in ('visible', 'removed') then now() - p_age end, case when p_approved then now() - p_age end,
    case when p_state in ('rejected', 'removed') then now() - p_age end, case when p_state in ('rejected', 'removed') then coalesce(p_reason, 'spam') end)
  returning id
$$;
create function pg_temp.trust(p_tag text) returns void language sql as $$ select pg_temp.put(p_tag, 'side', 'visible', '100 days', true) from generate_series(1, 3) $$;
-- Der Aufruf als dieses Konto: Ergebnis oder „Code Meldung“.
create function pg_temp.post(p_tag text, p_fact text, p_text text, p_operation uuid default gen_random_uuid(), p_language text default 'de')
returns jsonb language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  return public.post_comment(pg_temp.fact(p_fact), p_text, p_language, p_operation) -> 'data';
exception when others then return to_jsonb(sqlstate || ' ' || sqlerrm);
end $$;
create function pg_temp.said(p jsonb) returns text language sql as $$ select case when jsonb_typeof(p) = 'object' then p ->> 'state' else p #>> '{}' end $$;
create function pg_temp.say(p_tag text, p_fact text, p_text text) returns text language sql as $$ select pg_temp.said(pg_temp.post(p_tag, p_fact, p_text)) $$;
create function pg_temp.decide(p_tag text, p_comment uuid, p_decision text, p_reason text default null, p_note text default null) returns text language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  return public.decide_comment(p_comment, p_decision, p_reason, p_note, gen_random_uuid()) #>> '{data,state}';
exception when others then return sqlstate;
end $$;
create function pg_temp.erase(p_tag text, p_comment uuid) returns text language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  return public.delete_comment(p_comment, gen_random_uuid()) #>> '{data,state}';
exception when others then return sqlstate;
end $$;
create function pg_temp.heart(p_tag text, p_fact text, p_on boolean) returns text language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  return public.set_fact_like(pg_temp.fact(p_fact), p_on, gen_random_uuid()) #>> '{data,like_count}';
exception when others then return sqlstate || ' ' || sqlerrm;
end $$;
create function pg_temp.page(p_tag text, p_fact text, p_cursor text default null, p_limit integer default 20) returns jsonb language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  return public.get_fact_comments(pg_temp.fact(p_fact), p_cursor, p_limit);
exception when others then return to_jsonb(sqlstate);
end $$;
create function pg_temp.names(p_page jsonb) returns text language sql as $$
  select coalesce(string_agg(substr(e ->> 'username', 6), ',' order by e ->> 'username'), '') || ':' || (p_page ->> 'comment_count') from jsonb_array_elements(p_page -> 'items') e
$$;
create function pg_temp.call(p_tag text, p_sql text) returns jsonb language plpgsql as $$
declare v jsonb;
begin
  perform pg_temp.login(p_tag);
  execute 'select to_jsonb(' || p_sql || ')' into v;
  return v;
exception when others then return to_jsonb(sqlstate);
end $$;
create function pg_temp.coins(p_tag text) returns bigint language sql security definer as $$
  select coalesce((select coin_balance from app.wallet_balances where user_id = pg_temp.id(p_tag)), 0)
$$;

-- Konten: vera schreibt Geschichten, mod und mod2 moderieren, nora hat keinen Namen.
select pg_temp.person(t) from unnest(array['anna', 'bert', 'cara', 'vera', 'mod', 'mod2']) t;
select pg_temp.person(t, false) from unnest(array['nora', 'gast']) t;
insert into private.user_roles (user_id, role, granted_by) values (pg_temp.id('mod'), 'moderator', pg_temp.id('mod')), (pg_temp.id('mod2'), 'admin', pg_temp.id('mod'));

-- Fakten: f1 bis f9 redaktionell, side trägt die alten Freigaben, story, old, gone gehören vera.
select set_config('t.' || case n when 10 then 'side' else 'f' || n end, id::text, true)
  from (select id, row_number() over (order by id) n from app.facts where status = 'published' and origin = 'editorial') f where n <= 10;
alter table app.facts disable trigger fact_guard;
alter table app.fact_texts disable trigger fact_text_guard;
create function pg_temp.story(p_tag text) returns void language plpgsql as $$
declare v_id bigint;
begin
  insert into app.facts (city_id, category_id, location, quality_score, origin, author_id, default_language, status, published_revision, published_at)
  select city_id, category_id, location, 2, 'community', pg_temp.id('vera'), 'de', 'published', 1, now() from app.facts where id = pg_temp.fact('f1') returning id into v_id;
  insert into app.fact_texts (fact_id, language_code, title, body, translation_status)
  values (v_id, 'de', 'Geschichte ' || p_tag, 'Text', 'approved'), (v_id, 'en', 'Story ' || p_tag, 'Text', 'approved');
  insert into private.fact_revisions (fact_id, revision_no, published_by, snapshot) values (v_id, 1, pg_temp.id('mod'), '{}');
  perform set_config('t.' || p_tag, v_id::text, true);
end $$;
select pg_temp.story(t) from unnest(array['story', 'old', 'many']) t;
set constraints all immediate;
set constraints all deferred;
alter table app.facts enable trigger fact_guard;
alter table app.fact_texts enable trigger fact_text_guard;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- F23. Rechte ----------------------------------------------------------------------------------------
select is_empty($$ select t || ':' || r || ':' || p from unnest(array['app.fact_comments', 'app.fact_likes', 'app.comment_news_seen',
    'private.comment_settings', 'private.comment_review_terms']) t, unnest(array['anon', 'authenticated', 'service_role']) r,
    unnest(array['select', 'insert', 'update', 'delete', 'truncate']) p where has_table_privilege(r, t, p) $$, 'F23: keine Rolle der API liest oder schreibt eine Tabelle direkt');
select is_empty($$ select c.oid::regclass from pg_class c where c.oid in ('app.fact_comments'::regclass, 'app.fact_likes'::regclass,
    'app.comment_news_seen'::regclass, 'private.comment_settings'::regclass, 'private.comment_review_terms'::regclass) and not c.relrowsecurity $$, 'F23: alle fünf unter RLS');
create temporary view new_functions as select p.oid, n.nspname, p.proname, p.prosecdef, p.proconfig, p.proowner::regrole::text as owner
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname in ('public', 'private') and p.proname in (
    'clean_comment', 'comment_is_blank', 'comment_has_link', 'comment_hits', 'comment_reason_serious', 'comment_key', 'read_comment_cursor', 'comments_readable',
    'comment_standing', 'comment_refusal', 'comment_coins', 'pay_comment_reward', 'forget_old_comment_decisions', 'erase_account_comments', 'comment_row',
    'get_fact_comments', 'get_my_comments', 'get_comment_news', 'mark_comment_news_seen', 'post_comment', 'delete_comment', 'set_fact_like',
    'list_comments_for_review', 'decide_comment', 'is_comment_claim', 'approved_comment_of', 'configure_comment_reward_rule');
select is((select string_agg(proname, ',' order by proname) from new_functions where nspname = 'public' and has_function_privilege('anon', oid, 'execute')),
  'get_fact_comments', 'F23: ein Gast ruft nur das Lesen auf');
select is((select count(*)::int from new_functions where nspname = 'public' and has_function_privilege('authenticated', oid, 'execute') and not prosecdef), 9,
  'F23: ein Konto ruft alle neun auf, jede als INVOKER');
select is((select string_agg(proname, ',' order by proname) from new_functions where nspname = 'private' and has_function_privilege('authenticated', oid, 'execute')),
  'decide_comment,delete_comment,get_comment_news,get_fact_comments,get_my_comments,list_comments_for_review,mark_comment_news_seen,post_comment,set_fact_like',
  'F23: dahinter genau dieselben neun, kein Baustein');
select is_empty($$ select proname from new_functions where has_function_privilege('service_role', oid, 'execute') $$, 'F23: service_role ruft keine auf');
select is_empty($$ select proname from new_functions where proconfig is null or not 'search_path=""' = any(proconfig) $$, 'F23: jede mit festem search_path');
select is_empty($$ select proname from new_functions where prosecdef and owner <> 'fact_runtime' $$, 'F23: was mit fremden Rechten läuft, gehört fact_runtime');

-- Ab Werk ist alles aus ----------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.collected('anna', 'f1');
select is(pg_temp.page('anna', 'f1') - 'server_time' - 'can_comment', '{"comments_enabled":false,"likes_enabled":false,"comment_count":0,"like_count":0,"liked":false,
  "coins_possible":false,"mine":[],"items":[],"next_cursor":null}'::jsonb, 'ausgeschaltet: leer und kein Fehler');
select is(pg_temp.say('anna', 'f1', 'Hallo'), '55000 comments disabled', 'ausgeschaltet: niemand schreibt');
select is(pg_temp.heart('anna', 'f1', true), '22023 published fact required', 'ausgeschaltet: kein Herz');
select pg_temp.run('update private.comment_settings set comments_enabled = true, likes_enabled = true');

-- Wer schreiben darf, in der Reihenfolge der App ---------------------------------------------------------------
select is(pg_temp.say('gast', 'f1', 'Hallo'), '42501 registered account required', 'ein Gast schreibt nicht');
select is(pg_temp.page('gast', 'f1') #>> '{can_comment,reason}', 'registered account required', 'und liest denselben Grund');
select pg_temp.collected('nora', 'f1');
select is(pg_temp.say('nora', 'f1', 'Hallo'), '55000 username required', 'ohne Namen auch nicht');
select is(pg_temp.page('nora', 'f1') #>> '{can_comment,reason}', 'username required', 'mit demselben Grund');
select is(pg_temp.say('bert', 'f1', 'Hallo'), '55000 fact not collected', 'nicht gesammelt');
select is(pg_temp.page('bert', 'f1') #>> '{can_comment,reason}', 'fact not collected', 'mit demselben Grund');
select pg_temp.run('update private.comment_settings set write_rule = ''account''');
select is(pg_temp.page('bert', 'f1') #>> '{can_comment,ok}', 'true', 'J154: mit write_rule account darf jedes Konto');
select pg_temp.run('update private.comment_settings set write_rule = ''collected''');
select is(pg_temp.say('vera', 'story', 'Schön, dass ihr da wart'), 'pending', 'die Verfasserin schreibt unter ihre Geschichte, ohne sie gesammelt zu haben');
select pg_temp.run('delete from app.fact_comments');
select is(pg_temp.said(pg_temp.post('anna', 'f1', 'Hallo', gen_random_uuid(), 'fr')), '22023 comment language must be an app language', 'eine Sprache, die die App nicht hat');
select pg_temp.run($$ select set_config('t.f0', '999999999', true) $$);
select is(pg_temp.say('anna', 'f0', 'Hallo'), '22023 published fact required', 'ein Fakt, den es nicht gibt');
select is(pg_temp.page('anna', 'f0'), '"22023"'::jsonb, 'und beim Lesen');

-- F1. Neues Konto --------------------------------------------------------------------------------------------
select pg_temp.run($$ select set_config('t.c1', '', true) $$);
select set_config('t.c1', pg_temp.post('anna', 'f1', '  Die Glocke läutet.  ') ->> 'comment_id', true);
select is(pg_temp.page('anna', 'f1') #> '{mine,0}' ->> 'state', 'pending', 'F1: das neue Konto wartet und sieht seinen Text');
select is(pg_temp.page('anna', 'f1') #> '{mine,0}' ->> 'text', 'Die Glocke läutet.', 'F1: aufgeräumt gespeichert');
select is(pg_temp.page('bert', 'f1') -> 'mine' || (pg_temp.page('bert', 'f1') -> 'items') || (pg_temp.page('bert', 'f1') -> 'comment_count'), '[0]'::jsonb, 'F1: ein anderes Konto sieht weder Text noch Zahl');
set local role anon;
select is(pg_temp.page(null, 'f1') -> 'mine' || (pg_temp.page(null, 'f1') -> 'items') || (pg_temp.page(null, 'f1') -> 'comment_count'), '[0]'::jsonb, 'F1: ein Gast auch nicht');
set local role authenticated;

-- F2 und F0. Vertrauen und review_mode --------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person(t), pg_temp.collected(t, 'f2') from unnest(array['zwei', 'drei', 'dreiweg', 'auto']) t $$);
select pg_temp.put('zwei', 'side', 'visible', '9 days', true) from generate_series(1, 2);
select pg_temp.trust('drei'), pg_temp.trust('dreiweg');
select pg_temp.run($$ update app.fact_comments set state = 'deleted', body = null where id = (select id from app.fact_comments where author_id = pg_temp.id('dreiweg') limit 1) $$);
select pg_temp.put('auto', 'side', 'visible', '9 days', false) from generate_series(1, 3);
select is(array[pg_temp.say('zwei', 'f2', 'Eins'), pg_temp.say('drei', 'f2', 'Eins'), pg_temp.say('dreiweg', 'f2', 'Eins'), pg_temp.say('auto', 'f2', 'Eins')],
  array['pending', 'visible', 'visible', 'pending'], 'F2: zwei Freigaben, drei, drei mit einer gelöschten, drei automatische');
select pg_temp.run($$ update private.comment_settings set review_mode = 'all' $$);
select is(array[pg_temp.say('drei', 'f2', 'Zwei'), pg_temp.say('drei', 'f2', 'Du Idiot')], array['pending', 'pending'], 'F0: all prüft auch ein vertrautes Konto');
select pg_temp.run($$ update private.comment_settings set review_mode = 'none'; delete from app.fact_comments where fact_id = pg_temp.fact('f2') $$);
select is(array[pg_temp.say('drei', 'f2', 'Zwei'), pg_temp.say('drei', 'f2', 'Du Idiot'), pg_temp.say('auto', 'f2', 'Zwei')], array['visible', 'pending', 'visible'],
  'F0: none zeigt alles außer Treffern');
select pg_temp.run($$ update private.comment_settings set review_mode = 'trusted'; delete from app.fact_comments where fact_id = pg_temp.fact('f2') $$);
select is(array[pg_temp.say('drei', 'f2', 'Zwei'), pg_temp.say('drei', 'f2', 'Du Idiot')], array['visible', 'pending'], 'F0: trusted zeigt es ohne Treffer gleich');

-- F3. Die Wortliste ------------------------------------------------------------------------------------------------
reset role;
set local role fact_runtime;
select is((select array_agg(s) from unnest(array['1488 war die Frauenkirche fertig', 'In der Nazizeit stand hier ein Lager', 'Hier begann der Hitlerputsch', 'St. Ignazius ist nebenan',
    'Ein schöner Ansporn', 'Eine genaue Analyse', 'Was für eine dicke Mauer', 'Der Henker wohnte hier', 'Am 01.05.1945 war Schluss', 'Von 1933 bis 1945', 'Zwischen 12:30 und 14:00 Uhr',
    'Hausnummer 0815', 'Der Marsch der Studenten', 'Am Arschloch-Brunnen'::text, 'Die Rasse der Hunde', 'Sussex und Essex', 'Mein Vater hieß Dick', 'Der Negus von Äthiopien',
    'Mohrenstraße hieß sie früher', 'Der Klassiker', 'Ich passe auf', 'Sprich mit dem Pastor', 'Bitte kommen', 'Die Hurerei im Mittelalter', '0 Euro Eintritt', 'Tel Aviv war das Vorbild']) s
  where cardinality(private.comment_hits(s)) > 0), array['Am Arschloch-Brunnen'], 'F3: 25 harmlose Sätze gehen durch, das Wort aus der Liste auch mit Bindestrich nicht');
select is_empty($$ select s from unnest(array['Du Idiot', 'So ein IDIOTEN-Text', 'verpisst euch', 'Du Arschloch!', 'fick dich', 'Was für Schlampen', 'ihr Hurensöhne',
    'you asshole', 'fucking tourists', 'stupid bitches', 'Schreib an max@laden.de', 'Ruf an: 089 1234567', '+49 (0)171/123 45-67', 'wa 0171-2345678']) s
  where cardinality(private.comment_hits(s)) = 0 $$, 'F3: Beschimpfungen, Mail und Telefon gehen in die Prüfung');

-- F17. Aufräumen und Links. Die ganze Liste der App läuft in Gate 5e durch post_comment.
select is(private.clean_comment(E'  a\r\nb\rc\u2028d\te  '), E'a\nb\nc\nd e', 'F17: Zeilenenden und Tab');
select is(private.clean_comment(E'a\n \n\t\n\u00a0\nb'), E'a\n\nb', 'F17: höchstens eine Leerzeile');
select is(private.clean_comment(E'\u202eabc\u202c \u2066x\u2069\u200b'), 'abc x', 'F17: keine umgedrehte Schrift, nichts ohne Breite');
select is(private.clean_comment(U&'a\0308'), 'ä', 'F17: NFC, sonst wäre dasselbe Wort zweimal verschieden');
select is_empty($$ select s from unnest(array['', ' ', E'\u200d', E'\ufe0f', E'\u200d\u200d \u00ad', E'\u3164']) s where not private.comment_is_blank(private.clean_comment(s)) $$, 'F17: Unsichtbares ist leer');
select is_empty($$ select s from unnest(array['http://x.de', 'HTTP://X', 'www.x.de', 'WWW.beispiel.at', 'Kauf im laden.shop', '(laden.shop)', 'mein-laden.io']) s where not private.comment_has_link(s) $$, 'F17: Links');
select is_empty($$ select s from unnest(array['Die Kirche St.Peter', 'Es ist fertig.Da steht er', 'Hausnr.5', 'z.B. am Tor', 'Der 3.Stock, 12.30 Uhr', 'max@laden.de', 'das deutsche.desaster']) s
  where private.comment_has_link(s) $$, 'F17: keine Links');
reset role;
set local role authenticated;
select pg_temp.run($$ select pg_temp.person('lang'), pg_temp.collected('lang', 'f1') $$);
select is(array[pg_temp.say('lang', 'f1', 'Schau auf www.x.de'), pg_temp.say('lang', 'f1', E' \u200b '), pg_temp.say('lang', 'f1', null), pg_temp.say('lang', 'f1', repeat('x', 501)), pg_temp.say('lang', 'f1', repeat('x', 500))],
  array['22023 links not allowed', '22023 comment text must be 1 to 500 characters', '22023 comment text must be 1 to 500 characters', '22023 comment text must be 1 to 500 characters', 'pending'],
  'F17: über die Tür: Link, leer, nichts, 501 und 500 Zeichen');
select is(pg_temp.say('lang', 'f1', '  ' || repeat('x', 500) || E'\n'), '23505 comment repeats a recent one', 'derselbe Text in 24 Stunden, nach dem Aufräumen verglichen');

-- F4 und F5. Vertrauen verlieren ----------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person(t), pg_temp.collected(t, 'f3') from unnest(array['weg', 'mild', 'zurueck']) t $$);
select pg_temp.trust('weg'), pg_temp.trust('mild'), pg_temp.trust('zurueck');
select set_config('t.w', pg_temp.put('weg', 'side', 'visible', '1 day')::text, true);
select is(pg_temp.decide('mod', current_setting('t.w')::uuid, 'remove', 'offensive'), 'removed', 'F4: einer wird entfernt');
select is(pg_temp.say('weg', 'f3', 'Eins'), 'pending', 'F4: der nächste wartet wieder');
select pg_temp.run($$ update app.fact_comments set refused_at = now() - interval '90 days' + interval '1 minute' where id = current_setting('t.w')::uuid $$);
select is(pg_temp.say('weg', 'f3', 'Zwei'), 'pending', 'F4: kurz vor Ablauf der 90 Tage noch immer');
select pg_temp.run($$ update app.fact_comments set refused_at = now() - interval '90 days' - interval '1 second' where id = current_setting('t.w')::uuid $$);
select is(pg_temp.say('weg', 'f3', 'Drei'), 'visible', 'F4: danach steht er wieder gleich da');
select is(pg_temp.val($$ select count(*) from app.fact_comments where author_id = pg_temp.id('weg') and fact_id = pg_temp.fact('side') and state = 'visible' $$), '3', 'F4: die früheren blieben sichtbar');
select set_config('t.w', pg_temp.put('mild', 'side', 'visible', '1 day')::text, true), set_config('t.w2', pg_temp.put('mild', 'side', 'visible', '1 day')::text, true);
select is(array[pg_temp.decide('mod', current_setting('t.w')::uuid, 'remove', 'outdated'), pg_temp.decide('mod', current_setting('t.w2')::uuid, 'remove', 'spoiler')], array['removed', 'removed'], 'F5: zwei milde Gründe');
select is(pg_temp.say('mild', 'f3', 'Eins'), 'visible', 'F5: kosten kein Vertrauen');
select set_config('t.w', pg_temp.put('zurueck', 'side', 'visible', '1 day')::text, true);
select is(array[pg_temp.decide('mod', current_setting('t.w')::uuid, 'remove', 'spam'), pg_temp.decide('mod', current_setting('t.w')::uuid, 'restore')], array['removed', 'visible'], 'F5: entfernt und zurückgeholt');
select is(pg_temp.say('zurueck', 'f3', 'Eins'), 'visible', 'F5: auch das kostet nichts');

-- F6. Schreibpause ----------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('pause'), pg_temp.collected('pause', 'f3') $$);
select pg_temp.put('pause', 'side', 'rejected', make_interval(days => d)) from unnest(array[29, 5, 1]) d;
select pg_temp.put('pause', 'side', 'rejected', '1 hour', false, 'outdated');
select is(pg_temp.say('pause', 'f3', 'Eins'), '55000 comments paused', 'F6: drei ernste Ablehnungen in 30 Tagen');
select is((pg_temp.page('pause', 'f3') #>> '{can_comment,until}')::timestamptz, now() + interval '1 day', 'F6: 30 Tage ab der drittletzten, die milde zählt nicht');
create function pg_temp.detail(p_tag text, p_fact text) returns text language plpgsql as $$
declare v text;
begin
  perform pg_temp.login(p_tag);
  perform public.post_comment(pg_temp.fact(p_fact), 'Noch ein Satz', 'de', gen_random_uuid());
  return 'ok';
exception when others then get stacked diagnostics v = pg_exception_detail; return v;
end $$;
select is(pg_temp.detail('pause', 'f3')::timestamptz, now() + interval '1 day', 'F6: der Fehler nennt denselben Zeitpunkt');
select matches(pg_temp.detail('pause', 'f3'), '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{6}Z$', 'F6: in der Schreibweise, die die App liest');
select is(array[pg_temp.erase('pause', pg_temp.val($$ select id from app.fact_comments where author_id = pg_temp.id('pause') limit 1 $$)::uuid), pg_temp.heart('pause', 'f3', true)],
  array['deleted', '1'], 'F6: Löschen und Herz gehen weiter');
select is(pg_temp.say('pause', 'f3', 'Eins'), '55000 comments paused', 'F6: Löschen verkürzt die Pause nicht');
select pg_temp.run($$ update app.fact_comments set refused_at = refused_at - interval '1 day 1 minute' where author_id = pg_temp.id('pause') $$);
select is(pg_temp.say('pause', 'f3', 'Eins'), 'pending', 'F6: nach Ablauf geht es');

-- F7. Grenzen (nacheinander; zugleich in Gate 5e) ------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('viel'); select pg_temp.collected('viel', f) from unnest(array['f1', 'f2']) f $$);
select is(array(select pg_temp.say('viel', 'f1', 'Satz ' || n) from generate_series(1, 4) n), array['pending', 'pending', 'pending', '54000 comment limit per fact'], 'F7: drei je Fakt');
select set_config('t.w', pg_temp.val($$ select id from app.fact_comments where author_id = pg_temp.id('viel') limit 1 $$), true);
select is(pg_temp.erase('viel', current_setting('t.w')::uuid), 'deleted', 'F7: einer gelöscht');
select is(pg_temp.say('viel', 'f1', 'Satz 5'), 'pending', 'F7: dann geht wieder einer');
select pg_temp.put('viel', 'side', 'deleted', '23 hours') from generate_series(1, 5);
select is(array[pg_temp.say('viel', 'f2', 'Der zehnte'), pg_temp.say('viel', 'f2', 'Der elfte')], array['pending', '54000 comment limit per day'], 'F7: zehn am Tag, gelöschte zählen mit');
select is((pg_temp.page('viel', 'f2') #>> '{can_comment,until}')::timestamptz, now() + interval '1 hour', 'F7: wieder, sobald der älteste einen Tag alt ist');
select pg_temp.run($$ update app.fact_comments set created_at = created_at - interval '1 hour 1 minute' where author_id = pg_temp.id('viel') and state = 'deleted' and created_at < now() - interval '1 hour' $$);
select is(pg_temp.say('viel', 'f2', 'Der elfte'), 'pending', 'F7: eine Stunde später geht er');

-- F8. Wiederholen, fremde Kommentare --------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('doppelt'), pg_temp.collected('doppelt', 'f1') $$);
select set_config('t.w', pg_temp.post('doppelt', 'f1', 'Geheimwort Blaumeise', pg_temp.id('op'))::text, true);
select is(pg_temp.post('doppelt', 'f1', 'Geheimwort Blaumeise', pg_temp.id('op')), current_setting('t.w')::jsonb, 'F8: dieselbe Kennung, dieselbe Antwort');
select is(pg_temp.val($$ select count(*) from app.fact_comments where author_id = pg_temp.id('doppelt') $$), '1', 'F8: eine Zeile');
select matches(pg_temp.said(pg_temp.post('doppelt', 'f1', 'Ein anderer Text', pg_temp.id('op'))), '^22023 ', 'F8: dieselbe Kennung mit anderem Text');
select is(array[pg_temp.erase('bert', (current_setting('t.w')::jsonb ->> 'comment_id')::uuid), pg_temp.erase('bert', gen_random_uuid())], array['42501', '42501'], 'F8: fremd und unbekannt sind dieselbe Antwort');
select is(array[pg_temp.erase('doppelt', (current_setting('t.w')::jsonb ->> 'comment_id')::uuid), pg_temp.erase('doppelt', (current_setting('t.w')::jsonb ->> 'comment_id')::uuid)], array['deleted', 'deleted'], 'F8: schon gelöscht ist ein Erfolg');
select is(pg_temp.val($$ select count(*) from (select r::text x from private.command_receipts r union all select a::text from private.audit_log a union all select c::text from app.fact_comments c) z where x like '%Blaumeise%' $$),
  '0', 'F8: danach steht der Text nirgends mehr, auch nicht in einer Quittung (E-446)');

-- F9. Coins ---------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person(t) from unnest(array['reich', 'fern', 'warte']) t $$);
select pg_temp.run($$ select pg_temp.collected('reich', 'f' || n) from generate_series(1, 7) n; select pg_temp.collected('fern', 'f1', false); select pg_temp.collected('warte', 'f' || n) from generate_series(1, 7) n $$);
select pg_temp.trust('reich'), pg_temp.trust('fern');
select is(pg_temp.page('reich', 'f1') ->> 'coins_possible', 'true', 'F9: das Feld verspricht Coins');
select is(pg_temp.post('reich', 'f1', 'Eins') - 'comment_id' - 'fact_id', '{"state":"visible","credited_coins":2,"coin_balance":2}'::jsonb, 'F9: geprüfter Besuch, 2 Coins');
select is(pg_temp.coins('reich'), 2::bigint, 'F9: und so viele sind es wirklich');
select is(array[pg_temp.page('fern', 'f1') ->> 'coins_possible', pg_temp.post('fern', 'f1', 'Eins') ->> 'credited_coins'], array['false', '0'], 'F9: nur ein Funkloch-Eintrag, 0 (E-445)');
select is(pg_temp.erase('reich', pg_temp.val($$ select id from app.fact_comments where author_id = pg_temp.id('reich') and fact_id = pg_temp.fact('f1') $$)::uuid), 'deleted', 'F9: gelöscht');
select is(pg_temp.post('reich', 'f1', 'Neu') - 'comment_id' - 'fact_id', '{"state":"visible","credited_coins":0,"coin_balance":2}'::jsonb, 'F9: neu geschrieben zahlt nicht noch einmal');
select is(array(select pg_temp.post('reich', 'f' || n, 'Hier auch ' || n) ->> 'credited_coins' from generate_series(2, 6) n), array['2', '2', '2', '2', '0'], 'F9: der sechste in 24 Stunden zahlt nicht');
select is(array(select pg_temp.say('warte', 'f' || n, 'Hier auch ' || n) from generate_series(1, 6) n), array_fill('pending'::text, array[6]), 'F9: sechs warten');
select pg_temp.run($$ select set_config('t.wait', (select string_agg(id::text, ',' order by created_at desc) from app.fact_comments where author_id = pg_temp.id('warte')), true) $$);
select is(array(select pg_temp.decide('mod', x::uuid, 'approve') from unnest(string_to_array(current_setting('t.wait'), ',')) x), array_fill('visible'::text, array[6]), 'F9: rückwärts freigegeben');
select is(pg_temp.coins('warte'), 10::bigint, 'F9: genau fünf zahlen, egal in welcher Reihenfolge');
select is(array[pg_temp.decide('mod', split_part(current_setting('t.wait'), ',', 3)::uuid, 'remove', 'spam'), pg_temp.decide('mod2', split_part(current_setting('t.wait'), ',', 3)::uuid, 'restore')], array['removed', 'visible'], 'F9: entfernt, von jemand anderem zurückgeholt');
select is(pg_temp.coins('warte'), 10::bigint, 'F9: zahlt nicht noch einmal');
select pg_temp.collected('mod', 'f1');
select is(pg_temp.say('mod', 'f1', 'Meiner'), 'pending', 'F9: die Moderation schreibt selbst');
select is(pg_temp.decide('mod', pg_temp.val($$ select id from app.fact_comments where author_id = pg_temp.id('mod') $$)::uuid, 'approve'), 'visible', 'F9: gibt ihn selbst frei');
select is(pg_temp.coins('mod'), 0::bigint, 'F9: und bekommt nichts');
select pg_temp.run($$ select pg_temp.person('null'), pg_temp.collected('null', 'f1'), pg_temp.collected('null', 'f2') $$);
select is(pg_temp.say('null', 'f1', 'Eins'), 'pending', 'F9: vor der Regel 0 geschrieben');
reset role;
select private.configure_comment_reward_rule(0, 1, 'P129f-Test', gen_random_uuid());
set local role authenticated;
select is(pg_temp.decide('mod', pg_temp.val($$ select id from app.fact_comments where author_id = pg_temp.id('null') $$)::uuid, 'approve'), 'visible', 'F9: bei Regel 0 freigegeben');
select is(array[pg_temp.coins('null')::text, pg_temp.page('null', 'f2') ->> 'coins_possible'], array['0', 'false'], 'F9: Regel 0 zahlt und verspricht nichts');
reset role;
select private.configure_comment_reward_rule(2, 2, 'P129f-Test', gen_random_uuid());
select is_empty($$ select user_id from app.wallet_balances b full join (select user_id, sum(coin_delta) s from private.wallet_entries group by 1) j using (user_id) where coalesce(coin_balance, 0) <> coalesce(s, 0) $$,
  'F9: jedes Guthaben ist die Summe seines Journals');
select throws_ok($$ insert into private.reward_sources (cause_code, source_kind, comment_user_id, comment_fact_id, command_name, command_actor, command_operation)
  values ('comment_visible', 'comment', pg_temp.id('null'), pg_temp.fact('f1'), 'show_comment', pg_temp.id('mod'), gen_random_uuid()) $$, '42501', null, 'F9: von Hand entsteht keine Quelle');
set local role fact_runtime;
select throws_ok($$ insert into private.reward_sources (cause_code, source_kind, comment_user_id, comment_fact_id, command_name, command_actor, command_operation)
  values ('comment_visible', 'comment', pg_temp.id('null'), pg_temp.fact('f1'), 'show_comment', pg_temp.id('mod'), gen_random_uuid()) $$, '23514', null, 'F9: und ohne passende Quittung auch keine');
reset role;
set local role authenticated;

-- F10, F11, F12. Blockieren ----------------------------------------------------------------------------------------------------------------
select pg_temp.put(t, 'f8', 'visible', '1 hour', true) from unnest(array['anna', 'bert', 'cara']) t;
select is(array[pg_temp.names(pg_temp.page('anna', 'f8')), pg_temp.names(pg_temp.page('bert', 'f8'))], array['anna,bert,cara:3', 'anna,bert,cara:3'], 'F10: ohne Block sehen beide alle drei');
select pg_temp.heart('bert', 'f8', true);
select set_config('t.w', pg_temp.val($$ select id from app.fact_comments where fact_id = pg_temp.fact('f8') and author_id = pg_temp.id('bert') $$), true);
select is(pg_temp.call('anna', $$ public.block_user('comment', current_setting('t.w'), gen_random_uuid()) #>> '{data,scope}' $$), '"player"', 'F10: Block über den Kommentar trifft die Person');
select is(array[pg_temp.names(pg_temp.page('anna', 'f8')), pg_temp.names(pg_temp.page('bert', 'f8')), pg_temp.names(pg_temp.page('cara', 'f8'))],
  array['anna,cara:2', 'anna,bert,cara:3', 'anna,bert,cara:3'], 'F10: Anna sieht Bert nicht, Liste und Zahl passen; Bert merkt nichts');
select is(pg_temp.page('anna', 'f8') ->> 'like_count', '1', 'F11: sein Herz zählt weiter');
select pg_temp.call('bert', $$ public.block_user('player', (select pg_temp.val('select public_handle from app.profiles where id = pg_temp.id(''anna'')')), gen_random_uuid()) $$);
select is(array[pg_temp.names(pg_temp.page('anna', 'f8')), pg_temp.names(pg_temp.page('bert', 'f8'))], array['anna,cara:2', 'bert,cara:2'], 'F10: beide blockieren sich');
select is(pg_temp.call('anna', $$ public.block_user('comment', pg_temp.val('select id from app.fact_comments where author_id = pg_temp.id(''anna'') limit 1'), gen_random_uuid()) $$), '"22023"', 'F10: sich selbst blockiert niemand');
select is(pg_temp.call('cara', $$ public.block_user('comment', pg_temp.val('select id from app.fact_comments where author_id = pg_temp.id(''lang'') limit 1'), gen_random_uuid()) $$), '"22023"', 'F10: ein wartender Kommentar verrät nicht, dass es ihn gibt');
select pg_temp.put('vera', 'f8', 'visible', '1 hour', true);
select pg_temp.collected('cara', 'story'), pg_temp.collected('cara', 'old');
select pg_temp.heart('cara', 'story', true);
select pg_temp.call('cara', $$ public.block_user('fact', current_setting('t.story'), gen_random_uuid()) $$);
select is(array[pg_temp.page('cara', 'story') #>> '{}', pg_temp.say('cara', 'story', 'Hallo'), pg_temp.heart('cara', 'story', false)], array['22023', '22023 published fact required', '0'],
  'F12: die blockierte Geschichte gibt es nicht mehr, das Herz lässt sich wegnehmen');
select is(pg_temp.names(pg_temp.page('cara', 'f8')), 'anna,bert,cara,vera:4', 'F12: ihr Kommentar anderswo steht weiter da und verrät nichts');

-- F13. Die Verfasserin unter ihrer Geschichte -------------------------------------------------------------------------------------------------
select pg_temp.put('vera', 'old', 'visible', '1 hour', true);
select is(pg_temp.page('anna', 'old') #>> '{items,0,is_author}', 'false', 'F13: ohne ihren Namen an der Geschichte kein Hinweis');
select pg_temp.call('vera', $$ public.set_story_author_name(pg_temp.fact('old'), true, gen_random_uuid()) $$);
select is(pg_temp.page('anna', 'old') #>> '{items,0,is_author}', 'true', 'F13: mit Namen steht es dabei');

-- F14. Seiten ------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.put('vera', 'many', 'visible', '1 hour', false, null, 'Satz ' || n) from generate_series(1, 45) n;
create function pg_temp.walk(p_queue text, p_limit integer) returns text[] language plpgsql as $$
declare v_cursor text; v_page jsonb; v_all text[] := '{}';
begin
  loop
    if p_queue is null then v_page := public.get_fact_comments(pg_temp.fact('many'), v_cursor, p_limit);
      -- Oben kommt zwischen zwei Seiten einer dazu.
      perform pg_temp.put('vera', 'many', 'visible', '1 minute', false, null, 'neu');
    elsif p_queue = 'mine' then v_page := public.get_my_comments(v_cursor, p_limit);
    else v_page := public.list_comments_for_review(p_queue, v_cursor, p_limit); end if;
    v_all := v_all || array(select e ->> 'id' from jsonb_array_elements(v_page -> 'items') e);
    v_cursor := v_page ->> 'next_cursor';
    exit when v_cursor is null;
  end loop;
  return v_all;
end $$;
select pg_temp.login('anna');
select set_config('t.w', array_to_string(pg_temp.walk(null, 20), ','), true);
select is((select array[count(*), count(distinct x)] from unnest(string_to_array(current_setting('t.w'), ',')) x), array[45, 45]::bigint[], 'F14: jeder der 45 genau einmal, trotz neuer dazwischen und gleicher Zeit');
select is(array[pg_temp.page('anna', 'many', null, 0), pg_temp.page('anna', 'many', null, 51), pg_temp.page('anna', 'many', null, null), pg_temp.page('anna', 'many', 'kaputt'), pg_temp.page('anna', 'many', '1_' || repeat('g', 36))],
  array_fill('"22023"'::jsonb, array[5]), 'F14: Limit 0, 51, keins und kaputte Zeiger');
select is(pg_temp.page('anna', 'many', null, 45) ->> 'next_cursor' is not null, true, 'F14: es gibt mehr als 45');
select is(position(pg_temp.id('vera')::text in pg_temp.page('anna', 'many')::text), 0, 'F14: keine Kontonummer in der Antwort');

-- F15. Archiviert ------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.collected('anna', 'old');
select set_config('t.w', pg_temp.post('anna', 'old', 'Wartet noch') ->> 'comment_id', true);
reset role;
alter table app.facts disable trigger fact_guard;
update app.facts set status = 'archived' where id = pg_temp.fact('old');
set constraints all immediate;
set constraints all deferred;
alter table app.facts enable trigger fact_guard;
set local role authenticated;
select is(array[jsonb_typeof(pg_temp.page('anna', 'old')), jsonb_typeof(pg_temp.page('vera', 'old')), pg_temp.page('bert', 'old') #>> '{}'], array['object', 'object', '22023'], 'F15: Sammlerin und Verfasserin lesen, Fremde nicht');
select is(array[pg_temp.say('anna', 'old', 'Noch einer'), pg_temp.page('anna', 'old') #>> '{can_comment,reason}', pg_temp.heart('anna', 'old', true)], array['55000 fact archived', 'fact archived', '22023 published fact required'], 'F15: neu geht nichts mehr');
select set_config('t.w2', pg_temp.coins('anna')::text, true);
select is(pg_temp.decide('mod', current_setting('t.w')::uuid, 'approve'), 'visible', 'F15: der wartende wird noch entschieden');
select is(pg_temp.coins('anna') - current_setting('t.w2')::bigint, 2::bigint, 'F15: mit Coins');

-- F16. Jede Entscheidung aus jedem Zustand -------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('akte') $$);
create temporary table outcome (from_state text, decision text, result text);
grant all on outcome to authenticated;
insert into outcome select s, d, pg_temp.decide('mod', pg_temp.put('akte', 'side', s, '50 days'), d, case when d in ('reject', 'remove') then 'spam' end)
  from unnest(array['pending', 'visible', 'rejected', 'removed', 'deleted']) s, unnest(array['approve', 'reject', 'remove', 'restore', 'check']) d;
select results_eq($$ select from_state || ' ' || decision || ' ' || result from outcome where result <> '40001' order by 1 $$,
  $$ values ('pending approve visible'), ('pending reject rejected'), ('rejected restore visible'), ('removed restore visible'), ('visible check visible'), ('visible remove removed') $$,
  'F16: genau die Übergänge der Tabelle');
select is((select count(*)::int from outcome where result = '40001'), 19, 'F16: alles andere ist 40001');
select set_config('t.w', pg_temp.put('akte', 'side', 'pending')::text, true);
select is(array[pg_temp.decide('anna', current_setting('t.w')::uuid, 'approve'), pg_temp.decide('mod', gen_random_uuid(), 'approve'), pg_temp.decide('mod', current_setting('t.w')::uuid, 'hide'), pg_temp.decide('mod', current_setting('t.w')::uuid, 'reject'),
    pg_temp.decide('mod', current_setting('t.w')::uuid, 'reject', 'boring'), pg_temp.decide('mod', current_setting('t.w')::uuid, 'reject', 'other', ' '), pg_temp.decide('mod', current_setting('t.w')::uuid, 'reject', 'other', repeat('x', 501))],
  array['42501', '42501', '22023', '22023', '22023', '22023', '22023'], 'F16: ohne Rolle, unbekannt, unbekannte Entscheidung, ohne Grund, falscher Grund, other ohne Notiz, zu lange Notiz');
select is(pg_temp.decide('mod', current_setting('t.w')::uuid, 'reject', 'other', ' Bitte freundlicher '), 'rejected', 'F16: mit Notiz geht es');
select is(pg_temp.call('akte', $$ (select jsonb_build_array(e ->> 'state', e ->> 'reason', e ->> 'note') from jsonb_array_elements(public.get_my_comments(null, 50) -> 'items') e where e ->> 'id' = current_setting('t.w')) $$),
  '["rejected","other","Bitte freundlicher"]'::jsonb, 'F16: die Person liest Grund und Notiz unter „Meine Kommentare“');
select is(pg_temp.val($$ select reason || (changes ->> 'from') || (changes ->> 'to') || (changes::text like '%freundlicher%')::text from private.audit_log where action = 'reject_comment' and entity_id = current_setting('t.w') $$), 'otherpendingrejectedfalse', 'F16: das Protokoll nennt Grund und Wechsel, nicht die Notiz');

-- F18. Verbotener Name --------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('xyzzyx'); insert into private.username_blocked_terms (term) values ('xyzzyx') $$);
select set_config('t.w', pg_temp.put('xyzzyx', 'f9', 'visible', '1 hour')::text, true);
select is(pg_temp.page('cara', 'f9') #> '{items,0,username}', 'null'::jsonb, 'F18: ein verbotener Name fehlt');
select is(pg_temp.call('cara', $$ public.block_user('comment', current_setting('t.w'), gen_random_uuid()) #>> '{data,scope}' $$), '"player"', 'F18: blockieren geht trotzdem');

-- F20. Neues an eigenen Geschichten ------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ delete from app.fact_comments where fact_id in (pg_temp.fact('many'), pg_temp.fact('story'), pg_temp.fact('old')); select pg_temp.person('gern') $$);
select is(pg_temp.call('vera', 'public.get_comment_news() -> ''stories'''), '[]'::jsonb, 'F20: nichts Neues');
select set_config('t.w', pg_temp.put('gern', 'story', 'pending', '3 days')::text, true);
select pg_temp.call('vera', $$ public.mark_comment_news_seen(pg_temp.fact('story'), now() - interval '2 days') $$);
select is(pg_temp.decide('mod', current_setting('t.w')::uuid, 'approve'), 'visible', 'F20: Mittwoch freigegeben');
select pg_temp.put('vera', 'story', 'visible', '1 hour'), pg_temp.put('bert', 'story', 'visible', '1 hour');
select pg_temp.call('vera', $$ public.block_user('comment', pg_temp.val('select id from app.fact_comments where fact_id = pg_temp.fact(''story'') and author_id = pg_temp.id(''bert'')'), gen_random_uuid()) $$);
select is(pg_temp.call('vera', 'public.get_comment_news() #> ''{stories,0,count}'''), '1'::jsonb, 'F20: Montag geschrieben, Dienstag gesehen, Mittwoch frei: 1. Der eigene und der Blockierte zählen nicht');
select is((pg_temp.call('vera', $$ public.mark_comment_news_seen(pg_temp.fact('story'), now() + interval '9 years') #> '{data,seen_at}' $$) #>> '{}')::timestamptz < clock_timestamp() + interval '1 minute', true, 'F20: niemand merkt sich die Zukunft');
select pg_temp.call('vera', $$ public.mark_comment_news_seen(pg_temp.fact('story'), now() - interval '9 years') $$);
select is(pg_temp.call('vera', 'public.get_comment_news() -> ''stories'''), '[]'::jsonb, 'F20: gesehen, und ein alter Stand dreht es nicht zurück');
select is(array[pg_temp.call('anna', $$ public.mark_comment_news_seen(pg_temp.fact('story'), now()) $$), pg_temp.call('gast', 'public.get_comment_news()')], array['"42501"', '"42501"']::jsonb[], 'F20: fremde Geschichte und Gast');

-- F21. Nach sechs Monaten ---------------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('alt') $$);
select set_config('t.w', pg_temp.put('alt', 'side', 'rejected')::text, true), set_config('t.w2', pg_temp.put('alt', 'side', 'removed')::text, true);
select pg_temp.run($$ update app.fact_comments set refused_at = now() - interval '6 months' + case when id = current_setting('t.w')::uuid then interval '1 day' else interval '-1 day' end where author_id = pg_temp.id('alt') $$);
select pg_temp.decide('mod', pg_temp.put('gern', 'side', 'pending'), 'approve');
select is(pg_temp.val($$ select string_agg(state || ' ' || (body is null), ',' order by state) from app.fact_comments where author_id = pg_temp.id('alt') $$), 'deleted true,rejected false', 'F21: nur der ältere verliert seinen Text');
select is(array[pg_temp.decide('mod', current_setting('t.w2')::uuid, 'restore'), pg_temp.decide('mod', current_setting('t.w')::uuid, 'restore')], array['40001', 'visible'], 'F21: und lässt sich nicht mehr zurückholen');

-- F22. Melden ------------------------------------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person(t) from unnest(array['frech', 'm1', 'm2']) t $$);
select set_config('t.w', pg_temp.put('frech', 'f9', 'visible', '1 hour', true, null, 'Etwas Gemeines')::text, true), set_config('t.w2', pg_temp.put('frech', 'f9', 'visible', '1 hour', true, null, 'Etwas anderes')::text, true);
create function pg_temp.report(p_tag text, p_comment text) returns text language plpgsql as $$
begin
  perform pg_temp.login(p_tag);
  return public.report_content('comment', p_comment, 'offensive', null, gen_random_uuid()) #>> '{data,duplicate}';
exception when others then return sqlstate;
end $$;
select is(array[pg_temp.report('m1', current_setting('t.w')), pg_temp.report('m2', current_setting('t.w')), pg_temp.report('m1', current_setting('t.w2')), pg_temp.report('m1', current_setting('t.w'))], array['false', 'false', 'false', 'true'], 'F22: drei Meldungen, eine doppelt');
select is(array[pg_temp.report('frech', current_setting('t.w')), pg_temp.report('m1', gen_random_uuid()::text), pg_temp.report('m1', 'abc'), pg_temp.report('gast', current_setting('t.w')), pg_temp.report('m1', pg_temp.put('frech', 'f9', 'pending')::text)],
  array['22023', '22023', '22023', '42501', '22023'], 'F22: der eigene, ein unbekannter, keine Kennung, ein Gast, ein wartender');
select is(pg_temp.erase('frech', current_setting('t.w')::uuid), 'deleted', 'F22: die Person löscht den gemeldeten');
select is(pg_temp.call('mod', $$ (select jsonb_object_agg(coalesce(e ->> 'text', '(gelöscht)'), jsonb_build_array(e ->> 'reported_text', e -> 'open_reports', e ->> 'username')) from jsonb_array_elements(public.list_comments_for_review('reported', null, 50) -> 'items') e where e ->> 'username' = 'p129_frech') $$),
  '{"(gelöscht)":["Etwas Gemeines",2,"p129_frech"],"Etwas anderes":["Etwas anderes",1,"p129_frech"]}'::jsonb, 'F22: die Prüfseite liest die Abschrift, je Kommentar die eigene Zahl');
select is(pg_temp.call('mod', $$ (select jsonb_agg(e -> 'open_on_target' order by e -> 'open_on_target') from jsonb_array_elements(public.list_open_reports(200)) e where e ->> 'comment_id' in (current_setting('t.w'), current_setting('t.w2'))) $$), '[1,2,2]'::jsonb, 'F22: list_open_reports zählt sie auch getrennt');
select is(pg_temp.decide('mod', current_setting('t.w')::uuid, 'remove', 'offensive'), 'deleted', 'F22: entfernen räumt einen gelöschten weg');
select is(pg_temp.val($$ select string_agg(distinct status, ',') from app.content_reports where comment_id = current_setting('t.w')::uuid $$), 'resolved', 'F22: seine Meldungen sind zu');
select is(pg_temp.val($$ select refused_at is not null from app.fact_comments where id = current_setting('t.w')::uuid $$), 'true', 'F22: und das Vertrauen ist weg');
select is(pg_temp.decide('mod', current_setting('t.w2')::uuid, 'check'), 'visible', 'F22: angesehen, bleibt stehen');
select is(pg_temp.val($$ select status from app.content_reports where comment_id = current_setting('t.w2')::uuid $$), 'dismissed', 'F22: die Meldung ist verworfen');
select pg_temp.run($$ update app.content_reports set resolved_at = resolved_at - interval '6 months 1 day' where comment_id = current_setting('t.w')::uuid $$);
select pg_temp.decide('mod', pg_temp.put('gern', 'side', 'pending'), 'approve');
select is(pg_temp.val($$ select count(reported_text) from app.content_reports where comment_id = current_setting('t.w')::uuid $$), '0', 'F21: auch die Abschrift geht nach sechs Monaten');

-- Die vier Listen der Moderation --------------------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run('delete from app.fact_comments');
select pg_temp.run($$ select pg_temp.person('frisch') $$);
select pg_temp.put('frisch', 'side', 'removed', '10 days', false, 'offensive');
select pg_temp.put('gern', 'f1', 'visible', make_interval(hours => n), false, null, 'gern ' || n) from generate_series(1, 5) n;
select pg_temp.put('gern', 'f1', 'visible', '9 hours', true), pg_temp.put('frisch', 'f1', 'visible', '1 minute', false, null, 'frisch');
select pg_temp.put('gern', 'f1', 'pending', make_interval(hours => n), false, null, 'wartet ' || n || ' Idiot') from generate_series(1, 5) n;
select pg_temp.put('gern', 'f1', 'rejected', make_interval(days => n), false, 'outdated', 'nein ' || n) from generate_series(1, 5) n;
create function pg_temp.queue(p_queue text) returns text language plpgsql as $$
declare v_ids text[];
begin
  perform pg_temp.login('mod');
  v_ids := pg_temp.walk(p_queue, 2);
  return pg_temp.val(format('select string_agg(coalesce(body, ''-''), '','' order by n) from unnest(%L::uuid[]) with ordinality u(i, n) join app.fact_comments c on c.id = u.i', v_ids));
end $$;
select is(pg_temp.queue('pending'), 'wartet 5 Idiot,wartet 4 Idiot,wartet 3 Idiot,wartet 2 Idiot,wartet 1 Idiot', 'wartend: der älteste zuerst, je zwei auf einer Seite');
select is(pg_temp.queue('unchecked'), 'frisch,gern 5,gern 4,gern 3,gern 2,gern 1', 'noch nicht angesehen: Konten mit frischer Ablehnung zuerst, angesehene fehlen');
select is(pg_temp.queue('refused'), 'nein 1,nein 2,nein 3,nein 4,nein 5,Ein Satz', 'abgelehnt oder entfernt: die jüngste Entscheidung zuerst');
select is(pg_temp.queue('reported'), null, 'gemeldet: nichts');
select is(pg_temp.call('mod', $$ (public.list_comments_for_review('pending', null, 1) #> '{items,0}') - 'id' - 'created_at' - 'fact_id' - 'fact_title' $$),
  '{"text":"wartet 5 Idiot","reported_text":null,"language":"de","state":"pending","username":"p129_gern","hits":["idiot"],"recent_refusals":0,"open_reports":0}'::jsonb, 'eine Zeile, mit dem Treffer und ohne Kontonummer');
select is(array[pg_temp.call('anna', $$ public.list_comments_for_review('pending', null, 50) $$), pg_temp.call('mod', $$ public.list_comments_for_review('all', null, 50) $$), pg_temp.call('mod', $$ public.list_comments_for_review('pending', null, 51) $$)],
  array['"42501"', '"22023"', '"22023"']::jsonb[], 'ohne Rolle, unbekannte Liste, Limit 51');

-- „Meine Kommentare“ -------------------------------------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ update private.comment_settings set comments_enabled = false $$);
select pg_temp.put('gern', 'f1', 'deleted');
select pg_temp.login('gern');
select is(cardinality(pg_temp.walk('mine', 4)), 16, 'alle eigenen außer dem gelöschten, auch wenn Kommentare aus sind');
select is(pg_temp.call('gern', $$ public.get_my_comments(null, 1) #> '{items,0,titles}' ? 'de' $$), 'true'::jsonb, 'mit dem Titel der Geschichte');
select is(pg_temp.erase('gern', pg_temp.val($$ select id from app.fact_comments where author_id = pg_temp.id('gern') and state = 'visible' limit 1 $$)::uuid), 'deleted', 'und löschen geht auch dann');
select is(pg_temp.call('gast', 'public.get_my_comments(null, 20)'), '"42501"'::jsonb, 'ein Gast hat keine');
select pg_temp.run($$ update private.comment_settings set comments_enabled = true $$);

-- Herzen ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
select is(array[pg_temp.heart('anna', 'f5', true), pg_temp.heart('anna', 'f5', true), pg_temp.heart('cara', 'f5', true), pg_temp.heart('anna', 'f5', false), pg_temp.heart('anna', 'f5', false)], array['1', '1', '2', '1', '1'], 'ein Herz je Konto, zweimal dasselbe ändert nichts');
select is(array[pg_temp.page('cara', 'f5') ->> 'liked', pg_temp.page('anna', 'f5') ->> 'liked'], array['true', 'false'], 'liked ist das eigene');
-- 500 Herzen brauchen 500 Fakten. Die gibt es hier nicht, also ohne Fremdschlüssel.
reset role;
alter table app.fact_likes drop constraint fact_likes_fact_id_fkey;
insert into app.fact_likes select pg_temp.id('bert'), -n from generate_series(1, 500) n;
set local role authenticated;
select is(array[pg_temp.heart('bert', 'f5', true), pg_temp.heart('bert', 'f8', false)], array['54000 like limit per day', '0'], 'mehr als 500 neue am Tag nicht, wegnehmen schon');
select pg_temp.run($$ update app.fact_likes set created_at = created_at - interval '25 hours' where fact_id = -1 $$);
select is(pg_temp.heart('bert', 'f5', true), '2', 'das 500. geht');
select is(pg_temp.heart('gast', 'f5', true), '42501 registered account required', 'das Herz eines Gastes liegt am Gerät');

-- F19. Konto löschen (P105) -----------------------------------------------------------------------------------------------------------------------------------------------------------------
select pg_temp.run($$ select pg_temp.person('ende'), pg_temp.collected('ende', 'f6') $$);
select set_config('t.w', pg_temp.put('ende', 'f6', 'visible', '1 hour', true)::text, true);
select pg_temp.report('m1', current_setting('t.w')), pg_temp.heart('ende', 'f6', true);
select pg_temp.run($$ insert into app.comment_news_seen values (pg_temp.id('ende'), pg_temp.fact('f6'), now()) $$);
select is(array[pg_temp.page('cara', 'f6') ->> 'comment_count', pg_temp.page('cara', 'f6') ->> 'like_count'], array['1', '1'], 'F19: vorher ist beides da');
reset role;
set local role fact_runtime;
select private.erase_account_comments(pg_temp.id('ende'));
select lives_ok($$ select private.erase_account_comments(pg_temp.id('ende')) $$, 'F19: ein zweiter Lauf schadet nicht');
reset role;
select is(array[pg_temp.page('cara', 'f6') ->> 'comment_count', pg_temp.page('cara', 'f6') ->> 'like_count'], array['0', '0'], 'F19: weg aus Liste und Zahlen');
select is_empty($$ select 1 from app.content_reports where comment_id = current_setting('t.w')::uuid $$, 'F19: keine Meldung und keine Abschrift bleibt');
-- Kommt eine Tabelle mit Verweis auf ein Konto dazu, wird das hier rot. Die Quelle
-- in reward_sources löscht P105 mit dem übrigen Belohnungsverlauf.
select results_eq($$ select (conrelid::regclass::text || '.' || a.attname) collate "default" from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = c.conkey[1]
    where c.contype = 'f' and c.confrelid = 'app.profiles'::regclass and (conrelid::regclass::text ~ '(comment|like)' or a.attname ~ 'comment') order by 1 $$,
  $$ values ('app.comment_news_seen.user_id'), ('app.fact_comments.author_id'), ('app.fact_likes.user_id'), ('private.reward_sources.comment_user_id') $$, 'F19: das sind alle Verweise auf ein Konto');

-- F19 über den ganzen Weg (P79, E-968): die Kontolöschung ruft den Baustein selbst, als postgres.
select set_config('t.w', pg_temp.put('ende', 'f6', 'visible', '1 hour', true)::text, true);
select pg_temp.report('m1', current_setting('t.w')), pg_temp.heart('ende', 'f6', true);
select pg_temp.run($$ insert into app.comment_news_seen values (pg_temp.id('ende'), pg_temp.fact('f6'), now()) $$);
select is((select count(*)::int from app.fact_comments where author_id = pg_temp.id('ende')) + (select count(*)::int from app.fact_likes where user_id = pg_temp.id('ende'))
  + (select count(*)::int from app.comment_news_seen where user_id = pg_temp.id('ende')), 3, 'P79: Kommentar, Herz und Gesehen-Stand sind wieder da');
select private.close_account(pg_temp.id('ende'));
select lives_ok($$ select private.erase_closed_account(pg_temp.id('ende')) $$, 'P79: das Konto mit Kommentaren lässt sich leeren');
select is_empty($$ select * from private.account_leftovers(pg_temp.id('ende')) $$, 'P79: nichts zeigt mehr darauf');
select is_empty($$ select 1 from app.fact_comments where author_id = pg_temp.id('ende') union all select 1 from app.fact_likes where user_id = pg_temp.id('ende')
  union all select 1 from app.comment_news_seen where user_id = pg_temp.id('ende') union all select 1 from app.content_reports where comment_id = current_setting('t.w')::uuid $$,
  'P79: Kommentar, Herz, Gesehen-Stand und Meldung sind weg');
delete from auth.users where id = pg_temp.id('ende');
select lives_ok($$ select private.finish_account_erasure(pg_temp.id('ende')) $$, 'P79: mit dem Login ist der Fall abgeschlossen');
select isnt((select login_deleted_at from private.account_closures where user_id = pg_temp.id('ende')), null, 'P79: und steht als fertig im Löscheintrag');

select * from finish();
rollback;
