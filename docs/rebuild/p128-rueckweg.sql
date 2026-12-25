begin;
-- Rückweg zu 20261223119500_editorial_pictures.sql (P128). Kein Teil der Migrationen:
-- von Hand auszuführen, Anleitung in docs/rebuild/p128-bilder-der-redaktion.md.
--
-- Stellt den Stand nach 20261223119000 her. Die Funktionen unten sind aus einer
-- Datenbank mit genau diesem Stand gelesen (pg_get_functiondef). Eine spätere
-- Migration, die eine davon ersetzt, macht diese Datei ungültig.
--
-- Bricht ab, solange Bilder da sind: Dateien löscht nur die Edge Function.
-- service_role behält usage auf private, die Kontolöschung braucht es auch.
do $$ begin
 if exists(select 1 from app.media_assets where storage_bucket='published-media' and state<>'blocked') then
  raise exception using errcode='55000',message='withdraw every picture first';
 end if;
 if exists(select 1 from app.puzzle_versions where evaluation_type='region') then
  raise exception using errcode='55000',message='picture puzzles exist';
 end if;
 if exists(select 1 from supabase_migrations.schema_migrations where version>'20261223119500') then
  raise exception using errcode='55000',message='later migrations exist, check them first';
 end if;
end $$;

drop view public.facts;
drop function public.get_fact_picture_puzzles(bigint,text),public.get_fact_media(bigint),public.register_picture(jsonb,uuid),
 public.withdraw_picture(uuid,text,uuid),public.attach_fact_media(bigint,uuid,text,uuid,uuid),
 public.set_puzzle_picture(uuid,bigint,uuid,jsonb,boolean,boolean,uuid),public.finish_picture(uuid,jsonb,jsonb),public.unused_picture_files();
drop trigger fact_media_guard on app.fact_media;
drop trigger fact_media_guard_update on app.fact_media;
drop trigger fact_media_guard_delete on app.fact_media;

grant create on schema private to fact_runtime;
set local role fact_runtime;
drop function private.get_fact_picture_puzzles(bigint,text),private.get_fact_media(bigint),private.fact_hint_media(bigint),
 private.fact_picture(bigint,text),private.picture_json(uuid),private.media_texts_json(uuid),private.register_picture(jsonb,uuid),
 private.withdraw_picture(uuid,text,uuid),private.attach_fact_media(bigint,uuid,text,uuid,uuid),
 private.set_puzzle_picture(uuid,bigint,uuid,jsonb,boolean,boolean,uuid),private.finish_picture(uuid,jsonb,jsonb),
 private.unused_picture_files(),private.puzzle_route(app.puzzle_versions,text),private.check_puzzle_region(jsonb,integer,integer,integer),
 private.region_shape(jsonb,integer,integer),private.region_point(integer,integer,integer,integer),
 private.takes_picture(bigint,text),private.drops_picture(bigint,uuid);
CREATE OR REPLACE FUNCTION private.get_editor_puzzle_draft(p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare p app.puzzles; v app.puzzle_versions;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 select * into p from app.puzzles where id=p_id and current_version_id is null and archived_at is null;
 if not found or (select count(*) from app.puzzle_versions where puzzle_id=p.id)<>1 then raise exception using errcode='42501',message='new puzzle draft not accessible'; end if;
 select * into v from app.puzzle_versions where puzzle_id=p.id and revision_no=1 and state='draft';
 if not found then raise exception using errcode='42501',message='new puzzle draft not accessible'; end if;
 return jsonb_build_object('puzzle',to_jsonb(p),'version',to_jsonb(v),'texts',
  (select coalesce(jsonb_agg(jsonb_build_object('language_code',t.language_code,'question',t.question,'choices',
   (select coalesce(jsonb_agg(jsonb_build_object('id',c.choice_id,'position',c.position,'label',c.label) order by c.position),'[]'::jsonb) from app.puzzle_choices c where c.puzzle_version_id=v.id and c.language_code=t.language_code),
   'solution',(select to_jsonb(s)-'puzzle_version_id'-'language_code' from private.puzzle_solutions s where s.puzzle_version_id=v.id and s.language_code=t.language_code),
   'hints',(select coalesce(jsonb_agg(h.text order by h.hint_index),'[]'::jsonb) from private.puzzle_hints h where h.puzzle_version_id=v.id and h.language_code=t.language_code)) order by t.language_code),'[]'::jsonb)
   from app.puzzle_texts t where t.puzzle_version_id=v.id));
end $function$;
CREATE OR REPLACE FUNCTION private.guard_media()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 perform pg_catalog.pg_advisory_xact_lock(779100);
 if tg_op<>'INSERT' and old.frozen_at is not null then raise exception using errcode='55000',message='frozen media is immutable'; end if;
 if tg_op='DELETE' then return old; end if;
 if tg_op='UPDATE' and new.id<>old.id then raise exception using errcode='55000',message='media identity is immutable'; end if;
 if new.state='ready' or new.frozen_at is not null then raise exception using errcode='0A000',message='trusted storage finalization not activated'; end if;
 if new.thumbnail_asset_id is not null and exists(
  with recursive links(id,thumbnail_asset_id) as (
   select id,thumbnail_asset_id from app.media_assets where id=new.thumbnail_asset_id
   union select m.id,m.thumbnail_asset_id from app.media_assets m join links l on m.id=l.thumbnail_asset_id
  ) select 1 from links where id=new.id
 ) then raise exception using errcode='23514',message='thumbnail cycle'; end if;
 return new;
end $function$;
CREATE OR REPLACE FUNCTION private.puzzle_is_correct(p_version app.puzzle_versions, p_language text, p_answer text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare sol private.puzzle_solutions; given text; number_given numeric;
begin
 select * into strict sol from private.puzzle_solutions where puzzle_version_id=p_version.id and language_code=p_language;
 if p_version.evaluation_type='choice' then
  if not exists(select 1 from app.puzzle_choices where puzzle_version_id=p_version.id and language_code=p_language and choice_id=p_answer) then return null; end if;
  return p_answer=sol.correct_choice_id;
 elsif p_version.evaluation_type='text' then
  given:=private.puzzle_normalize(p_answer);
  if given='' then return null; end if;
  return exists(select 1 from unnest(sol.accepted_texts) a where private.puzzle_normalize(a)=given
   or (p_version.presentation_type='kompass' and private.puzzle_compass_code(a)=private.puzzle_compass_code(p_answer)));
 elsif p_version.evaluation_type in ('number','count','estimate') then
  number_given:=private.puzzle_number(p_answer,p_language);
  if number_given is null then return null; end if;
  -- Ohne Angabe darf man sich beim Zählen um eins vertun, wie in der PWA.
  return abs(number_given-sol.expected_number)<=coalesce(sol.tolerance,case when p_version.evaluation_type='count' then 1 else 0 end);
 end if;
 raise exception using errcode='0A000',message='evaluation type not activated';
end $function$;
CREATE OR REPLACE FUNCTION private.puzzle_state(p_actor uuid, p_puzzle uuid, p_version app.puzzle_versions, p_at timestamp with time zone, OUT solved boolean, OUT allowed integer, OUT used integer, OUT locked_until timestamp with time zone)
 RETURNS record
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select s.solved,s.allowed,w.used,case when not s.solved then w.attempts[s.allowed]+interval '24 hours' end
 from (select exists(select 1 from app.puzzle_attempts where user_id=p_actor and puzzle_id=p_puzzle and correct) as solved,
   case when p_version.evaluation_type='choice' or p_version.presentation_type='kompass' then 1 else 2 end as allowed) s
 cross join (select count(*)::integer as used,array_agg(attempted_at order by attempted_at desc) as attempts
  from app.puzzle_attempts where user_id=p_actor and puzzle_id=p_puzzle and attempted_at>p_at-interval '24 hours') w
$function$;
CREATE OR REPLACE FUNCTION private.submit_puzzle_answer(p_puzzle_version_id uuid, p_language text, p_answer text, p_operation uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor();
 v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid; ver app.puzzle_versions;
 is_correct boolean; was_solved boolean; answered_at timestamptz; st record;
 rule private.reward_cause_versions; pays boolean:=false; v_source uuid; v_claim uuid; balance bigint; total_xp bigint; total_score bigint;
 hints integer; coins bigint:=0; v_rule uuid;
begin
 args:=jsonb_build_object('puzzle_version_id',p_puzzle_version_id,'language',p_language,'answer',p_answer);
 cached:=private.command_begin(p_operation,'submit_puzzle_answer',args); if cached is not null then return cached; end if;
 if p_puzzle_version_id is null or p_language is null or p_answer is null or octet_length(p_answer)>1000 then raise exception using errcode='22023',message='puzzle version, language and bounded answer required'; end if;
 -- Reihenfolge der Sperren wie in collect_fact: Stadt, Fakt, Rätsel, Regel, Konto.
 select p.id,p.fact_id,f.city_id into v_puzzle,v_fact,v_city from app.puzzle_versions v join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id where v.id=p_puzzle_version_id and v.state='published';
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.cities where id=v_city and status='live' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.facts where id=v_fact and status='published' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 select current_version_id into v_current from app.puzzles where id=v_puzzle and archived_at is null for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 if v_current is distinct from p_puzzle_version_id then raise exception using errcode='40001',message='puzzle version is no longer current'; end if;
 select * into strict ver from app.puzzle_versions where id=p_puzzle_version_id;
 -- Kein Ersatz durch Deutsch: wer auf Englisch spielt, wird auf Englisch geprüft (E-08).
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=ver.id and language_code=p_language) then raise exception using errcode='22023',message='puzzle not available in this language'; end if;
 is_correct:=private.puzzle_is_correct(ver,p_language,p_answer);
 if is_correct is null then raise exception using errcode='22023',message='answer does not fit this puzzle'; end if;
 select rule_version_id into v_rule from private.reward_cause_current where cause_code='puzzle_solved' for share;
 select * into rule from private.reward_cause_versions where id=v_rule and active;
 pays:=found;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 answered_at:=clock_timestamp();
 st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 was_solved:=st.solved;
 pays:=pays and is_correct and not was_solved;
 -- J30: unter der Sperre gezählt, die auch buy_puzzle_hint nimmt.
 hints:=private.puzzle_hints_used(actor,v_puzzle);
 if pays then coins:=private.puzzle_reward_coins(rule.coins,hints,rule.hint_deduction,rule.minimum_coins); end if;
 if not was_solved then
  if st.locked_until is not null then raise exception using errcode='55000',message='puzzle attempts exhausted',detail=to_char(st.locked_until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'); end if;
  insert into app.puzzle_attempts(user_id,puzzle_id,attempt_no,puzzle_version_id,language_code,correct,attempted_at,operation_id)
  values(actor,v_puzzle,(select coalesce(max(attempt_no),0)+1 from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle),ver.id,p_language,is_correct,answered_at,p_operation);
  st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 end if;
 if pays and coins>0 then
  insert into app.wallet_balances(user_id,coin_balance) values(actor,coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
 end if;
 if pays and (rule.xp>0 or rule.score>0) then
  insert into app.progress_totals(user_id,xp,score) values(actor,rule.xp,rule.score)
  on conflict(user_id) do update set xp=progress_totals.xp+excluded.xp,score=progress_totals.score+excluded.score,version=progress_totals.version+1,updated_at=clock_timestamp();
 end if;
 select coin_balance into balance from app.wallet_balances where user_id=actor;
 select xp,score into total_xp,total_score from app.progress_totals where user_id=actor;
 result:=private.command_finish(p_operation,'submit_puzzle_answer',args,null,jsonb_build_object(
  'puzzle_id',v_puzzle,'puzzle_version_id',ver.id,'language',p_language,'correct',is_correct,'already_solved',was_solved,
  'attempts_left',case when not is_correct and not was_solved then st.allowed-st.used end,
  'locked_until',case when not is_correct and not was_solved then st.locked_until end,
  -- Die Erklärung nennt meist die Lösung. Nach einer falschen Antwort bleibt sie weg.
  'explanation',case when is_correct then (select explanation from private.puzzle_solutions where puzzle_version_id=ver.id and language_code=p_language) end,
  'rewarded',pays,'credited_coins',coins,'credited_xp',case when pays then rule.xp else 0 end,'credited_score',case when pays then rule.score else 0 end,
  'hints_used',hints,
  'coin_balance',coalesce(balance,0),'xp',coalesce(total_xp,0),'score',coalesce(total_score,0)));
 -- Anlass und Journal hängen an der Quittung, deshalb erst nach command_finish.
 if pays then
  insert into private.reward_sources(cause_code,source_kind,puzzle_id,command_name,command_actor,command_operation)
  values('puzzle_solved','puzzle',v_puzzle,'submit_puzzle_answer',actor,p_operation) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(actor,'puzzle_solved',v_source,rule.id) returning id into v_claim;
  if coins>0 then insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(actor,'reward','puzzle_solved:'||v_claim::text,v_claim,coins); end if;
  if rule.xp>0 or rule.score>0 then insert into private.progress_entries(user_id,cause_claim_id,xp_delta,score_delta) values(actor,v_claim,rule.xp,rule.score); end if;
 end if;
 return result;
end $function$;
CREATE OR REPLACE FUNCTION private.validate_puzzle(p_version uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;
set local role postgres;
drop table app.media_texts,private.puzzle_regions;
set local role fact_runtime;
drop function private.guard_media_text(),private.guard_puzzle_region();
set local role postgres;
revoke create on schema private from fact_runtime;
drop function private.stored_file(text,text),private.stored_files(text);

CREATE OR REPLACE FUNCTION public.get_fact_puzzles(p_fact_id bigint, p_language text DEFAULT 'de'::text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
 select coalesce(jsonb_agg(q.payload order by q.puzzle_id,q.puzzle_version_id),'[]'::jsonb)
 from (
  select p.id as puzzle_id,v.id as puzzle_version_id,
   jsonb_build_object(
    'puzzle_id',p.id,'puzzle_version_id',v.id,'language',p_language,'languages',t.languages,
    'question',t.question,'type',v.presentation_type,'difficulty',v.difficulty,
    'quality',v.quality,'findability',v.findability,'gpsRadius',v.gps_radius_m,
    'choices',coalesce((select jsonb_agg(ch.label order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language),'[]'::jsonb),
    'choice_ids',coalesce((select jsonb_agg(ch.choice_id order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language),'[]'::jsonb)
   ) as payload
  from app.facts f
  join app.cities c on c.id=f.city_id and c.status='live'
  join app.puzzles p on p.fact_id=f.id and p.archived_at is null
  join app.puzzle_versions v on v.id=p.current_version_id and v.puzzle_id=p.id and v.state='published'
  cross join lateral (select jsonb_agg(l.language_code order by l.language_code) as languages,max(l.question) filter(where l.language_code=p_language) as question
   from app.puzzle_texts l where l.puzzle_version_id=v.id) t
  where f.id=p_fact_id and f.status='published' and t.question is not null
 ) q;
$function$;
create view public.facts with(security_invoker=true) as  SELECT f.id,
    t.title AS titel,
    t.body AS text,
    t.body_extra AS text2,
    t.body_background AS text3,
    t.body_today AS text4,
    t.place AS ort,
    cat.label AS kategorie,
    t.source_display AS quelle,
    t.caption,
    ct.name AS city,
    c.slug AS city_slug,
    f.city_id,
    f.category_id,
    f.genre_id AS genre,
    z.code AS zone,
    st_y((f.location)::geometry) AS lat,
    st_x((f.location)::geometry) AS lng,
    f.quality_score,
    f.hero_colors AS hero,
    (f.origin = 'community'::text) AS is_user_created,
    true AS is_approved,
    f.version,
    f.published_at,
    'de'::text AS content_language,
    false AS is_language_fallback,
    COALESCE(( SELECT jsonb_object_agg(i.language_code, jsonb_build_object('titel', i.title, 'text', i.body, 'text2', i.body_extra, 'text3', i.body_background, 'text4', i.body_today, 'ort', i.place, 'quelle', i.source_display, 'caption', i.caption, 'hook', i.hook, 'kategorie', ( SELECT k.label
                   FROM app.category_texts k
                  WHERE ((k.category_id = f.category_id) AND ((k.language_code)::text = (i.language_code)::text))), 'next_hints',
                CASE
                    WHEN (h.hints ? (i.language_code)::text) THEN jsonb_build_array((h.hints -> (i.language_code)::text))
                    ELSE NULL::jsonb
                END)) AS jsonb_object_agg
           FROM app.fact_texts i
          WHERE (i.fact_id = f.id)), '{}'::jsonb) AS _i18n,
    get_fact_puzzles(f.id, 'de'::text) AS puzzle_fit,
    t.hook,
        CASE
            WHEN (h.hints ? 'de'::text) THEN ARRAY[(h.hints ->> 'de'::text)]
            ELSE NULL::text[]
        END AS next_hints,
    (f.id = ANY (( SELECT private.my_story_ids() AS my_story_ids)::bigint[])) AS is_mine,
        CASE
            WHEN (f.origin = 'community'::text) THEN private.story_author_name(f.id)
            ELSE NULL::text
        END AS author_name
   FROM ((((((app.facts f
     JOIN app.fact_texts t ON (((t.fact_id = f.id) AND ((t.language_code)::text = 'de'::text) AND (t.translation_status = 'approved'::text))))
     JOIN app.cities c ON (((c.id = f.city_id) AND (c.status = 'live'::text))))
     JOIN app.city_texts ct ON (((ct.city_id = c.id) AND ((ct.language_code)::text = 'de'::text))))
     JOIN app.category_texts cat ON (((cat.category_id = f.category_id) AND ((cat.language_code)::text = 'de'::text))))
     LEFT JOIN app.city_zones z ON (((z.id = f.zone_id) AND (z.city_id = f.city_id))))
     CROSS JOIN LATERAL ( SELECT private.fact_first_hints(f.id) AS hints
         OFFSET 0) h)
  WHERE ((f.status = 'published'::text) AND ((f.origin <> 'community'::text) OR (NOT private.story_blocked(f.id))));
grant select on public.facts to anon,authenticated;
COMMENT ON COLUMN public.facts.is_mine IS 'P108: die Geschichte stammt vom angemeldeten Konto. Für Gäste immer false.';
COMMENT ON COLUMN public.facts.author_name IS 'P108: Benutzername, wenn die Verfasserin zugestimmt hat, sonst null.';
create trigger fact_media_guard before insert or update or delete on app.fact_media for each row execute function private.guard_fact_child();
-- Danach, denn der Trigger braucht das Recht beim Anlegen. Vorher hatte postgres es nicht.
set local role fact_runtime;
revoke execute on function private.guard_fact_child() from postgres;
set local role postgres;

revoke insert on app.media_assets from fact_runtime;
revoke update(state,frozen_at,content_sha256,byte_size,width,height,mime_type,thumbnail_asset_id) on app.media_assets from fact_runtime;
revoke insert,delete on app.fact_media from fact_runtime;
revoke update(photo_media_id) on app.puzzle_texts from fact_runtime;
revoke select(photo_media_id) on app.puzzle_texts from anon,authenticated;
alter table app.fact_media drop column counterpart_media_id;
alter table app.puzzle_attempts drop column route;
alter table app.puzzle_versions drop column solvable_without_picture,drop column credit_reveals_answer;
alter table app.puzzle_versions drop constraint puzzle_versions_evaluation_type_check;
alter table app.puzzle_versions add constraint puzzle_versions_evaluation_type_check
 check(evaluation_type in ('text','number','choice','count','combination','estimate','manual'));
alter table app.media_assets drop constraint media_assets_standpoint;
alter table app.media_assets drop column title,drop column license_url,drop column view_lat,drop column view_lng,drop column view_bearing;

delete from supabase_migrations.schema_migrations where version='20261223119500';
commit;
