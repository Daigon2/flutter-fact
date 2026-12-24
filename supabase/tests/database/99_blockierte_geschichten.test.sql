-- Geschichten blockierter Verfasser auf jedem Leseweg (P103, E-275).
--
-- public.facts lässt sie seit P84 weg. Dieselbe Regel gilt für die
-- archivierten Fakten im Reisebuch (get_my_archived_facts) und für
-- get_fact_text. Gesammeltes bleibt gesammelt, und nach dem Aufheben des
-- Blocks ist alles wieder da. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(23);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('b2750000-0000-4000-8000-00000000000a', 'p103-verfasser@test.local'),
               ('b2750000-0000-4000-8000-00000000000c', 'p103-c@test.local'),
               ('b2750000-0000-4000-8000-00000000000d', 'p103-d@test.local'),
               ('b2750000-0000-4000-8000-00000000000e', 'p103-red@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('b2750000-0000-4000-8000-00000000000e', 'editor', 'b2750000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p_tag is null then '' else jsonb_build_object('sub',
    'b2750000-0000-4000-8000-00000000000' || p_tag, 'role', 'authenticated', 'is_anonymous', false)::text end, true)
$$;
-- Eine Geschichte des Verfassers, über den echten Weg eingereicht und freigegeben.
create function pg_temp.story(p_name text) returns void language plpgsql as $$
declare v uuid;
begin
  perform pg_temp.login('a');
  v := (public.save_submission(null, null, null, jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'),
    'category_id', 'hist', 'latitude', 51.53, 'longitude', 9.93,
    'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', p_name || ' ' || l, 'body', 'Text')) from unnest(array['de', 'en']) l),
    'sources', '[{"position":1,"citation":"Quelle"}]'::jsonb), 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  perform public.transition_submission(v, 'submit', null, 1, gen_random_uuid());
  perform pg_temp.login('e');
  perform set_config('t.' || p_name, public.approve_new_fact_submission(v, 2, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,fact_id}', true);
end $$;
create function pg_temp.collect(p_name text) returns void language plpgsql as $$
begin
  perform public.collect_fact(f.id, f.lat, f.lng, 5, clock_timestamp(), gen_random_uuid()) from public.facts f where f.id = current_setting('t.' || p_name)::bigint;
  if not found then raise exception 'Fakt % nicht sichtbar', p_name; end if;
end $$;
create function pg_temp.archived() returns text[] language sql as $$
  select coalesce(array_agg(n order by n), '{}') from jsonb_array_elements(public.get_my_archived_facts()) r
    join unnest(array['alt', 'redaktion']) n on current_setting('t.' || n) = r ->> 'id'
$$;
create function pg_temp.title(p_name text, p_language text default 'de') returns text language sql as $$
  select public.get_fact_text(current_setting('t.' || p_name)::bigint, p_language) ->> 'title'
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

select set_config('t.redaktion', min(id)::text, true) from app.facts where status = 'published' and origin = 'editorial' and location is not null;
select pg_temp.login('a'), public.set_username('p103_verfasser', 1, gen_random_uuid());
select set_config('t.handle', public_handle::text, true) from app.profiles where id = 'b2750000-0000-4000-8000-00000000000a';

-- C und D sammeln eine Geschichte und einen redaktionellen Fakt; beide werden archiviert.
set local role authenticated;
select pg_temp.story('alt'), pg_temp.story('neu');
select pg_temp.login('c');
select pg_temp.collect('alt'), pg_temp.collect('redaktion');
select pg_temp.login('d');
select pg_temp.collect('alt'), pg_temp.collect('redaktion');
reset role;
select set_config('t.v.' || n, (select version::text from app.facts where id = current_setting('t.' || n)::bigint), true) from unnest(array['alt', 'redaktion']) n;
set local role authenticated;
select pg_temp.login('e');
select public.archive_fact(current_setting('t.' || n)::bigint, current_setting('t.v.' || n)::bigint, 'Test', gen_random_uuid()) from unnest(array['alt', 'redaktion']) n;

-- 1. Vor dem Block --------------------------------------------------------------
select pg_temp.login('c');
select is(pg_temp.archived(), array['alt', 'redaktion'], 'vorher sieht C beide archivierten Fakten');
select is(pg_temp.title('neu'), 'neu de', 'und liest die veröffentlichte Geschichte');

-- 2. Nach dem Block über eine andere Geschichte desselben Verfassers ---------------
select set_config('t.block', public.block_user('fact', current_setting('t.neu'), gen_random_uuid()) #>> '{data,block_id}', true);
select is(pg_temp.archived(), array['redaktion'], 'die archivierte Geschichte ist weg, der redaktionelle Fakt bleibt');
select ok(public.get_my_archived_facts()::text !~ 'alt (de|en)', 'auch ihr Text steht nirgends in der Antwort');
select is(pg_temp.title('neu', l), null, 'get_fact_text liefert nichts: ' || l) from unnest(array['de', 'en', 'it']) l;
select is((select count(*) from public.facts where id = current_setting('t.neu')::bigint), 0::bigint, 'public.facts wie bisher auch nicht');
select is((select count(*) from public.collected_facts where fact_id = current_setting('t.alt')::bigint), 1::bigint, 'gesammelt bleibt gesammelt');

-- 3. Andere merken nichts ---------------------------------------------------------------
select pg_temp.login('d');
select is(pg_temp.archived(), array['alt', 'redaktion'], 'D sieht weiter beide');
select is(pg_temp.title('neu', 'en'), 'neu en', 'und liest die Geschichte');
select public.block_user('player', current_setting('t.handle'), gen_random_uuid());
select is(pg_temp.archived(), array['alt', 'redaktion'], 'ein Spieler-Block blendet keine Geschichte aus, sonst verriete er den Verfasser');
select is(pg_temp.title('neu'), 'neu de', 'auch nicht in get_fact_text');
reset role;
set local role anon;
select pg_temp.login(null);
select is(pg_temp.title('neu'), 'neu de', 'Gäste lesen die Geschichte');
select is(pg_temp.title('neu', 'it'), 'neu de', 'mit dem bisherigen Rückfall des Vertrags');
select is(pg_temp.title('alt'), null, 'eine archivierte Geschichte nicht');
select throws_ok('select public.get_my_archived_facts()', '42501', null, 'und kein Reisebuch');
reset role;

-- 4. Aufheben ------------------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('c');
select public.unblock_user(current_setting('t.block')::uuid, gen_random_uuid());
select is(pg_temp.archived(), array['alt', 'redaktion'], 'nach dem Aufheben sind beide zurück');
select is(pg_temp.title('neu'), 'neu de', 'und der Text auch');
reset role;

-- 5. Rechte und Form -------------------------------------------------------------------------
select is((select proowner::regrole::text || ':' || prosecdef || ':' || proconfig::text from pg_proc where oid = 'private.get_my_archived_facts()'::regprocedure),
  'fact_runtime:true:{"search_path=\"\""}', 'get_my_archived_facts: Besitzer, DEFINER und search_path unverändert');
select is((select prosecdef || ':' || proconfig::text from pg_proc where oid = 'public.get_fact_text(bigint,text)'::regprocedure),
  'false:{"search_path=\"\""}', 'get_fact_text bleibt INVOKER');
select results_eq($$ select r, has_function_privilege(r, 'private.get_my_archived_facts()', 'execute'), has_function_privilege(r, 'public.get_fact_text(bigint,text)', 'execute')
    from unnest(array['anon', 'authenticated', 'service_role']) r $$,
  $$ values ('anon', false, true), ('authenticated', true, true), ('service_role', false, false) $$, 'keine Rolle hat ein Recht dazubekommen');
select ok(pg_get_functiondef('private.get_my_archived_facts()'::regprocedure) ~ 'private\.story_blocked\(f\.id\)', 'dieselbe Frage wie in public.facts');

select * from finish();
rollback;
