-- Einreichungen (P04b, Nr. 19): niemand sieht oder ändert die eines anderen
-- Kontos, außer der Redaktion. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(28);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('a1900000-0000-4000-8000-00000000000a', 'p04b-a@test.local'),
               ('a1900000-0000-4000-8000-00000000000b', 'p04b-b@test.local'),
               ('a1900000-0000-4000-8000-00000000000e', 'p04b-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('a1900000-0000-4000-8000-00000000000e', 'editor', 'a1900000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text, p_anonymous boolean default false)
returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'a1900000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', p_anonymous)::text, true)
$$;
create function pg_temp.submit(p_title text) returns text language sql as $$
  select public.save_submission(null, null, null, jsonb_build_object('title', p_title), 0, gen_random_uuid()) #>> '{data,submission_id}'
$$;
create function pg_temp.move(p_name text, p_action text, p_version bigint) returns jsonb language sql as $$
  select public.transition_submission(current_setting('t.' || p_name)::uuid, p_action, 'Grund', p_version, gen_random_uuid()) -> 'data'
$$;
create function pg_temp.ids(p_list jsonb) returns text[] language sql as $$
  select array_agg(i ->> 'id' order by i ->> 'id') from jsonb_array_elements(p_list -> 'items') i
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

set local role authenticated;
select pg_temp.login('a');
select set_config('t.entwurf', pg_temp.submit('A Entwurf'), true), set_config('t.offen', pg_temp.submit('A eingereicht'), true);
select pg_temp.move('offen', 'submit', 1);
select is(pg_temp.ids(public.list_my_submissions()), (select array_agg(v order by v) from unnest(array[current_setting('t.entwurf'), current_setting('t.offen')]) v),
  'A sieht die eigenen zwei');
select is(public.get_my_submission(current_setting('t.entwurf')::uuid) #>> '{draft_payload,title}', 'A Entwurf', 'mit Inhalt');
reset role;
-- Der Stand, der nach allen Versuchen von B noch genauso aussehen muss.
select set_config('t.before', (select jsonb_agg(to_jsonb(s) order by id) from app.fact_submissions s)::text, true);

-- Ohne Konto ----------------------------------------------------------------------
set local role anon;
select throws_ok($$ select public.list_my_submissions() $$, '42501', null, 'anon bekommt keine Liste');
select throws_ok($$ select public.get_my_submission(current_setting('t.entwurf')::uuid) $$, '42501', null, 'anon liest keine Einreichung');
select throws_ok($$ select * from app.fact_submissions $$, '42501', null, 'anon liest die Tabelle nicht');
select throws_ok($$ select pg_temp.submit('anon') $$, '42501', null, 'anon reicht nichts ein');
reset role;
set local role authenticated;
select pg_temp.login('a', true);
select throws_ok($$ select pg_temp.submit('Gast') $$, '42501', 'registered account required', 'ein Gastkonto auch nicht');
select is((select count(*) from app.fact_submissions), 0::bigint, 'und es sieht keine Zeile');

-- Konto B ----------------------------------------------------------------------------
select pg_temp.login('b');
select set_config('t.eigen', pg_temp.submit('B Entwurf'), true);
select is(pg_temp.ids(public.list_my_submissions()), array[current_setting('t.eigen')], 'B bekommt nur die eigene');
select is((select array_agg(id::text) from app.fact_submissions), array[current_setting('t.eigen')], 'auch in der Tabelle');
select throws_ok(format('select public.get_my_submission(%L)', current_setting('t.' || n)), '42501', 'submission not accessible', 'B liest A nicht: ' || n)
  from unnest(array['entwurf', 'offen']) n;
select throws_ok($$ select public.save_submission(current_setting('t.entwurf')::uuid, null, null, '{"title":"B war hier"}', 1, gen_random_uuid()) $$,
  '42501', 'submission not accessible', 'B überschreibt den Entwurf von A nicht');
select throws_ok(format('select pg_temp.move(%L, %L, %s)', n, a, v), '42501', 'submission transition not permitted', format('B darf nicht: %s bei %s', a, n))
  from (values ('entwurf', 'submit', 1), ('entwurf', 'withdraw', 1), ('offen', 'withdraw', 2), ('offen', 'reject', 2), ('offen', 'approve', 2)) v(n, a, v);
select throws_ok($$ select public.approve_new_fact_submission(current_setting('t.offen')::uuid, 2, 2::smallint, 'Grund', gen_random_uuid()) $$,
  '42501', 'editor role required', 'B gibt nichts frei');
select throws_ok($$ update app.fact_submissions set state = 'withdrawn' $$, '42501', null, 'direkt ändern geht nicht');
select throws_ok($$ delete from app.fact_submissions $$, '42501', null, 'direkt löschen auch nicht');
select throws_ok($$ insert into app.fact_submissions (author_id, payload_version, draft_payload)
  values ('a1900000-0000-4000-8000-00000000000a', 1, '{}') $$, '42501', null, 'und nichts im Namen von A anlegen');
reset role;
select is((select jsonb_agg(to_jsonb(s) order by id) from app.fact_submissions s where id <> current_setting('t.eigen')::uuid),
  current_setting('t.before')::jsonb, 'beide Einreichungen von A sind Zeichen für Zeichen unverändert');

-- Redaktion und Autor kommen weiter heran --------------------------------------------
set local role authenticated;
select pg_temp.login('e');
select is((select count(*) from app.fact_submissions), 3::bigint, 'die Redaktion sieht alle drei');
select is(pg_temp.ids(public.list_my_submissions()), null, 'unter „meine“ aber keine');
select is(pg_temp.move('offen', 'reject', 2) ->> 'state', 'rejected', 'sie darf ablehnen');
select pg_temp.login('a');
select is(public.get_my_submission(current_setting('t.offen')::uuid) ->> 'review_note', 'Grund', 'A liest den Grund');
select is(pg_temp.move('entwurf', 'withdraw', 1) ->> 'state', 'withdrawn', 'und zieht den eigenen Entwurf zurück');

reset role;
select * from finish();
rollback;
