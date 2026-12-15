begin;
-- 010: no new tables, no direct API DML, no changes to publication guards or Community approval.
create function private.editor_object(p_value jsonb,p_allowed text[],p_required text[]) returns void
language plpgsql immutable security invoker set search_path='' as $$
begin
 if jsonb_typeof(p_value) is distinct from 'object' then raise exception using errcode='22023',message='typed object required'; end if;
 if exists(select 1 from jsonb_object_keys(p_value) k where k<>all(p_allowed)) or not p_value ?& p_required then
  raise exception using errcode='22023',message='unknown or missing draft fields'; end if;
end $$;

create function private.editor_integer(p_value jsonb,p_min integer,p_max integer,p_nullable boolean) returns integer
language plpgsql immutable security invoker set search_path='' as $$
declare n numeric;
begin
 if p_value is null or p_value='null'::jsonb then
  if p_nullable then return null; end if;
  raise exception using errcode='22023',message='integer required';
 end if;
 if jsonb_typeof(p_value)<>'number' then raise exception using errcode='22023',message='typed integer required'; end if;
 n:=(p_value #>> '{}')::numeric;
 if n<>trunc(n) or n<p_min or n>p_max then raise exception using errcode='22023',message='integer range/fraction rejected'; end if;
 return n::integer;
end $$;
create function private.editor_text_fields(p_value jsonb,p_fields text[],p_max_bytes integer) returns void
language plpgsql immutable security invoker set search_path='' as $$
begin
 if exists(select 1 from jsonb_each(p_value) e where e.key=any(p_fields) and
  (jsonb_typeof(e.value) not in ('string','null') or octet_length(e.value #>> '{}')>p_max_bytes)) then
  raise exception using errcode='22023',message='invalid draft text field'; end if;
end $$;

create function private.save_editor_fact_draft(p_id bigint,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; f app.facts; tr jsonb; src jsonb; lat double precision; lng double precision;
 city uuid; category text; genre text; zone uuid; quality smallint; langs text[]:='{}'; positions integer[]:='{}'; pos integer;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'payload',p_payload);
 cached:=private.command_begin(p_operation,'save_editor_fact_draft',args); if cached is not null then return cached; end if;
 perform private.editor_object(p_payload,array['payload_version','city_id','category_id','genre_id','zone_id','latitude','longitude','quality_score','texts','sources'],array['payload_version','city_id','category_id','texts','sources']);
 if octet_length(p_payload::text)>65536 or jsonb_typeof(p_payload->'payload_version') is distinct from 'number' or (p_payload->>'payload_version')::numeric<>1 then
  raise exception using errcode='22023',message='bounded draft payload v1 required'; end if;
 perform private.editor_text_fields(p_payload,array['city_id','category_id','genre_id','zone_id'],256);
 if jsonb_typeof(p_payload->'city_id') is distinct from 'string' or jsonb_typeof(p_payload->'category_id') is distinct from 'string' or
  jsonb_typeof(p_payload->'texts') is distinct from 'array' or jsonb_typeof(p_payload->'sources') is distinct from 'array' then
  raise exception using errcode='22023',message='typed fact metadata and arrays required'; end if;
 if jsonb_array_length(p_payload->'texts')>2 or jsonb_array_length(p_payload->'sources')>50 then raise exception using errcode='22023',message='fact array limit exceeded'; end if;
 if exists(select 1 from jsonb_each(p_payload) e where e.key=any(array['latitude','longitude','quality_score']) and jsonb_typeof(e.value) not in ('number','null')) then
  raise exception using errcode='22023',message='numeric fact metadata required'; end if;
 city:=(p_payload->>'city_id')::uuid; category:=p_payload->>'category_id'; genre:=p_payload->>'genre_id'; zone:=(p_payload->>'zone_id')::uuid;
 lat:=(p_payload->>'latitude')::double precision; lng:=(p_payload->>'longitude')::double precision; quality:=private.editor_integer(p_payload->'quality_score',1,3,true)::smallint;
 if (lat is null)<>(lng is null) or (lat is not null and (lat::text in ('NaN','Infinity','-Infinity') or lng::text in ('NaN','Infinity','-Infinity') or lat not between -90 and 90 or lng not between -180 and 180)) or
  (quality is not null and quality not between 1 and 3) then raise exception using errcode='22023',message='invalid coordinates or quality'; end if;
 if p_id is null then
  if p_expected_version is distinct from 0::bigint then raise exception using errcode='40001',message='new fact requires expected_version 0'; end if;
  insert into app.facts(city_id,category_id,genre_id,zone_id,location,quality_score,origin,author_id,default_language)
  values(city,category,genre,zone,case when lat is not null then extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography end,quality,'editorial',private.request_actor(),'de') returning * into f;
 else
  select * into f from app.facts where id=p_id for update;
  if not found or f.origin<>'editorial' or f.status<>'draft' or f.version is distinct from p_expected_version then raise exception using errcode='40001',message='editorial fact draft state/version conflict'; end if;
  update app.facts set city_id=city,category_id=category,genre_id=genre,zone_id=zone,
   location=case when lat is not null then extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography end,
   quality_score=quality,version=version+1,updated_at=clock_timestamp() where id=f.id returning * into f;
 end if;
 for tr in select value from jsonb_array_elements(p_payload->'texts') loop
  perform private.editor_object(tr,array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display','translation_status'],array['language_code','translation_status']);
  perform private.editor_text_fields(tr,array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display','translation_status'],16384);
  if coalesce(tr->>'language_code','') not in ('de','en') or coalesce(tr->>'translation_status','') not in ('draft','approved') or (tr->>'language_code')=any(langs) then
   raise exception using errcode='22023',message='unique de/en texts and explicit translation_status required'; end if;
  langs:=array_append(langs,tr->>'language_code');
  insert into app.fact_texts(fact_id,language_code,title,body,body_extra,body_background,body_today,place,caption,source_display,translation_status)
  values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',tr->>'source_display',tr->>'translation_status')
  on conflict(fact_id,language_code) do update set title=excluded.title,body=excluded.body,body_extra=excluded.body_extra,body_background=excluded.body_background,body_today=excluded.body_today,place=excluded.place,caption=excluded.caption,source_display=excluded.source_display,translation_status=excluded.translation_status;
 end loop;
 delete from app.fact_texts where fact_id=f.id and not(language_code=any(langs));
 for src in select value from jsonb_array_elements(p_payload->'sources') loop
  perform private.editor_object(src,array['position','citation','url','accessed_on','language_code'],array['position','citation']);
  perform private.editor_text_fields(src,array['citation','url','accessed_on','language_code'],16384);
  if jsonb_typeof(src->'position') is distinct from 'number' or btrim(coalesce(src->>'citation',''))='' or
   (src->>'language_code' is not null and src->>'language_code' not in ('de','en')) then raise exception using errcode='22023',message='invalid typed source'; end if;
  pos:=private.editor_integer(src->'position',1,50,false);
  if pos not between 1 and 50 or pos=any(positions) then raise exception using errcode='22023',message='unique source positions 1..50 required'; end if;
  positions:=array_append(positions,pos);
  insert into app.fact_sources(fact_id,position,citation,url,accessed_on,language_code)
  values(f.id,pos,src->>'citation',src->>'url',(src->>'accessed_on')::date,src->>'language_code')
  on conflict(fact_id,position) do update set citation=excluded.citation,url=excluded.url,accessed_on=excluded.accessed_on,language_code=excluded.language_code;
 end loop;
 delete from app.fact_sources where fact_id=f.id and not(position=any(positions));
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes)
 values(private.request_actor(),'save_draft','fact',f.id::text,p_operation,jsonb_build_object('version',f.version));
 return private.command_finish(p_operation,'save_editor_fact_draft',args,f.version,jsonb_build_object('fact_id',f.id,'state',f.status));
exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format or datetime_field_overflow then
 raise exception using errcode='22023',message='invalid typed fact value';
end $$;

create function private.get_editor_fact_draft(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare f app.facts;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 select * into f from app.facts where id=p_id and origin='editorial' and status='draft';
 if not found then raise exception using errcode='42501',message='editorial fact draft not accessible'; end if;
 return jsonb_build_object('fact',to_jsonb(f),'texts',(select coalesce(jsonb_agg(to_jsonb(t) order by t.language_code),'[]'::jsonb) from app.fact_texts t where t.fact_id=f.id),
  'sources',(select coalesce(jsonb_agg(to_jsonb(s) order by s.position),'[]'::jsonb) from app.fact_sources s where s.fact_id=f.id));
end $$;

create function private.save_editor_puzzle_draft(p_id uuid,p_fact_id bigint,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; p app.puzzles; v app.puzzle_versions; tr jsonb; ch jsonb; sol jsonb; val jsonb;
 langs text[]:='{}'; ids text[]; positions integer[]; pos integer; evaluation text; draft_quality smallint; radius integer; accepted text[];
 expected numeric; tol numeric; correct text;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'fact_id',p_fact_id,'expected_version',p_expected_version,'payload',p_payload);
 cached:=private.command_begin(p_operation,'save_editor_puzzle_draft',args); if cached is not null then return cached; end if;
 perform private.editor_object(p_payload,array['payload_version','presentation_type','evaluation_type','difficulty','gps_radius_m','quality','findability','provenance','texts'],array['payload_version','presentation_type','evaluation_type','difficulty','texts']);
 if octet_length(p_payload::text)>65536 or jsonb_typeof(p_payload->'payload_version') is distinct from 'number' or (p_payload->>'payload_version')::numeric<>1 then raise exception using errcode='22023',message='bounded draft payload v1 required'; end if;
 perform private.editor_text_fields(p_payload,array['presentation_type','evaluation_type','difficulty','findability','provenance'],4096);
 evaluation:=p_payload->>'evaluation_type';
 if coalesce(evaluation,'') not in ('text','choice','number','count','estimate') or btrim(coalesce(p_payload->>'presentation_type',''))='' or lower(p_payload->>'presentation_type') in ('photo','image','foto') or
  coalesce(p_payload->>'difficulty','') not in ('leicht','mittel','schwer') or jsonb_typeof(p_payload->'texts') is distinct from 'array' then
  raise exception using errcode='22023',message='supported typed puzzle metadata required'; end if;
 if jsonb_array_length(p_payload->'texts')>2 or exists(select 1 from jsonb_each(p_payload) e where e.key=any(array['gps_radius_m','quality']) and jsonb_typeof(e.value) not in ('number','null')) then
  raise exception using errcode='22023',message='invalid puzzle arrays/numbers'; end if;
 draft_quality:=private.editor_integer(p_payload->'quality',1,3,true)::smallint; radius:=private.editor_integer(p_payload->'gps_radius_m',1,2147483647,true);
 if (draft_quality is not null and draft_quality not between 1 and 3) or (radius is not null and radius<=0) then raise exception using errcode='22023',message='invalid puzzle quality/radius'; end if;
 -- Lock order: fact, puzzle identity, version; publishers already lock identity then version.
 perform 1 from app.facts where id=p_fact_id and status in ('draft','published') for share;
 if not found then raise exception using errcode='42501',message='puzzle fact not accessible'; end if;
 if p_id is null then
  if p_expected_version is distinct from 0::bigint then raise exception using errcode='40001',message='new puzzle requires expected_version 0'; end if;
  insert into app.puzzles(fact_id) values(p_fact_id) returning * into p;
  insert into app.puzzle_versions(puzzle_id,revision_no,presentation_type,evaluation_type,difficulty,gps_radius_m,quality,findability,provenance)
  values(p.id,1,p_payload->>'presentation_type',evaluation,p_payload->>'difficulty',radius,draft_quality,p_payload->>'findability',p_payload->>'provenance') returning * into v;
 else
  select * into p from app.puzzles where id=p_id for update;
  if not found or p.fact_id is distinct from p_fact_id or p.current_version_id is not null or p.archived_at is not null or p.version is distinct from p_expected_version then
   raise exception using errcode='40001',message='new puzzle draft state/version conflict'; end if;
  if (select count(*) from app.puzzle_versions where puzzle_id=p.id)<>1 then raise exception using errcode='40001',message='exactly one initial puzzle draft required'; end if;
  select * into v from app.puzzle_versions where puzzle_id=p.id and revision_no=1 and state='draft' for update;
  if not found then raise exception using errcode='40001',message='initial puzzle draft required'; end if;
  update app.puzzles set version=version+1 where id=p.id returning * into p;
  update app.puzzle_versions set presentation_type=p_payload->>'presentation_type',evaluation_type=evaluation,difficulty=p_payload->>'difficulty',gps_radius_m=radius,quality=draft_quality,findability=p_payload->>'findability',provenance=p_payload->>'provenance' where id=v.id returning * into v;
 end if;
 -- These endpoints do not silently discard future media/operand/hint additions made by trusted tools.
 if exists(select 1 from app.puzzle_texts where puzzle_version_id=v.id and (operand_labels is not null or photo_media_id is not null)) or exists(select 1 from private.puzzle_hints where puzzle_version_id=v.id) then
  raise exception using errcode='0A000',message='extended puzzle draft requires another editor contract'; end if;
 delete from private.puzzle_solutions where puzzle_version_id=v.id;
 delete from app.puzzle_choices where puzzle_version_id=v.id;
 delete from app.puzzle_texts where puzzle_version_id=v.id;
 for tr in select value from jsonb_array_elements(p_payload->'texts') loop
  perform private.editor_object(tr,array['language_code','question','choices','solution'],array['language_code','question','choices','solution']);
  perform private.editor_text_fields(tr,array['language_code','question'],16384);
  if coalesce(tr->>'language_code','') not in ('de','en') or (tr->>'language_code')=any(langs) or btrim(coalesce(tr->>'question',''))='' or jsonb_typeof(tr->'choices') is distinct from 'array' then
   raise exception using errcode='22023',message='unique de/en question and choices required'; end if;
  if jsonb_array_length(tr->'choices')>20 or (evaluation<>'choice' and jsonb_array_length(tr->'choices')<>0) then raise exception using errcode='22023',message='invalid choices for evaluation type'; end if;
  langs:=array_append(langs,tr->>'language_code');
  insert into app.puzzle_texts(puzzle_version_id,language_code,question) values(v.id,tr->>'language_code',tr->>'question');
  ids:='{}'; positions:='{}';
  for ch in select value from jsonb_array_elements(tr->'choices') loop
   perform private.editor_object(ch,array['id','position','label'],array['id','position','label']);
   perform private.editor_text_fields(ch,array['id','label'],4096);
   if coalesce(ch->>'id','') !~ '^[A-Za-z0-9_-]{1,64}$' or btrim(coalesce(ch->>'label',''))='' or jsonb_typeof(ch->'position') is distinct from 'number' then raise exception using errcode='22023',message='typed choice required'; end if;
   pos:=private.editor_integer(ch->'position',1,20,false);
   if pos not between 1 and 20 or pos=any(positions) or (ch->>'id')=any(ids) then raise exception using errcode='22023',message='unique choice IDs/positions required'; end if;
   positions:=array_append(positions,pos); ids:=array_append(ids,ch->>'id');
   insert into app.puzzle_choices(puzzle_version_id,language_code,choice_id,position,label) values(v.id,tr->>'language_code',ch->>'id',pos,ch->>'label');
  end loop;
  sol:=tr->'solution';
  if sol='null'::jsonb then continue; end if;
  perform private.editor_object(sol,case evaluation when 'choice' then array['correct_choice_id','explanation'] when 'text' then array['accepted_texts','explanation'] else array['expected_number','tolerance','explanation'] end,'{}'::text[]);
  perform private.editor_text_fields(sol,array['correct_choice_id','explanation'],16384);
  accepted:=null; expected:=null; tol:=null; correct:=sol->>'correct_choice_id';
  if evaluation='text' and sol ? 'accepted_texts' and sol->'accepted_texts'<>'null'::jsonb then
   if jsonb_typeof(sol->'accepted_texts') is distinct from 'array' then raise exception using errcode='22023',message='accepted_texts must be array'; end if;
   if jsonb_array_length(sol->'accepted_texts') not between 1 and 100 or octet_length((sol->'accepted_texts')::text)>16384 then raise exception using errcode='22023',message='accepted_texts limits'; end if;
   accepted:='{}';
   for val in select value from jsonb_array_elements(sol->'accepted_texts') loop
    if jsonb_typeof(val) is distinct from 'string' or btrim(val #>> '{}')='' then raise exception using errcode='22023',message='nonempty accepted text required'; end if;
    accepted:=array_append(accepted,val #>> '{}');
   end loop;
  end if;
  if evaluation in ('number','count','estimate') then
   if exists(select 1 from jsonb_each(sol) e where e.key=any(array['expected_number','tolerance']) and jsonb_typeof(e.value) not in ('number','null')) then raise exception using errcode='22023',message='typed finite numeric solution required'; end if;
   expected:=(sol->>'expected_number')::numeric; tol:=(sol->>'tolerance')::numeric;
   if expected::text in ('NaN','Infinity','-Infinity') or tol::text in ('NaN','Infinity','-Infinity') or tol<0 or (evaluation='count' and (expected<0 or expected<>trunc(expected) or tol<>trunc(tol))) then raise exception using errcode='22023',message='invalid numeric solution/tolerance'; end if;
  end if;
  insert into private.puzzle_solutions(puzzle_version_id,language_code,accepted_texts,expected_number,tolerance,correct_choice_id,explanation)
  values(v.id,tr->>'language_code',accepted,expected,tol,correct,sol->>'explanation');
 end loop;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes)
 values(private.request_actor(),'save_draft','puzzle',p.id::text,p_operation,jsonb_build_object('version',p.version,'puzzle_version_id',v.id));
 return private.command_finish(p_operation,'save_editor_puzzle_draft',args,p.version,jsonb_build_object('puzzle_id',p.id,'puzzle_version_id',v.id,'fact_id',p.fact_id,'state','draft'));
exception when invalid_text_representation or numeric_value_out_of_range then raise exception using errcode='22023',message='invalid typed puzzle value';
end $$;

create function private.get_editor_puzzle_draft(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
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
   'solution',(select to_jsonb(s)-'puzzle_version_id'-'language_code' from private.puzzle_solutions s where s.puzzle_version_id=v.id and s.language_code=t.language_code)) order by t.language_code),'[]'::jsonb) from app.puzzle_texts t where t.puzzle_version_id=v.id));
end $$;

create function public.save_editor_fact_draft(p_id bigint,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.save_editor_fact_draft(p_id,p_expected_version,p_payload,p_operation) $$;
create function public.get_editor_fact_draft(p_id bigint) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_editor_fact_draft(p_id) $$;
create function public.save_editor_puzzle_draft(p_id uuid,p_fact_id bigint,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.save_editor_puzzle_draft(p_id,p_fact_id,p_expected_version,p_payload,p_operation) $$;
create function public.get_editor_puzzle_draft(p_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_editor_puzzle_draft(p_id) $$;

-- Fixed helpers expose no SQL execution, arbitrary actor, amount, status, role or public/private payload merge.
-- Existing runtime_access RLS covers these exact tables; broaden only capabilities required above.
grant update(city_id,category_id,genre_id,zone_id,location,quality_score) on app.facts to fact_runtime;
grant update,delete on app.fact_texts,app.fact_sources to fact_runtime;
grant insert on app.puzzles,app.puzzle_versions,app.puzzle_texts,app.puzzle_choices,private.puzzle_solutions to fact_runtime;
grant update(presentation_type,evaluation_type,difficulty,gps_radius_m,quality,findability,provenance) on app.puzzle_versions to fact_runtime;
grant delete on app.puzzle_texts,app.puzzle_choices,private.puzzle_solutions to fact_runtime;

revoke execute on function private.editor_object(jsonb,text[],text[]),private.editor_integer(jsonb,integer,integer,boolean),private.editor_text_fields(jsonb,text[],integer),
 private.save_editor_fact_draft(bigint,bigint,jsonb,uuid),private.get_editor_fact_draft(bigint),private.save_editor_puzzle_draft(uuid,bigint,bigint,jsonb,uuid),private.get_editor_puzzle_draft(uuid),
 public.save_editor_fact_draft(bigint,bigint,jsonb,uuid),public.get_editor_fact_draft(bigint),public.save_editor_puzzle_draft(uuid,bigint,bigint,jsonb,uuid),public.get_editor_puzzle_draft(uuid)
 from public,anon,authenticated,service_role;
grant execute on function private.save_editor_fact_draft(bigint,bigint,jsonb,uuid),private.get_editor_fact_draft(bigint),private.save_editor_puzzle_draft(uuid,bigint,bigint,jsonb,uuid),private.get_editor_puzzle_draft(uuid),
 public.save_editor_fact_draft(bigint,bigint,jsonb,uuid),public.get_editor_fact_draft(bigint),public.save_editor_puzzle_draft(uuid,bigint,bigint,jsonb,uuid),public.get_editor_puzzle_draft(uuid) to authenticated;
grant execute on function private.editor_object(jsonb,text[],text[]),private.editor_integer(jsonb,integer,integer,boolean),private.editor_text_fields(jsonb,text[],integer) to fact_runtime;
grant create on schema private to fact_runtime;
alter function private.editor_object(jsonb,text[],text[]) owner to fact_runtime;
alter function private.editor_integer(jsonb,integer,integer,boolean) owner to fact_runtime;
alter function private.editor_text_fields(jsonb,text[],integer) owner to fact_runtime;
alter function private.save_editor_fact_draft(bigint,bigint,jsonb,uuid) owner to fact_runtime;
alter function private.get_editor_fact_draft(bigint) owner to fact_runtime;
alter function private.save_editor_puzzle_draft(uuid,bigint,bigint,jsonb,uuid) owner to fact_runtime;
alter function private.get_editor_puzzle_draft(uuid) owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
