-- Gesperrte Namen (P121, E-695): niemand heißt wie die Redaktion oder die App.
-- Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

create function pg_temp.try(p_sql text) returns text language plpgsql as $$
begin execute p_sql; return 'ok'; exception when others then return sqlstate; end $$;
-- Welche der Namen check_username sperrt, der Weg der App beim Tippen.
create function pg_temp.blocked(p_names text[]) returns text[] language sql as $$
  select coalesce(array_agg(n order by o), '{}') from unnest(p_names) with ordinality u(n, o)
   where pg_temp.try(format('select public.check_username(%L)', n)) = '23514'
$$;

select is(pg_temp.blocked(array['redaktion', 'redaktion_muc', 'die_redaktion', 'r3daktion', 'redakteurin']),
  array['redaktion', 'redaktion_muc', 'die_redaktion', 'r3daktion', 'redakteurin'], 'Redaktion in jeder Form');
select is(pg_temp.blocked(array['editor', 'fact_editor', 'editorial', 'moderation', 'moderation_1']),
  array['editor', 'fact_editor', 'editorial', 'moderation', 'moderation_1'], 'dasselbe auf Englisch, und die Moderation');
select is(pg_temp.blocked(array['fact', 'FACT', 'f_a_c_t', 'fact1', 'f4ct', 'fact_app', 'factapp', 'factapp_de', 'factcityguide']),
  array['fact', 'FACT', 'f_a_c_t', 'fact1', 'f4ct', 'fact_app', 'factapp', 'factapp_de', 'factcityguide'], 'der Name der App');
select is(pg_temp.blocked(array['facts4me', 'artifact', 'factory_girl', 'max_1', 'reda', 'appfan', 'editha']),
  '{}'::text[], 'was nur so ähnlich klingt, bleibt frei');

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
values ('00000000-0000-0000-0000-000000000000', 'e6950000-0000-4000-8000-00000000000a', 'authenticated', 'authenticated', 'e695-a@test.local', now(), now(), false, '{}', '{}'),
       ('00000000-0000-0000-0000-000000000000', 'e6950000-0000-4000-8000-00000000000b', 'authenticated', 'authenticated', 'e695-b@test.local', now(), now(), false, '{}', '{}');
-- Annas Name stammt aus der Zeit vor der Liste.
delete from private.username_blocked_terms where term = 'redaktion';
update app.profiles set username = 'redaktion_e695' where id = 'e6950000-0000-4000-8000-00000000000a';
insert into private.username_blocked_terms (term) values ('redaktion');

update app.profiles set updated_at = now() where id = 'e6950000-0000-4000-8000-00000000000a';
select is((select username from app.profiles where id = 'e6950000-0000-4000-8000-00000000000a'), 'redaktion_e695', 'ein vergebener Name bleibt');

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"e6950000-0000-4000-8000-00000000000b","role":"authenticated","is_anonymous":false}', true);
select is(pg_temp.try($$ select public.set_username('redaktion', 1, gen_random_uuid()) $$), '23514', 'das Speichern sperrt ihn auch');
select is(public.set_username('e695_bea', 1, gen_random_uuid()) #>> '{data,username}', 'e695_bea', 'ein anderer Name geht');
reset role;

select * from finish();
rollback;
