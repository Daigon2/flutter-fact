begin;
-- 019 (P93, D3, D11): Redaktionsverträge für die Faktenpipeline. Vertrag und
-- Begründung: docs/rebuild/p93-redaktionsvertraege.md.
--
-- Dairen, 21.12.2026, Abschnitt 6: kein Import-RPC mit service_role, sondern
-- die bestehende Entwurfs- und Freigabestrecke erweitern. Genau das tut diese
-- Datei, und nur das:
--
-- 1. save_editor_fact_draft nimmt den Hook je Sprache und eine stabile externe
--    Kennung (external_ref) an. get_editor_fact_draft liefert beides zurück.
-- 2. save_editor_puzzle_draft nimmt Hinweise je Sprache an (hints, eine Liste
--    in Reihenfolge). get_editor_puzzle_draft liefert sie zurück.
-- 3. approve_new_fact_submission bekommt eine zweite Form mit p_translations:
--    die Redaktion schreibt die Sprachen dazu, die eine Einreichung nicht hat,
--    im selben Schritt wie die Freigabe. Den Text der Person überschreibt sie
--    nicht. Die bisherige Form ruft die neue ohne Übersetzungen auf.
-- 4. Statt de und en fest im Code fragen alle drei private.app_languages()
--    (J75). Ob veröffentlicht werden darf, prüfen weiter nur validate_fact und
--    validate_puzzle.
--
-- Unverändert: Rollenprüfung, erwartete Version, Grund bei publish_fact,
-- publish_puzzle und der Freigabe, Protokoll in private.audit_log, Quittung
-- in private.command_receipts. Die Signaturen der bestehenden Funktionen
-- bleiben, ihre Besitzer und Rechte auch (create or replace als fact_runtime).

-- Rechte der Laufzeitrolle, nur so weit die Funktionen unten sie brauchen.
grant insert,delete on private.puzzle_hints to fact_runtime;
grant select,insert on app.fact_external_ids to fact_runtime;
create policy runtime_access on app.fact_external_ids to fact_runtime using(true) with check(true);

grant create on schema private to fact_runtime;
set local role fact_runtime;

-- 1. Fakt: Hook, externe Kennung, Sprachen aus app_languages -------------------
create or replace function private.save_editor_fact_draft(p_id bigint,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; f app.facts; tr jsonb; src jsonb; lat double precision; lng double precision;
 city uuid; category text; genre text; zone uuid; quality smallint; langs text[]:='{}'; positions integer[]:='{}'; pos integer;
 app_langs text[]:=private.app_languages(); ref jsonb; ref_system text; ref_id text; linked bigint;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'payload',p_payload);
 cached:=private.command_begin(p_operation,'save_editor_fact_draft',args); if cached is not null then return cached; end if;
 perform private.editor_object(p_payload,array['payload_version','city_id','category_id','genre_id','zone_id','latitude','longitude','quality_score','texts','sources','external_ref'],array['payload_version','city_id','category_id','texts','sources']);
 if octet_length(p_payload::text)>65536 or jsonb_typeof(p_payload->'payload_version') is distinct from 'number' or (p_payload->>'payload_version')::numeric<>1 then
  raise exception using errcode='22023',message='bounded draft payload v1 required'; end if;
 perform private.editor_text_fields(p_payload,array['city_id','category_id','genre_id','zone_id'],256);
 if jsonb_typeof(p_payload->'city_id') is distinct from 'string' or jsonb_typeof(p_payload->'category_id') is distinct from 'string' or
  jsonb_typeof(p_payload->'texts') is distinct from 'array' or jsonb_typeof(p_payload->'sources') is distinct from 'array' then
  raise exception using errcode='22023',message='typed fact metadata and arrays required'; end if;
 if jsonb_array_length(p_payload->'texts')>cardinality(app_langs) or jsonb_array_length(p_payload->'sources')>50 then raise exception using errcode='22023',message='fact array limit exceeded'; end if;
 if exists(select 1 from jsonb_each(p_payload) e where e.key=any(array['latitude','longitude','quality_score']) and jsonb_typeof(e.value) not in ('number','null')) then
  raise exception using errcode='22023',message='numeric fact metadata required'; end if;
 -- P93: stabile Kennung der Pipeline. Ein zweiter Lauf mit derselben Kennung
 -- legt keinen zweiten Fakt an, sondern bekommt 23505 und im detail die ID.
 ref:=p_payload->'external_ref';
 if ref is not null and ref<>'null'::jsonb then
  perform private.editor_object(ref,array['source_system','external_id'],array['source_system','external_id']);
  ref_system:=ref->>'source_system'; ref_id:=ref->>'external_id';
  if jsonb_typeof(ref->'source_system') is distinct from 'string' or jsonb_typeof(ref->'external_id') is distinct from 'string' or
   ref_system !~ '^[a-z][a-z0-9_]{1,31}$' or btrim(ref_id)='' or octet_length(ref_id)>256 then
   raise exception using errcode='22023',message='invalid external_ref'; end if;
  select fact_id into linked from app.fact_external_ids where source_system=ref_system and external_id=ref_id;
  if linked is not null and linked is distinct from p_id then raise exception using errcode='23505',message='external id already linked',detail=linked::text; end if;
 end if;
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
 if ref_system is not null and linked is null then
  if exists(select 1 from app.fact_external_ids where fact_id=f.id and source_system=ref_system) then
   raise exception using errcode='22023',message='fact already has another external id in this source system'; end if;
  begin
   insert into app.fact_external_ids(source_system,external_id,fact_id) values(ref_system,ref_id,f.id);
  exception when unique_violation then
   raise exception using errcode='23505',message='external id already linked',detail=(select e.fact_id::text from app.fact_external_ids e where e.source_system=ref_system and e.external_id=ref_id);
  end;
 end if;
 for tr in select value from jsonb_array_elements(p_payload->'texts') loop
  perform private.editor_object(tr,array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display','hook','translation_status'],array['language_code','translation_status']);
  perform private.editor_text_fields(tr,array['language_code','title','body','body_extra','body_background','body_today','place','caption','source_display','hook','translation_status'],16384);
  if coalesce(tr->>'language_code','')<>all(app_langs) or coalesce(tr->>'translation_status','') not in ('draft','approved') or (tr->>'language_code')=any(langs) then
   raise exception using errcode='22023',message='unique app-language texts and explicit translation_status required'; end if;
  -- P93, D3: dieselbe Grenze wie fact_texts_hook_length, aber als 22023 mit
  -- eigener Meldung statt der Meldung der Prüfregel. Kein Hook heißt null.
  if tr->>'hook' is not null and char_length(btrim(tr->>'hook',E' \t\r\n')) not between 1 and 60 then
   raise exception using errcode='22023',message='hook must be 1 to 60 characters'; end if;
  langs:=array_append(langs,tr->>'language_code');
  insert into app.fact_texts(fact_id,language_code,title,body,body_extra,body_background,body_today,place,caption,source_display,hook,translation_status)
  values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',tr->>'source_display',tr->>'hook',tr->>'translation_status')
  on conflict(fact_id,language_code) do update set title=excluded.title,body=excluded.body,body_extra=excluded.body_extra,body_background=excluded.body_background,body_today=excluded.body_today,place=excluded.place,caption=excluded.caption,source_display=excluded.source_display,hook=excluded.hook,translation_status=excluded.translation_status;
 end loop;
 delete from app.fact_texts where fact_id=f.id and not(language_code=any(langs));
 for src in select value from jsonb_array_elements(p_payload->'sources') loop
  perform private.editor_object(src,array['position','citation','url','accessed_on','language_code'],array['position','citation']);
  perform private.editor_text_fields(src,array['citation','url','accessed_on','language_code'],16384);
  if jsonb_typeof(src->'position') is distinct from 'number' or btrim(coalesce(src->>'citation',''))='' or
   (src->>'language_code' is not null and src->>'language_code'<>all(app_langs)) then raise exception using errcode='22023',message='invalid typed source'; end if;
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

create or replace function private.get_editor_fact_draft(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare f app.facts;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 select * into f from app.facts where id=p_id and origin='editorial' and status='draft';
 if not found then raise exception using errcode='42501',message='editorial fact draft not accessible'; end if;
 return jsonb_build_object('fact',to_jsonb(f),'texts',(select coalesce(jsonb_agg(to_jsonb(t) order by t.language_code),'[]'::jsonb) from app.fact_texts t where t.fact_id=f.id),
  'sources',(select coalesce(jsonb_agg(to_jsonb(s) order by s.position),'[]'::jsonb) from app.fact_sources s where s.fact_id=f.id),
  'external_ids',(select coalesce(jsonb_agg(jsonb_build_object('source_system',e.source_system,'external_id',e.external_id) order by e.source_system,e.external_id),'[]'::jsonb) from app.fact_external_ids e where e.fact_id=f.id));
end $$;

-- 2. Rätsel: Hinweise, Sprachen aus app_languages ------------------------------
create or replace function private.save_editor_puzzle_draft(p_id uuid,p_fact_id bigint,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; p app.puzzles; v app.puzzle_versions; tr jsonb; ch jsonb; sol jsonb; val jsonb;
 langs text[]:='{}'; ids text[]; positions integer[]; pos integer; evaluation text; draft_quality smallint; radius integer; accepted text[];
 expected numeric; tol numeric; correct text; app_langs text[]:=private.app_languages();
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
 if jsonb_array_length(p_payload->'texts')>cardinality(app_langs) or exists(select 1 from jsonb_each(p_payload) e where e.key=any(array['gps_radius_m','quality']) and jsonb_typeof(e.value) not in ('number','null')) then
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
 -- Medien und Operanden haben weiter keinen Vertrag und werden nicht still
 -- verworfen. Hinweise hat dieser Vertrag seit P93.
 if exists(select 1 from app.puzzle_texts where puzzle_version_id=v.id and (operand_labels is not null or photo_media_id is not null)) then
  raise exception using errcode='0A000',message='extended puzzle draft requires another editor contract'; end if;
 delete from private.puzzle_hints where puzzle_version_id=v.id;
 delete from private.puzzle_solutions where puzzle_version_id=v.id;
 delete from app.puzzle_choices where puzzle_version_id=v.id;
 delete from app.puzzle_texts where puzzle_version_id=v.id;
 for tr in select value from jsonb_array_elements(p_payload->'texts') loop
  perform private.editor_object(tr,array['language_code','question','choices','solution','hints'],array['language_code','question','choices','solution']);
  perform private.editor_text_fields(tr,array['language_code','question'],16384);
  if coalesce(tr->>'language_code','')<>all(app_langs) or (tr->>'language_code')=any(langs) or btrim(coalesce(tr->>'question',''))='' or jsonb_typeof(tr->'choices') is distinct from 'array' then
   raise exception using errcode='22023',message='unique app-language question and choices required'; end if;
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
  -- P93, D11: Hinweise als Liste in Reihenfolge, Nummer = Stelle ab 1. Ob jeder
  -- Hinweis in jeder Sprache da ist, prüft validate_puzzle bei der Freigabe.
  if tr ? 'hints' and tr->'hints'<>'null'::jsonb then
   if jsonb_typeof(tr->'hints') is distinct from 'array' or jsonb_array_length(tr->'hints')>10 then
    raise exception using errcode='22023',message='hints must be a list of up to 10 nonempty texts'; end if;
   for i in 0..jsonb_array_length(tr->'hints')-1 loop
    val:=tr->'hints'->i;
    if jsonb_typeof(val) is distinct from 'string' or btrim(val #>> '{}')='' or octet_length(val #>> '{}')>16384 then
     raise exception using errcode='22023',message='hints must be a list of up to 10 nonempty texts'; end if;
    insert into private.puzzle_hints(puzzle_version_id,language_code,hint_index,text) values(v.id,tr->>'language_code',i+1,val #>> '{}');
   end loop;
  end if;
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

create or replace function private.get_editor_puzzle_draft(p_id uuid) returns jsonb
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
   'solution',(select to_jsonb(s)-'puzzle_version_id'-'language_code' from private.puzzle_solutions s where s.puzzle_version_id=v.id and s.language_code=t.language_code),
   'hints',(select coalesce(jsonb_agg(h.text order by h.hint_index),'[]'::jsonb) from private.puzzle_hints h where h.puzzle_version_id=v.id and h.language_code=t.language_code)) order by t.language_code),'[]'::jsonb)
   from app.puzzle_texts t where t.puzzle_version_id=v.id));
end $$;

-- 3. Einreichung freigeben, mit den Sprachen, die ihr fehlen -------------------
-- Rumpf wie 20261022102402; neu sind p_translations und die markierten Stellen.
-- Die Quittung heißt weiter approve_new_fact_submission, damit spätere
-- Belohnungsquellen (reward_causes.command_name) sie erkennen. Ohne
-- Übersetzungen ist args wortgleich mit der alten Form, eine Wiederholung über
-- den Deploy hinweg trifft also dieselbe Quittung.
create function private.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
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

-- Die bisherige Form bleibt als Vertrag und ruft die neue ohne Übersetzungen.
-- So gibt es den Rumpf nur einmal.
create or replace function private.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_reason text,p_operation uuid) returns jsonb
language sql security definer set search_path='' as $$
 select private.approve_new_fact_submission(p_id,p_expected_version,p_quality_score,null::jsonb,p_reason,p_operation)
$$;

revoke execute on function private.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid) from public,anon,authenticated,service_role;
grant execute on function private.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid) to authenticated;
set local role postgres;
revoke create on schema private from fact_runtime;

create function public.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_reason text,p_operation uuid) returns jsonb
language sql security invoker set search_path='' as $$
 select private.approve_new_fact_submission(p_id,p_expected_version,p_quality_score,p_translations,p_reason,p_operation)
$$;
comment on function public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid) is 'Redaktion: gibt eine eingereichte neue Geschichte frei und schreibt in p_translations die Sprachen der App dazu, die die Person nicht geschrieben hat. Nur editor oder admin.';
revoke execute on function public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.approve_new_fact_submission(uuid,bigint,smallint,jsonb,text,uuid) to authenticated;
commit;
