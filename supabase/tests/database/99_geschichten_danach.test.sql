-- Was nach dem Abschicken einer Geschichte geschieht (P121, E-652 bis E-658):
-- die Warteschlange der Redaktion, das Herunternehmen, die Quelle der Person, die
-- Grenzen beim Einreichen, die Entfernung zur Stadt und der Meldegrund „stimmt
-- nicht“. Vertrag: docs/rebuild/p121-geschichten-danach.md. Alles verschwindet mit
-- dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(79);

insert into auth.users (instance_id, id, aud, role, email, created_at,
  updated_at, is_anonymous, raw_app_meta_data, raw_user_meta_data)
select '00000000-0000-0000-0000-000000000000', id::uuid, 'authenticated',
  'authenticated', mail, now(), now(), false, '{}', '{}'
  from (values ('b1210000-0000-4000-8000-00000000000a', 'p121-a@test.local'),
               ('b1210000-0000-4000-8000-00000000000b', 'p121-b@test.local'),
               ('b1210000-0000-4000-8000-00000000000c', 'p121-m@test.local'),
               ('b1210000-0000-4000-8000-00000000000e', 'p121-e@test.local')) u(id, mail);
insert into private.user_roles (user_id, role, granted_by)
values ('b1210000-0000-4000-8000-00000000000e', 'editor', 'b1210000-0000-4000-8000-00000000000e'),
       ('b1210000-0000-4000-8000-00000000000c', 'moderator', 'b1210000-0000-4000-8000-00000000000e');
update app.profiles set username = 'erzaehlerin121' where id = 'b1210000-0000-4000-8000-00000000000a';
select set_config('t.handle', (select public_handle::text from app.profiles where id = 'b1210000-0000-4000-8000-00000000000a'), true);

create function pg_temp.login(p_tag text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('sub', 'b1210000-0000-4000-8000-00000000000' || p_tag,
    'role', 'authenticated', 'is_anonymous', false)::text, true)
$$;
create function pg_temp.id(p_name text) returns uuid language sql as $$ select current_setting('t.' || p_name)::uuid $$;
create function pg_temp.city(p_slug text) returns text language sql as $$ select id::text from app.cities where slug = p_slug $$;
-- So schickt die App eine Geschichte: eine Sprache, eine Quelle, 80 Zeichen Text.
create function pg_temp.payload(p_title text default 'Der Brunnen', p_body text default repeat('Er läuft. ', 9)) returns jsonb language sql as $$
  select jsonb_build_object('city_id', pg_temp.city('goettingen'), 'category_id', 'hist', 'latitude', 51.5351, 'longitude', 9.9398,
    'texts', jsonb_build_array(jsonb_build_object('language_code', 'de', 'title', p_title, 'body', p_body)),
    'sources', '[{"position":1,"citation":"Meine Oma, 1962"}]'::jsonb)
$$;
create function pg_temp.sent(p_name text, p_payload jsonb) returns text language plpgsql as $$
declare r jsonb := public.save_submission(null, null, null, p_payload, 0, gen_random_uuid());
begin
  perform set_config('t.' || p_name, r #>> '{data,submission_id}', true);
  return public.transition_submission(pg_temp.id(p_name), 'submit', null, 1, gen_random_uuid()) #>> '{data,state}';
end $$;
create function pg_temp.queue(p_limit integer default 50) returns jsonb language sql as $$ select public.list_open_submissions(null, null, p_limit) $$;
create function pg_temp.queued(p_name text) returns jsonb language sql as $$
  select i from jsonb_array_elements(pg_temp.queue() -> 'items') i where i ->> 'id' = pg_temp.id(p_name)::text
$$;
create function pg_temp.mine(p_name text) returns jsonb language sql as $$
  select i from jsonb_array_elements(public.list_my_submissions(null, null, 50) -> 'items') i where i ->> 'id' = pg_temp.id(p_name)::text
$$;
create function pg_temp.approve(p_name text, p_fixes jsonb default null, p_en jsonb default null) returns bigint language sql as $$
  select (public.approve_new_fact_submission(pg_temp.id(p_name), 2, 2::smallint,
    jsonb_build_array(coalesce(p_en, '{"language_code":"en","title":"The fountain","body":"It runs."}'::jsonb)), p_fixes, 'Schön erzählt', gen_random_uuid()) #>> '{data,fact_id}')::bigint
$$;
create function pg_temp.quelle(p_fact bigint, p_language text) returns text language sql as $$
  select coalesce(case p_language when 'de' then quelle else _i18n #>> '{en,quelle}' end, '-') from public.facts where id = p_fact
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- 1. Wer die Warteschlange liest ---------------------------------------------------------
select ok(not has_function_privilege('anon', 'public.list_open_submissions(timestamptz,uuid,integer)', 'execute'), 'Gäste dürfen die Liste nicht aufrufen');
select ok(not has_function_privilege('service_role', 'public.list_open_submissions(timestamptz,uuid,integer)', 'execute'), 'service_role auch nicht');
select ok(not has_table_privilege('authenticated', 'private.submission_rules', 'select'), 'die Regeltabelle liest keine API-Rolle');
select ok(not has_table_privilege('authenticated', 'private.audit_log', 'select'), 'das Protokoll weiterhin auch nicht');
set local role authenticated;
select pg_temp.login('a');
select is(pg_temp.sent('eins', pg_temp.payload() || '{"show_author_name":true,"place_name":"Am Gänseliesel"}'), 'submitted', 'eine Geschichte wie aus der App geht hinaus');
select throws_ok($$ select pg_temp.queue() $$, '42501', 'editor role required', 'die Verfasserin liest die Warteschlange nicht');
select pg_temp.login('c');
select throws_ok($$ select pg_temp.queue() $$, '42501', 'editor role required', 'Moderation allein auch nicht');
select pg_temp.login('e');
select lives_ok($$ select pg_temp.queue() $$, 'die Redaktion schon');

-- 2. Was darin steht ---------------------------------------------------------------------
select is(pg_temp.queued('eins') #>> '{texts,0,title}', 'Der Brunnen', 'der Titel');
select is(pg_temp.queued('eins') #>> '{texts,0,body}', repeat('Er läuft. ', 9), 'der ganze Text');
select is(pg_temp.queued('eins') #>> '{texts,0,language_code}', 'de', 'die Sprache');
select is(pg_temp.queued('eins') #>> '{sources,0,citation}', 'Meine Oma, 1962', 'die Quelle');
select is(pg_temp.queued('eins') ->> 'category_id', 'hist', 'die Kategorie');
select is(pg_temp.queued('eins') ->> 'version', '2', 'die Fassung für die Entscheidung');
select is(pg_temp.queued('eins') ->> 'place_name', 'Am Gänseliesel', 'der Name des Ortes');
select is(pg_temp.queued('eins') #>> '{city,slug}', 'goettingen', 'die Stadt');
select ok((pg_temp.queued('eins') #>> '{city,distance_m}')::integer < 50, 'und wie weit ihre Mitte weg ist');
select is(pg_temp.queued('eins') #>> '{city,within_reach}', 'true', 'und dass die Stadt passt');
select is(pg_temp.queued('eins') ->> 'show_author_name', 'true', 'der Name soll dabeistehen');
select is(pg_temp.queued('eins') ->> 'author_name', 'erzaehlerin121', 'dann steht er auch hier');
select is(pg_temp.queued('eins') ->> 'is_mine', 'false', 'die Geschichte einer anderen');
select ok((pg_temp.queued('eins') ->> 'submitted_at')::timestamptz <= clock_timestamp(), 'seit wann sie wartet');
select unalike(pg_temp.queue()::text, '%@test.local%', 'keine E-Mail-Adresse');
select unalike(pg_temp.queue()::text, '%b1210000-0000-4000-8000-00000000000a%', 'und keine Kontokennung');

select pg_temp.login('b');
select is(pg_temp.sent('fern', pg_temp.payload('Rosenheim') || jsonb_build_object('latitude', 47.8564, 'longitude', 12.1289, 'city_id', pg_temp.city('muenchen'))), 'submitted', 'eine aus Rosenheim, als München eingereicht');
select is(pg_temp.sent('ohne', (pg_temp.payload('Ohne Stadt') || jsonb_build_object('latitude', 53.55, 'longitude', 9.99)) - 'city_id'), 'submitted', 'eine ohne Stadt');
select is(pg_temp.sent('krumm', pg_temp.payload('Krumm') || '{"city_id":"keine","latitude":"hier","category_id":7,"sources":"nein"}'), 'submitted', 'eine mit unlesbaren Angaben');
select pg_temp.login('e');
select is(pg_temp.queued('fern') ->> 'author_name', null, 'ohne Zustimmung steht kein Name da');
select is(pg_temp.queued('fern') ->> 'show_author_name', 'false', 'sondern dass er fehlen soll');
select is(pg_temp.queued('fern') #>> '{city,within_reach}', 'false', 'Rosenheim liegt nicht bei München');
select is(pg_temp.queued('ohne') -> 'city', 'null'::jsonb, 'keine Stadt heißt null');
select is(pg_temp.queued('ohne') #>> '{nearest_city,slug}', 'goettingen', 'dann hilft die nächste');
select ok((pg_temp.queued('ohne') #>> '{nearest_city,distance_m}')::integer between 200000 and 260000, 'mit ihrer Entfernung');
select is(pg_temp.queued('krumm') -> 'city', 'null'::jsonb, 'Unlesbares bricht die Liste nicht');
select is(pg_temp.queued('krumm') -> 'nearest_stories', '[]'::jsonb, 'ohne Ort keine Nachbarn');
select is(pg_temp.queued('krumm') -> 'sources', '[]'::jsonb, 'und ohne Liste keine Quellen');

-- Seiten: die älteste zuerst.
select set_config('t.seite', pg_temp.queue(2)::text, true);
select is(jsonb_array_length(current_setting('t.seite')::jsonb -> 'items'), 2, 'eine Seite ist so lang wie bestellt');
select is(current_setting('t.seite')::jsonb #>> '{items,0,id}', pg_temp.id('eins')::text, 'die älteste steht vorn');
select is((select string_agg(i ->> 'id', ',') from jsonb_array_elements(public.list_open_submissions((current_setting('t.seite')::jsonb #>> '{next_cursor,submitted_at}')::timestamptz, (current_setting('t.seite')::jsonb #>> '{next_cursor,id}')::uuid, 50) -> 'items') i),
  pg_temp.id('ohne') || ',' || pg_temp.id('krumm'), 'die zweite Seite schließt genau an');
select lives_ok($$ select public.list_open_submissions() $$, 'die erste Seite braucht keine Angaben');
select throws_ok($$ select public.list_open_submissions(now(), null, 10) $$, '22023', 'complete submission cursor required', 'ein halber Zeiger gilt nicht');
select throws_ok($$ select pg_temp.queue(51) $$, '22023', 'submission page limit 1-50 required', 'höchstens 50 je Seite');

-- 3. Die Quelle der Person steht an der Geschichte -----------------------------------------
select set_config('t.f1', pg_temp.approve('eins')::text, true);
select is(pg_temp.quelle(current_setting('t.f1')::bigint, 'de'), 'Meine Oma, 1962', 'die eigene Quelle steht an der Geschichte');
select is(pg_temp.quelle(current_setting('t.f1')::bigint, 'en'), 'Meine Oma, 1962', 'auch an der Übersetzung');
select is(pg_temp.queued('eins'), null, 'nach der Freigabe ist sie nicht mehr offen');
select pg_temp.login('b');
select pg_temp.sent('zwei', pg_temp.payload('Zwei'));
select pg_temp.sent('drei', pg_temp.payload('Drei'));
select pg_temp.login('e');
select is(pg_temp.queued('zwei') #>> '{nearest_stories,0,title}', 'Der Brunnen', 'die nächste Geschichte mit Titel');
select is(pg_temp.queued('zwei') #>> '{nearest_stories,0,distance_m}', '0', 'und Entfernung');
select is(pg_temp.quelle(pg_temp.approve('zwei', '{"texts":[{"language_code":"de","source_display":"Erzählt von einer Anwohnerin"}]}'), 'en'), 'Erzählt von einer Anwohnerin', 'die Redaktion kann sie ändern, dann gilt das überall');
select is(pg_temp.quelle(pg_temp.approve('drei', '{"texts":[{"language_code":"de","source_display":null}]}'), 'de'), '-', 'oder weglassen');

-- 4. Zu weit weg von der Stadt -------------------------------------------------------------
select throws_ok($$ select pg_temp.approve('fern') $$, '22023', 'story is too far away from the city', 'Rosenheim wird nicht zu München');
select throws_ok(format($$ select pg_temp.approve('ohne', '{"city_id":"%s"}') $$, pg_temp.city('goettingen')), '22023', 'story is too far away from the city', 'auch nicht über die Redaktion');
select is(pg_temp.queued('fern') ->> 'version', '2', 'sie bleibt offen und unverändert');

-- 5. Heruntergenommen ----------------------------------------------------------------------
select pg_temp.login('a');
select is(pg_temp.mine('eins') -> 'taken_down', 'null'::jsonb, 'solange sie auf der Karte steht, nichts');
select is(public.get_my_submission(pg_temp.id('eins')) #>> '{published,texts,0,source_display}', 'Meine Oma, 1962', 'die erschienene Fassung ist zu lesen');
select is(public.get_my_submission(pg_temp.id('eins')) #>> '{published,category_id}', 'hist', 'mit ihrer Kategorie');
select pg_temp.login('e');
select public.archive_fact(current_setting('t.f1')::bigint, 2, 'Das Haus ist privat.', gen_random_uuid());
select pg_temp.login('a');
select is(pg_temp.mine('eins') ->> 'state', 'approved', 'der Zustand bleibt, damit alte Apps die Liste lesen');
select is(pg_temp.mine('eins') #>> '{taken_down,reason}', 'Das Haus ist privat.', 'aber der Grund steht dabei');
select ok((pg_temp.mine('eins') #>> '{taken_down,at}')::timestamptz <= clock_timestamp(), 'und wann');
select is(public.get_my_submission(pg_temp.id('eins')) -> 'taken_down', pg_temp.mine('eins') -> 'taken_down', 'die Geschichte selbst sagt dasselbe');
select pg_temp.login('b');
select throws_ok(format($$ select public.get_my_submission(%L) $$, pg_temp.id('eins')), '42501', 'submission not accessible', 'eine fremde liest den Grund nicht');

-- 6. Eine Überarbeitung nennt die Fassung davor ----------------------------------------------
select pg_temp.login('e');
select public.transition_submission(pg_temp.id('ohne'), 'reject', 'Welches Haus ist das?', 2, gen_random_uuid());
select pg_temp.login('b');
select pg_temp.sent('neu', pg_temp.payload('Neu erzählt') || jsonb_build_object('revises_submission_id', pg_temp.id('ohne')));
select pg_temp.login('e');
select is(pg_temp.queued('neu') #>> '{revises,reason}', 'Welches Haus ist das?', 'der Grund von damals');
select is(pg_temp.queued('neu') #>> '{revises,title}', 'Ohne Stadt', 'und wie sie hieß');
select is(pg_temp.queued('zwei'), null, 'erledigte kommen nicht zurück');

-- 7. Längen --------------------------------------------------------------------------------
select pg_temp.login('a');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload(p_body => repeat('a', 79))) $$, '23514', 'story text too short', '79 Zeichen sind zu wenig');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload(p_body => repeat('a', 79) || repeat(E' \n', 40))) $$, '23514', 'story text too short', 'Leerraum am Rand zählt nicht');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload(p_title => ' ')) $$, '23514', 'story title missing', 'ohne Titel nicht');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload(p_title => repeat('a', 121))) $$, '22023', 'story title too long', '121 Zeichen Titel sind zu viel');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload(p_body => repeat('a', 10001))) $$, '22023', 'story text too long', '10001 Zeichen Text auch');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload() - 'texts') $$, '23514', 'story text too short', 'und ohne Text geht nichts');
select throws_ok($$ select pg_temp.sent('x', pg_temp.payload() || '{"place_name":5}') $$, '22023', 'place_name must be text of at most 200 characters', 'der Ortsname ist Text');

-- 8. Zehn am Tag ---------------------------------------------------------------------------
-- a hat eine geschickt. Zurückziehen macht keinen Platz frei.
select lives_ok($$ do $b$ begin for i in 2..10 loop perform pg_temp.sent('n' || i, pg_temp.payload('Nummer ' || i)); perform public.transition_submission(pg_temp.id('n' || i), 'withdraw', null, 2, gen_random_uuid()); end loop; end $b$ $$, 'zehn am Tag gehen');
select throws_ok($$ select pg_temp.sent('elf', pg_temp.payload('Elf')) $$, '54000', 'submission limit reached', 'die elfte nicht, auch nach dem Zurückziehen');
select lives_ok($$ select public.save_submission(null, null, null, pg_temp.payload('Elf'), 0, gen_random_uuid()) $$, 'als Entwurf liegt sie trotzdem auf dem Server');
select throws_ok($$ select private.configure_submission_rules(1, 1, 1, 1, 1, 1, 'x') $$, '42501', null, 'die Regel ändert keine API-Rolle');
reset role;
select is(private.configure_submission_rules(11, 80, 10000, 120, 30000, 1, 'Test'), 2::bigint, 'die Redaktionsleitung ändert sie als neue Fassung');
select throws_ok($$ select private.configure_submission_rules(12, 80, 10000, 120, 30000, 1, 'Test') $$, '40001', 'submission rule version conflict', 'mit veralteter Fassung nicht');
set local role authenticated;
select lives_ok($$ select pg_temp.sent('elf', pg_temp.payload('Elf')) $$, 'danach geht die elfte');

-- 9. Das stimmt nicht --------------------------------------------------------------------------
select set_config('t.f2', (select min(id) from public.facts where titel = 'Zwei')::text, true);
select is(public.report_content('fact', current_setting('t.f2'), 'incorrect', null, gen_random_uuid()) #>> '{data,duplicate}', 'false', 'eine Geschichte lässt sich als falsch melden');
select pg_temp.login('b');
select throws_ok($$ select public.report_content('player', current_setting('t.handle'), 'incorrect', null, gen_random_uuid()) $$, '23514', null, 'eine Person nicht');

select * from finish();
rollback;
