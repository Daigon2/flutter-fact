begin;
-- P108: der Serverteil des neuen Creators. Entscheidungen von Janek am
-- 22.12.2026, Vertrag zur App in docs/rebuild/p108-creator-server.md. Die 50
-- Münzen stehen getrennt in 20261222190000_story_reward.sql, damit man sie für
-- sich prüfen oder weglassen kann.
--
-- 1. Eigene Geschichten (E-260): public.facts und get_my_archived_facts sagen
--    mit is_mine, ob die Geschichte vom eigenen Konto stammt. Eine Kennung der
--    Verfasserin geht nie hinaus, Gäste bekommen immer false.
-- 2. Redaktion ergänzt (D27): approve_new_fact_submission bekommt eine dritte
--    Form mit p_corrections für Stadt, Kategorie, Quellen und Wortlaut. Die
--    Einreichung selbst bleibt unverändert. Die beiden bisherigen Formen
--    gelten weiter und rufen die neue. Eine Quelle bleibt Pflicht.
-- 3. Name an der Geschichte, freiwillig und ab Werk aus: show_author_name in
--    der Einreichung, danach private.story_author_credits am Fakt. public.facts
--    liefert in author_name den heutigen Benutzernamen, oder null.
-- 4. Überarbeiten nach einer Ablehnung: eine neue Einreichung nennt die
--    abgelehnte in revises_submission_id. Die abgelehnte bleibt, wie sie war.
--
-- 5. list_my_submissions nennt je Eintrag auch Titel, Kategorie, Ort und bei einer
--    Ablehnung den Grund, damit die Karte die eigenen wartenden Geschichten ohne
--    einen Aufruf je Geschichte zeigen kann.
--
-- Keine API-Rolle bekommt ein Recht an einer Tabelle dazu.
--
-- Rückweg: die Rümpfe aus 20261222170000 und die View aus 20261222120000 wieder
-- einspielen (die View vorher löschen, sie verliert zwei Spalten), dann die
-- neuen Funktionen und private.story_author_credits löschen.

-- 1. Zustimmung zum Namen ------------------------------------------------------
-- Eine Zeile heißt: der Name darf an dieser Geschichte stehen. Keine Zeile
-- heißt nein. Der Name selbst steht nirgends als Kopie, er kommt bei jedem Lesen
-- aus app.profiles. Deshalb hängt hier auch kein Verweis auf ein Konto, um den
-- sich ein Löschweg (P79) kümmern müsste. Eine eigene Tabelle statt einer Spalte
-- an app.facts, weil guard_fact einen veröffentlichten Fakt einfriert.
create table private.story_author_credits (
 fact_id bigint primary key references app.facts on delete cascade,
 granted_at timestamptz not null default clock_timestamp()
);
alter table private.story_author_credits enable row level security;
revoke all on private.story_author_credits from public,anon,authenticated,service_role;
grant select,insert,delete on private.story_author_credits to fact_runtime;
create policy runtime_story_credits on private.story_author_credits to fact_runtime using(true) with check(true);
-- Welcher Fakt aus welcher Einreichung wurde. Nur diese Spalten, nicht der Abzug.
grant select(fact_id,revision_no,submission_id) on private.fact_revisions to fact_runtime;

-- 2. Bausteine -----------------------------------------------------------------

-- Die veröffentlichten Geschichten des Kontos aus dem Token. Ohne Konto leer.
create function private.my_story_ids() returns bigint[] language sql stable security definer set search_path='' as $$
 select coalesce(array_agg(f.id),'{}'::bigint[]) from app.facts f
 where f.author_id=private.request_actor() and f.origin='community' and f.status='published' and private.is_registered()
$$;
-- Der Name an einer Geschichte, oder null. Null heißt: nicht zugestimmt, kein
-- Benutzername, kein Konto mehr dahinter, der Name steht inzwischen auf der
-- Verbotsliste, oder der Leser hat die Person blockiert.
create function private.story_author_name(p_fact bigint) returns text language sql stable security definer set search_path='' as $$
 select p.username from private.story_author_credits s
 join app.facts f on f.id=s.fact_id and f.origin='community' and f.status in ('published','archived')
 join app.profiles p on p.id=f.author_id
 where s.fact_id=p_fact and p.username is not null and private.username_allowed(p.username)
  and not private.actor_blocks(p.id,'player')
$$;
-- Die beiden neuen Felder einer Einreichung. Fehlen sie, ist alles wie bisher.
create function private.require_submission_options(p_payload jsonb) returns void language plpgsql stable security invoker set search_path='' as $$
declare v_state text;
begin
 if p_payload ? 'show_author_name' and jsonb_typeof(p_payload->'show_author_name') not in ('boolean','null') then
  raise exception using errcode='22023',message='show_author_name must be a boolean'; end if;
 if coalesce(p_payload->'revises_submission_id','null'::jsonb)<>'null'::jsonb then
  if jsonb_typeof(p_payload->'revises_submission_id')<>'string' or p_payload->>'revises_submission_id' !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
   raise exception using errcode='22023',message='revises_submission_id must be a submission id'; end if;
  select state into v_state from app.fact_submissions where id=(p_payload->>'revises_submission_id')::uuid and author_id=private.request_actor();
  if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
  if v_state<>'rejected' then raise exception using errcode='40001',message='only a rejected submission can be revised'; end if;
 end if;
end $$;
-- Die Form von p_corrections. Was city_id, category_id und sources enthalten,
-- prüft danach die Freigabe selbst, mit denselben Regeln wie bei der Person.
create function private.check_submission_corrections(p_corrections jsonb) returns void language plpgsql immutable security invoker set search_path='' as $$
declare fix jsonb; seen text[]:='{}'::text[];
begin
 if jsonb_typeof(p_corrections)<>'object' or octet_length(p_corrections::text)>65536 then
  raise exception using errcode='22023',message='bounded corrections object required'; end if;
 if exists(select 1 from jsonb_object_keys(p_corrections) k where k<>all(array['city_id','category_id','sources','texts'])) then
  raise exception using errcode='22023',message='unsupported correction fields'; end if;
 if not p_corrections ? 'texts' then return; end if;
 if jsonb_typeof(p_corrections->'texts')<>'array' then raise exception using errcode='22023',message='invalid typed correction texts'; end if;
 for fix in select value from jsonb_array_elements(p_corrections->'texts') loop
  if jsonb_typeof(fix)<>'object' or exists(select 1 from jsonb_object_keys(fix) k where k<>all(array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display'])) then
   raise exception using errcode='22023',message='unsupported text fields'; end if;
  if jsonb_typeof(fix->'language_code') is distinct from 'string' or fix-'language_code'='{}'::jsonb or
   exists(select 1 from jsonb_each(fix) field where jsonb_typeof(field.value)<>'string' and not (field.key<>all(array['language_code','title','body']) and jsonb_typeof(field.value)='null')) or
   exists(select 1 from jsonb_each(fix) field where octet_length(field.value #>> '{}')>16384) then
   raise exception using errcode='22023',message='invalid typed correction texts'; end if;
  if fix->>'language_code'=any(seen) then raise exception using errcode='22023',message='correction language must be unique'; end if;
  seen:=array_append(seen,fix->>'language_code');
 end loop;
end $$;

-- Kurzfassung eines Entwurfs. Ein Entwurf darf alles enthalten; was nicht passt, wird
-- null. Der Titel ist der erste vorhandene, also in der zuerst geschriebenen Sprache.
-- Zahlen bleiben numeric: nach double ließen sich 1e400 und 1e-400 nicht wandeln.
create function private.submission_summary(p_payload jsonb) returns jsonb language sql immutable security invoker set search_path='' as $$
 select jsonb_build_object(
  'title',(select btrim(t.value->>'title') from jsonb_array_elements(case when jsonb_typeof(p_payload->'texts')='array' then p_payload->'texts' else '[]'::jsonb end) with ordinality t(value,n)
   where jsonb_typeof(t.value->'title')='string' and btrim(t.value->>'title')<>'' order by t.n limit 1),
  'category_id',case when jsonb_typeof(p_payload->'category_id')='string' and p_payload->>'category_id' ~ '^[a-z][a-z0-9_]*$' then p_payload->>'category_id' end,
  'latitude',case when jsonb_typeof(p_payload->'latitude')='number' then case when (p_payload->>'latitude')::numeric between -90 and 90 then p_payload->'latitude' end end,
  'longitude',case when jsonb_typeof(p_payload->'longitude')='number' then case when (p_payload->>'longitude')::numeric between -180 and 180 then p_payload->'longitude' end end)
$$;

revoke execute on function private.my_story_ids(),private.story_author_name(bigint),private.submission_summary(jsonb),
 private.require_submission_options(jsonb),private.check_submission_corrections(jsonb) from public,anon,authenticated,service_role;
-- public.facts läuft mit den Rechten des Lesers und fragt diese beiden, wie story_blocked.
grant execute on function private.my_story_ids(),private.story_author_name(bigint) to anon,authenticated;
grant execute on function private.require_submission_options(jsonb),private.check_submission_corrections(jsonb),private.submission_summary(jsonb) to fact_runtime;
grant create on schema private to fact_runtime;
alter function private.my_story_ids() owner to fact_runtime;
alter function private.story_author_name(bigint) owner to fact_runtime;

set local role fact_runtime;
-- 3. Speichern und Einreichen ----------------------------------------------------
-- Rümpfe aus 20261222170000; neu ist nur je die Zeile mit require_submission_options.
create or replace function private.save_submission(p_id uuid,p_target bigint,p_base_version bigint,p_payload jsonb,p_expected_version bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.fact_submissions; actor uuid:=private.request_actor();
begin
 args:=jsonb_build_object('id',p_id,'target',p_target,'base_version',p_base_version,'payload',p_payload,'expected_version',p_expected_version);
 cached:=private.command_begin(p_operation,'save_submission',args); if cached is not null then return cached; end if;
 if p_payload is null or jsonb_typeof(p_payload)<>'object' or octet_length(p_payload::text)>65536 then raise exception using errcode='22023',message='bounded object payload required'; end if;
 perform private.require_app_languages(p_payload);
 perform private.require_submission_options(p_payload);
 if p_target is not null and not exists(select 1 from app.facts where id=p_target and status='published' and version=p_base_version) then raise exception using errcode='40001',message='target fact version conflict'; end if;
 if p_id is null then
  if p_expected_version is distinct from 0::bigint then raise exception using errcode='40001',message='new submission requires expected_version 0'; end if;
  insert into app.fact_submissions(author_id,target_fact_id,base_version,payload_version,draft_payload) values(actor,p_target,p_base_version,1,p_payload) returning * into s;
 else
  select * into s from app.fact_submissions where id=p_id for update;
  if not found or s.author_id<>actor then raise exception using errcode='42501',message='submission not accessible'; end if;
  if s.state<>'draft' or s.version is distinct from p_expected_version then raise exception using errcode='40001',message='submission state/version conflict'; end if;
  update app.fact_submissions set target_fact_id=p_target,base_version=p_base_version,draft_payload=p_payload,version=version+1,updated_at=clock_timestamp() where id=p_id returning * into s;
 end if;
 return private.command_finish(p_operation,'save_submission',args,s.version,jsonb_build_object('submission_id',s.id,'state',s.state));
end $$;

create or replace function private.transition_submission(p_id uuid,p_action text,p_note text,p_expected_version bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.fact_submissions; next_state text;
begin
 args:=jsonb_build_object('id',p_id,'action',p_action,'note',p_note,'expected_version',p_expected_version);
 cached:=private.command_begin(p_operation,'transition_submission',args); if cached is not null then return cached; end if;
 select * into s from app.fact_submissions where id=p_id for update;
 if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
 if s.version is distinct from p_expected_version then raise exception using errcode='40001',message='submission version conflict'; end if;
 if p_action='submit' and s.author_id=private.request_actor() and s.state='draft' then
  perform private.require_app_languages(s.draft_payload);
  perform private.require_submission_options(s.draft_payload);
  next_state:='submitted';
 elsif p_action='withdraw' and s.author_id=private.request_actor() and s.state in ('draft','submitted') then next_state:='withdrawn';
 elsif p_action='reject' and private.has_role(array['editor','admin']) and s.state='submitted' then
  if p_note is null or btrim(p_note)='' or length(p_note)>4000 then raise exception using errcode='22023',message='review reason required'; end if;
  next_state:='rejected';
 elsif p_action='approve' and private.has_role(array['editor','admin']) then
  raise exception using errcode='0A000',message='typed submission application and approval not activated';
 else raise exception using errcode='42501',message='submission transition not permitted'; end if;
 update app.fact_submissions set state=next_state,version=version+1,updated_at=clock_timestamp(),
 reviewer_id=case when next_state='rejected' then private.request_actor() else null end,
 review_note=case when next_state='rejected' then p_note else null end,
 reviewed_at=case when next_state='rejected' then clock_timestamp() else null end where id=p_id returning * into s;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),p_action,'submission',p_id::text,case when next_state='rejected' then p_note else null end,p_operation,jsonb_build_object('state',s.state,'version',s.version));
 return private.command_finish(p_operation,'transition_submission',args,s.version,jsonb_build_object('submission_id',s.id,'state',s.state));
end $$;

-- 4. Freigabe mit Ergänzungen der Redaktion ----------------------------------------
-- Rumpf aus 20261222170000; neu sind p_corrections und die mit P108 markierten
-- Stellen. Ohne p_corrections ist args wortgleich mit der Form davor, eine
-- Wiederholung über den Deploy hinweg trifft also dieselbe Quittung.
create function private.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_corrections jsonb,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; s app.fact_submissions; payload jsonb; tr jsonb; src jsonb;
 f app.facts; snapshot jsonb; lat double precision; lng double precision;
 city uuid; category text; genre text; zone uuid; app_langs text[]:=private.app_languages(); translated text[]:='{}'::text[];
 fixes jsonb:=coalesce(nullif(p_corrections,'null'::jsonb),'{}'::jsonb); fix jsonb; corrected jsonb:='{}'::jsonb; fixed_texts jsonb:='{}'::jsonb; missing text;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'quality_score',p_quality_score,'reason',p_reason);
 if p_translations is not null then args:=args||jsonb_build_object('translations',p_translations); end if;
 if p_corrections is not null then args:=args||jsonb_build_object('corrections',p_corrections); end if;
 cached:=private.command_begin(p_operation,'approve_new_fact_submission',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='review reason required'; end if;
 if p_quality_score is null or p_quality_score not between 1 and 3 then raise exception using errcode='22023',message='editor quality score 1-3 required'; end if;
 if p_translations is not null and p_translations<>'null'::jsonb and (jsonb_typeof(p_translations)<>'array' or jsonb_array_length(p_translations)>cardinality(app_langs)) then
  raise exception using errcode='22023',message='translations must be a list of app-language texts'; end if;
 perform private.check_submission_corrections(fixes);
 select * into s from app.fact_submissions where id=p_id for update;
 if not found or s.state<>'submitted' or s.version is distinct from p_expected_version then raise exception using errcode='40001',message='submission state/version conflict'; end if;
 if s.target_fact_id is not null then raise exception using errcode='0A000',message='published fact revision application not activated'; end if;
 -- P108: city_id, category_id und sources der Redaktion treten an die Stelle
 -- der Einreichung und laufen durch dieselben Prüfungen wie sie. draft_payload
 -- bleibt, wie die Person es geschickt hat.
 payload:=s.draft_payload||(fixes-'texts');
 -- Eine Zone gehört zu ihrer Stadt; mit einer anderen Stadt gilt sie nicht mehr.
 if fixes ? 'city_id' and fixes->>'city_id' is distinct from s.draft_payload->>'city_id' then payload:=payload-'zone_id'; end if;
 if s.payload_version<>1 or exists(select 1 from jsonb_object_keys(payload) k where k<>all(array['city_id','category_id','genre_id','zone_id','latitude','longitude','texts','sources','show_author_name','revises_submission_id'])) then
 raise exception using errcode='22023',message='unsupported submission payload fields'; end if;
 select string_agg(k,',' order by k) into missing from unnest(array['category_id','city_id','sources']) k
 where coalesce(payload->k,'null'::jsonb) in ('null'::jsonb,'[]'::jsonb);
 if missing is not null then raise exception using errcode='22023',message='invalid typed submission fields',detail='missing: '||missing,
  hint='supply them in p_corrections'; end if;
 if jsonb_typeof(payload->'city_id') is distinct from 'string' or jsonb_typeof(payload->'category_id') is distinct from 'string' or
 jsonb_typeof(payload->'latitude') is distinct from 'number' or jsonb_typeof(payload->'longitude') is distinct from 'number' or
 jsonb_typeof(payload->'texts') is distinct from 'array' or jsonb_typeof(payload->'sources') is distinct from 'array' or
 jsonb_array_length(payload->'texts') not between 1 and 50 or jsonb_array_length(payload->'sources') not between 1 and 50 or
 (payload ? 'genre_id' and jsonb_typeof(payload->'genre_id') not in ('string','null')) or
 (payload ? 'zone_id' and jsonb_typeof(payload->'zone_id') not in ('string','null')) or
 (payload ? 'show_author_name' and jsonb_typeof(payload->'show_author_name') not in ('boolean','null')) or
 (payload ? 'revises_submission_id' and jsonb_typeof(payload->'revises_submission_id') not in ('string','null')) then
 raise exception using errcode='22023',message='invalid typed submission fields'; end if;
 begin
 city:=(payload->>'city_id')::uuid; category:=payload->>'category_id'; genre:=payload->>'genre_id'; zone:=(payload->>'zone_id')::uuid;
 lat:=(payload->>'latitude')::double precision; lng:=(payload->>'longitude')::double precision;
 exception when invalid_text_representation or numeric_value_out_of_range then raise exception using errcode='22023',message='invalid submission identifier or coordinates'; end;
 if lat::text in ('NaN','Infinity','-Infinity') or lng::text in ('NaN','Infinity','-Infinity') or lat not between -90 and 90 or lng not between -180 and 180 then
 raise exception using errcode='22023',message='submission coordinates out of range'; end if;
 perform private.require_app_languages(payload);
 insert into app.facts(city_id,category_id,genre_id,zone_id,location,quality_score,origin,author_id,default_language)
 values(city,category,genre,zone,extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography,p_quality_score,'community',s.author_id,'de') returning * into f;
 for tr in select value from jsonb_array_elements(payload->'texts') loop
  if jsonb_typeof(tr) is distinct from 'object' or exists(select 1 from jsonb_object_keys(tr) k where k<>all(array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display'])) then
   raise exception using errcode='22023',message='unsupported text fields'; end if;
  if jsonb_typeof(tr->'language_code') is distinct from 'string' or jsonb_typeof(tr->'title') is distinct from 'string' or jsonb_typeof(tr->'body') is distinct from 'string' or
   exists(select 1 from jsonb_each(tr) field where field.key<>'language_code' and jsonb_typeof(field.value) not in ('string','null')) then
   raise exception using errcode='22023',message='invalid typed text fields'; end if;
  -- P108: der Wortlaut der Redaktion in der Sprache der Person, Feld für Feld.
  select c-'language_code' into fix from jsonb_array_elements(coalesce(fixes->'texts','[]'::jsonb)) c where c->>'language_code'=tr->>'language_code';
  if found then
   tr:=tr||fix;
   fixed_texts:=fixed_texts||jsonb_build_object(tr->>'language_code',(select jsonb_agg(k order by k) from jsonb_object_keys(fix) k));
  end if;
  insert into app.fact_texts(fact_id,language_code,title,body,body_extra,body_background,body_today,place,caption,source_display,translation_status)
  values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',tr->>'source_display','approved');
 end loop;
 if jsonb_array_length(coalesce(fixes->'texts','[]'::jsonb))<>(select count(*) from jsonb_object_keys(fixed_texts)) then
  raise exception using errcode='22023',message='correction must address an authored language'; end if;
 -- P93, D11 Frage 3: die Redaktion schreibt fehlende Sprachen dazu. Gleiche
 -- Felder wie der Text der Person, nur Sprachen der App, jede einmal, und nie
 -- eine Sprache, die die Person selbst geschrieben hat.
 if p_translations is not null and p_translations<>'null'::jsonb then
  for tr in select value from jsonb_array_elements(p_translations) loop
   if jsonb_typeof(tr) is distinct from 'object' or exists(select 1 from jsonb_object_keys(tr) k where k<>all(array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display'])) then
    raise exception using errcode='22023',message='unsupported text fields'; end if;
   if jsonb_typeof(tr->'language_code') is distinct from 'string' or jsonb_typeof(tr->'title') is distinct from 'string' or jsonb_typeof(tr->'body') is distinct from 'string' or
    exists(select 1 from jsonb_each(tr) field where field.key<>'language_code' and (jsonb_typeof(field.value) not in ('string','null') or octet_length(field.value #>> '{}')>16384)) then
    raise exception using errcode='22023',message='invalid typed text fields'; end if;
   if (tr->>'language_code')<>all(app_langs) or (tr->>'language_code')=any(translated) then
    raise exception using errcode='22023',message='translation language must be a unique app language'; end if;
   if exists(select 1 from app.fact_texts t where t.fact_id=f.id and t.language_code=tr->>'language_code') then
    raise exception using errcode='22023',message='translation must not replace an authored language'; end if;
   translated:=array_append(translated,tr->>'language_code');
   insert into app.fact_texts(fact_id,language_code,title,body,body_extra,body_background,body_today,place,caption,source_display,translation_status)
   values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',tr->>'source_display','approved');
  end loop;
 end if;
 for src in select value from jsonb_array_elements(payload->'sources') loop
  if jsonb_typeof(src) is distinct from 'object' or exists(select 1 from jsonb_object_keys(src) k where k<>all(array['position','citation','url','accessed_on','language_code'])) then
   raise exception using errcode='22023',message='unsupported source fields'; end if;
  if jsonb_typeof(src->'position') is distinct from 'number' or jsonb_typeof(src->'citation') is distinct from 'string' or
   exists(select 1 from jsonb_each(src) field where field.key<>'position' and jsonb_typeof(field.value) not in ('string','null')) then
   raise exception using errcode='22023',message='invalid typed source fields'; end if;
  begin
   insert into app.fact_sources(fact_id,position,citation,url,accessed_on,language_code)
   values(f.id,(src->>'position')::integer,src->>'citation',src->>'url',(src->>'accessed_on')::date,src->>'language_code');
  exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format or datetime_field_overflow then
   raise exception using errcode='22023',message='invalid typed source value'; end;
 end loop;
 perform private.validate_fact(f.id);
 -- P108: die Zustimmung zum Namen geht mit auf den Fakt, nie der Name selbst.
 if payload->'show_author_name'='true'::jsonb then insert into private.story_author_credits(fact_id) values(f.id); end if;
 -- Was die Redaktion geändert hat: Stadt und Kategorie mit vorher und nachher,
 -- von Quellen und Wortlaut, was ersetzt wurde. Der Wortlaut selbst steht
 -- vorher in der Einreichung und nachher in der Fassung 1 (fact_revisions).
 if fixes ? 'city_id' then corrected:=corrected||jsonb_build_object('city_id',jsonb_build_object('from',left(s.draft_payload->>'city_id',64),'to',city)); end if;
 if fixes ? 'category_id' then corrected:=corrected||jsonb_build_object('category_id',jsonb_build_object('from',left(s.draft_payload->>'category_id',64),'to',left(category,64))); end if;
 if fixes ? 'sources' then corrected:=corrected||jsonb_build_object('sources',jsonb_build_object(
  'from',case when jsonb_typeof(s.draft_payload->'sources')='array' then jsonb_array_length(s.draft_payload->'sources') else 0 end,'to',jsonb_array_length(fixes->'sources'))); end if;
 if fixed_texts<>'{}'::jsonb then corrected:=corrected||jsonb_build_object('texts',fixed_texts); end if;
 snapshot:=jsonb_build_object('fact',to_jsonb(f),'texts',(select coalesce(jsonb_agg(to_jsonb(t) order by t.language_code),'[]') from app.fact_texts t where t.fact_id=f.id),
 'sources',(select coalesce(jsonb_agg(to_jsonb(srcrow) order by srcrow.position),'[]') from app.fact_sources srcrow where srcrow.fact_id=f.id),'media','[]'::jsonb);
 insert into private.fact_revisions(fact_id,revision_no,submission_id,published_by,snapshot) values(f.id,1,s.id,private.request_actor(),snapshot);
 update app.facts set status='published',published_revision=1,published_at=clock_timestamp(),version=version+1,updated_at=clock_timestamp() where id=f.id returning * into f;
 update app.fact_submissions set state='approved',reviewer_id=private.request_actor(),review_note=p_reason,reviewed_at=clock_timestamp(),version=version+1,updated_at=clock_timestamp() where id=s.id returning * into s;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),'approve','submission',s.id::text,p_reason,p_operation,jsonb_build_object('fact_id',f.id,'revision',1,'submission_version',s.version)
  ||case when cardinality(translated)>0 then jsonb_build_object('translated_languages',to_jsonb(translated)) else '{}'::jsonb end
  ||case when corrected<>'{}'::jsonb then jsonb_build_object('corrections',corrected) else '{}'::jsonb end);
 return private.command_finish(p_operation,'approve_new_fact_submission',args,s.version,jsonb_build_object('submission_id',s.id,'state',s.state,'fact_id',f.id,'fact_version',f.version,'revision',1));
end $$;

-- Die Form mit Übersetzungen bleibt als Vertrag und ruft die neue. Die älteste
-- ruft weiter diese hier.
create or replace function private.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_reason text,p_operation uuid) returns jsonb
language sql security definer set search_path='' as $$
 select private.approve_new_fact_submission(p_id,p_expected_version,p_quality_score,p_translations,null::jsonb,p_reason,p_operation)
$$;

-- 5. Name später ändern ---------------------------------------------------------------
-- Nur die Verfasserin, nur an einer eigenen Geschichte, die schon erschienen ist.
-- Eine fremde und eine unbekannte Geschichte geben dieselbe Antwort.
create function private.set_story_author_name(p_fact_id bigint,p_visible boolean,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb;
begin
 args:=jsonb_build_object('fact_id',p_fact_id,'visible',p_visible);
 cached:=private.command_begin(p_operation,'set_story_author_name',args); if cached is not null then return cached; end if;
 if p_fact_id is null or p_visible is null then raise exception using errcode='22023',message='fact id and visible boolean required'; end if;
 if not exists(select 1 from app.facts where id=p_fact_id and author_id=private.request_actor() and origin='community' and status in ('published','archived')) then
  raise exception using errcode='42501',message='story not accessible'; end if;
 if p_visible then insert into private.story_author_credits(fact_id) values(p_fact_id) on conflict(fact_id) do nothing;
 else delete from private.story_author_credits where fact_id=p_fact_id; end if;
 return private.command_finish(p_operation,'set_story_author_name',args,null,
  jsonb_build_object('fact_id',p_fact_id,'show_author_name',p_visible,'author_name',private.story_author_name(p_fact_id)));
end $$;

-- 6. Lesen ------------------------------------------------------------------------------
-- Rumpf aus 20261212084716; neu sind fact_id und show_author_name.
create or replace function private.get_my_submission(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare s app.fact_submissions; v_fact bigint;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 select * into s from app.fact_submissions where id=p_id and author_id=private.request_actor();
 if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
 select r.fact_id into v_fact from private.fact_revisions r where r.submission_id=s.id order by r.revision_no limit 1;
 return jsonb_build_object(
  'id',s.id,'state',s.state,'version',s.version,'created_at',s.created_at,
  'updated_at',s.updated_at,'target_fact_id',s.target_fact_id,'reviewed_at',s.reviewed_at,
  'draft_payload',s.draft_payload,
  -- Der Fakt, der daraus wurde, und die Wahl, die heute gilt: nach der Freigabe
  -- die am Fakt, vorher die aus der Einreichung.
  'fact_id',v_fact,
  'show_author_name',case when v_fact is not null then exists(select 1 from private.story_author_credits c where c.fact_id=v_fact)
   else coalesce(s.draft_payload->'show_author_name'='true'::jsonb,false) end,
  -- Approval reasons are editorial; only an explicit rejection reason is user feedback.
  'review_note',case when s.state='rejected' then s.review_note else null end
 );
end $$;

-- Rumpf aus 20261212084716; neu sind review_note und submission_summary. Grenzen,
-- Reihenfolge und Zeiger bleiben.
create or replace function private.list_my_submissions(
 p_before_created_at timestamptz default null,
 p_before_id uuid default null,
 p_limit integer default 20
) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid; v_limit integer; items jsonb;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 if (p_before_created_at is null) <> (p_before_id is null) then
  raise exception using errcode='22023',message='complete submission cursor required';
 end if;
 v_limit:=coalesce(p_limit,20);
 if v_limit<1 or v_limit>50 then raise exception using errcode='22023',message='submission page limit 1-50 required'; end if;
 actor:=private.request_actor();
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',s.id,'state',s.state,'version',s.version,'created_at',s.created_at,
  'updated_at',s.updated_at,'target_fact_id',s.target_fact_id,'reviewed_at',s.reviewed_at,
  -- Wie in get_my_submission: nur der Grund einer Ablehnung geht hinaus.
  'review_note',case when s.state='rejected' then s.review_note end
 ) || private.submission_summary(s.draft_payload) order by s.created_at desc,s.id desc),'[]'::jsonb) into items
 from (
  select id,state,version,created_at,updated_at,target_fact_id,reviewed_at,review_note,draft_payload
  from app.fact_submissions
  where author_id=actor and (p_before_created_at is null or (created_at,id)<(p_before_created_at,p_before_id))
  order by created_at desc,id desc limit v_limit
 ) s;
 return jsonb_build_object('items',items,'next_cursor',
  case when jsonb_array_length(items)=v_limit then
   jsonb_build_object('created_at',items->(v_limit-1)->'created_at','id',items->(v_limit-1)->'id')
  else null end);
end $$;

-- Was der Server mit einer Geschichte kann. Die App verspricht Name und Münzen
-- nur, wenn diese Funktion antwortet, und nennt den Betrag von hier. Ohne
-- 20261222190000 gibt es die Regel story_approved nicht, dann steht hier 0.
create function private.get_story_terms() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return jsonb_build_object('author_name',true,'approval_coins',coalesce((select r.coins from private.reward_cause_current c
  join private.reward_cause_versions r on r.id=c.rule_version_id where c.cause_code='story_approved' and r.active),0));
end $$;

-- Rumpf aus 20261222170000; neu sind is_mine und author_name, damit die Form die
-- einer Zeile aus public.facts bleibt.
create or replace function private.get_my_archived_facts() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=private.request_actor();
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return coalesce((select jsonb_agg(to_jsonb(r) order by r.id) from (
  select f.id,t.title as titel,t.body as text,t.body_extra as text2,t.body_background as text3,t.body_today as text4,
   t.place as ort,cat.label as kategorie,t.source_display as quelle,t.caption,
   ct.name as city,c.slug as city_slug,f.city_id,f.category_id,f.genre_id as genre,z.code as zone,
   extensions.st_y(f.location::extensions.geometry) as lat,extensions.st_x(f.location::extensions.geometry) as lng,
   f.quality_score,f.hero_colors as hero,(f.origin='community') as is_user_created,true as is_approved,f.version,f.published_at,
   'de'::text as content_language,false as is_language_fallback,
   coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('titel',i.title,'text',i.body,'text2',i.body_extra,'text3',i.body_background,'text4',i.body_today,'ort',i.place,'quelle',i.source_display,'caption',i.caption,'hook',i.hook,
     'kategorie',(select k.label from app.category_texts k where k.category_id=f.category_id and k.language_code=i.language_code),
     'next_hints',null))
    from app.fact_texts i where i.fact_id=f.id and i.translation_status='approved'),'{}'::jsonb) as _i18n,
   '[]'::jsonb as puzzle_fit,
   t.hook as hook,
   null::text[] as next_hints,
   (f.origin='community' and coalesce(f.author_id=actor,false)) as is_mine,
   case when f.origin='community' then private.story_author_name(f.id) end as author_name
  from app.collected_facts cf
  join app.facts f on f.id=cf.fact_id and f.status='archived'
  join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
  join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
  join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
  left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
  where cf.user_id=actor and not private.story_blocked(f.id)) r),'[]'::jsonb);
end $$;
revoke execute on function private.approve_new_fact_submission(uuid,bigint,smallint,jsonb,jsonb,text,uuid),private.set_story_author_name(bigint,boolean,uuid),
 private.get_story_terms() from public,anon,authenticated,service_role;
grant execute on function private.approve_new_fact_submission(uuid,bigint,smallint,jsonb,jsonb,text,uuid),private.set_story_author_name(bigint,boolean,uuid),
 private.get_story_terms() to authenticated;
set local role postgres;
revoke create on schema private from fact_runtime;

create function public.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_corrections jsonb,p_reason text,p_operation uuid) returns jsonb
language sql security invoker set search_path='' as $$
 select private.approve_new_fact_submission(p_id,p_expected_version,p_quality_score,p_translations,p_corrections,p_reason,p_operation)
$$;
comment on function public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,jsonb,text,uuid) is 'Redaktion (P108): gibt eine eingereichte neue Geschichte frei. p_translations schreibt fehlende Sprachen dazu. p_corrections ist ein Objekt aus city_id, category_id, sources (ersetzt die Liste) und texts (Liste aus language_code und den geänderten Feldern, nur Sprachen der Person). Die Einreichung bleibt unverändert, das Protokoll nennt die Änderungen. Nur editor oder admin.';
create function public.set_story_author_name(p_fact_id bigint,p_visible boolean,p_operation uuid) returns jsonb
language sql security invoker set search_path='' as $$ select private.set_story_author_name(p_fact_id,p_visible,p_operation) $$;
comment on function public.set_story_author_name(bigint,boolean,uuid) is 'Vertrag zur App (P108): blendet den eigenen Benutzernamen an einer eigenen erschienenen Geschichte ein oder aus. Fremd oder unbekannt: 42501. data: fact_id, show_author_name, author_name.';
create function public.get_story_terms() returns jsonb
language sql stable security invoker set search_path='' as $$ select private.get_story_terms() $$;
comment on function public.get_story_terms() is 'Vertrag zur App (P108): author_name (der Server kennt den Namensschalter) und approval_coins (Münzen je freigegebener Geschichte, 0 heißt keine). Fehlt die Funktion, verspricht die App nichts davon. Nur mit Konto.';
revoke execute on function public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,jsonb,text,uuid),public.set_story_author_name(bigint,boolean,uuid),
 public.get_story_terms() from public,anon,authenticated,service_role;
grant execute on function public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,jsonb,text,uuid),public.set_story_author_name(bigint,boolean,uuid),
 public.get_story_terms() to authenticated;

-- 7. Karte ----------------------------------------------------------------------------------
-- Die View aus 20261222120000 mit zwei Spalten am Ende. Rechte und
-- security_invoker bleiben.
create or replace view public.facts with(security_invoker=true) as
select f.id,t.title as titel,t.body as text,t.body_extra as text2,t.body_background as text3,t.body_today as text4,
 t.place as ort,cat.label as kategorie,t.source_display as quelle,t.caption,
 ct.name as city,c.slug as city_slug,f.city_id,f.category_id,f.genre_id as genre,z.code as zone,
 extensions.st_y(f.location::extensions.geometry) as lat,extensions.st_x(f.location::extensions.geometry) as lng,
 f.quality_score,f.hero_colors as hero,(f.origin='community') as is_user_created,true as is_approved,f.version,f.published_at,
 'de'::text as content_language,false as is_language_fallback,
 coalesce((select jsonb_object_agg(i.language_code,jsonb_build_object('titel',i.title,'text',i.body,'text2',i.body_extra,'text3',i.body_background,'text4',i.body_today,'ort',i.place,'quelle',i.source_display,'caption',i.caption,'hook',i.hook,
   'kategorie',(select k.label from app.category_texts k where k.category_id=f.category_id and k.language_code=i.language_code),
   'next_hints',case when h.hints ? i.language_code then jsonb_build_array(h.hints->i.language_code) end))
  from app.fact_texts i where i.fact_id=f.id),'{}'::jsonb) as _i18n,
 public.get_fact_puzzles(f.id,'de') as puzzle_fit,
 t.hook as hook,
 case when h.hints ? 'de' then array[h.hints->>'de'] end as next_hints,
 -- Ohne Bezug zur Zeile, also einmal je Abfrage gerechnet und nicht je Fakt.
 f.id=any((select private.my_story_ids())::bigint[]) as is_mine,
 case when f.origin='community' then private.story_author_name(f.id) end as author_name
from app.facts f join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
-- offset 0 hält den Planer davon ab, die Funktion für jede Verwendung neu zu rechnen.
cross join lateral (select private.fact_first_hints(f.id) as hints offset 0) h
where f.status='published' and (f.origin<>'community' or not private.story_blocked(f.id));
comment on column public.facts.is_mine is 'P108: die Geschichte stammt vom angemeldeten Konto. Für Gäste immer false.';
comment on column public.facts.author_name is 'P108: Benutzername, wenn die Verfasserin zugestimmt hat, sonst null.';
commit;
