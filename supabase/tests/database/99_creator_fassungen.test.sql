-- Zu einer zurückgegebenen Geschichte gibt es höchstens eine neue Fassung (P110,
-- E-294). Vertrag: docs/rebuild/p110-eigene-einreichungen.md. Dazu der Weg, auf dem
-- die App einen verworfenen Entwurf zurückzieht (E-295). Alles verschwindet mit dem
-- rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(46);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('b1100000-0000-4000-8000-00000000000a', 'p110-a@test.local'),
               ('b1100000-0000-4000-8000-00000000000b', 'p110-b@test.local'),
               ('b1100000-0000-4000-8000-00000000000e', 'p110-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('b1100000-0000-4000-8000-00000000000e', 'editor', 'b1100000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'b1100000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
create function pg_temp.id(p_name text) returns uuid language sql as $$ select current_setting('t.' || p_name)::uuid $$;
-- Eine vollständige Geschichte; p_old nennt die, die sie überarbeitet.
create function pg_temp.payload(p_old text default null, p_title text default 'Der Brunnen') returns jsonb language sql as $$
  select jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'), 'category_id', 'hist', 'latitude', 51.53, 'longitude', 9.93,
    'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'title', p_title, 'body', 'Er läuft.'), jsonb_build_object('language_code', 'en', 'title', p_title, 'body', 'It runs.')),
    'sources', '[{"position":1,"citation":"Chronik"}]'::jsonb) || case when p_old is null then '{}' else jsonb_build_object('revises_submission_id', pg_temp.id(p_old)) end
$$;
-- Legt einen neuen Entwurf unter t.<name> ab.
create function pg_temp.draft(p_name text, p_old text default null, p_op uuid default gen_random_uuid()) returns jsonb language plpgsql as $$
declare r jsonb := public.save_submission(null, null, null, pg_temp.payload(p_old), 0, p_op);
begin perform set_config('t.' || p_name, r #>> '{data,submission_id}', true); return r; end $$;
-- Der nächste Schritt, mit dem Stand, den die Person gerade sieht.
create function pg_temp.move(p_name text, p_action text, p_version bigint) returns text language sql as $$
  select public.transition_submission(pg_temp.id(p_name), p_action, case when p_action = 'reject' then 'Wann war das?' end, p_version, gen_random_uuid()) #>> '{data,state}'
$$;
-- Eingereicht von A und von der Redaktion zurückgegeben. Danach ist A angemeldet.
create function pg_temp.returned(p_name text, p_old text default null) returns void language plpgsql as $$
begin
  perform pg_temp.login('a'); perform pg_temp.draft(p_name, p_old); perform pg_temp.move(p_name, 'submit', 1);
  perform pg_temp.login('e'); perform pg_temp.move(p_name, 'reject', 2);
  perform pg_temp.login('a');
end $$;
-- Was die Liste und was die Geschichte selbst als neue Fassung nennen, als Name.
create function pg_temp.newer(p_name text) returns text language sql as $$
  select coalesce(j #>> '{revised_by,state}', '-') || case when j #>> '{revised_by,id}' is null then '' else ' ' || (select n from unnest(array['neu', 'neu2', 'enkel', 'alt1', 'alt2', 'los']) n where current_setting('t.' || n, true) = j #>> '{revised_by,id}') end
  from (select i as j from jsonb_array_elements(public.list_my_submissions(null, null, 50) -> 'items') i where i ->> 'id' = pg_temp.id(p_name)::text) l
$$;
create function pg_temp.agrees(p_name text) returns boolean language sql as $$
  select public.get_my_submission(pg_temp.id(p_name)) -> 'revised_by' is not distinct from
    (select i -> 'revised_by' from jsonb_array_elements(public.list_my_submissions(null, null, 50) -> 'items') i where i ->> 'id' = pg_temp.id(p_name)::text)
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- 1. Die Liste nennt die neue Fassung, und eine zweite gibt es nicht --------------------
set local role authenticated;
select pg_temp.returned('alt');
select is(pg_temp.newer('alt'), '-', 'ohne neue Fassung steht dort nichts');
select is(public.get_my_submission(pg_temp.id('alt')) -> 'revised_by', 'null'::jsonb, 'das Feld ist trotzdem da');
select set_config('t.r', pg_temp.draft('neu', 'alt', 'c1100000-0000-4000-8000-000000000001')::text, true);
select is(pg_temp.newer('alt'), 'draft neu', 'schon ein Entwurf zählt als neue Fassung');
select ok(pg_temp.agrees('alt'), 'Liste und Geschichte sagen dasselbe');
select is(public.get_my_submission(pg_temp.id('neu')) -> 'revised_by', 'null'::jsonb, 'die neue hat selbst keine');
select throws_ok($$ select pg_temp.draft('zweite', 'alt') $$, '23505', 'submission already has a newer version', 'eine zweite Überarbeitung lehnt der Server ab');
select is(pg_temp.draft('neu', 'alt', 'c1100000-0000-4000-8000-000000000001'), current_setting('t.r')::jsonb, 'dieselbe Operation noch einmal: dieselbe Quittung');
select is((select count(*) from jsonb_array_elements(public.list_my_submissions(null, null, 50) -> 'items')), 2::bigint, 'und keine weitere Zeile');
select is(public.save_submission(pg_temp.id('neu'), null, null, pg_temp.payload('alt', 'Der Teich'), 1, gen_random_uuid()) ->> 'entity_version', '2', 'die neue Fassung selbst bleibt änderbar');
select is(pg_temp.move('neu', 'submit', 2), 'submitted', 'und lässt sich einreichen');
select is(pg_temp.newer('alt'), 'submitted neu', 'der Stand der neuen steht dabei');
select throws_ok($$ select pg_temp.draft('zweite', 'alt') $$, '23505', null, 'auch jetzt keine zweite');

-- 2. Zurückgezogen zählt nicht ------------------------------------------------------------
select is(pg_temp.move('neu', 'withdraw', 3), 'withdrawn', 'A zieht die neue zurück');
select is(pg_temp.newer('alt'), '-', 'danach gibt es keine neue Fassung mehr');
select lives_ok($$ select pg_temp.draft('neu2', 'alt') $$, 'und die alte lässt sich wieder überarbeiten');
select is(pg_temp.draft('neu', 'alt', 'c1100000-0000-4000-8000-000000000001'), current_setting('t.r')::jsonb, 'die alte Quittung gilt auch jetzt noch');
select is(pg_temp.newer('alt'), 'draft neu2', 'genannt wird die, die gilt');

-- 3. Auch die neue kam zurück: weiter geht es an ihr ----------------------------------------
select pg_temp.move('neu2', 'submit', 1);
select pg_temp.login('e');
select is(pg_temp.newer('alt'), null, 'die Redaktion sieht in ihrer Liste nichts davon');
select pg_temp.move('neu2', 'reject', 2);
select pg_temp.login('a');
select is(pg_temp.newer('alt'), 'rejected neu2', 'die alte nennt weiter die neuere');
select throws_ok($$ select pg_temp.draft('zweite', 'alt') $$, '23505', null, 'an der alten geht es nicht weiter');
select is(pg_temp.newer('neu2'), '-', 'die zurückgegebene neuere ist frei');
select lives_ok($$ select pg_temp.draft('enkel', 'neu2') $$, 'an ihr geht es weiter');
select is(pg_temp.newer('neu2') || ', ' || pg_temp.newer('alt'), 'draft enkel, rejected neu2', 'jede nennt die nächste');
select pg_temp.move('enkel', 'submit', 1);
select pg_temp.login('e');
select is(public.approve_new_fact_submission(pg_temp.id('enkel'), 2, 2::smallint, 'Gut', gen_random_uuid()) #>> '{data,state}', 'approved', 'die letzte wird freigegeben');
select pg_temp.login('a');
select is(pg_temp.newer('neu2'), 'approved enkel', 'auch eine freigegebene Fassung zählt');
select throws_ok($$ select pg_temp.draft('zweite', 'neu2') $$, '23505', null, 'danach keine Überarbeitung mehr');
select ok(pg_temp.agrees('neu2'), 'Liste und Geschichte sagen dasselbe');

-- 4. Ein Entwurf ändert seinen Verweis ----------------------------------------------------------
select pg_temp.returned('frei');
select pg_temp.draft('los');
select is(pg_temp.newer('frei'), '-', 'eine Geschichte ohne Verweis ist keine Fassung');
select public.save_submission(pg_temp.id('los'), null, null, pg_temp.payload('frei'), 1, gen_random_uuid());
select is(pg_temp.newer('frei'), 'draft los', 'mit Verweis schon');
select public.save_submission(pg_temp.id('los'), null, null, pg_temp.payload(), 2, gen_random_uuid());
select is(pg_temp.newer('frei'), '-', 'fällt er weg, ist die alte wieder frei');
select throws_ok($$ select public.save_submission(pg_temp.id('los'), null, null, pg_temp.payload('alt'), 3, gen_random_uuid()) $$, '23505', null, 'auch ein bestehender Entwurf darf sich nicht dazwischendrängen');

-- 5. Was vor dieser Migration entstand ---------------------------------------------------------------
reset role;
insert into app.fact_submissions (id, author_id, payload_version, draft_payload, state, created_at)
select id::uuid, 'b1100000-0000-4000-8000-00000000000a', 1, pg_temp.payload('frei'), 'draft', at::timestamptz from (values
  ('c1100000-0000-4000-8000-0000000000a1', '2026-12-01'), ('c1100000-0000-4000-8000-0000000000a2', '2026-12-02')) v(id, at);
insert into app.fact_submissions (author_id, payload_version, draft_payload) values
  ('b1100000-0000-4000-8000-00000000000a', 1, jsonb_build_object('revises_submission_id', repeat('x', 60000))),
  ('b1100000-0000-4000-8000-00000000000a', 1, '{"revises_submission_id":7}');
select set_config('t.alt1', 'c1100000-0000-4000-8000-0000000000a1', true), set_config('t.alt2', 'c1100000-0000-4000-8000-0000000000a2', true);
set local role authenticated;
select is(pg_temp.newer('frei'), 'draft alt2', 'von zwei alten Entwürfen steht der jüngere da');
select is(pg_temp.move('alt1', 'submit', 1), 'submitted', 'ein liegengebliebener Entwurf hält den anderen nicht auf');
select throws_ok($$ select pg_temp.move('alt2', 'submit', 1) $$, '23505', 'submission already has a newer version', 'nach dem ersten ist Schluss');
select is(pg_temp.move('alt2', 'withdraw', 1), 'withdrawn', 'zurückziehen geht immer');
select is(pg_temp.newer('frei'), 'submitted alt1', 'dann gilt der eingereichte');

-- 6. Fremdes ---------------------------------------------------------------------------------------------
select pg_temp.returned('eigene');
reset role;
insert into app.fact_submissions (author_id, payload_version, draft_payload) values
  ('b1100000-0000-4000-8000-00000000000b', 1, jsonb_build_object('revises_submission_id', pg_temp.id('eigene')));
set local role authenticated;
select is(pg_temp.newer('eigene'), '-', 'ein untergeschobener Verweis eines anderen Kontos zählt nicht');
select lives_ok($$ select pg_temp.draft('neu', 'eigene') $$, 'und sperrt auch nichts');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.draft('zweite', 'eigene') $$, '42501', 'submission not accessible', 'B erfährt nicht, ob es schon eine neue Fassung gibt');

-- 7. Verwerfen: die App zieht einen gespeicherten Entwurf zurück ---------------------------------------------
select pg_temp.login('a');
select pg_temp.draft('weg');
select throws_ok($$ select pg_temp.move('weg', 'withdraw', 7) $$, '40001', 'submission version conflict', 'mit falschem Stand nicht');
select pg_temp.login('b');
select throws_ok($$ select pg_temp.move('weg', 'withdraw', 1) $$, '42501', 'submission transition not permitted', 'nicht von einem anderen Konto');
select pg_temp.login('a');
select set_config('t.w', public.transition_submission(pg_temp.id('weg'), 'withdraw', null, 1, 'c1100000-0000-4000-8000-000000000009')::text, true);
select is(current_setting('t.w')::jsonb #>> '{data,state}', 'withdrawn', 'ein Entwurf lässt sich zurückziehen');
select is(public.transition_submission(pg_temp.id('weg'), 'withdraw', null, 1, 'c1100000-0000-4000-8000-000000000009'), current_setting('t.w')::jsonb, 'dieselbe Operation noch einmal: dieselbe Quittung');
select throws_ok($$ select public.save_submission(pg_temp.id('weg'), null, null, pg_temp.payload(), 2, gen_random_uuid()) $$, '40001', 'submission state/version conflict', 'danach lässt er sich nicht mehr ändern');
reset role;

-- 8. Rechte ---------------------------------------------------------------------------------------------------
select is_empty($$ select p.oid::regprocedure, r from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r
  where p.pronamespace = 'private'::regnamespace and p.proname in ('submission_revised_by', 'require_single_revision') and has_function_privilege(r, p.oid, 'execute') $$, 'die neuen Bausteine ruft niemand von außen auf');
select is((select count(*) from pg_proc p where p.pronamespace = 'private'::regnamespace and p.proname in ('submission_revised_by', 'require_single_revision')
  and not p.prosecdef and p.proconfig::text = '{"search_path=\"\""}'), 2::bigint, 'mit leerem search_path und ohne eigene Rechte');

select * from finish();
rollback;
