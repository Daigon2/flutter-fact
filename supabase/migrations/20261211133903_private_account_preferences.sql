begin;
-- 011: existing private preferences only. No schema/table/index or public projection change.
create function private.get_account_preferences() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare prefs record;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 select content_language,hometown_city_id,version into prefs from app.account_preferences where user_id=private.request_actor();
 if not found then raise exception using errcode='42501',message='own preferences not available'; end if;
 return jsonb_build_object('content_language',prefs.content_language,'hometown_city_id',prefs.hometown_city_id,'version',prefs.version);
end $$;

create function private.set_account_preferences(p_content_language text,p_hometown_city_id uuid,p_expected_version bigint,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; prefs record;
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 args:=jsonb_build_object('content_language',p_content_language,'hometown_city_id',p_hometown_city_id,'expected_version',p_expected_version);
 cached:=private.command_begin(p_operation,'set_account_preferences',args); if cached is not null then return cached; end if;
 if p_content_language is not null and p_content_language not in ('de','en') then raise exception using errcode='22023',message='supported language or NULL required'; end if;
 select user_id,content_language,hometown_city_id,version,updated_at into prefs from app.account_preferences where user_id=private.request_actor() for update;
 if not found or prefs.version is distinct from p_expected_version then raise exception using errcode='40001',message='preferences version conflict'; end if;
 -- A newly selected city must be publicly selectable. Preserve an unchanged historical selection.
 if p_hometown_city_id is not null and p_hometown_city_id is distinct from prefs.hometown_city_id then
  perform 1 from app.cities where id=p_hometown_city_id and status='live' for share;
  if not found then raise exception using errcode='22023',message='selectable city or NULL required'; end if;
 end if;
 update app.account_preferences set content_language=p_content_language,hometown_city_id=p_hometown_city_id,
  version=version+1,updated_at=clock_timestamp() where user_id=private.request_actor() returning version into prefs;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes)
 values(private.request_actor(),'set_preferences','account_preferences',private.request_actor()::text,p_operation,jsonb_build_object('version',prefs.version));
 -- Do not retain historical language/city values in append-only receipts or audit.
 return private.command_finish(p_operation,'set_account_preferences',args,prefs.version,jsonb_build_object('updated',true));
end $$;

create function public.get_account_preferences() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_account_preferences() $$;
create function public.set_account_preferences(p_content_language text,p_hometown_city_id uuid,p_expected_version bigint,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.set_account_preferences(p_content_language,p_hometown_city_id,p_expected_version,p_operation) $$;
-- Existing runtime_preferences RLS remains authoritative. Never grant hometown_text capability.
grant select(user_id,content_language,hometown_city_id,version,updated_at) on app.account_preferences to fact_runtime;
grant update(content_language,hometown_city_id,version,updated_at) on app.account_preferences to fact_runtime;
revoke execute on function private.get_account_preferences(),private.set_account_preferences(text,uuid,bigint,uuid),public.get_account_preferences(),public.set_account_preferences(text,uuid,bigint,uuid) from public,anon,authenticated,service_role;
grant execute on function private.get_account_preferences(),private.set_account_preferences(text,uuid,bigint,uuid),public.get_account_preferences(),public.set_account_preferences(text,uuid,bigint,uuid) to authenticated;
grant create on schema private to fact_runtime;
alter function private.get_account_preferences() owner to fact_runtime;
alter function private.set_account_preferences(text,uuid,bigint,uuid) owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
