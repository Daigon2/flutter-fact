begin;
-- P121: was nach dem Abschicken einer Geschichte geschieht (E-652 bis E-658).
-- Vertrag zur App und zur Redaktion in docs/rebuild/p121-geschichten-danach.md.
--
-- 1. list_open_submissions: die offenen Einreichungen für die Redaktion, die älteste
--    zuerst, mit allem, was eine Entscheidung braucht. Ohne E-Mail und ohne
--    Kontokennung; den Benutzernamen nur, wenn er an der Geschichte stehen soll.
-- 2. list_my_submissions und get_my_submission nennen in taken_down, wann und
--    warum eine erschienene Geschichte heruntergenommen wurde. get_my_submission
--    nennt in published, was heute an der Geschichte steht.
-- 3. Die Quelle der Person kommt bei der Freigabe an die Geschichte
--    (source_display). Die Redaktion ändert sie mit p_corrections.texts oder lässt
--    sie mit null weg.
-- 4. Einreichen prüft Längen und höchstens 10 Geschichten in 24 Stunden je Konto.
--    Entwürfe bleiben frei. Die Zahlen stehen als versionierte Regel in
--    private.submission_rules.
-- 5. Die Freigabe lehnt eine Stadt ab, deren Mitte weiter als 30 km entfernt ist,
--    wie die App es rechnet (cityAt). Wohin Orte ohne Stadt gehören, entscheidet
--    weiter P106 (D36).
-- 6. Neuer Meldegrund incorrect, nur für Geschichten.
-- 7. Eine Einreichung darf den Namen der gewählten Stelle mitschicken (place_name).
--    Er steht in der Warteschlange und wird nicht von selbst veröffentlicht.
--
-- Nur Neues: eine Tabelle, ein Index je Leseweg, Felder in Antworten. Kein
-- bestehendes Recht fällt weg. fact_runtime liest dazu vom Protokoll genau die
-- Zeilen des Herunternehmens, API-Rollen weiterhin keine.
--
-- Rückweg: die Rümpfe von transition_submission, get_my_submission und
-- list_my_submissions aus 20261223100000, die von approve_new_fact_submission,
-- get_story_terms und require_submission_options aus 20261222180000 und
-- report_reason_valid aus 20261222120000 wieder einspielen, dann die neuen
-- Funktionen, die Tabelle, die Indexe und die Policy löschen. Meldungen mit
-- incorrect vorher auf other setzen, dann den alten Check.

-- 1. Regeln ------------------------------------------------------------------------
-- Es gilt die Zeile mit der höchsten version. body_min 0 heißt: keine Untergrenze.
-- Längen zählen Zeichen, nicht Bytes, ohne Leerraum am Rand.
create table private.submission_rules (
 version bigint primary key check(version>0),
 daily_limit integer not null check(daily_limit between 1 and 1000),
 body_min integer not null check(body_min between 0 and 1000),
 body_max integer not null check(body_max between 1000 and 16000),
 title_max integer not null check(title_max between 20 and 500),
 city_reach_m integer not null check(city_reach_m between 1000 and 200000),
 created_at timestamptz not null default clock_timestamp()
);
create trigger submission_rules_immutable before update or delete on private.submission_rules for each row execute function private.append_only();
alter table private.submission_rules enable row level security;
revoke all on private.submission_rules from public,anon,authenticated,service_role;
grant select on private.submission_rules to fact_runtime;
create policy runtime_submission_rules_read on private.submission_rules for select to fact_runtime using(true);

-- Nur vertrauenswürdiges SQL, wie configure_puzzle_hint_prices.
create function private.configure_submission_rules(p_daily_limit integer,p_body_min integer,p_body_max integer,p_title_max integer,p_city_reach_m integer,p_expected_version bigint,p_reason text) returns bigint language plpgsql security invoker set search_path='' as $$
declare current_version bigint;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted SQL submission configuration required'; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='configuration reason required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.submission.config',0));
 select coalesce(max(version),0) into current_version from private.submission_rules;
 if current_version is distinct from p_expected_version then raise exception using errcode='40001',message='submission rule version conflict'; end if;
 insert into private.submission_rules(version,daily_limit,body_min,body_max,title_max,city_reach_m)
 values(current_version+1,p_daily_limit,p_body_min,p_body_max,p_title_max,p_city_reach_m);
 insert into private.audit_log(action,entity_type,entity_id,reason,changes)
 values('configure_submission_rules','submission_rule',(current_version+1)::text,p_reason,jsonb_build_object('daily_limit',p_daily_limit,'body_min',p_body_min,
  'body_max',p_body_max,'title_max',p_title_max,'city_reach_m',p_city_reach_m,'database_role',current_user));
 return current_version+1;
end $$;
revoke execute on function private.configure_submission_rules(integer,integer,integer,integer,integer,bigint,text) from public,anon,authenticated,service_role,fact_runtime;
select private.configure_submission_rules(10,80,10000,120,30000,0,'P121: Laengen und 30 km wie in der App, zehn Einreichungen am Tag');

-- 2. Lesewege -----------------------------------------------------------------------
-- updated_at einer eingereichten Zeile ist der Zeitpunkt des Einreichens: danach
-- ändert sie erst die Entscheidung oder das Zurückziehen.
create index submissions_waiting on app.fact_submissions(updated_at,id) where state='submitted';
create index audit_fact_archived on private.audit_log(entity_id) where entity_type='fact' and action='archive';
-- Der Grund steht nur im Protokoll. fact_runtime bekommt genau diese Zeilen zu lesen,
-- und davon nicht, wer entschieden hat.
grant select(id,action,entity_type,entity_id,reason,occurred_at) on private.audit_log to fact_runtime;
create policy runtime_audit_archived on private.audit_log for select to fact_runtime using(entity_type='fact' and action='archive');

-- 3. Meldegrund ----------------------------------------------------------------------
alter table app.content_reports drop constraint content_reports_reason_check;
alter table app.content_reports add constraint content_reports_reason_check check(reason in ('offensive','sexual','violence','spam','personal_data','impersonation','incorrect','other'));
-- An der Tabelle und nicht in report_content, das ein offener Vorschlag ersetzt.
alter table app.content_reports add constraint content_reports_incorrect_check check(reason<>'incorrect' or target_type='fact');

-- 4. Bausteine -------------------------------------------------------------------------
-- Zeichen ohne Leerraum am Rand, 0 für alles, was kein Text ist.
create function private.trimmed_length(p_value jsonb) returns integer language sql immutable security invoker set search_path='' as $$
 select case when jsonb_typeof(p_value)='string' then char_length(regexp_replace(p_value #>> '{}','^\s+|\s+$','','g')) else 0 end
$$;
-- Titel und Text in jeder geschriebenen Sprache. Eigene Codes, damit die App den
-- Grund sagen kann: 23514 fehlt oder zu kurz, 22023 zu lang.
create function private.require_submission_texts(p_payload jsonb) returns void language plpgsql stable security invoker set search_path='' as $$
declare r private.submission_rules; t jsonb; n integer; v_texts jsonb:=case when jsonb_typeof(p_payload->'texts')='array' then p_payload->'texts' else '[]'::jsonb end;
begin
 select * into r from private.submission_rules order by version desc limit 1;
 if r.body_min>0 and v_texts='[]'::jsonb then raise exception using errcode='23514',message='story text too short',detail='minimum: '||r.body_min; end if;
 for t in select value from jsonb_array_elements(v_texts) loop
  n:=private.trimmed_length(t->'title');
  if n=0 and r.body_min>0 then raise exception using errcode='23514',message='story title missing'; end if;
  if n>r.title_max then raise exception using errcode='22023',message='story title too long',detail='maximum: '||r.title_max; end if;
  n:=private.trimmed_length(t->'body');
  if n<r.body_min then raise exception using errcode='23514',message='story text too short',detail='minimum: '||r.body_min; end if;
  if n>r.body_max then raise exception using errcode='22023',message='story text too long',detail='maximum: '||r.body_max; end if;
 end loop;
end $$;
-- Das Tageslimit. Gezählt werden die Quittungen und nicht die Einreichungen: wer
-- zurückzieht und neu schickt, umgeht es sonst. Die Sperre je Konto reiht
-- gleichzeitige Aufrufe, der zweite zählt den ersten schon mit.
create function private.require_submission_slot() returns void language plpgsql volatile security invoker set search_path='' as $$
declare actor uuid:=private.request_actor(); v_limit integer; n bigint;
begin
 select daily_limit into v_limit from private.submission_rules order by version desc limit 1;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.submission.day:'||actor::text,0));
 select count(*) into n from private.command_receipts c
 where c.actor_id=actor and c.command='transition_submission' and c.result #>> '{data,state}'='submitted' and c.created_at>clock_timestamp()-interval '24 hours';
 if n>=v_limit then raise exception using errcode='54000',message='submission limit reached',detail=v_limit||' per 24 hours'; end if;
end $$;
-- Entfernung zur Mitte der Stadt in Metern, null ohne Mitte.
create function private.city_distance_m(p_city uuid,p_lat double precision,p_lng double precision) returns integer language sql stable security invoker set search_path='' as $$
 select round(extensions.st_distance(c.center,extensions.st_setsrid(extensions.st_makepoint(p_lng,p_lat),4326)::extensions.geography))::integer from app.cities c where c.id=p_city
$$;
create function private.city_reach_m() returns integer language sql stable security invoker set search_path='' as $$
 select city_reach_m from private.submission_rules order by version desc limit 1
$$;
-- Eine Stadt ohne Mitte lässt sich nicht prüfen und geht durch, wie bisher.
create function private.require_city_in_reach(p_city uuid,p_lat double precision,p_lng double precision) returns void language plpgsql stable security invoker set search_path='' as $$
declare v_distance integer:=private.city_distance_m(p_city,p_lat,p_lng); v_reach integer:=private.city_reach_m();
begin
 if v_distance>v_reach then raise exception using errcode='22023',message='story is too far away from the city',
  detail='distance: '||v_distance||' m, limit: '||v_reach||' m',hint='choose the right city in p_corrections'; end if;
end $$;
-- Was als Quelle an der Geschichte steht: die Korrektur der Redaktion, sonst was die
-- Person angegeben hat. null in der Korrektur heißt weglassen.
create function private.submission_source_line(p_sources jsonb,p_fixes jsonb) returns text language sql immutable security invoker set search_path='' as $$
 with fix as (select value->'source_display' as line from jsonb_array_elements(coalesce(p_fixes,'[]'::jsonb)) with ordinality x(value,n) where value ? 'source_display' order by n)
 select case when exists(select 1 from fix) then (select nullif(btrim(line #>> '{}'),'') from fix order by (jsonb_typeof(line)='null') desc limit 1)
  else (select nullif(string_agg(btrim(s.value->>'citation'),'; ' order by s.n),'') from jsonb_array_elements(p_sources) with ordinality s(value,n)
   where jsonb_typeof(s.value)='object' and btrim(s.value->>'citation')<>'') end
$$;
-- Wann und warum eine erschienene Geschichte heruntergenommen wurde, sonst null.
create function private.submission_taken_down(p_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('at',coalesce(a.occurred_at,f.updated_at),'reason',a.reason)
 from private.fact_revisions r join app.facts f on f.id=r.fact_id and f.status='archived'
 left join lateral (select l.occurred_at,l.reason from private.audit_log l where l.entity_type='fact' and l.action='archive' and l.entity_id=f.id::text order by l.id desc limit 1) a on true
 where r.submission_id=p_id order by r.revision_no limit 1
$$;
-- Was heute an der Geschichte steht, je Sprache in der Form der Einreichung.
create function private.submission_published(p_fact bigint) returns jsonb language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('category_id',f.category_id,'texts',(select coalesce(jsonb_agg(jsonb_build_object('language_code',t.language_code,'title',t.title,'body',t.body,
   'place',t.place,'source_display',t.source_display) order by t.language_code),'[]'::jsonb) from app.fact_texts t where t.fact_id=f.id and t.translation_status='approved'))
 from app.facts f where f.id=p_fact and f.status in ('published','archived')
$$;

-- 5. Die neue Angabe einer Einreichung ---------------------------------------------------
-- Rumpf aus 20261222180000; neu ist place_name.
create or replace function private.require_submission_options(p_payload jsonb) returns void language plpgsql stable security invoker set search_path='' as $$
declare v_state text;
begin
 if p_payload ? 'show_author_name' and jsonb_typeof(p_payload->'show_author_name') not in ('boolean','null') then
  raise exception using errcode='22023',message='show_author_name must be a boolean'; end if;
 if coalesce(p_payload->'place_name','null'::jsonb)<>'null'::jsonb and (jsonb_typeof(p_payload->'place_name')<>'string' or char_length(p_payload->>'place_name')>200) then
  raise exception using errcode='22023',message='place_name must be text of at most 200 characters'; end if;
 if coalesce(p_payload->'revises_submission_id','null'::jsonb)<>'null'::jsonb then
  if jsonb_typeof(p_payload->'revises_submission_id')<>'string' or p_payload->>'revises_submission_id' !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
   raise exception using errcode='22023',message='revises_submission_id must be a submission id'; end if;
  select state into v_state from app.fact_submissions where id=(p_payload->>'revises_submission_id')::uuid and author_id=private.request_actor();
  if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
  if v_state<>'rejected' then raise exception using errcode='40001',message='only a rejected submission can be revised'; end if;
 end if;
end $$;

-- 6. Die Warteschlange der Redaktion ---------------------------------------------------------
-- Ein Eintrag. Ein Entwurf darf alles enthalten: was nicht passt, wird null oder leer,
-- damit eine unlesbare Einreichung nie die ganze Liste sperrt.
create function private.open_submission_item(p_id uuid) returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare s app.fact_submissions; p jsonb; o jsonb; v_city uuid; lat double precision; lng double precision; pt extensions.geography; v_reach integer:=private.city_reach_m();
begin
 select * into strict s from app.fact_submissions where id=p_id;
 p:=s.draft_payload; o:=private.submission_summary(p);
 if p->>'city_id' ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then v_city:=(p->>'city_id')::uuid; end if;
 if jsonb_typeof(o->'latitude')='number' and jsonb_typeof(o->'longitude')='number' then
  -- Über numeric gerundet: sehr kleine Zahlen passen nicht nach double.
  lat:=round((o->>'latitude')::numeric,7); lng:=round((o->>'longitude')::numeric,7);
  pt:=extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography;
 end if;
 return jsonb_build_object(
  'id',s.id,'version',s.version,'submitted_at',s.updated_at,'target_fact_id',s.target_fact_id,
  'is_mine',s.author_id=private.request_actor(),
  'texts',case when jsonb_typeof(p->'texts')='array' then p->'texts' else '[]'::jsonb end,
  'sources',case when jsonb_typeof(p->'sources')='array' then p->'sources' else '[]'::jsonb end,
  'category_id',o->'category_id','latitude',o->'latitude','longitude',o->'longitude',
  'place_name',case when jsonb_typeof(p->'place_name')='string' then nullif(btrim(p->>'place_name'),'') end,
  'show_author_name',coalesce(p->'show_author_name'='true'::jsonb,false),
  'author_name',case when p->'show_author_name'='true'::jsonb then (select a.username from app.profiles a where a.id=s.author_id and private.username_allowed(a.username)) end,
  'city',(select jsonb_build_object('id',c.id,'slug',c.slug,'name',(select t.name from app.city_texts t where t.city_id=c.id and t.language_code='de'),
    'distance_m',private.city_distance_m(c.id,lat,lng),'within_reach',coalesce(private.city_distance_m(c.id,lat,lng)<=v_reach,true)) from app.cities c where c.id=v_city),
  'nearest_city',case when pt is not null then (select jsonb_build_object('id',c.id,'slug',c.slug,'name',(select t.name from app.city_texts t where t.city_id=c.id and t.language_code='de'),
    'distance_m',private.city_distance_m(c.id,lat,lng),'within_reach',private.city_distance_m(c.id,lat,lng)<=v_reach)
   from app.cities c where c.status='live' and c.center is not null order by extensions.st_distance(c.center,pt),c.id limit 1) end,
  'nearest_stories',case when pt is null then '[]'::jsonb else (select coalesce(jsonb_agg(jsonb_build_object('fact_id',n.id,'title',n.title,'distance_m',n.distance_m) order by n.distance_m,n.id),'[]'::jsonb)
   from (select f.id,(select t.title from app.fact_texts t where t.fact_id=f.id and t.language_code='de') as title,round(extensions.st_distance(f.location,pt))::integer as distance_m
    from app.facts f where f.status='published' order by f.location operator(extensions.<->) pt limit 3) n) end,
  'revises',(select jsonb_build_object('id',b.id,'title',private.submission_summary(b.draft_payload)->'title','reason',b.review_note,'reviewed_at',b.reviewed_at)
   from app.fact_submissions b where b.id::text=p->>'revises_submission_id' and b.author_id=s.author_id and b.state='rejected'));
end $$;

revoke execute on function private.trimmed_length(jsonb),private.require_submission_texts(jsonb),private.require_submission_slot(),private.city_distance_m(uuid,double precision,double precision),
 private.city_reach_m(),private.require_city_in_reach(uuid,double precision,double precision),private.submission_source_line(jsonb,jsonb),private.submission_taken_down(uuid),
 private.submission_published(bigint),private.open_submission_item(uuid) from public,anon,authenticated,service_role;
grant execute on function private.trimmed_length(jsonb),private.require_submission_texts(jsonb),private.require_submission_slot(),private.city_distance_m(uuid,double precision,double precision),
 private.city_reach_m(),private.require_city_in_reach(uuid,double precision,double precision),private.submission_source_line(jsonb,jsonb),private.submission_taken_down(uuid),
 private.submission_published(bigint),private.open_submission_item(uuid) to fact_runtime;

grant create on schema private to fact_runtime;
set local role fact_runtime;
create or replace function private.report_reason_valid(p_reason text) returns boolean language sql immutable set search_path='' as $$
 select p_reason is not null and p_reason in ('offensive','sexual','violence','spam','personal_data','impersonation','incorrect','other')
$$;

create function private.list_open_submissions(p_after_submitted_at timestamptz,p_after_id uuid,p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_limit integer:=coalesce(p_limit,20); items jsonb;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 if (p_after_submitted_at is null)<>(p_after_id is null) then raise exception using errcode='22023',message='complete submission cursor required'; end if;
 if v_limit not between 1 and 50 then raise exception using errcode='22023',message='submission page limit 1-50 required'; end if;
 select coalesce(jsonb_agg(private.open_submission_item(q.id) order by q.updated_at,q.id),'[]'::jsonb) into items
 from (select s.id,s.updated_at from app.fact_submissions s
  where s.state='submitted' and (p_after_submitted_at is null or (s.updated_at,s.id)>(p_after_submitted_at,p_after_id))
  order by s.updated_at,s.id limit v_limit) q;
 return jsonb_build_object('items',items,'waiting',(select count(*) from app.fact_submissions where state='submitted'),
  'next_cursor',case when jsonb_array_length(items)=v_limit then jsonb_build_object('submitted_at',items->(v_limit-1)->'submitted_at','id',items->(v_limit-1)->'id') end);
end $$;
revoke execute on function private.list_open_submissions(timestamptz,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function private.list_open_submissions(timestamptz,uuid,integer) to authenticated;

-- 7. Einreichen -----------------------------------------------------------------
-- Rumpf aus 20261223100000; neu sind die Zeilen mit require_submission_texts und
-- require_submission_slot. Die Sperre des Tageslimits kommt zuletzt, nach denen auf
-- den Zeilen, und immer in dieser Reihenfolge.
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
  perform private.require_submission_texts(s.draft_payload);
  perform private.require_submission_slot();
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

-- 8. Freigabe --------------------------------------------------------------------
-- Rumpf aus 20261222180000; neu sind place_name unter den bekannten Feldern und die
-- mit P121 markierten Stellen. Ohne diese Angaben bleibt args, wie es war.
create or replace function private.approve_new_fact_submission(p_id uuid,p_expected_version bigint,p_quality_score smallint,p_translations jsonb,p_corrections jsonb,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; s app.fact_submissions; payload jsonb; tr jsonb; src jsonb;
 f app.facts; snapshot jsonb; lat double precision; lng double precision;
 city uuid; category text; genre text; zone uuid; app_langs text[]:=private.app_languages(); translated text[]:='{}'::text[];
 fixes jsonb:=coalesce(nullif(p_corrections,'null'::jsonb),'{}'::jsonb); fix jsonb; corrected jsonb:='{}'::jsonb; fixed_texts jsonb:='{}'::jsonb; missing text;
 v_source text;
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
 if s.payload_version<>1 or exists(select 1 from jsonb_object_keys(payload) k where k<>all(array['city_id','category_id','genre_id','zone_id','latitude','longitude','texts','sources','show_author_name','revises_submission_id','place_name'])) then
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
 -- P121: keine Geschichte aus Rosenheim unter München.
 perform private.require_city_in_reach(city,lat,lng);
 -- P121: die Quelle der Person steht an der Geschichte, wenn die Redaktion nichts
 -- anderes sagt. Eine Korrektur gilt für alle Sprachen, null lässt sie weg.
 v_source:=private.submission_source_line(payload->'sources',fixes->'texts');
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
  values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',coalesce(nullif(btrim(tr->>'source_display'),''),v_source),'approved');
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
   values(f.id,tr->>'language_code',tr->>'title',tr->>'body',tr->>'body_extra',tr->>'body_background',tr->>'body_today',tr->>'place',tr->>'caption',coalesce(nullif(btrim(tr->>'source_display'),''),v_source),'approved');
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

-- 9. Lesen für die Verfasserin ---------------------------------------------------
-- Rümpfe aus 20261223100000; neu sind taken_down und published. Der Zustand bleibt
-- approved: eine alte App läse sonst die ganze Liste nicht mehr.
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
  'revised_by',case when s.state='rejected' then private.submission_revised_by(s.id,s.author_id) end,
  'taken_down',case when s.state='approved' then private.submission_taken_down(s.id) end,
  'published',case when s.state='approved' then private.submission_published(v_fact) end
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
  'revised_by',case when s.state='rejected' then private.submission_revised_by(s.id,actor) end,
  'taken_down',case when s.state='approved' then private.submission_taken_down(s.id) end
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

-- Rumpf aus 20261222180000; neu ist place_name: der Server nimmt den Namen des Ortes.
create or replace function private.get_story_terms() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return jsonb_build_object('author_name',true,'place_name',true,'approval_coins',coalesce((select r.coins from private.reward_cause_current c
  join private.reward_cause_versions r on r.id=c.rule_version_id where c.cause_code='story_approved' and r.active),0));
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;

create function public.list_open_submissions(p_after_submitted_at timestamptz default null,p_after_id uuid default null,p_limit integer default 20) returns jsonb
language sql stable security invoker set search_path='' as $$ select private.list_open_submissions(p_after_submitted_at,p_after_id,p_limit) $$;
comment on function public.list_open_submissions(timestamptz,uuid,integer) is 'Redaktion (P121): die offenen Einreichungen, die älteste zuerst, höchstens p_limit (1 bis 50, sonst 20). Weiter geht es mit next_cursor. Je Eintrag id und version für die Entscheidung, Texte, Quellen, Kategorie, Ort, gewählte und nächste Stadt mit Entfernung, die drei nächsten Geschichten und die zurückgegebene Fassung davor. Ohne E-Mail und Kontokennung; author_name nur, wenn der Name an der Geschichte stehen soll. Nur editor oder admin.';
revoke execute on function public.list_open_submissions(timestamptz,uuid,integer) from public,anon,authenticated,service_role;
grant execute on function public.list_open_submissions(timestamptz,uuid,integer) to authenticated;

comment on function public.archive_fact(bigint,bigint,text,uuid) is 'Redaktion (P92): setzt einen veröffentlichten Fakt auf archived. Verlangt editor oder admin, die erwartete Version, einen Grund (1 bis 4000 Zeichen) und eine operation_id. Stammt die Geschichte aus der Community, liest die Verfasserin den Grund (P121, taken_down). Antwort wie publish_fact, data: fact_id und state.';
comment on function public.report_content(text,text,text,text,uuid) is 'P84: meldet eine veröffentlichte Geschichte (target_type fact, target_id die Fakt-ID) oder eine Spielerin (player, die öffentliche Kennung). Grund aus offensive, sexual, violence, spam, personal_data, impersonation, other, für Geschichten auch incorrect (P121); Begründung höchstens 500 Zeichen. Nur mit Konto. Je Konto und Ziel eine offene Meldung (duplicate true), höchstens 10 neue in 24 Stunden (54000). data: report_id, status, duplicate.';
commit;
