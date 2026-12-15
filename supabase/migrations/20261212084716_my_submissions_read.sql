begin;
-- 013: bounded, own-only Community submission reads. No new data or direct table grants.
create function private.list_my_submissions(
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
  'updated_at',s.updated_at,'target_fact_id',s.target_fact_id,'reviewed_at',s.reviewed_at
 ) order by s.created_at desc,s.id desc),'[]'::jsonb) into items
 from (
  select id,state,version,created_at,updated_at,target_fact_id,reviewed_at
  from app.fact_submissions
  where author_id=actor and (p_before_created_at is null or (created_at,id)<(p_before_created_at,p_before_id))
  order by created_at desc,id desc limit v_limit
 ) s;
 return jsonb_build_object('items',items,'next_cursor',
  case when jsonb_array_length(items)=v_limit then
   jsonb_build_object('created_at',items->(v_limit-1)->'created_at','id',items->(v_limit-1)->'id')
  else null end);
end $$;

create function private.get_my_submission(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare s app.fact_submissions;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 select * into s from app.fact_submissions where id=p_id and author_id=private.request_actor();
 if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
 return jsonb_build_object(
  'id',s.id,'state',s.state,'version',s.version,'created_at',s.created_at,
  'updated_at',s.updated_at,'target_fact_id',s.target_fact_id,'reviewed_at',s.reviewed_at,
  'draft_payload',s.draft_payload,
  -- Approval reasons are editorial; only an explicit rejection reason is user feedback.
  'review_note',case when s.state='rejected' then s.review_note else null end
 );
end $$;

create function public.list_my_submissions(
 p_before_created_at timestamptz default null,
 p_before_id uuid default null,
 p_limit integer default 20
) returns jsonb language sql stable security invoker set search_path='' as $$
 select private.list_my_submissions(p_before_created_at,p_before_id,p_limit)
$$;
create function public.get_my_submission(p_id uuid) returns jsonb
language sql stable security invoker set search_path='' as $$
 select private.get_my_submission(p_id)
$$;
revoke execute on function private.list_my_submissions(timestamptz,uuid,integer),private.get_my_submission(uuid),
 public.list_my_submissions(timestamptz,uuid,integer),public.get_my_submission(uuid)
 from public,anon,authenticated,service_role;
grant execute on function private.list_my_submissions(timestamptz,uuid,integer),private.get_my_submission(uuid),
 public.list_my_submissions(timestamptz,uuid,integer),public.get_my_submission(uuid) to authenticated;
grant create on schema private to fact_runtime;
alter function private.list_my_submissions(timestamptz,uuid,integer) owner to fact_runtime;
alter function private.get_my_submission(uuid) owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
