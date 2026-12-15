begin;
-- 008: central Daily content; first action forever per account/story; no rewards.
create table private.daily_configuration (
 singleton boolean primary key check(singleton), default_timezone text not null,
 version bigint not null default 1 check(version>0)
);
create table app.daily_account_settings (
 user_id uuid primary key references app.profiles on delete restrict, timezone text not null,
 version bigint not null default 1 check(version>0), updated_at timestamptz not null default clock_timestamp()
);
create table app.daily_stories (
 id uuid primary key default gen_random_uuid(), story_key text not null unique check(story_key ~ '^[A-Za-z0-9_-]{2,60}$'),
 city_id uuid references app.cities on delete restrict, fact_id bigint references app.facts on delete restrict,
 created_by uuid not null references app.profiles on delete restrict, created_at timestamptz not null default clock_timestamp(),
 version bigint not null default 1 check(version>0)
);
create table app.daily_story_versions (
 id uuid primary key default gen_random_uuid(), story_id uuid not null references app.daily_stories on delete restrict,
 revision integer not null check(revision>0), format text not null check(format in ('odd','truefalse','city','estimate')),
 state text not null default 'draft' check(state in ('draft','published')),
 difficulty smallint not null default 2 check(difficulty between 1 and 3), appeal smallint not null default 3 check(appeal between 1 and 5),
 minimum numeric, maximum numeric, step numeric, tolerance numeric,
 validator_version smallint not null default 1 check(validator_version=1),
 created_by uuid not null references app.profiles on delete restrict, created_at timestamptz not null default clock_timestamp(), published_at timestamptz,
 unique(story_id,revision), unique(story_id,id),
 check((state='draft' and published_at is null) or (state='published' and published_at is not null)),
 check((format='estimate' and minimum is not null and maximum is not null and step is not null and tolerance is not null and minimum<maximum and step>0 and tolerance>0 and
 minimum::text not in ('NaN','Infinity','-Infinity') and maximum::text not in ('NaN','Infinity','-Infinity') and step::text not in ('NaN','Infinity','-Infinity') and tolerance::text not in ('NaN','Infinity','-Infinity')) or
 (format<>'estimate' and minimum is null and maximum is null and step is null and tolerance is null))
);
create table app.daily_story_texts (
 version_id uuid not null references app.daily_story_versions on delete restrict, language text not null check(language in ('de','en')),
 teaser text not null check(length(btrim(teaser)) between 1 and 60), question text not null check(length(btrim(question)) between 1 and 500),
 title text not null check(length(btrim(title)) between 1 and 150), body text not null check(length(btrim(body)) between 1 and 16000),
 source text not null check(length(btrim(source)) between 1 and 4000), unit text check(unit is null or length(btrim(unit)) between 1 and 100),
 answer_label text check(answer_label is null or length(btrim(answer_label)) between 1 and 500), primary key(version_id,language)
);
-- Option identity is shared across languages, so translation cannot reorder the answer ID.
create table app.daily_story_options (
 version_id uuid not null references app.daily_story_versions on delete restrict,
 choice_id text not null check(choice_id ~ '^[A-Za-z0-9_-]{1,64}$'), position smallint not null check(position between 1 and 10),
 primary key(version_id,choice_id), unique(version_id,position)
);
create table app.daily_story_option_texts (
 version_id uuid not null, choice_id text not null, language text not null, label text not null check(length(btrim(label)) between 1 and 2000),
 primary key(version_id,choice_id,language),
 foreign key(version_id,choice_id) references app.daily_story_options on delete restrict,
 foreign key(version_id,language) references app.daily_story_texts on delete restrict
);
create table private.daily_story_solutions (
 version_id uuid primary key references app.daily_story_versions on delete restrict,
 correct_choice_id text, expected_number numeric check(expected_number is null or expected_number::text not in ('NaN','Infinity','-Infinity')),
 foreign key(version_id,correct_choice_id) references app.daily_story_options(version_id,choice_id) on delete restrict,
 check(num_nonnulls(correct_choice_id,expected_number)=1)
);
create table app.daily_schedule (
 issue_date date primary key check(isfinite(issue_date)), version_id uuid not null references app.daily_story_versions on delete restrict,
 planned_by uuid not null references app.profiles on delete restrict, planned_at timestamptz not null default clock_timestamp(),
 version bigint not null default 1 check(version>0)
);
create index daily_schedule_version on app.daily_schedule(version_id,issue_date);
create table app.daily_answers (
 user_id uuid not null references app.profiles on delete restrict, story_id uuid not null, version_id uuid not null,
 action text not null check(action in ('read','skip','answer')), choice_id text, number_value numeric,
 correct boolean, near boolean not null default false,
 received_at timestamptz not null default clock_timestamp(), client_recorded_at timestamptz,
 server_day date not null, timezone text not null, operation_id uuid not null,
 primary key(user_id,story_id),
 foreign key(user_id,operation_id) references private.command_receipts(actor_id,operation_id) on delete restrict deferrable initially deferred,
 foreign key(story_id,version_id) references app.daily_story_versions(story_id,id) on delete restrict,
 foreign key(version_id,choice_id) references app.daily_story_options(version_id,choice_id) on delete restrict,
 check(client_recorded_at is null or isfinite(client_recorded_at)),
 check(number_value is null or number_value::text not in ('NaN','Infinity','-Infinity')),
 check((action in ('read','skip') and choice_id is null and number_value is null and correct is null and not near) or
 (action='answer' and num_nonnulls(choice_id,number_value)=1 and correct is not null and (not near or not correct)))
);
create index daily_answers_history on app.daily_answers(user_id,received_at desc,story_id desc);
create index daily_answers_version on app.daily_answers(user_id,version_id);
create index daily_story_city on app.daily_stories(city_id) where city_id is not null;
create index daily_story_fact on app.daily_stories(fact_id) where fact_id is not null;
create index daily_story_author on app.daily_stories(created_by);
create index daily_version_author on app.daily_story_versions(created_by);
create index daily_label_language on app.daily_story_option_texts(version_id,language);
create index daily_plan_author on app.daily_schedule(planned_by);
create index daily_answer_version_fk on app.daily_answers(story_id,version_id);
create index daily_answer_choice_fk on app.daily_answers(version_id,choice_id) where choice_id is not null;
create function private.daily_valid_timezone(p_zone text) returns boolean language sql stable security invoker set search_path='' as $$
 select p_zone is not null and exists(select 1 from pg_catalog.pg_timezone_names where name=p_zone and (name like '%/%' or name='UTC') and name not like 'posix/%' and name not like 'right/%');
$$;
create function private.daily_timezone_guard() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if not private.daily_valid_timezone(new.timezone) then raise exception using errcode='22023',message='IANA timezone required'; end if;
 new.updated_at:=clock_timestamp(); return new;
end $$;
create function private.daily_config_guard() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if current_user<>'postgres' or tg_op='DELETE' then raise exception using errcode='42501',message='trusted Daily configuration only'; end if;
 if not private.daily_valid_timezone(new.default_timezone) then raise exception using errcode='22023',message='IANA default timezone required'; end if;
 if tg_op='UPDATE' and new.version<>old.version+1 then raise exception using errcode='40001',message='Daily configuration version conflict'; end if;
 return new;
end $$;
create trigger daily_timezone_validate before insert or update on app.daily_account_settings for each row execute function private.daily_timezone_guard();
create trigger daily_config_validate before insert or update or delete on private.daily_configuration for each row execute function private.daily_config_guard();
insert into private.daily_configuration(singleton,default_timezone) values(true,'Europe/Berlin');
create function private.daily_context(p_now timestamptz) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('timezone',z.zone,'server_day',((p_now at time zone z.zone)-interval '4 hours')::date)
 from (select coalesce((select timezone from app.daily_account_settings where user_id=private.request_actor()),(select default_timezone from private.daily_configuration where singleton)) as zone) z;
$$;
create function private.daily_latest_day(p_now timestamptz) returns date language sql stable security invoker set search_path='' as $$
 select max(((p_now at time zone name)-interval '4 hours')::date) from pg_catalog.pg_timezone_names
 where (name like '%/%' or name='UTC') and name not like 'posix/%' and name not like 'right/%';
$$;
create function private.daily_child_guard() returns trigger language plpgsql security definer set search_path='' as $$
declare parent_id uuid; current_state text;
begin
 parent_id:=case when tg_op='DELETE' then old.version_id else new.version_id end;
 if tg_op='UPDATE' and new.version_id<>old.version_id then raise exception using errcode='55000',message='cannot move Daily child'; end if;
 select state into current_state from app.daily_story_versions where id=parent_id for update;
 if not found or current_state<>'draft' then raise exception using errcode='55000',message='published Daily version immutable'; end if;
 if tg_op='DELETE' then return old; end if; return new;
end $$;
create function private.daily_version_guard() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if tg_op='DELETE' then raise exception using errcode='55000',message='Daily versions retained'; end if;
 if tg_op='UPDATE' then
  if old.state='published' or new.id<>old.id or new.story_id<>old.story_id or new.revision<>old.revision or new.created_by<>old.created_by or new.created_at<>old.created_at then raise exception using errcode='55000',message='immutable Daily identity/published version'; end if;
 elsif new.state<>'draft' then raise exception using errcode='55000',message='create Daily draft before publication'; end if;
 if tg_op='UPDATE' and new.state='published' then perform private.daily_validate(new.id); new.published_at:=clock_timestamp(); end if;
 return new;
end $$;
create function private.daily_story_guard() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if tg_op='DELETE' or new.id<>old.id or new.story_key<>old.story_key or new.city_id is distinct from old.city_id or new.fact_id is distinct from old.fact_id or new.created_by<>old.created_by or new.created_at<>old.created_at then raise exception using errcode='55000',message='Daily story identity retained'; end if;
 return new;
end $$;
create function private.daily_schedule_guard() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='DELETE' or (tg_op='UPDATE' and (new.issue_date<>old.issue_date or old.issue_date<=private.daily_latest_day(clock_timestamp()))) then raise exception using errcode='55000',message='issued Daily schedule immutable'; end if;
 perform 1 from app.daily_story_versions where id=new.version_id and state='published' for share;
 if not found then raise exception using errcode='23514',message='published Daily version required for plan'; end if;
 new.planned_at:=clock_timestamp(); return new;
end $$;
create trigger daily_version_freeze before insert or update or delete on app.daily_story_versions for each row execute function private.daily_version_guard();
create trigger daily_story_identity before update or delete on app.daily_stories for each row execute function private.daily_story_guard();
create trigger daily_schedule_freeze before insert or update or delete on app.daily_schedule for each row execute function private.daily_schedule_guard();
create trigger daily_answer_immutable before update or delete on app.daily_answers for each row execute function private.append_only();
do $$ declare ns text; t text; begin
 foreach t in array array['daily_story_texts','daily_story_options','daily_story_option_texts'] loop
  execute format('create trigger daily_child_freeze before insert or update or delete on app.%I for each row execute function private.daily_child_guard()',t);
 end loop;
 create trigger daily_solution_freeze before insert or update or delete on private.daily_story_solutions for each row execute function private.daily_child_guard();
 foreach t in array array['daily_account_settings','daily_stories','daily_story_versions','daily_story_texts','daily_story_options','daily_story_option_texts','daily_schedule','daily_answers'] loop
  execute format('alter table app.%I enable row level security',t);
  execute format('revoke all on app.%I from public,anon,authenticated,service_role',t);
 end loop;
 alter table private.daily_configuration enable row level security;
 alter table private.daily_story_solutions enable row level security;
 revoke all on private.daily_configuration,private.daily_story_solutions from public,anon,authenticated,service_role;
end $$;
create function private.daily_validate(p_version uuid) returns void language plpgsql security invoker set search_path='' as $$
declare v app.daily_story_versions; sol private.daily_story_solutions; expected_count int; n int;
begin
 select * into strict v from app.daily_story_versions where id=p_version for update;
 select * into sol from private.daily_story_solutions where version_id=p_version;
 if not found then raise exception using errcode='23514',message='Daily solution required'; end if;
 if (select count(*) from app.daily_story_texts where version_id=p_version)<>2 then raise exception using errcode='23514',message='complete DE/EN required'; end if;
 expected_count:=case v.format when 'odd' then 3 when 'city' then 4 when 'truefalse' then 2 else 0 end;
 if (select count(*) from app.daily_story_options where version_id=p_version)<>expected_count then raise exception using errcode='23514',message='Daily option count mismatch'; end if;
 if exists(select 1 from (select position,row_number() over(order by position) expected from app.daily_story_options where version_id=p_version) x where position<>expected) then raise exception using errcode='23514',message='contiguous Daily option positions required'; end if;
 if (select count(*) from app.daily_story_option_texts where version_id=p_version)<>2*expected_count then raise exception using errcode='23514',message='translated choices required'; end if;
 if v.format='estimate' then
  if sol.expected_number is null or sol.correct_choice_id is not null or sol.expected_number<v.minimum or sol.expected_number>v.maximum or exists(select 1 from app.daily_story_texts where version_id=p_version and (unit is null or answer_label is null)) then raise exception using errcode='23514',message='complete finite estimate solution/labels required'; end if;
 elsif sol.correct_choice_id is null or sol.expected_number is not null then raise exception using errcode='23514',message='Daily choice solution required'; end if;
end $$;
create function private.daily_save_draft(p_key text,p_expected_version bigint,p_document jsonb,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; story app.daily_stories; ver app.daily_story_versions; item jsonb; rev int;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('key',p_key,'expected_version',p_expected_version,'document',p_document,'reason',p_reason);
 cached:=private.command_begin(p_operation,'daily_save_draft',args); if cached is not null then return cached; end if;
 if p_expected_version is null or p_expected_version<0 or p_document is null or jsonb_typeof(p_document)<>'object' or octet_length(p_document::text)>65536 or nullif(btrim(p_reason),'') is null then raise exception using errcode='22023',message='bounded document, expected version and reason required'; end if;
 if exists(select 1 from jsonb_object_keys(p_document) k where k not in ('city_id','fact_id','format','difficulty','appeal','minimum','maximum','step','tolerance','texts','options','solution')) then raise exception using errcode='22023',message='unknown Daily document field'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.daily.story:'||p_key,0));
 select * into story from app.daily_stories where story_key=p_key for update;
 if not found then
  if p_expected_version<>0 then raise exception using errcode='40001',message='new story expected version must be zero'; end if;
  insert into app.daily_stories(story_key,city_id,fact_id,created_by) values(p_key,(p_document->>'city_id')::uuid,(p_document->>'fact_id')::bigint,private.request_actor()) returning * into story;
 else
  if story.version<>p_expected_version then raise exception using errcode='40001',message='Daily story version conflict'; end if;
  if story.city_id is distinct from (p_document->>'city_id')::uuid or story.fact_id is distinct from (p_document->>'fact_id')::bigint then raise exception using errcode='55000',message='story source identity cannot change'; end if;
  update app.daily_stories set version=version+1 where id=story.id returning * into story;
 end if;
 select coalesce(max(revision),0)+1 into rev from app.daily_story_versions where story_id=story.id;
 insert into app.daily_story_versions(story_id,revision,format,difficulty,appeal,minimum,maximum,step,tolerance,created_by)
 values(story.id,rev,p_document->>'format',coalesce((p_document->>'difficulty')::smallint,2),coalesce((p_document->>'appeal')::smallint,3),(p_document->>'minimum')::numeric,(p_document->>'maximum')::numeric,(p_document->>'step')::numeric,(p_document->>'tolerance')::numeric,private.request_actor()) returning * into ver;
 if jsonb_typeof(p_document->'texts') is distinct from 'array' or jsonb_typeof(p_document->'options') is distinct from 'array' or jsonb_typeof(p_document->'solution') is distinct from 'object' then raise exception using errcode='22023',message='texts/options arrays and typed solution required'; end if;
 if jsonb_array_length(p_document->'texts')>2 or jsonb_array_length(p_document->'options')>10 or exists(select 1 from jsonb_object_keys(p_document->'solution') k where k not in ('correct_choice_id','expected_number')) then raise exception using errcode='22023',message='bounded arrays/typed solution required'; end if;
 for item in select value from jsonb_array_elements(p_document->'texts') loop
  if jsonb_typeof(item)<>'object' or exists(select 1 from jsonb_object_keys(item) k where k not in ('language','teaser','question','title','body','source','unit','answer_label')) then raise exception using errcode='22023',message='unknown Daily text field'; end if;
  insert into app.daily_story_texts(version_id,language,teaser,question,title,body,source,unit,answer_label)
  values(ver.id,item->>'language',item->>'teaser',item->>'question',item->>'title',item->>'body',item->>'source',item->>'unit',item->>'answer_label');
 end loop;
 for item in select value from jsonb_array_elements(p_document->'options') loop
  if jsonb_typeof(item)<>'object' or exists(select 1 from jsonb_object_keys(item) k where k not in ('id','position','de','en')) then raise exception using errcode='22023',message='unknown Daily option field'; end if;
  insert into app.daily_story_options(version_id,choice_id,position) values(ver.id,item->>'id',(item->>'position')::smallint);
  insert into app.daily_story_option_texts(version_id,choice_id,language,label) select ver.id,item->>'id',lang,item->>lang from (values('de'),('en')) x(lang) where item ? lang;
 end loop;
 insert into private.daily_story_solutions(version_id,correct_choice_id,expected_number) values(ver.id,p_document->'solution'->>'correct_choice_id',(p_document->'solution'->>'expected_number')::numeric);
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'daily_draft','daily_story',story.id::text,p_reason,p_operation,jsonb_build_object('version_id',ver.id,'revision',rev));
 return private.command_finish(p_operation,'daily_save_draft',args,story.version,jsonb_build_object('story_id',story.id,'version_id',ver.id,'revision',rev,'state','draft'));
end $$;
create function private.daily_publish(p_version uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.daily_stories; v app.daily_story_versions; story_uuid uuid;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('version_id',p_version,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'daily_publish',args); if cached is not null then return cached; end if;
 if p_expected_version is null or nullif(btrim(p_reason),'') is null then raise exception using errcode='22023',message='expected version/reason required'; end if;
 select story_id into story_uuid from app.daily_story_versions where id=p_version;
 select * into s from app.daily_stories where id=story_uuid for update;
 if not found or s.version<>p_expected_version then raise exception using errcode='40001',message='Daily story version conflict'; end if;
 select * into v from app.daily_story_versions where id=p_version for update;
 if v.state<>'draft' then raise exception using errcode='55000',message='draft required'; end if;
 perform private.daily_validate(v.id);
 update app.daily_story_versions set state='published',published_at=clock_timestamp() where id=v.id;
 update app.daily_stories set version=version+1 where id=s.id returning * into s;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'daily_publish','daily_story',s.id::text,p_reason,p_operation,jsonb_build_object('version_id',v.id));
 return private.command_finish(p_operation,'daily_publish',args,s.version,jsonb_build_object('story_id',s.id,'version_id',v.id,'state','published'));
end $$;
create function private.daily_plan(p_day date,p_version uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; planned app.daily_schedule;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('day',p_day,'version_id',p_version,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'daily_plan',args); if cached is not null then return cached; end if;
 if p_day is null or not isfinite(p_day) or p_version is null or p_expected_version is null or p_expected_version<0 or nullif(btrim(p_reason),'') is null then raise exception using errcode='22023',message='finite day/version/reason required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.daily.plan:'||p_day::text,0));
 select * into planned from app.daily_schedule where issue_date=p_day for update;
 if found then
  if planned.version<>p_expected_version then raise exception using errcode='40001',message='Daily plan version conflict'; end if;
  update app.daily_schedule set version_id=p_version,version=version+1,planned_by=private.request_actor() where issue_date=p_day returning * into planned;
 else
  if p_expected_version<>0 then raise exception using errcode='40001',message='new plan expected version zero'; end if;
  insert into app.daily_schedule(issue_date,version_id,planned_by) values(p_day,p_version,private.request_actor()) returning * into planned;
 end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'daily_plan','daily_issue',p_day::text,p_reason,p_operation,jsonb_build_object('version_id',p_version,'plan_version',planned.version));
 return private.command_finish(p_operation,'daily_plan',args,planned.version,jsonb_build_object('issue_date',p_day,'version_id',p_version));
end $$;
create function private.daily_set_timezone(p_zone text,p_expected_version bigint,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; own app.daily_account_settings;
begin
 args:=jsonb_build_object('timezone',p_zone,'expected_version',p_expected_version);
 cached:=private.command_begin(p_operation,'daily_set_timezone',args); if cached is not null then return cached; end if;
 if p_expected_version is null or p_expected_version<0 or not private.daily_valid_timezone(p_zone) then raise exception using errcode='22023',message='IANA timezone/expected version required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.daily.zone:'||private.request_actor()::text,0));
 select * into own from app.daily_account_settings where user_id=private.request_actor() for update;
 if found then
  if own.version<>p_expected_version then raise exception using errcode='40001',message='Daily timezone version conflict'; end if;
  update app.daily_account_settings set timezone=p_zone,version=version+1 where user_id=private.request_actor() returning * into own;
 else
  if p_expected_version<>0 then raise exception using errcode='40001',message='new timezone expected version zero'; end if;
  insert into app.daily_account_settings(user_id,timezone) values(private.request_actor(),p_zone) returning * into own;
 end if;
 return private.command_finish(p_operation,'daily_set_timezone',args,own.version,private.daily_context(clock_timestamp()));
end $$;
-- Question projection excludes body/source/solution and city/fact identifiers for city quizzes.
create function private.daily_question(p_version uuid,p_language text) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('story_id',s.id,'version_id',v.id,'revision',v.revision,'format',v.format,'language',t.language,
 'teaser',t.teaser,'question',t.question,'difficulty',v.difficulty,'appeal',v.appeal,'unit',t.unit,'minimum',v.minimum,'maximum',v.maximum,'step',v.step,
 'city_id',case when v.format<>'city' then s.city_id end,'fact_id',case when v.format<>'city' then s.fact_id end,
 'options',coalesce((select jsonb_agg(jsonb_build_object('id',o.choice_id,'label',ot.label) order by o.position) from app.daily_story_options o join app.daily_story_option_texts ot on ot.version_id=o.version_id and ot.choice_id=o.choice_id and ot.language=p_language where o.version_id=v.id),'[]'::jsonb))
 from app.daily_story_versions v join app.daily_stories s on s.id=v.story_id join app.daily_story_texts t on t.version_id=v.id and t.language=p_language where v.id=p_version and v.state='published';
$$;
create function private.daily_reveal(p_version uuid,p_language text) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('title',t.title,'body',t.body,'source',t.source,'answer_label',t.answer_label,'correct_choice_id',sol.correct_choice_id,'expected_number',sol.expected_number,'city_id',s.city_id,'fact_id',s.fact_id)
 from app.daily_answers a join app.daily_story_versions v on v.id=a.version_id join app.daily_stories s on s.id=a.story_id join app.daily_story_texts t on t.version_id=v.id and t.language=p_language join private.daily_story_solutions sol on sol.version_id=v.id
 where a.user_id=private.request_actor() and a.version_id=p_version;
$$;
create function private.daily_get(p_version uuid,p_language text) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v app.daily_story_versions; answer app.daily_answers; context jsonb;
begin
 if p_language is null or p_language not in ('de','en') then raise exception using errcode='22023',message='Daily language de/en required'; end if;
 context:=private.daily_context(clock_timestamp());
 select * into v from app.daily_story_versions where id=p_version and state='published';
 if not found then raise exception using errcode='22023',message='Daily unavailable'; end if;
 select * into answer from app.daily_answers where user_id=private.request_actor() and story_id=v.story_id;
 if answer.version_id is distinct from v.id and not exists(select 1 from app.daily_schedule where version_id=v.id and issue_date<=(context->>'server_day')::date) then raise exception using errcode='22023',message='Daily not issued'; end if;
 return context||jsonb_build_object('requested_version_id',v.id,'question',private.daily_question(coalesce(answer.version_id,v.id),p_language),'completed_story',answer.story_id is not null,'history',case when answer.story_id is not null then to_jsonb(answer)-'user_id' end,'reveal',private.daily_reveal(answer.version_id,p_language));
end $$;
create function private.daily_today(p_language text) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare context jsonb; v uuid;
begin
 if p_language is null or p_language not in ('de','en') then raise exception using errcode='22023',message='Daily language de/en required'; end if;
 context:=private.daily_context(clock_timestamp());
 select version_id into v from app.daily_schedule where issue_date=(context->>'server_day')::date;
 if v is null then return context||jsonb_build_object('scheduled',null); end if;
 return context||jsonb_build_object('scheduled',private.daily_get(v,p_language));
end $$;
create function private.daily_submit(p_version uuid,p_action text,p_choice text,p_number numeric,p_client_recorded_at timestamptz,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; v app.daily_story_versions; sol private.daily_story_solutions; answer app.daily_answers; context jsonb; action_now timestamptz; is_correct boolean; is_near boolean:=false;
begin
 args:=jsonb_build_object('version_id',p_version,'action',p_action,'choice',p_choice,'number',p_number,'client_recorded_at',p_client_recorded_at at time zone 'UTC');
 cached:=private.command_begin(p_operation,'daily_submit',args); if cached is not null then return cached; end if;
 if p_version is null or p_action is null or p_action not in ('read','skip','answer') or (p_client_recorded_at is not null and not isfinite(p_client_recorded_at)) then raise exception using errcode='22023',message='valid Daily action/version/client timestamp required'; end if;
 select * into v from app.daily_story_versions where id=p_version and state='published' for share;
 if not found then raise exception using errcode='22023',message='published Daily version required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.daily.answer:'||private.request_actor()::text||v.story_id::text,0));
 select * into answer from app.daily_answers where user_id=private.request_actor() and story_id=v.story_id;
 if not found then
  action_now:=clock_timestamp();
  context:=private.daily_context(action_now);
  if not exists(select 1 from app.daily_schedule where version_id=v.id and issue_date<=(context->>'server_day')::date) then raise exception using errcode='22023',message='Daily not issued'; end if;
  if p_action in ('read','skip') then
   if p_choice is not null or p_number is not null then raise exception using errcode='22023',message='read/skip cannot contain an answer'; end if;
  else
   select * into strict sol from private.daily_story_solutions where version_id=v.id;
   if v.format='estimate' then
    if p_choice is not null or p_number is null or p_number::text in ('NaN','Infinity','-Infinity') or p_number<v.minimum or p_number>v.maximum or mod(p_number-v.minimum,v.step)<>0 then raise exception using errcode='22023',message='finite bounded estimate required'; end if;
    is_correct:=abs(p_number-sol.expected_number)<=v.tolerance/2;
    is_near:=not is_correct and abs(p_number-sol.expected_number)<=v.tolerance*1.5;
   else
    if p_number is not null or p_choice is null or not exists(select 1 from app.daily_story_options where version_id=v.id and choice_id=p_choice) then raise exception using errcode='22023',message='valid Daily choice required'; end if;
    is_correct:=p_choice=sol.correct_choice_id;
   end if;
  end if;
  insert into app.daily_answers(user_id,story_id,version_id,action,choice_id,number_value,correct,near,client_recorded_at,received_at,server_day,timezone,operation_id)
  values(private.request_actor(),v.story_id,v.id,p_action,p_choice,p_number,is_correct,is_near,p_client_recorded_at,action_now,(context->>'server_day')::date,context->>'timezone',p_operation) returning * into answer;
 end if;
 return private.command_finish(p_operation,'daily_submit',args,1,jsonb_build_object('history',to_jsonb(answer)-'user_id','reveal',jsonb_build_object('de',private.daily_reveal(answer.version_id,'de'),'en',private.daily_reveal(answer.version_id,'en'))));
end $$;
create function private.daily_history(p_language text,p_limit integer,p_before_at timestamptz,p_before_story uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 if p_language is null or p_language not in ('de','en') or p_limit is null or p_limit not between 1 and 100 or (p_before_at is null)<>(p_before_story is null) or (p_before_at is not null and not isfinite(p_before_at)) then raise exception using errcode='22023',message='language/bounded limit/complete cursor required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('history',to_jsonb(a)-'user_id','question',private.daily_question(a.version_id,p_language),'reveal',private.daily_reveal(a.version_id,p_language)) order by a.received_at desc,a.story_id desc)
 from (select * from app.daily_answers where user_id=private.request_actor() and (p_before_at is null or (received_at,story_id)<(p_before_at,p_before_story)) order by received_at desc,story_id desc limit p_limit) a),'[]'::jsonb);
end $$;
create function private.daily_editor_version(p_version uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.is_registered() or not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor required'; end if;
 return (select jsonb_build_object('version',to_jsonb(v),'texts',(select jsonb_agg(to_jsonb(t)) from app.daily_story_texts t where version_id=v.id),'options',(select jsonb_agg(to_jsonb(o)) from app.daily_story_options o where version_id=v.id),'labels',(select jsonb_agg(to_jsonb(ot)) from app.daily_story_option_texts ot where version_id=v.id),'solution',(select to_jsonb(sol) from private.daily_story_solutions sol where version_id=v.id)) from app.daily_story_versions v where id=p_version);
end $$;
-- API roles never SELECT Daily base tables. Whitelisted RPCs are the only API surface.
grant select,insert,update on app.daily_account_settings to fact_runtime;
create policy daily_account_runtime on app.daily_account_settings to fact_runtime using(user_id=(select private.request_actor()) and (select private.is_registered())) with check(user_id=(select private.request_actor()) and (select private.is_registered()));
grant select,insert on app.daily_stories,app.daily_story_versions,app.daily_story_texts,app.daily_story_options,app.daily_story_option_texts,app.daily_schedule to fact_runtime;
grant update(version) on app.daily_stories to fact_runtime;
grant update(state,published_at) on app.daily_story_versions to fact_runtime;
grant update(version_id,planned_by,planned_at,version) on app.daily_schedule to fact_runtime;
do $$ declare t text; begin
 foreach t in array array['daily_stories','daily_story_versions','daily_story_texts','daily_story_options','daily_story_option_texts','daily_schedule'] loop
  execute format('create policy daily_content_runtime on app.%I to fact_runtime using(true) with check(true)',t);
 end loop;
end $$;
grant select,insert on app.daily_answers to fact_runtime;
create policy daily_answer_runtime on app.daily_answers to fact_runtime using(user_id=(select private.request_actor()) and (select private.is_registered())) with check(user_id=(select private.request_actor()) and (select private.is_registered()));
grant select on private.daily_configuration to fact_runtime;
create policy daily_config_runtime on private.daily_configuration for select to fact_runtime using(true);
grant select,insert on private.daily_story_solutions to fact_runtime;
create policy daily_solution_runtime on private.daily_story_solutions to fact_runtime using(true) with check(true);
create function public.save_daily_draft(p_key text,p_expected_version bigint,p_document jsonb,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_save_draft(p_key,p_expected_version,p_document,p_reason,p_operation) $$;
create function public.publish_daily_version(p_version uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_publish(p_version,p_expected_version,p_reason,p_operation) $$;
create function public.plan_daily_issue(p_day date,p_version uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_plan(p_day,p_version,p_expected_version,p_reason,p_operation) $$;
create function public.set_daily_timezone(p_zone text,p_expected_version bigint,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_set_timezone(p_zone,p_expected_version,p_operation) $$;
create function public.get_daily_today(p_language text default 'de') returns jsonb language sql security invoker set search_path='' as $$ select private.daily_today(p_language) $$;
create function public.get_daily_story(p_version uuid,p_language text default 'de') returns jsonb language sql security invoker set search_path='' as $$ select private.daily_get(p_version,p_language) $$;
create function public.submit_daily_action(p_version uuid,p_action text,p_choice text,p_number numeric,p_client_recorded_at timestamptz,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_submit(p_version,p_action,p_choice,p_number,p_client_recorded_at,p_operation) $$;
create function public.get_daily_history(p_language text default 'de',p_limit integer default 50,p_before_at timestamptz default null,p_before_story uuid default null) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_history(p_language,p_limit,p_before_at,p_before_story) $$;
create function public.get_daily_editor_version(p_version uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.daily_editor_version(p_version) $$;
-- Explicit ACLs BEFORE transferring NOINHERIT-owned functions.
do $$ declare f record; begin
 for f in select p.oid::regprocedure signature from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='private' and p.proname like 'daily_%' loop
  execute format('revoke execute on function %s from public,anon,authenticated,service_role,fact_runtime',f.signature);
 end loop;
end $$;
revoke execute on function public.save_daily_draft(text,bigint,jsonb,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.save_daily_draft(text,bigint,jsonb,text,uuid),private.daily_save_draft(text,bigint,jsonb,text,uuid) to authenticated;
revoke execute on function public.publish_daily_version(uuid,bigint,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.publish_daily_version(uuid,bigint,text,uuid),private.daily_publish(uuid,bigint,text,uuid) to authenticated;
revoke execute on function public.plan_daily_issue(date,uuid,bigint,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.plan_daily_issue(date,uuid,bigint,text,uuid),private.daily_plan(date,uuid,bigint,text,uuid) to authenticated;
revoke execute on function public.set_daily_timezone(text,bigint,uuid) from public,anon,authenticated,service_role;
grant execute on function public.set_daily_timezone(text,bigint,uuid),private.daily_set_timezone(text,bigint,uuid) to authenticated;
revoke execute on function public.get_daily_today(text) from public,anon,authenticated,service_role;
grant execute on function public.get_daily_today(text),private.daily_today(text) to anon,authenticated;
revoke execute on function public.get_daily_story(uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.get_daily_story(uuid,text),private.daily_get(uuid,text) to anon,authenticated;
revoke execute on function public.submit_daily_action(uuid,text,text,numeric,timestamptz,uuid) from public,anon,authenticated,service_role;
grant execute on function public.submit_daily_action(uuid,text,text,numeric,timestamptz,uuid),private.daily_submit(uuid,text,text,numeric,timestamptz,uuid) to authenticated;
revoke execute on function public.get_daily_history(text,integer,timestamptz,uuid) from public,anon,authenticated,service_role;
grant execute on function public.get_daily_history(text,integer,timestamptz,uuid),private.daily_history(text,integer,timestamptz,uuid) to authenticated;
revoke execute on function public.get_daily_editor_version(uuid) from public,anon,authenticated,service_role;
grant execute on function public.get_daily_editor_version(uuid),private.daily_editor_version(uuid) to authenticated;
grant execute on function private.daily_valid_timezone(text),private.daily_latest_day(timestamptz) to fact_runtime;
grant create on schema private to fact_runtime;
do $$ declare f record; begin
 for f in select p.oid::regprocedure signature from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='private' and p.proname like 'daily_%' and p.proname not in ('daily_valid_timezone','daily_latest_day','daily_config_guard') loop
  execute format('alter function %s owner to fact_runtime',f.signature);
 end loop;
end $$;
revoke create on schema private from fact_runtime;
commit;
