-- 50 Münzen für eine freigegebene Geschichte (P108, Teil 2). Gehört zu
-- 20261222190000_story_reward.sql und fällt mit ihr weg. Bezahlt wird die
-- Verfasserin, ausgelöst von der Redaktion, einmal je Einreichung und in der
-- Transaktion der Freigabe. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(53);
-- Kurze Texte und viele Einreichungen: die Grenzen prüft 99_geschichten_danach.
select private.configure_submission_rules(1000, 0, 10000, 120, 30000, 1, 'Test');

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('b1081000-0000-4000-8000-00000000000a', 'p108l-a@test.local'),
               ('b1081000-0000-4000-8000-00000000000b', 'p108l-b@test.local'),
               ('b1081000-0000-4000-8000-00000000000e', 'p108l-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('b1081000-0000-4000-8000-00000000000e', 'editor', 'b1081000-0000-4000-8000-00000000000e');

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'b1081000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
create function pg_temp.submitted(p_name text, p_tag text) returns void language plpgsql as $$
declare v uuid;
begin
  perform pg_temp.login(p_tag);
  v := (public.save_submission(null, null, null, jsonb_build_object('city_id', (select id from app.cities where slug = 'goettingen'),
    'category_id', 'hist', 'latitude', 51.53, 'longitude', 9.93,
    'texts', (select jsonb_agg(jsonb_build_object('language_code', l, 'title', p_name, 'body', 'Text')) from unnest(array['de', 'en']) l),
    'sources', '[{"position":1,"citation":"Quelle"}]'::jsonb), 0, gen_random_uuid()) #>> '{data,submission_id}')::uuid;
  perform public.transition_submission(v, 'submit', null, 1, gen_random_uuid());
  perform set_config('t.' || p_name, v::text, true);
end $$;
create function pg_temp.approve(p_name text, p_op uuid default gen_random_uuid(), p_version bigint default 2) returns jsonb language sql as $$
  select public.approve_new_fact_submission(current_setting('t.' || p_name)::uuid, p_version, 2::smallint, 'Gut', p_op)
$$;
-- Was das angemeldete Konto sieht: Münzen, XP, Punkte.
create function pg_temp.shown() returns jsonb language sql as $$
  select jsonb_build_array(coin_balance, xp, score) from public.wallet_balance join public.progress_totals using (user_id)
$$;
create function pg_temp.booked(p_tag text) returns bigint language sql as $$
  select coalesce(sum(coin_delta), 0)::bigint from private.wallet_entries where user_id = ('b1081000-0000-4000-8000-00000000000' || p_tag)::uuid
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- 1. Eingereicht zahlt nichts, freigegeben genau einmal ------------------------------
set local role authenticated;
select pg_temp.submitted('eins', 'a'), pg_temp.submitted('zwei', 'a'), pg_temp.submitted('drei', 'a');
select pg_temp.login('a');
select is(pg_temp.shown(), '[0,0,0]'::jsonb, 'einreichen allein zahlt nichts');
select is(public.get_story_terms() -> 'approval_coins', '50'::jsonb, 'versprochen sind 50');
select pg_temp.login('e');
select set_config('t.r', pg_temp.approve('eins', 'c1081000-0000-4000-8000-000000000001')::text, true);
select is(pg_temp.shown(), '[0,0,0]'::jsonb, 'die Redaktion bekommt nichts');
select is(pg_temp.approve('eins', 'c1081000-0000-4000-8000-000000000001'), current_setting('t.r')::jsonb, 'dieselbe Operation noch einmal: dieselbe Quittung');
select throws_ok($$ select pg_temp.approve('eins', p_version => 3) $$, '40001', null, 'eine zweite Freigabe gibt es nicht');
select pg_temp.login('a');
select is(pg_temp.shown(), '[50,0,0]'::jsonb, 'A hat genau 50 Münzen, keine XP und keine Punkte');
select pg_temp.login('e');
select public.transition_submission(current_setting('t.zwei')::uuid, 'reject', 'Nein', 2, gen_random_uuid());
select pg_temp.login('a');
select is(pg_temp.shown(), '[50,0,0]'::jsonb, 'eine abgelehnte Geschichte zahlt nichts');
select pg_temp.login('e');
select pg_temp.approve('drei');
select pg_temp.login('a');
select is(pg_temp.shown(), '[100,0,0]'::jsonb, 'eine zweite Geschichte zahlt wieder');
select pg_temp.login('b');
select is(pg_temp.shown(), '[0,0,0]'::jsonb, 'B bekommt nichts');
reset role;
select is(pg_temp.booked('a'), 100::bigint, 'der Stand ist die Summe des Journals');
select is(pg_temp.booked('e'), 0::bigint, 'im Journal der Redaktion steht nichts');
select results_eq($$ select w.kind, w.coin_delta, c.cause_code, r.version, s.command_actor::text from private.wallet_entries w join private.reward_cause_claims c on c.id = w.cause_claim_id
    join private.reward_cause_versions r on r.id = c.rule_version_id join private.reward_sources s on s.id = c.source_id where s.submission_id = current_setting('t.eins')::uuid $$,
  $$ values ('reward', 50::bigint, 'story_approved', 1::bigint, 'b1081000-0000-4000-8000-00000000000e') $$, 'die Buchung zeigt auf Einreichung, Regel und Freigabe');

-- 2. Alles in einer Transaktion ---------------------------------------------------------
set local role authenticated;
select pg_temp.submitted('vier', 'a');
reset role;
create function pg_temp.kaputt() returns trigger language plpgsql as $$ begin raise exception using errcode = 'P0108', message = 'Konto klemmt'; end $$;
create trigger p108_kaputt before update on app.wallet_balances for each row execute function pg_temp.kaputt();
select set_config('t.facts', count(*)::text, true) from app.facts;
set local role authenticated;
select pg_temp.login('e');
select throws_ok($$ select pg_temp.approve('vier') $$, 'P0108', 'Konto klemmt', 'scheitert die Zahlung, scheitert die Freigabe');
reset role;
select is((select state from app.fact_submissions where id = current_setting('t.vier')::uuid), 'submitted', 'die Geschichte wartet weiter');
select is((select count(*)::text from app.facts), current_setting('t.facts'), 'und kein Fakt ist entstanden');
drop trigger p108_kaputt on app.wallet_balances;

-- 3. Die eigene Geschichte darf man freigeben, sie zahlt aber nichts ------------------------
create function pg_temp.traces(p_name text) returns text language sql as $$
  select concat_ws(' ', (select count(*) from private.reward_sources where submission_id = current_setting('t.' || p_name)::uuid),
    (select count(*) from private.reward_cause_claims c join private.reward_sources s on s.id = c.source_id where s.submission_id = current_setting('t.' || p_name)::uuid),
    (select count(*) from private.wallet_entries w join private.reward_cause_claims c on c.id = w.cause_claim_id join private.reward_sources s on s.id = c.source_id
      where s.submission_id = current_setting('t.' || p_name)::uuid))
$$;
set local role authenticated;
select pg_temp.submitted('eigen', 'e'), pg_temp.submitted('fremd', 'a');
select pg_temp.login('e');
select set_config('t.r', pg_temp.approve('eigen', 'c1081000-0000-4000-8000-0000000000e1')::text, true);
select is(current_setting('t.r')::jsonb #>> '{data,state}', 'approved', 'die Redaktion gibt die eigene Geschichte frei');
select is((select is_mine from public.facts where id = (current_setting('t.r')::jsonb #>> '{data,fact_id}')::bigint), true, 'und sie ist erschienen');
select is(pg_temp.shown(), '[0,0,0]'::jsonb, 'bezahlt wird sie nicht');
select is(pg_temp.approve('eigen', 'c1081000-0000-4000-8000-0000000000e1'), current_setting('t.r')::jsonb, 'dieselbe Operation noch einmal: dieselbe Quittung');
select is(pg_temp.shown(), '[0,0,0]'::jsonb, 'und weiter keine Münzen');
reset role;
select is(pg_temp.traces('eigen'), '0 0 0', 'keine Quelle, kein Anspruch, keine Buchung');
select is(pg_temp.booked('e'), 0::bigint, 'das Journal der Redaktion bleibt leer');
select is((select count(*) from private.command_receipts where operation_id = 'c1081000-0000-4000-8000-0000000000e1'), 1::bigint, 'nur die Quittung der Freigabe ist da');
-- Auch nicht an pay_story_reward vorbei: mit echter Quittung und als Laufzeitrolle.
set local role fact_runtime;
select throws_ok(format($$ insert into private.reward_sources (cause_code, source_kind, submission_id, command_name, command_actor, command_operation)
  values ('story_approved', 'submission', %L, 'approve_new_fact_submission', 'b1081000-0000-4000-8000-00000000000e', 'c1081000-0000-4000-8000-0000000000e1') $$, current_setting('t.eigen')),
  '23514', 'source must match the approval of this submission', 'eine eigene Freigabe ist auf keinem Weg ein Anlass');
reset role;
set local role authenticated;
select pg_temp.approve('fremd');
select pg_temp.login('a');
select is(pg_temp.shown(), '[150,0,0]'::jsonb, 'die Geschichte einer anderen Person zahlt weiter 50');
reset role;
select is(pg_temp.traces('fremd'), '1 1 1', 'mit genau einer Quelle, einem Anspruch und einer Buchung');
select is(pg_temp.booked('a'), 150::bigint, 'und der Stand ist die Summe des Journals');

-- 4. Eine neue Regel gilt für neue Freigaben, null schaltet aus -----------------------------
select is(private.configure_story_reward_rule(20, 1, 'Test', 'c1081000-0000-4000-8000-000000000002') ->> 'config_version', '2', 'der Eigentümer setzt 20');
select is(private.configure_story_reward_rule(20, 1, 'Test', 'c1081000-0000-4000-8000-000000000002') ->> 'config_version', '2', 'die Wiederholung ändert nichts');
select throws_ok($$ select private.configure_story_reward_rule(30, 1, 'Test', 'c1081000-0000-4000-8000-000000000002') $$, '22023', null, 'dieselbe Operation mit anderem Betrag nicht');
select throws_ok($$ select private.configure_story_reward_rule(30, 1, 'Test', gen_random_uuid()) $$, '40001', null, 'veraltete Fassung nicht');
select throws_ok($$ select private.configure_story_reward_rule(-1, 2, 'Test', gen_random_uuid()) $$, '22023', null, 'nichts Negatives');
set local role authenticated;
select pg_temp.login('e');
select pg_temp.approve('vier');
select pg_temp.login('a');
select is(pg_temp.shown(), '[170,0,0]'::jsonb, 'die neue Freigabe zahlt 20, die alten bleiben bei 50');
reset role;
select private.configure_story_reward_rule(0, 2, 'Pause', gen_random_uuid());
set local role authenticated;
select pg_temp.submitted('fuenf', 'a');
select is(public.get_story_terms() -> 'approval_coins', '0'::jsonb, 'ausgeschaltet verspricht der Server nichts');
select pg_temp.login('e');
select is(pg_temp.approve('fuenf') #>> '{data,state}', 'approved', 'freigeben geht weiter');
select pg_temp.login('a');
select is(pg_temp.shown(), '[170,0,0]'::jsonb, 'nur eben ohne Münzen');
reset role;
select private.configure_story_reward_rule(50, 3, 'Weiter', gen_random_uuid());

-- 5. Niemand kommt am Weg vorbei ------------------------------------------------------------
-- Als Laufzeitrolle, also mit dem Höchsten, was eine Server-Funktion darf.
set local role authenticated;
select pg_temp.submitted('sechs', 'b'), pg_temp.login('e');
reset role;
set local role fact_runtime;
select throws_ok(format($$ insert into private.reward_sources (cause_code, source_kind, submission_id, command_name, command_actor, command_operation)
  values ('story_approved', 'submission', %L, 'approve_new_fact_submission', 'b1081000-0000-4000-8000-00000000000e', 'c1081000-0000-4000-8000-000000000001') $$, current_setting('t.sechs')),
  '23514', 'source must match the approval of this submission', 'eine nur eingereichte Geschichte ist kein Anlass');
select throws_ok(format($$ insert into private.reward_sources (cause_code, source_kind, submission_id, command_name, command_actor, command_operation)
  values ('story_approved', 'submission', %L, 'approve_new_fact_submission', 'b1081000-0000-4000-8000-00000000000e', 'c1081000-0000-4000-8000-000000000001') $$, current_setting('t.eins')),
  '23505', null, 'dieselbe Freigabe zählt kein zweites Mal');
select throws_ok($$ insert into private.reward_cause_claims (user_id, cause_code, source_id, rule_version_id)
  select 'b1081000-0000-4000-8000-00000000000e', 'story_approved', s.id, c.rule_version_id from private.reward_sources s, private.reward_cause_current c
   where s.submission_id = current_setting('t.eins')::uuid and c.cause_code = 'story_approved' $$, '23514', 'claim must belong to the author of the story', 'die Redaktion schreibt sich den Anspruch nicht selbst zu');
select throws_ok($$ insert into private.wallet_entries (user_id, kind, source_key, cause_claim_id, coin_delta)
  select user_id, 'reward', 'p108:mehr', id, 5000 from private.reward_cause_claims where cause_code = 'story_approved' limit 1 $$, '23514', 'journal amount must match the claimed rule', 'der Betrag kommt aus der Regel');
select throws_ok($$ insert into private.progress_entries (user_id, cause_claim_id, xp_delta, score_delta)
  select user_id, id, 5, 5 from private.reward_cause_claims where cause_code = 'story_approved' limit 1 $$, '0A000', 'generic reward journal writer not activated', 'XP und Punkte gibt es dafür nicht');
select throws_ok($$ insert into private.wallet_entries (user_id, kind, source_key, coin_delta, reason) values ('b1081000-0000-4000-8000-00000000000a', 'adjustment', 'p108:frei', 5, 'x') $$, '42501', null, 'freie Buchungen für andere bleiben zu');
select throws_ok($$ insert into app.wallet_balances (user_id, coin_balance) values ('b1081000-0000-4000-8000-00000000000b', 5) $$, '42501', null, 'das Guthaben einer Person ohne freigegebene Geschichte auch');
reset role;
select pg_temp.login('b');
set local role fact_runtime;
select is((select count(*) from app.wallet_balances), 0::bigint, 'B sieht auch auf diesem Weg kein fremdes Guthaben');
select is((select count(*) from private.reward_cause_claims), 0::bigint, 'und keinen fremden Anspruch');
reset role;
select throws_ok($$ insert into private.reward_causes (code, source_kind, command_name, description, enabled)
  values ('p108_bonus', 'submission', 'approve_new_fact_submission', 'x', true) $$, '23514', null, 'andere Anlässe für Einreichungen bleiben gesperrt');
set local role authenticated;
select throws_ok($$ select private.configure_story_reward_rule(9999, 4, 'x', gen_random_uuid()) $$, '42501', null, 'kein Konto stellt den Betrag');
select throws_ok($$ select * from private.reward_cause_claims $$, '42501', null, 'die Ansprüche bleiben zu');
reset role;

-- 6. Keine Verfasserin mehr ----------------------------------------------------------------------
-- Den Löschweg gibt es noch nicht (P79). Nachgestellt: die Einreichung ist entkoppelt.
set constraints all immediate;
alter table app.fact_submissions alter column author_id drop not null;
update app.fact_submissions set author_id = null where id = current_setting('t.sechs')::uuid;
set local role authenticated;
select pg_temp.login('e');
select is(pg_temp.approve('sechs') #>> '{data,state}', 'approved', 'die Geschichte einer gelöschten Person lässt sich freigeben');
reset role;
select is((select count(*) from private.reward_sources where submission_id = current_setting('t.sechs')::uuid), 0::bigint, 'bezahlt wird niemand');
select is(pg_temp.booked('b'), 0::bigint, 'auch nicht das alte Konto');
select is_empty($$ select user_id from app.wallet_balances b full join (select user_id, sum(coin_delta) coins from private.wallet_entries group by 1) j using (user_id)
  where coalesce(b.coin_balance, 0) <> coalesce(j.coins, 0) $$, 'jedes Guthaben ist die Summe seines Journals');

-- 7. Rechte ------------------------------------------------------------------------------------------
select is_empty($$ select p.oid::regprocedure, r from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r where p.pronamespace = 'private'::regnamespace
  and p.proname in ('configure_story_reward_rule', 'pay_story_reward', 'guard_story_journal', 'is_story_claim', 'approved_story_of') and has_function_privilege(r, p.oid, 'execute') $$, 'nichts davon ruft jemand von außen auf');

select * from finish();
rollback;
