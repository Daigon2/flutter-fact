begin;
-- P110 (E-294): Zu einer zurückgegebenen Geschichte gibt es höchstens eine neue
-- Fassung. Vertrag zur App in docs/rebuild/p110-eigene-einreichungen.md.
--
-- 1. list_my_submissions und get_my_submission nennen in revised_by die neue
--    Fassung: {"id", "state"} oder null.
-- 2. save_submission lehnt eine zweite Überarbeitung mit 23505 ab, solange es eine
--    Fassung gibt, die nicht zurückgezogen ist. Auch eine Fassung, die selbst
--    zurückkam, zählt: dann geht es an ihr weiter, nicht an der alten. Sonst gäbe
--    es alt <- zurückgegeben <- eingereicht und daneben noch eine von der alten.
-- 3. Eine zurückgezogene Fassung zählt nicht. Danach lässt sich die alte wieder
--    überarbeiten.
--
-- Die Quittung geht vor: dieselbe operation_id liefert weiter dieselbe Antwort.
-- 40001 heißt hier „Stand veraltet“, deshalb trägt die zweite Fassung einen
-- eigenen Code. Nur Felder kommen dazu, keine Tabelle und keine Spalte. Verträgt
-- sich mit PR 97, der andere Funktionen ersetzt.
--
-- Rückweg: die vier Rümpfe aus 20261222180000 wieder einspielen, dann die beiden
-- neuen Funktionen und den Index löschen.

-- Ein Hash-Index: der alte Server hat das Feld ungeprüft gespeichert, und ein
-- B-Baum nähme einen sehr langen Wert nicht an. Leere Werte stehen nicht darin.
create index submissions_revises on app.fact_submissions using hash ((draft_payload->>'revises_submission_id'));

-- Die neue Fassung zu p_id, die jüngste, falls es aus der Zeit davor mehrere gibt.
create function private.submission_revised_by(p_id uuid,p_author uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('id',n.id,'state',n.state) from app.fact_submissions n
 where n.draft_payload->>'revises_submission_id'=p_id::text and n.author_id=p_author and n.id<>p_id and n.state<>'withdrawn'
 order by n.created_at desc,n.id desc limit 1
$$;
-- Nach require_submission_options, die Form und Besitz schon geprüft hat. Die Sperre
-- auf der alten Geschichte reiht zwei gleichzeitige Überarbeitungen. Reihenfolge
-- immer: erst die eigene Zeile, dann die alte.
-- Beim Einreichen stört ein liegengebliebener Entwurf nicht, sonst hielten sich zwei
-- Entwürfe aus der Zeit davor gegenseitig auf.
create function private.require_single_revision(p_payload jsonb,p_self uuid,p_submitting boolean) returns void language plpgsql volatile security invoker set search_path='' as $$
declare v_old text:=p_payload->>'revises_submission_id'; v_newer uuid;
begin
 if v_old is null then return; end if;
 perform 1 from app.fact_submissions where id=v_old::uuid for update;
 select n.id into v_newer from app.fact_submissions n
 where n.draft_payload->>'revises_submission_id'=v_old and n.author_id=private.request_actor() and n.id is distinct from p_self
  and n.state<>'withdrawn' and not (p_submitting and n.state='draft')
 order by n.created_at desc,n.id desc limit 1;
 if found then raise exception using errcode='23505',message='submission already has a newer version',detail='newer: '||v_newer::text; end if;
end $$;
revoke execute on function private.submission_revised_by(uuid,uuid),private.require_single_revision(jsonb,uuid,boolean) from public,anon,authenticated,service_role;
grant execute on function private.submission_revised_by(uuid,uuid),private.require_single_revision(jsonb,uuid,boolean) to fact_runtime;

grant create on schema private to fact_runtime;
set local role fact_runtime;
-- Rümpfe aus 20261222180000; neu ist je die Zeile mit require_single_revision.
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
  perform private.require_single_revision(p_payload,null,false);
  insert into app.fact_submissions(author_id,target_fact_id,base_version,payload_version,draft_payload) values(actor,p_target,p_base_version,1,p_payload) returning * into s;
 else
  select * into s from app.fact_submissions where id=p_id for update;
  if not found or s.author_id<>actor then raise exception using errcode='42501',message='submission not accessible'; end if;
  if s.state<>'draft' or s.version is distinct from p_expected_version then raise exception using errcode='40001',message='submission state/version conflict'; end if;
  perform private.require_single_revision(p_payload,p_id,false);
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
  perform private.require_single_revision(s.draft_payload,s.id,true);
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

-- Rümpfe aus 20261222180000; neu ist je revised_by, nur bei einer zurückgegebenen.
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
  'review_note',case when s.state='rejected' then s.review_note else null end,
  'revised_by',case when s.state='rejected' then private.submission_revised_by(s.id,s.author_id) end
 );
end $$;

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
  'review_note',case when s.state='rejected' then s.review_note end,
  'revised_by',case when s.state='rejected' then private.submission_revised_by(s.id,actor) end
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
set local role postgres;
revoke create on schema private from fact_runtime;
commit;
