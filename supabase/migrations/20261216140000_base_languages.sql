begin;
-- 018 (P16, P76, P91): jede Sprache der App ist Pflicht, und kein Fragetext
-- verrät die Lösung. Einzelheiten: docs/rebuild/p16-englisch.md und
-- docs/rebuild/p91-einspielbarer-stand.md.
--
-- Die Regel (J75, Janek 21.12.2026, endgültig): jeder Fakt, jedes Rätsel und
-- jeder Hinweis gibt es in jeder Sprache der App, heute Deutsch und Englisch.
-- Keine Ausnahme, kein deutscher Rückfall.
--
-- Bis P91 prüften das zwei eigene Trigger zusätzlich zu validate_fact und
-- validate_puzzle. Dairen wollte eine Regel an einer Stelle statt Trigger plus
-- Funktion (PR #72, D11). Weil diese Datei nie live war, ist sie an Ort und
-- Stelle umgeschrieben: private.app_languages() nennt die Sprachen, und die
-- beiden Prüfungen aus 20261021225158 fragen sie. Beide laufen auf jedem Weg
-- zur Veröffentlichung (publish_fact, publish_puzzle,
-- approve_new_fact_submission und direktes SQL über guard_fact und
-- guard_puzzle_version). Eine neue Sprache der App ist eine Zeile hier.
--
-- Dazu P76 (D9, E-101): validate_puzzle lehnt Fragen mit einem bekannten
-- Lösungsmarker ab. Ob eine freie Frage ihre Lösung anders verrät, kann keine
-- Prüfung sehen; das bleibt Sache der Redaktion.

-- Die Sprachen der App. Gehört postgres, damit vertrauenswürdiges SQL und Tests
-- sie lesen können; ausführen darf sonst nur die Laufzeitrolle.
create function private.app_languages() returns text[] language sql immutable security invoker set search_path='' as $$
 select array['de','en']::text[]
$$;
-- Marker, mit denen der Altbestand die Lösung an die Frage hängt
-- („→ ANTWORT_KURZ: 4“), dazu die englischen Formen. Nur mit Doppelpunkt,
-- damit eine Frage wie „Is the short answer …?“ durchgeht.
create function private.puzzle_question_has_solution_marker(p_question text) returns boolean language sql immutable security invoker set search_path='' as $$
 select coalesce(p_question ~* '(antwort[ _-]?kurz|short[ _-]?answer|answer[ _-]?short)\s*:',false)
$$;
revoke execute on function private.app_languages(),private.puzzle_question_has_solution_marker(text) from public,anon,authenticated,service_role;
grant execute on function private.app_languages(),private.puzzle_question_has_solution_marker(text) to fact_runtime;

-- Veröffentlichtes ist unveränderlich, ein fehlender Text ließe sich also nie
-- nachtragen und eine verratene Lösung nie entfernen. Gibt es so einen Bestand,
-- muss ihn vorher jemand ansehen. Die Produktion hat heute keinen.
do $$ begin
 if exists(select 1 from app.facts f cross join unnest(private.app_languages()) l where f.status='published'
   and not exists(select 1 from app.fact_texts t where t.fact_id=f.id and t.language_code=l and t.translation_status='approved'))
 or exists(select 1 from app.puzzles p cross join unnest(private.app_languages()) l where p.current_version_id is not null and p.archived_at is null
   and not exists(select 1 from app.puzzle_texts t where t.puzzle_version_id=p.current_version_id and t.language_code=l))
 or exists(select 1 from app.puzzles p join app.puzzle_texts t on t.puzzle_version_id=p.current_version_id
   where p.archived_at is null and private.puzzle_question_has_solution_marker(t.question)) then
  raise exception 'published content misses an app language or shows its solution; archive it before this migration';
 end if;
end $$;

-- Beide Prüfungen gehören fact_runtime (20261021225158). Die Rümpfe sind die von
-- dort; neu sind nur die markierten Stellen.
grant create on schema private to fact_runtime;
set local role fact_runtime;
create or replace function private.validate_fact(p_fact bigint) returns void language plpgsql security definer set search_path='' as $$
declare f app.facts; missing text;
begin
 select * into strict f from app.facts where id=p_fact for update;
 if f.location is null or f.quality_score is null then raise exception using errcode='23514',message='publication requires location and quality'; end if;
 perform 1 from app.cities c where c.id=f.city_id and c.status='live' for share;
 if not found then raise exception using errcode='23514',message='publication requires live city'; end if;
 -- P91, J75: freigegebener, vollständiger Text in jeder Sprache der App. Ersetzt
 -- die Prüfung nur auf Deutsch.
 select string_agg(l,',' order by l) into missing from unnest(private.app_languages()) l
 where not exists(select 1 from app.fact_texts t where t.fact_id=f.id and t.language_code=l and t.translation_status='approved' and btrim(t.title)<>'' and btrim(t.body)<>'');
 if missing is not null then raise exception using errcode='23514',message='approved complete text required in every app language',detail=missing; end if;
 -- P91, J75: Stadt und Kategorie heißen in jeder Sprache der App etwas, die
 -- Kategorie wie bisher auch in der Grundsprache des Fakts.
 select string_agg(l,',' order by l) into missing from (
  select l from unnest(private.app_languages()) l where not exists(select 1 from app.city_texts t where t.city_id=f.city_id and t.language_code=l)
  union
  select l from unnest(private.app_languages()||f.default_language::text) l where not exists(select 1 from app.category_texts t where t.category_id=f.category_id and t.language_code=l)
 ) m;
 if missing is not null then raise exception using errcode='23514',message='city and category names required in every app language',detail=missing; end if;
 -- An approved translation must fill every field populated in the German base.
 -- This makes language-row fallback explicit and prevents partially empty approved public translations.
 if exists(
  select 1 from app.fact_texts base join app.fact_texts tr on tr.fact_id=base.fact_id and tr.translation_status='approved'
  cross join lateral jsonb_each_text(to_jsonb(base)-'fact_id'-'language_code'-'translation_status') b
  where base.fact_id=f.id and base.language_code='de' and btrim(coalesce(b.value,''))<>''
  and btrim(coalesce(to_jsonb(tr)->>b.key,''))=''
 ) then raise exception using errcode='23514',message='approved translation must cover all populated German base fields'; end if;
 if not exists(select 1 from app.fact_sources s where s.fact_id=f.id) then raise exception using errcode='23514',message='publication requires source'; end if;
 if exists(select 1 from app.fact_media fm join app.media_assets m on m.id=fm.media_id where fm.fact_id=f.id and (m.state<>'ready' or m.frozen_at is null)) then
 raise exception using errcode='23514',message='media finalization required'; end if;
end $$;

create or replace function private.validate_puzzle(p_version uuid) returns void language plpgsql security definer set search_path='' as $$
declare v app.puzzle_versions; t record; s private.puzzle_solutions; n integer; reference_ids text[]; ids text[]; reference_correct text; missing text;
begin
 select * into strict v from app.puzzle_versions where id=p_version for update;
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=p_version) then raise exception using errcode='23514',message='puzzle requires a playable language'; end if;
 -- P91, J75: die Frage in jeder Sprache der App.
 select string_agg(l,',' order by l) into missing from unnest(private.app_languages()) l
 where not exists(select 1 from app.puzzle_texts where puzzle_version_id=p_version and language_code=l);
 if missing is not null then raise exception using errcode='23514',message='puzzle text required in every app language',detail=missing; end if;
 -- P91, J75: jeder Hinweis, den es in irgendeiner Sprache gibt, in jeder Sprache der App.
 select string_agg(distinct h.hint_index::text||':'||l,',') into missing
 from (select distinct hint_index from private.puzzle_hints where puzzle_version_id=p_version) h cross join unnest(private.app_languages()) l
 where not exists(select 1 from private.puzzle_hints x where x.puzzle_version_id=p_version and x.hint_index=h.hint_index and x.language_code=l);
 if missing is not null then raise exception using errcode='23514',message='every hint required in every app language',detail=missing; end if;
 -- P76, D9: kein Fragetext verrät die Lösung über einen bekannten Marker.
 select string_agg(language_code,',' order by language_code) into missing from app.puzzle_texts
 where puzzle_version_id=p_version and private.puzzle_question_has_solution_marker(question);
 if missing is not null then raise exception using errcode='23514',message='puzzle question must not contain a solution marker',detail=missing; end if;
 -- Combination AST evaluation/manual evidence rules are not implemented in A. No pretend validation.
 if v.evaluation_type in ('combination','manual') then raise exception using errcode='0A000',message='evaluation type not activated'; end if;
 if v.presentation_type in ('photo','image','foto') and exists(select 1 from app.puzzle_texts where puzzle_version_id=p_version and photo_media_id is null) then
 raise exception using errcode='23514',message='image puzzle requires frozen media'; end if;
 for t in select * from app.puzzle_texts where puzzle_version_id=p_version order by language_code loop
  select * into s from private.puzzle_solutions where puzzle_version_id=p_version and language_code=t.language_code;
  if not found then raise exception using errcode='23514',message='missing solution for playable language'; end if;
  select count(*),array_agg(choice_id order by choice_id) into n,ids from app.puzzle_choices where puzzle_version_id=p_version and language_code=t.language_code;
  if v.evaluation_type='choice' then
   if n<2 or s.correct_choice_id is null or s.accepted_texts is not null or s.expected_number is not null or s.tolerance is not null or s.combination_rule is not null then
    raise exception using errcode='23514',message='choice puzzle requires at least two options and only a correct option solution'; end if;
   if reference_ids is null then reference_ids:=ids; reference_correct:=s.correct_choice_id;
   elsif ids is distinct from reference_ids or s.correct_choice_id is distinct from reference_correct then
    raise exception using errcode='23514',message='choice IDs and correct choice must agree across languages'; end if;
  elsif v.evaluation_type='text' then
   if s.accepted_texts is null or exists(select 1 from unnest(s.accepted_texts) a where btrim(a)='') or s.correct_choice_id is not null or s.expected_number is not null or s.tolerance is not null or s.combination_rule is not null or n<>0 then
    raise exception using errcode='23514',message='invalid text solution'; end if;
  elsif v.evaluation_type in ('number','count','estimate') then
   if s.expected_number is null or s.accepted_texts is not null or s.correct_choice_id is not null or s.combination_rule is not null or n<>0 then
    raise exception using errcode='23514',message='invalid numeric solution'; end if;
   if v.evaluation_type='count' and (s.expected_number<0 or s.expected_number<>trunc(s.expected_number) or coalesce(s.tolerance,0)<>trunc(coalesce(s.tolerance,0))) then
    raise exception using errcode='23514',message='count requires nonnegative integer expected value and integer tolerance'; end if;
  end if;
  if t.photo_media_id is not null then
   -- Row lock serializes media state changes with this publication.
   perform 1 from app.media_assets m where m.id=t.photo_media_id and m.state='ready' and m.frozen_at is not null and m.storage_path is not null for share;
   if not found then raise exception using errcode='23514',message='media finalization required'; end if;
  end if;
 end loop;
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;
commit;
