begin;
-- P125 (D40): Startpunkte und Themenrouten für den Rundgang als Inhalte. VORSCHLAG
-- an Dairen, noch nicht angenommen. Was er bringt, was offen ist und wie man ihn
-- ausprobiert: docs/rebuild/p125-vorschlag-themenrouten.md. Verhalten und
-- Testnummern (R1 bis R6): docs/rebuild/nv1-rundgang-faelle.md.
--
-- Nur Inhalte der Redaktion, für jede Stadt, auf Deutsch und Englisch. Der Rundgang
-- einer Person bleibt auf ihrem Gerät: hier gibt es keine Tabelle dafür, also auch
-- nichts, was beim Löschen eines Kontos zu tun wäre.
--
-- Nach dem Einspielen sind beide Tabellen leer, und die App nimmt weiter ihre
-- mitgelieferten Startpunkte.
--
-- Rückweg: die beiden Views, die Funktionen und die fünf Tabellen dieser Datei
-- löschen. Es ändert sich keine bestehende Tabelle und keine bestehende Funktion.

-- 1. Tabellen ------------------------------------------------------------------------
create table app.tour_starts (
 id uuid primary key default gen_random_uuid(),
 city_id uuid not null references app.cities on delete restrict,
 -- Eindeutig über alle Städte, denn das ist die Kennung in der App: ein gespeicherter
 -- Rundgang merkt sich nur sie, und die mitgelieferten heißen schon muc-marienplatz.
 -- Sie bleibt, wie sie angelegt wurde.
 slug text not null unique check(slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(slug)<=60),
 location extensions.geography(point,4326) not null,
 -- Das Zeichen in der Liste, wie bei den mitgelieferten. Fehlt es, nimmt die App ihres.
 emoji text check(char_length(emoji) between 1 and 8 and emoji !~ '[[:alnum:][:space:]]'),
 sort_order smallint not null default 0,
 status text not null default 'draft' check(status in ('draft','published','archived')),
 version bigint not null default 1 check(version>0),
 updated_at timestamptz not null default clock_timestamp(),
 unique(city_id,id)
);
create table app.tour_start_texts (
 tour_start_id uuid not null references app.tour_starts on delete cascade, language_code app.language_code not null,
 name text not null check(char_length(name) between 1 and 60 and name=btrim(name)), primary key(tour_start_id,language_code)
);
create table app.tour_routes (
 id uuid primary key default gen_random_uuid(),
 city_id uuid not null references app.cities on delete restrict,
 slug text not null unique check(slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(slug)<=60),
 tour_start_id uuid not null,
 sort_order smallint not null default 0,
 status text not null default 'draft' check(status in ('draft','published','archived')),
 version bigint not null default 1 check(version>0),
 updated_at timestamptz not null default clock_timestamp(),
 -- Der Startpunkt liegt immer in derselben Stadt.
 foreign key(city_id,tour_start_id) references app.tour_starts(city_id,id) on delete restrict
);
create index tour_routes_start on app.tour_routes(city_id,tour_start_id);
create table app.tour_route_texts (
 route_id uuid not null references app.tour_routes on delete cascade, language_code app.language_code not null,
 name text not null check(char_length(name) between 1 and 60 and name=btrim(name)),
 description text not null check(char_length(description) between 1 and 300 and description=btrim(description)), primary key(route_id,language_code)
);
create table app.tour_route_stops (
 route_id uuid not null references app.tour_routes on delete cascade, position smallint not null check(position between 1 and 20),
 -- Wer einen Fakt wirklich löschen will, muss zuerst die Route ändern. Archivieren
 -- geht immer, die Route kommt dann ohne ihn.
 fact_id bigint not null references app.facts on delete restrict, primary key(route_id,position), unique(route_id,fact_id)
);
create index tour_route_stops_fact on app.tour_route_stops(fact_id);

alter table app.tour_starts enable row level security;
alter table app.tour_start_texts enable row level security;
alter table app.tour_routes enable row level security;
alter table app.tour_route_texts enable row level security;
alter table app.tour_route_stops enable row level security;
revoke all on app.tour_starts,app.tour_start_texts,app.tour_routes,app.tour_route_texts,app.tour_route_stops from public,anon,authenticated,service_role;
-- Die Views laufen mit den Rechten des Lesers, darum braucht er sie hier, wie bei
-- app.cities. Das Schema app steht nicht in der Schnittstelle.
grant select on app.tour_starts,app.tour_start_texts,app.tour_routes,app.tour_route_texts,app.tour_route_stops to anon,authenticated;
create policy public_tour_start on app.tour_starts for select to anon,authenticated using(status='published' and exists(select 1 from app.cities c where c.id=city_id));
create policy public_tour_start_text on app.tour_start_texts for select to anon,authenticated using(exists(select 1 from app.tour_starts s where s.id=tour_start_id));
create policy public_tour_route on app.tour_routes for select to anon,authenticated using(status='published' and exists(select 1 from app.cities c where c.id=city_id));
create policy public_tour_route_text on app.tour_route_texts for select to anon,authenticated using(exists(select 1 from app.tour_routes r where r.id=route_id));
create policy public_tour_route_stop on app.tour_route_stops for select to anon,authenticated using(exists(select 1 from app.tour_routes r where r.id=route_id));
grant select,insert,update on app.tour_starts,app.tour_routes to fact_runtime;
grant select,insert,delete on app.tour_start_texts,app.tour_route_texts,app.tour_route_stops to fact_runtime;
create policy runtime_tour_starts on app.tour_starts to fact_runtime using(true) with check(true);
create policy runtime_tour_start_texts on app.tour_start_texts to fact_runtime using(true) with check(true);
create policy runtime_tour_routes on app.tour_routes to fact_runtime using(true) with check(true);
create policy runtime_tour_route_texts on app.tour_route_texts to fact_runtime using(true) with check(true);
create policy runtime_tour_route_stops on app.tour_route_stops to fact_runtime using(true) with check(true);

-- 2. Lesen --------------------------------------------------------------------------------
-- Gebaut wie public.cities: die Regeln oben gelten, und die Bedingungen stehen trotzdem
-- ausdrücklich da, damit auch eine Rolle ohne RLS keinen Entwurf sieht.
create view public.tour_starts with(security_invoker=true) as
select s.id,s.slug,c.slug as city_slug,extensions.st_y(s.location::extensions.geometry) as lat,extensions.st_x(s.location::extensions.geometry) as lng,s.emoji,s.sort_order,
 (select jsonb_object_agg(t.language_code,jsonb_build_object('name',t.name)) from app.tour_start_texts t where t.tour_start_id=s.id) as _i18n
from app.tour_starts s join app.cities c on c.id=s.city_id
where s.status='published' and c.status='live';
comment on view public.tour_starts is 'Vertrag zur App (P125): die Startpunkte für Rundgänge in Städten mit Status live. slug ist die feste Kennung, _i18n.<code>.name gibt es für de und en.';
-- Zurückgezogene Fakten fehlen in fact_ids. Bleiben unter drei, fehlt die Route.
create view public.tour_routes with(security_invoker=true) as
select r.id,r.slug,c.slug as city_slug,s.slug as start_slug,r.sort_order,x.fact_ids,
 (select jsonb_object_agg(t.language_code,jsonb_build_object('name',t.name,'description',t.description)) from app.tour_route_texts t where t.route_id=r.id) as _i18n
from app.tour_routes r join app.cities c on c.id=r.city_id join app.tour_starts s on s.id=r.tour_start_id
cross join lateral (select array_agg(f.id order by p.position) as fact_ids from app.tour_route_stops p join app.facts f on f.id=p.fact_id
 where p.route_id=r.id and f.status='published') x
where r.status='published' and s.status='published' and c.status='live' and cardinality(x.fact_ids)>=3;
comment on view public.tour_routes is 'Vertrag zur App (P125): Themenrouten in Städten mit Status live. fact_ids sind die Stopps in Gehreihenfolge, 3 bis 20, zurückgezogene fehlen schon. start_slug nennt den Startpunkt aus public.tour_starts, _i18n.<code> hat name und description für de und en.';
revoke all on public.tour_starts,public.tour_routes from public,anon,authenticated,service_role;
grant select on public.tour_starts,public.tour_routes to anon,authenticated;
grant select on public.tour_routes to fact_runtime;

-- 3. Schreiben: Redaktion, wie in 20261222110000 ---------------------------------------------
-- Anders als ein Fakt lässt sich Veröffentlichtes hier ändern: Speichern macht es wieder
-- zum Entwurf, bis es jemand freigibt. Niemand hat eine Route „gesammelt“, und an den
-- Rundgängen auf den Geräten ändert es nichts.
grant create on schema private to fact_runtime;
set local role fact_runtime;

create function private.tour_languages(p_texts jsonb) returns text[] language sql immutable security invoker set search_path='' as $$
 select coalesce(array_agg(t->>'language_code' order by t->>'language_code'),'{}') from jsonb_array_elements(p_texts) t
$$;
-- Was beide Entwürfe gemeinsam haben. Sprachen einzeln und nur die der App.
create function private.check_tour_payload(p_payload jsonb,p_required text[],p_optional text[],p_text_fields text[]) returns void language plpgsql immutable security invoker set search_path='' as $$
declare t jsonb; v_langs text[];
begin
 perform private.editor_object(p_payload,array['payload_version','city_id','slug','sort_order','texts']||p_required||p_optional,array['payload_version','city_id','slug','texts']||p_required);
 if octet_length(p_payload::text)>16384 or p_payload->'payload_version'<>'1'::jsonb then raise exception using errcode='22023',message='bounded tour payload v1 required'; end if;
 perform private.editor_text_fields(p_payload,array['city_id','slug','tour_start_id','emoji'],256);
 if coalesce(p_payload->>'slug','') !~ '^[a-z0-9]+(-[a-z0-9]+)*$' or length(p_payload->>'slug')>60 then raise exception using errcode='22023',message='slug of a-z, 0-9 and hyphens required, at most 60 characters'; end if;
 if jsonb_typeof(p_payload->'texts')<>'array' then raise exception using errcode='22023',message='texts must be an array'; end if;
 for t in select value from jsonb_array_elements(p_payload->'texts') loop
  perform private.editor_object(t,array['language_code']||p_text_fields,array['language_code']||p_text_fields);
  perform private.editor_text_fields(t,array['language_code']||p_text_fields,4096);
  if concat(t->>'name',t->>'description') ~ '[[:cntrl:]]' then raise exception using errcode='22023',message='texts on one line required'; end if;
  if coalesce(char_length(btrim(t->>'name')),0) not between 1 and 60 then raise exception using errcode='22023',message='name must be 1 to 60 characters'; end if;
  if 'description'=any(p_text_fields) and coalesce(char_length(btrim(t->>'description')),0) not between 1 and 300 then raise exception using errcode='22023',message='description must be 1 to 300 characters'; end if;
 end loop;
 v_langs:=private.tour_languages(p_payload->'texts');
 if not v_langs<@private.app_languages() or cardinality(v_langs)<>(select count(distinct l) from unnest(v_langs) l) then raise exception using errcode='22023',message='unique app-language texts required'; end if;
end $$;

create function private.save_editor_tour_start(p_id uuid,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.tour_starts; lat double precision; lng double precision;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'payload',p_payload);
 cached:=private.command_begin(p_operation,'save_editor_tour_start',args); if cached is not null then return cached; end if;
 perform private.check_tour_payload(p_payload,array['latitude','longitude'],array['emoji'],array['name']);
 if jsonb_typeof(p_payload->'latitude')<>'number' or jsonb_typeof(p_payload->'longitude')<>'number' or not (p_payload->>'latitude')::numeric between -90 and 90 or not (p_payload->>'longitude')::numeric between -180 and 180 then
  raise exception using errcode='22023',message='invalid coordinates'; end if;
 lat:=(p_payload->>'latitude')::double precision; lng:=(p_payload->>'longitude')::double precision;
 if p_id is null then
  if p_expected_version is distinct from 0::bigint then raise exception using errcode='40001',message='new tour start requires expected_version 0'; end if;
  insert into app.tour_starts(city_id,slug,location,emoji,sort_order) values((p_payload->>'city_id')::uuid,p_payload->>'slug',extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography,
   p_payload->>'emoji',coalesce(private.editor_integer(p_payload->'sort_order',-32768,32767,true),0)) returning * into s;
 else
  if exists(select 1 from app.tour_starts where id=p_id and slug<>p_payload->>'slug') then raise exception using errcode='22023',message='slug cannot change'; end if;
  update app.tour_starts set city_id=(p_payload->>'city_id')::uuid,location=extensions.st_setsrid(extensions.st_makepoint(lng,lat),4326)::extensions.geography,
   emoji=p_payload->>'emoji',sort_order=coalesce(private.editor_integer(p_payload->'sort_order',-32768,32767,true),0),status='draft',version=version+1,updated_at=clock_timestamp()
  where id=p_id and version=p_expected_version returning * into s;
  if not found then raise exception using errcode='40001',message='tour start state/version conflict'; end if;
 end if;
 delete from app.tour_start_texts where tour_start_id=s.id;
 insert into app.tour_start_texts(tour_start_id,language_code,name) select s.id,t->>'language_code',btrim(t->>'name') from jsonb_array_elements(p_payload->'texts') t;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes) values(private.request_actor(),'save_draft','tour_start',s.id::text,p_operation,jsonb_build_object('version',s.version));
 return private.command_finish(p_operation,'save_editor_tour_start',args,s.version,jsonb_build_object('tour_start_id',s.id,'state',s.status));
exception
 when invalid_text_representation or not_null_violation or check_violation then raise exception using errcode='22023',message='invalid typed tour value';
 when unique_violation then raise exception using errcode='23505',message='slug already used';
 when foreign_key_violation then raise exception using errcode='22023',message='city does not exist or start has routes in its city';
end $$;

create function private.save_editor_tour_route(p_id uuid,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; r app.tour_routes; v_facts bigint[];
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'payload',p_payload);
 cached:=private.command_begin(p_operation,'save_editor_tour_route',args); if cached is not null then return cached; end if;
 perform private.check_tour_payload(p_payload,array['tour_start_id','fact_ids'],'{}',array['name','description']);
 -- Ein Entwurf darf noch zu kurz sein. Doppelte und falsche Nummern nie.
 if jsonb_typeof(p_payload->'fact_ids')<>'array' or jsonb_array_length(p_payload->'fact_ids')>20 or exists(select 1 from jsonb_array_elements(p_payload->'fact_ids') f where f::text !~ '^[1-9][0-9]{0,17}$') then
  raise exception using errcode='22023',message='at most 20 fact ids required'; end if;
 v_facts:=array(select (f::text)::bigint from jsonb_array_elements(p_payload->'fact_ids') with ordinality x(f,n) order by n);
 if cardinality(v_facts)<>(select count(distinct f) from unnest(v_facts) f) then raise exception using errcode='22023',message='every fact only once'; end if;
 if p_id is null then
  if p_expected_version is distinct from 0::bigint then raise exception using errcode='40001',message='new tour route requires expected_version 0'; end if;
  insert into app.tour_routes(city_id,slug,tour_start_id,sort_order) values((p_payload->>'city_id')::uuid,p_payload->>'slug',(p_payload->>'tour_start_id')::uuid,
   coalesce(private.editor_integer(p_payload->'sort_order',-32768,32767,true),0)) returning * into r;
 else
  if exists(select 1 from app.tour_routes where id=p_id and slug<>p_payload->>'slug') then raise exception using errcode='22023',message='slug cannot change'; end if;
  update app.tour_routes set city_id=(p_payload->>'city_id')::uuid,tour_start_id=(p_payload->>'tour_start_id')::uuid,
   sort_order=coalesce(private.editor_integer(p_payload->'sort_order',-32768,32767,true),0),status='draft',version=version+1,updated_at=clock_timestamp()
  where id=p_id and version=p_expected_version returning * into r;
  if not found then raise exception using errcode='40001',message='tour route state/version conflict'; end if;
 end if;
 delete from app.tour_route_texts where route_id=r.id;
 insert into app.tour_route_texts(route_id,language_code,name,description) select r.id,t->>'language_code',btrim(t->>'name'),btrim(t->>'description') from jsonb_array_elements(p_payload->'texts') t;
 delete from app.tour_route_stops where route_id=r.id;
 insert into app.tour_route_stops(route_id,position,fact_id) select r.id,n,f from unnest(v_facts) with ordinality x(f,n);
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes) values(private.request_actor(),'save_draft','tour_route',r.id::text,p_operation,jsonb_build_object('version',r.version));
 return private.command_finish(p_operation,'save_editor_tour_route',args,r.version,jsonb_build_object('route_id',r.id,'state',r.status));
exception
 when invalid_text_representation or not_null_violation or check_violation then raise exception using errcode='22023',message='invalid typed tour value';
 when unique_violation then raise exception using errcode='23505',message='slug already used';
 when foreign_key_violation then raise exception using errcode='22023',message='start of the same city and existing facts required';
end $$;

create function private.publish_tour_start(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.tour_starts;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'publish_tour_start',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='publication reason required'; end if;
 update app.tour_starts set status='published',version=version+1,updated_at=clock_timestamp() where id=p_id and version=p_expected_version and status='draft' returning * into s;
 if not found then raise exception using errcode='40001',message='tour start state/version conflict'; end if;
 if not private.app_languages()<@array(select language_code::text from app.tour_start_texts where tour_start_id=p_id) then raise exception using errcode='23514',message='approved complete text required in every app language'; end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'publish','tour_start',p_id::text,p_reason,p_operation,jsonb_build_object('version',s.version));
 return private.command_finish(p_operation,'publish_tour_start',args,s.version,jsonb_build_object('tour_start_id',p_id,'state',s.status));
end $$;

create function private.publish_tour_route(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; r app.tour_routes; v_stops integer; v_good integer;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'publish_tour_route',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='publication reason required'; end if;
 update app.tour_routes set status='published',version=version+1,updated_at=clock_timestamp() where id=p_id and version=p_expected_version and status='draft' returning * into r;
 if not found then raise exception using errcode='40001',message='tour route state/version conflict'; end if;
 if not private.app_languages()<@array(select language_code::text from app.tour_route_texts where route_id=p_id) then raise exception using errcode='23514',message='approved complete text required in every app language'; end if;
 -- for share: archive_tour_start wartet, bis diese Route steht, und sieht sie dann.
 perform 1 from app.tour_starts where id=r.tour_start_id and status='published' for share;
 if not found then raise exception using errcode='23514',message='route needs a published start'; end if;
 -- Ohne Ort lässt sich zu einem Fakt nicht gehen.
 select count(*),count(*) filter(where f.status='published' and f.city_id=r.city_id and f.location is not null) into v_stops,v_good from app.tour_route_stops p join app.facts f on f.id=p.fact_id where p.route_id=p_id;
 if v_good<3 or v_good<>v_stops then raise exception using errcode='23514',message='route needs 3 to 20 published facts of its city',
  detail=v_good||' of '||v_stops; end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'publish','tour_route',p_id::text,p_reason,p_operation,jsonb_build_object('version',r.version,'stops',v_stops));
 return private.command_finish(p_operation,'publish_tour_route',args,r.version,jsonb_build_object('route_id',p_id,'state',r.status));
end $$;

create function private.archive_tour_start(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; s app.tour_starts;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'archive_tour_start',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='archive reason required'; end if;
 update app.tour_starts set status='archived',version=version+1,updated_at=clock_timestamp() where id=p_id and version=p_expected_version and status<>'archived' returning * into s;
 if not found then raise exception using errcode='40001',message='tour start state/version conflict'; end if;
 -- Sonst verschwände die Route mit, ohne dass es jemand merkt.
 if exists(select 1 from app.tour_routes where tour_start_id=p_id and status='published') then raise exception using errcode='23514',message='a published route begins here'; end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'archive','tour_start',p_id::text,p_reason,p_operation,jsonb_build_object('version',s.version));
 return private.command_finish(p_operation,'archive_tour_start',args,s.version,jsonb_build_object('tour_start_id',p_id,'state',s.status));
end $$;

create function private.archive_tour_route(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; r app.tour_routes;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'reason',p_reason);
 cached:=private.command_begin(p_operation,'archive_tour_route',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='archive reason required'; end if;
 update app.tour_routes set status='archived',version=version+1,updated_at=clock_timestamp() where id=p_id and version=p_expected_version and status<>'archived' returning * into r;
 if not found then raise exception using errcode='40001',message='tour route state/version conflict'; end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes) values(private.request_actor(),'archive','tour_route',p_id::text,p_reason,p_operation,jsonb_build_object('version',r.version));
 return private.command_finish(p_operation,'archive_tour_route',args,r.version,jsonb_build_object('route_id',p_id,'state',r.status));
end $$;

-- Alles einer Stadt, auch Entwürfe. visible sagt, ob die App die Route bekommt. Nein
-- trotz Freigabe heißt: ihr Startpunkt ist gerade Entwurf, oder es sind zu wenige
-- Fakten übrig (shown_stops). Das merkt sonst niemand.
create function private.get_editor_tour_content(p_city_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 return jsonb_build_object(
  'starts',coalesce((select jsonb_agg(jsonb_build_object('tour_start_id',s.id,'slug',s.slug,'latitude',extensions.st_y(s.location::extensions.geometry),'longitude',extensions.st_x(s.location::extensions.geometry),
    'emoji',s.emoji,'sort_order',s.sort_order,'state',s.status,'version',s.version,'texts',(select coalesce(jsonb_agg(jsonb_build_object('language_code',t.language_code,'name',t.name) order by t.language_code),'[]'::jsonb)
     from app.tour_start_texts t where t.tour_start_id=s.id)) order by s.sort_order,s.slug) from app.tour_starts s where s.city_id=p_city_id),'[]'::jsonb),
  'routes',coalesce((select jsonb_agg(jsonb_build_object('route_id',r.id,'slug',r.slug,'tour_start_id',r.tour_start_id,'sort_order',r.sort_order,'state',r.status,'version',r.version,
    'texts',(select coalesce(jsonb_agg(jsonb_build_object('language_code',t.language_code,'name',t.name,'description',t.description) order by t.language_code),'[]'::jsonb) from app.tour_route_texts t where t.route_id=r.id),
    'fact_ids',(select coalesce(jsonb_agg(p.fact_id order by p.position),'[]'::jsonb) from app.tour_route_stops p where p.route_id=r.id),
    'shown_stops',(select count(*) from app.tour_route_stops p join app.facts f on f.id=p.fact_id where p.route_id=r.id and f.status='published'),
    'visible',exists(select 1 from public.tour_routes v where v.id=r.id)) order by r.sort_order,r.slug)
   from app.tour_routes r where r.city_id=p_city_id),'[]'::jsonb));
end $$;

-- 4. Rechte ----------------------------------------------------------------------------------
revoke execute on function private.tour_languages(jsonb),private.check_tour_payload(jsonb,text[],text[],text[]),private.save_editor_tour_start(uuid,bigint,jsonb,uuid),
 private.save_editor_tour_route(uuid,bigint,jsonb,uuid),private.publish_tour_start(uuid,bigint,text,uuid),private.publish_tour_route(uuid,bigint,text,uuid),
 private.archive_tour_start(uuid,bigint,text,uuid),private.archive_tour_route(uuid,bigint,text,uuid),private.get_editor_tour_content(uuid) from public,anon,authenticated,service_role;
grant execute on function private.save_editor_tour_start(uuid,bigint,jsonb,uuid),private.save_editor_tour_route(uuid,bigint,jsonb,uuid),private.publish_tour_start(uuid,bigint,text,uuid),
 private.publish_tour_route(uuid,bigint,text,uuid),private.archive_tour_start(uuid,bigint,text,uuid),private.archive_tour_route(uuid,bigint,text,uuid),private.get_editor_tour_content(uuid) to authenticated;
set local role postgres;
revoke create on schema private from fact_runtime;

create function public.save_editor_tour_start(p_id uuid,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.save_editor_tour_start(p_id,p_expected_version,p_payload,p_operation) $$;
comment on function public.save_editor_tour_start(uuid,bigint,jsonb,uuid) is 'Redaktion (P125): legt einen Startpunkt an (p_id null, Version 0) oder ändert ihn; danach ist er Entwurf und bis zur Freigabe nicht in der App, auch keine Route, die dort beginnt. slug bleibt. payload: payload_version 1, city_id, slug, latitude, longitude, texts [language_code, name], wahlweise emoji und sort_order. data: tour_start_id, state.';
create function public.save_editor_tour_route(p_id uuid,p_expected_version bigint,p_payload jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.save_editor_tour_route(p_id,p_expected_version,p_payload,p_operation) $$;
comment on function public.save_editor_tour_route(uuid,bigint,jsonb,uuid) is 'Redaktion (P125): legt eine Themenroute an oder ändert sie; danach ist sie Entwurf. slug bleibt. payload: payload_version 1, city_id, slug, tour_start_id, fact_ids in Gehreihenfolge (höchstens 20), texts [language_code, name, description], wahlweise sort_order. data: route_id, state.';
create function public.publish_tour_start(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.publish_tour_start(p_id,p_expected_version,p_reason,p_operation) $$;
comment on function public.publish_tour_start(uuid,bigint,text,uuid) is 'Redaktion (P125): veröffentlicht einen Startpunkt mit Namen in jeder Sprache der App (sonst 23514).';
create function public.publish_tour_route(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.publish_tour_route(p_id,p_expected_version,p_reason,p_operation) $$;
comment on function public.publish_tour_route(uuid,bigint,text,uuid) is 'Redaktion (P125): veröffentlicht eine Route. 23514, wenn eine Sprache, ein veröffentlichter Startpunkt oder 3 bis 20 veröffentlichte Fakten ihrer Stadt mit Ort fehlen.';
create function public.archive_tour_start(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.archive_tour_start(p_id,p_expected_version,p_reason,p_operation) $$;
comment on function public.archive_tour_start(uuid,bigint,text,uuid) is 'Redaktion (P125): nimmt einen Startpunkt aus der App. 23514, solange dort eine veröffentlichte Route beginnt.';
create function public.archive_tour_route(p_id uuid,p_expected_version bigint,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.archive_tour_route(p_id,p_expected_version,p_reason,p_operation) $$;
comment on function public.archive_tour_route(uuid,bigint,text,uuid) is 'Redaktion (P125): nimmt eine Route aus der App.';
create function public.get_editor_tour_content(p_city_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_editor_tour_content(p_city_id) $$;
comment on function public.get_editor_tour_content(uuid) is 'Redaktion (P125): alle Startpunkte und Routen einer Stadt mit Zustand und Version. visible sagt, ob die App die Route bekommt, shown_stops, wie viele Stopps davon übrig sind.';
revoke execute on function public.save_editor_tour_start(uuid,bigint,jsonb,uuid),public.save_editor_tour_route(uuid,bigint,jsonb,uuid),public.publish_tour_start(uuid,bigint,text,uuid),
 public.publish_tour_route(uuid,bigint,text,uuid),public.archive_tour_start(uuid,bigint,text,uuid),public.archive_tour_route(uuid,bigint,text,uuid),public.get_editor_tour_content(uuid) from public,anon,authenticated,service_role;
grant execute on function public.save_editor_tour_start(uuid,bigint,jsonb,uuid),public.save_editor_tour_route(uuid,bigint,jsonb,uuid),public.publish_tour_start(uuid,bigint,text,uuid),
 public.publish_tour_route(uuid,bigint,text,uuid),public.archive_tour_start(uuid,bigint,text,uuid),public.archive_tour_route(uuid,bigint,text,uuid),public.get_editor_tour_content(uuid) to authenticated;
commit;
