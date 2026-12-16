-- Rätsel ohne Lösungen, Sprachregeln, Benutzername, Rangliste, Redaktion.
--
-- Braucht einen veröffentlichten Fakt mit Rätsel, ohne italienischen Text; den
-- liefert der Seed. Deutsch und Englisch hat jeder veröffentlichte Fakt (E8),
-- was bei einer fehlenden Sprache passiert, zeigt deshalb Italienisch.

begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
values
  ('00000000-0000-0000-0000-000000000000',
   '33333333-3333-4333-8333-333333333333', 'authenticated', 'authenticated',
   'c@test.local', now(), now(), false, '{}', '{}'),
  ('00000000-0000-0000-0000-000000000000',
   '44444444-4444-4444-8444-444444444444', 'authenticated', 'authenticated',
   'd@test.local', now(), now(), false, '{}', '{}');

-- Ein Fakt mit Rätsel und ohne italienischen Text.
select set_config('t.fact', f.id::text, true)
  from app.facts f
 where f.status = 'published'
   and exists (select 1 from app.puzzles p where p.fact_id = f.id
                and p.current_version_id is not null)
   and not exists (select 1 from app.fact_texts t where t.fact_id = f.id
                    and t.language_code = 'it')
 order by f.id
 limit 1;

-- Ein Entwurf, den niemand sehen darf.
insert into app.facts (city_id, category_id, location, quality_score, origin,
  default_language)
select city_id, category_id, location, 2, 'editorial', 'de'
  from app.facts where id = current_setting('t.fact')::bigint
returning set_config('t.draft', id::text, true);

set local role anon;

select ok(
  jsonb_array_length(public.get_fact_puzzles(current_setting('t.fact')::bigint, 'de')) > 0,
  'anon bekommt die Rätsel eines veröffentlichten Fakts'
);
select ok(
  public.get_fact_puzzles(current_setting('t.fact')::bigint, 'de')::text
    !~ '(accepted_texts|expected_number|correct_choice_id|explanation)',
  'die Rätselantwort enthält keine Lösung und keine Erklärung'
);
select is(
  public.get_fact_puzzles(current_setting('t.fact')::bigint, 'it'),
  '[]'::jsonb,
  'ohne italienischen Rätseltext gibt es auf Italienisch kein Rätsel'
);
select throws_ok(
  $$ select * from private.puzzle_solutions $$,
  '42501', null, 'anon liest keine Lösungen'
);
select is(
  (select count(*) from public.facts
    where id = current_setting('t.draft')::bigint),
  0::bigint, 'ein Entwurf erscheint nicht in public.facts'
);
select is(
  public.get_fact_text(current_setting('t.fact')::bigint, 'it') ->> 'is_language_fallback',
  'true', 'fehlt Italienisch, kommt Deutsch mit Fallback-Kennzeichen'
);
select throws_ok(
  $$ select public.check_username('ab') $$,
  '22023', null, 'check_username lehnt zwei Zeichen ab'
);
select throws_ok(
  $$ select public.get_leaderboard(0) $$,
  '22023', null, 'Rangliste mit Grenze 0 wird abgelehnt'
);
select throws_ok(
  $$ select public.get_leaderboard(101) $$,
  '22023', null, 'Rangliste mit Grenze 101 wird abgelehnt'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated","is_anonymous":false}', true);

select throws_ok(
  $$ select * from private.puzzle_hints $$,
  '42501', null, 'authenticated liest keine Hinweise direkt'
);
select throws_ok(
  $$ select public.set_username('Ab', 1, gen_random_uuid()) $$,
  '22023', null, 'set_username lehnt zwei Zeichen ab'
);
select is(
  public.set_username('Max_1', 1, gen_random_uuid()) #>> '{data,username}',
  'max_1', 'set_username speichert klein geschrieben'
);
select throws_ok(
  $$ select public.set_username('max_2', 2, gen_random_uuid()) $$,
  '55000', null, 'der Benutzername lässt sich nicht ändern'
);
select ok(
  public.get_leaderboard(10)::text !~ '"user_id"',
  'die Rangliste verrät keine Nutzer-ID'
);
select throws_ok(
  $$ select public.publish_fact(current_setting('t.draft')::bigint, 1, 'test',
       gen_random_uuid()) $$,
  '42501', null, 'ohne Redaktionsrolle wird nichts veröffentlicht'
);

select set_config('request.jwt.claims',
  '{"sub":"44444444-4444-4444-8444-444444444444","role":"authenticated","is_anonymous":false}', true);
select throws_ok(
  $$ select public.set_username('MAX_1', 1, gen_random_uuid()) $$,
  '23505', null, 'ein vergebener Name ist für alle Schreibweisen belegt'
);
select ok(
  public.check_username('max_1'),
  'check_username meldet den vergebenen Namen'
);

reset role;
select * from finish();
rollback;
