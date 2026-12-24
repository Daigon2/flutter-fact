-- Einreichungen nur in Sprachen der App (P103, D33, E-223).
--
-- Dairen am 22.12.2026: eine Einreichung in einer nicht unterstützten Sprache
-- wird mit 22023 abgelehnt. Das gilt an allen drei Stellen, durch die ein Text
-- einer Person geht: speichern, einreichen, freigeben. Welche Sprachen es gibt,
-- sagt private.app_languages(). Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(26);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('b1030000-0000-4000-8000-00000000000a', 'p103-a@test.local'),
               ('b1030000-0000-4000-8000-00000000000b', 'p103-b@test.local'),
               ('b1030000-0000-4000-8000-00000000000e', 'p103-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('b1030000-0000-4000-8000-00000000000e', 'editor', 'b1030000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'b1030000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
create function pg_temp.payload(p_langs text[], p_source_language text default null) returns jsonb language sql as $$
  select jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist',
    'latitude', 51.53, 'longitude', 9.93,
    'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', 'Titel', 'body', 'Text')) from unnest(p_langs) l),
    'sources', jsonb_build_array(jsonb_build_object('position', 1, 'citation', 'Quelle', 'language_code', p_source_language)))
$$;
create function pg_temp.save(p_payload jsonb, p_id text default null, p_version bigint default 0) returns jsonb language sql as $$
  select public.save_submission(p_id::uuid, null, null, p_payload, p_version, gen_random_uuid())
$$;
create function pg_temp.move(p_id text, p_action text, p_version bigint) returns text language sql as $$
  select public.transition_submission(p_id::uuid, p_action, 'Grund', p_version, gen_random_uuid()) #>> '{data,state}'
$$;
create function pg_temp.approve(p_id text) returns text language sql as $$
  select public.approve_new_fact_submission(p_id::uuid, 1, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,state}'
$$;
-- Eine Zeile von A am Befehl vorbei, wie sie vor dieser Regel entstehen konnte.
create function pg_temp.old_row(p_name text, p_state text, p_langs text[]) returns void language plpgsql as $$
declare v uuid;
begin
  insert into app.fact_submissions (author_id, payload_version, draft_payload, state)
  values ('b1030000-0000-4000-8000-00000000000a', 1, pg_temp.payload(p_langs), p_state) returning id into v;
  perform set_config('t.' || p_name, v::text, true);
end $$;
grant execute on all functions in schema pg_temp to authenticated;
select pg_temp.old_row('alt_entwurf', 'draft', array['de', 'fr']), pg_temp.old_row('alt_dazu', 'submitted', array['de', 'en', 'fr']),
       pg_temp.old_row('alt_nur', 'submitted', array['fr']), pg_temp.old_row('alt_gross', 'submitted', array['DE', 'en']);
select set_config('t.facts', count(*)::text, true) from app.facts;

-- 1. Speichern ------------------------------------------------------------------
set local role authenticated;
select pg_temp.login('a');
select throws_ok(format('select pg_temp.save(pg_temp.payload(%L))', l), '22023', 'submission language must be an app language', 'speichern abgelehnt: ' || l::text)
  from (values (array['fr']), (array['de', 'en', 'fr']), (array['DE']), (array['de-DE', 'de', 'en']), (array[''])) v(l);
select is((select count(*) from app.fact_submissions where author_id = auth.uid() and created_at >= now() and draft_payload -> 'texts' @> '[{"language_code":"de-DE"}]'),
  0::bigint, 'von den abgelehnten bleibt keine Zeile');
select set_config('t.gut', pg_temp.save(pg_temp.payload(array['de'])) #>> '{data,submission_id}', true);
select isnt(current_setting('t.gut'), '', 'Deutsch geht');
select isnt(pg_temp.save(pg_temp.payload(array['en'])) #>> '{data,submission_id}', null, 'Englisch allein auch');
select throws_ok($$ select pg_temp.save(pg_temp.payload(array['de', 'it']), current_setting('t.gut'), 1) $$,
  '22023', 'submission language must be an app language', 'ein Entwurf bekommt keine fremde Sprache nachgereicht');
select is(public.get_my_submission(current_setting('t.gut')::uuid) - 'updated_at' -> 'version', '1'::jsonb, 'und bleibt bei Version 1');
-- Ein Entwurf darf unfertig sein, wie bisher.
select lives_ok(format('select pg_temp.save(%L)', p), 'unfertiger Entwurf bleibt erlaubt: ' || p)
  from unnest(array['{}', '{"title":"x"}', '{"texts":"x"}', '{"texts":[{"title":"x"}]}', '{"texts":[{"language_code":null},7]}']) p;

-- 2. Einreichen -------------------------------------------------------------------
select throws_ok($$ select pg_temp.move(current_setting('t.alt_entwurf'), 'submit', 1) $$,
  '22023', 'submission language must be an app language', 'ein alter Entwurf mit Französisch lässt sich nicht einreichen');
select is(pg_temp.move(current_setting('t.gut'), 'submit', 1), 'submitted', 'ein deutscher Entwurf schon');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.move(current_setting('t.alt_entwurf'), 'submit', 1) $$,
  '42501', 'submission transition not permitted', 'ein fremdes Konto erfährt die Sprache nicht');
select pg_temp.login('a');
select is(pg_temp.move(current_setting('t.alt_entwurf'), 'withdraw', 1), 'withdrawn', 'zurückziehen geht trotzdem');

-- 3. Freigeben ----------------------------------------------------------------------
select pg_temp.login('e');
select throws_ok(format('select pg_temp.approve(current_setting(%L))', 't.' || n),
  '22023', 'submission language must be an app language', 'freigeben abgelehnt: ' || n) from unnest(array['alt_dazu', 'alt_nur', 'alt_gross']) n;
reset role;
select is((select count(*)::text from app.facts), current_setting('t.facts'), 'dabei ist kein Fakt entstanden');
select is(pg_temp.move(current_setting('t.alt_nur'), 'reject', 1), 'rejected', 'ablehnen kann die Redaktion sie weiter');
-- Die Sprache einer Quelle ist keine Sprache des Textes.
set local role authenticated;
select pg_temp.login('a');
select set_config('t.quelle', pg_temp.save(pg_temp.payload(array['de', 'en'], 'fr')) #>> '{data,submission_id}', true);
select pg_temp.move(current_setting('t.quelle'), 'submit', 1);
select pg_temp.login('e');
select is(public.approve_new_fact_submission(current_setting('t.quelle')::uuid, 2, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,state}',
  'approved', 'eine französische Quelle zu einem deutschen und englischen Text geht durch');
reset role;

-- 4. Rechte ---------------------------------------------------------------------------
select is_empty($$ select r from unnest(array['anon', 'authenticated', 'service_role']) r
  where has_function_privilege(r, 'private.require_app_languages(jsonb)', 'execute') $$, 'die Prüfung ruft niemand von außen auf');

select * from finish();
rollback;
