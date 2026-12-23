begin;
-- P103: zwei Lücken aus Dairens Prüfung vom 22.12.2026. Keine Tabelle ändert
-- sich, keine Rolle bekommt ein Recht dazu. Einzelheiten in
-- docs/rebuild/p103-blocks-und-sprachen.md.
--
-- 1. E-275: public.facts lässt seit 20261222120000 die Geschichten blockierter
--    Verfasser weg, get_my_archived_facts und get_fact_text taten es nicht.
--    Beide fragen jetzt private.story_blocked. Gesammeltes bleibt gesammelt;
--    nach dem Aufheben des Blocks ist die Geschichte wieder da.
-- 2. D33 (E-223): eine Einreichung mit einem Text in einer Sprache, die die App
--    nicht hat, wird mit 22023 abgelehnt, beim Speichern, beim Einreichen und
--    bei der Freigabe. Vorher ging sie bis in public.facts._i18n durch.
--
-- Rückweg: die Rümpfe aus den je genannten Dateien wieder einspielen und
-- private.require_app_languages löschen.

-- 1. Blockierte Verfasser --------------------------------------------------------

-- Rumpf aus 20261021225158; neu ist nur die Bedingung mit story_blocked. anon
-- und authenticated dürfen story_blocked seit 20261222120000 ausführen.
create or replace function public.get_fact_text(p_fact_id bigint,p_language text) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('fact_id',t.fact_id,'requested_language',p_language,'content_language',t.language_code,
 'is_language_fallback',t.language_code<>p_language,'title',t.title,'body',t.body,'body_extra',t.body_extra,'body_background',t.body_background,'body_today',t.body_today,'place',t.place,'caption',t.caption,'source_display',t.source_display)
 from app.fact_texts t where t.fact_id=p_fact_id and t.language_code in (p_language,'de')
 and not private.story_blocked(t.fact_id)
 order by (t.language_code=p_language) desc limit 1
$$;

grant create on schema private to fact_runtime;
set local role fact_runtime;
-- Rumpf aus 20261222100000; neu ist nur die Bedingung mit story_blocked.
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
   null::text[] as next_hints
  from app.collected_facts cf
  join app.facts f on f.id=cf.fact_id and f.status='archived'
  join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
  join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
  join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
  left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
  where cf.user_id=actor and not private.story_blocked(f.id)) r),'[]'::jsonb);
end $$;
set local role postgres;

-- 2. Sprachen einer Einreichung ------------------------------------------------------

-- Bricht ab, wenn ein Text der Einreichung eine Sprache nennt, die nicht in
-- private.app_languages() steht. Mehr prüft sie nicht: ein Entwurf darf
-- unfertig sein, und Form und Pflichtfelder prüft weiter die Freigabe. Die
-- Sprache einer Quelle zählt nicht.
create function private.require_app_languages(p_payload jsonb) returns void language plpgsql stable security invoker set search_path='' as $$
begin
 if exists(select 1 from jsonb_array_elements(case when jsonb_typeof(p_payload->'texts')='array' then p_payload->'texts' else '[]'::jsonb end) t
  where t->>'language_code' is not null and (t->>'language_code')<>all(private.app_languages())) then
  raise exception using errcode='22023',message='submission language must be an app language',detail='app languages: '||array_to_string(private.app_languages(),',');
 end if;
end $$;
revoke execute on function private.require_app_languages(jsonb) from public,anon,authenticated,service_role;
grant execute on function private.require_app_languages(jsonb) to fact_runtime;

set local role fact_runtime;
-- Rumpf aus 20261021225158; neu ist nur die Zeile mit require_app_languages.
create or replace function private.save_submission(p_id uuid,p_target bigint,p_base_version bigint,p_payload jsonb,p_expected_version bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.fact_submissions; actor uuid:=private.request_actor();
begin
 args:=jsonb_build_object('id',p_id,'target',p_target,'base_version',p_base_version,'payload',p_payload,'expected_version',p_expected_version);
 cached:=private.command_begin(p_operation,'save_submission',args); if cached is not null then return cached; end if;
 if p_payload is null or jsonb_typeof(p_payload)<>'object' or octet_length(p_payload::text)>65536 then raise exception using errcode='22023',message='bounded object payload required'; end if;
 perform private.require_app_languages(p_payload);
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

-- Rumpf aus 20261021225158; neu ist die Prüfung beim Einreichen. Zurückziehen
-- und Ablehnen gehen weiter, auch mit einer fremden Sprache.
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

-- Rumpf aus 20261222110000; neu ist nur die Zeile mit require_app_languages. Die
-- alte Form ohne Übersetzungen ruft diese hier und erbt die Prüfung.
create or replace function private.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; s app.fact_submissions; payload jsonb; tr jsonb; src jsonb;
 f app.facts; snapshot jsonb; lat double precision; lng double precision;
 city uuid; category text; genre text; zone uuid; app_langs text[]:=private.app_languages(); translated text[]:='{}'::text[];
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'quality_score',p_quality_score,'reason',p_reason);
 if p_translations is not null then args:=args||jsonb_build_object('translations',p_translations); end if;
 cached:=private.command_begin(p_operation,'approve_new_fact_submission',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='review reason required'; end if;
 if p_quality_score is null or p_quality_score not between 1 and 3 then raise exception using errcode='22023',message='editor quality score 1-3 required'; end if;
 if p_translations is not null and p_translations<>'null'::jsonb and (jsonb_typeof(p_translations)<>'array' or jsonb_array_length(p_translations)>cardinality(app_langs)) then
  raise exception using errcode='22023',message='translations must be a list of app-language texts'; end if;
 select * into s from app.fact_submissions where id=p_id for update;
 if not found or s.state<>'submitted' or s.version is distinct from p_expected_version then raise exception using errcode='40001',message='submission state/version conflict'; end if;
 if s.target_fact_id is not null then raise exception using errcode='0A000',message='published fact revision application not activated'; end if;
 payload:=s.draft_payload;
 if s.payload_version<>1 or exists(select 1 from jsonb_object_keys(payload) k where k<>all(array['city_id','category_id','genre_id','zone_id','latitude','longitude','texts','sources'])) then
 raise exception using errcode='22023',message='unsupported submission payload fields'; end if;
 if jsonb_typeof(payload->'city_id') is distinct from 'string' or jsonb_typeof(payload->'category_id') is distinct from 'string' or
 jsonb_typeof(payload->'latitude') is distinct from 'number' or jsonb_typeof(payload->'longitude') is distinct from 'number' or
 jsonb_typeof(payload->'texts') is distinct from 'array' or jsonb_typeof(payload->'sources') is distinct from 'array' or
 jsonb_array_length(payload->'texts') not between 1 and 50 or jsonb_array_length(payload->'sources') not between 1 and 50 or
 (payload ? 'genre_id' and jsonb_typeof(payload->'genre_id') not in ('string','null')) or
 (payload ? 'zone_id' and jsonb_typeof(payload->'zone_id') not in ('string','null')) then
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
  insert into app.fact_texts(fact_id,language_code,title,body,body_extra,body_background,body_today,place,caption,source_display,translation_status)
  values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',tr->>'source_display','approved');
 end loop;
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
 snapshot:=jsonb_build_object('fact',to_jsonb(f),'texts',(select coalesce(jsonb_agg(to_jsonb(t) order by t.language_code),'[]') from app.fact_texts t where t.fact_id=f.id),
 'sources',(select coalesce(jsonb_agg(to_jsonb(srcrow) order by srcrow.position),'[]') from app.fact_sources srcrow where srcrow.fact_id=f.id),'media','[]'::jsonb);
 insert into private.fact_revisions(fact_id,revision_no,submission_id,published_by,snapshot) values(f.id,1,s.id,private.request_actor(),snapshot);
 update app.facts set status='published',published_revision=1,published_at=clock_timestamp(),version=version+1,updated_at=clock_timestamp() where id=f.id returning * into f;
 update app.fact_submissions set state='approved',reviewer_id=private.request_actor(),review_note=p_reason,reviewed_at=clock_timestamp(),version=version+1,updated_at=clock_timestamp() where id=s.id returning * into s;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),'approve','submission',s.id::text,p_reason,p_operation,jsonb_build_object('fact_id',f.id,'revision',1,'submission_version',s.version)
  ||case when cardinality(translated)>0 then jsonb_build_object('translated_languages',to_jsonb(translated)) else '{}'::jsonb end);
 return private.command_finish(p_operation,'approve_new_fact_submission',args,s.version,jsonb_build_object('submission_id',s.id,'state',s.state,'fact_id',f.id,'fact_version',f.version,'revision',1));
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;
commit;
