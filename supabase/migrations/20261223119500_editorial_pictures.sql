begin;
-- P128 (F10, F12, D47): Bilder der Redaktion und Bildrätsel.
-- Beschreibung: docs/rebuild/p128-bilder-der-redaktion.md
--
-- Das Schema kennt Bilder seit 20261021225158, hat sie aber nie freigeschaltet:
-- guard_media lehnt jedes fertige Bild mit 0A000 ab, „trusted storage
-- finalization not activated“. Diese Datei schaltet genau das frei und sonst nichts:
--
-- 1. Der Speicher published-media. Schreiben kann dort nur der Server.
-- 2. Ein Bild wird fertig, wenn seine Datei im Speicher liegt und zu den
--    gemessenen Werten passt. Ein fertiges Bild lässt sich nur noch sperren.
-- 3. Titelbild und Damals-Bild für Fakten, auch für veröffentlichte.
-- 4. Rätsel mit Bild und die neue Auswertung „region“: eine Stelle antippen oder
--    aus einer Liste wählen.
--
-- Nichts davon ist zu sehen, solange die Redaktion kein Bild einspielt.
-- Nutzerfotos sind ein eigener Vorschlag und brauchen diese Datei nicht.
--
-- Abweichungen vom bisherigen Muster:
-- * private.stored_file gehört postgres und nicht fact_runtime. fact_runtime
--   bekäme sonst Leserechte auf storage.objects, also auf jeden Speicher.
-- * finish_picture und unused_picture_files sind für service_role freigegeben. Sie
--   werden nur von der Edge Function editor-pictures gerufen, denn SQL kann nicht in
--   eine Datei sehen. Dafür bekommt service_role usage auf private. Gemessen: Vorher
--   darf er dort keine einzige Funktion und keine Tabelle, nachher genau diese zwei.
-- * fact_media behält guard_fact_child als Wächter. Die zwei Ausnahmen für Bilder an
--   veröffentlichten Fakten stehen in der Bedingung der Trigger. So gilt für Bilder
--   alles weiter, was guard_fact_child sonst erlaubt, etwa das Entfernen einer
--   Geschichte mit dem Konto (20261223119000, E-971).
--
-- Rückweg: get_fact_puzzles, puzzle_state, puzzle_is_correct, submit_puzzle_answer,
-- validate_puzzle, guard_media, get_editor_puzzle_draft und die View public.facts aus
-- den Migrationen 20261216140000, 20261216160000, 20261216110000, 20261223090000,
-- 20261021225158, 20261222110000 und 20261222180000 wieder einspielen, danach die neuen Funktionen, Tabellen und
-- Spalten löschen. Der Speicher wird über die Storage-API geleert und gelöscht, in
-- SQL ist das gesperrt. Solange kein Bildrätsel veröffentlicht ist, geht nichts verloren.

-- 1. Speicher -----------------------------------------------------------------
-- Öffentlich lesbar über die Adresse, ohne Regel auf storage.objects: Damit kann
-- niemand den Inhalt auflisten und außer service_role niemand schreiben. Ein MB je
-- Datei: Der kostenlose Tarif hat 1 GB, und eine große Fassung braucht etwa 330 KB.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('published-media','published-media',true,1048576,array['image/jpeg']);

create function private.stored_file(p_bucket text,p_path text) returns bigint language sql stable security definer set search_path='' as $$
 select (o.metadata->>'size')::bigint from storage.objects o
 where o.bucket_id=p_bucket and o.name=p_path and o.metadata->>'mimetype'='image/jpeg'
$$;
comment on function private.stored_file(text,text) is 'P128: Größe einer JPEG-Datei im Speicher in Bytes, null ohne Datei.';

-- 2. Tabellen und Spalten --------------------------------------------------------
alter table app.media_assets add column title text check(btrim(title)<>'' and octet_length(title)<=1024),
 add column license_url text check(license_url ~ '^https://' and octet_length(license_url)<=2048),
 add column view_lat double precision check(view_lat between -90 and 90),
 add column view_lng double precision check(view_lng between -180 and 180),
 add column view_bearing smallint check(view_bearing between 0 and 359),
 add constraint media_assets_standpoint check(num_nonnulls(view_lat,view_lng,view_bearing) in (0,3));
comment on column app.media_assets.view_bearing is 'P128: Blickrichtung der Aufnahme in Grad gegen geografisch Nord, vom Standpunkt view_lat, view_lng aus.';

create table app.media_texts (
 media_id uuid not null references app.media_assets on delete restrict,
 language_code app.language_code not null,
 alt_text text not null check(btrim(alt_text)<>'' and octet_length(alt_text)<=2048),
 caption text check(btrim(caption)<>'' and octet_length(caption)<=2048),
 year_label text check(btrim(year_label)<>'' and octet_length(year_label)<=128),
 changes_note text check(btrim(changes_note)<>'' and octet_length(changes_note)<=1024),
 primary key(media_id,language_code)
);
comment on column app.media_texts.year_label is 'P128: wie „um 1890“ oder „around 1890“. app.media_assets.year bleibt die Zahl dazu.';

-- Das Heute-Bild hängt am Damals-Bild. Eins ohne das andere gibt es so nicht.
alter table app.fact_media add column counterpart_media_id uuid references app.media_assets on delete restrict,
 add constraint fact_media_counterpart check(counterpart_media_id is null or (role='historical' and counterpart_media_id<>media_id));
create index fact_media_counterpart on app.fact_media(counterpart_media_id) where counterpart_media_id is not null;

alter table app.puzzle_versions drop constraint puzzle_versions_evaluation_type_check;
alter table app.puzzle_versions add constraint puzzle_versions_evaluation_type_check
  check(evaluation_type in ('text','number','choice','count','combination','estimate','manual','region')),
 add column solvable_without_picture boolean not null default false,
 add column credit_reveals_answer boolean not null default true;

-- Eine Fläche je Fassung. private.puzzle_solutions hat eine Zeile je Sprache, dort
-- könnten zwei Sprachen verschiedene Flächen haben.
create table private.puzzle_regions (
 puzzle_version_id uuid primary key references app.puzzle_versions on delete restrict,
 polygons jsonb not null check(jsonb_typeof(polygons)='array' and octet_length(polygons::text)<=8192),
 margin integer not null check(margin between 0 and 100)
);
comment on table private.puzzle_regions is 'P128: die gesuchte Stelle als Vielecke [[[x,y],…],…] in Promille von Breite und Höhe. margin in Promille der längeren Seite.';

alter table app.puzzle_attempts add column route text check(route in ('point','list'));
comment on column app.puzzle_attempts.route is 'P128: bei region der gewählte Weg, sonst null.';

alter table app.media_texts enable row level security;
alter table private.puzzle_regions enable row level security;
revoke all on app.media_texts,private.puzzle_regions from public,anon,authenticated,service_role;
grant select,insert on app.media_texts to fact_runtime;
grant select,insert,delete on private.puzzle_regions to fact_runtime;
create policy runtime_access on app.media_texts to fact_runtime using(true) with check(true);
create policy runtime_access on private.puzzle_regions to fact_runtime using(true) with check(true);
grant insert on app.media_assets to fact_runtime;
grant update(state,frozen_at,content_sha256,byte_size,width,height,mime_type,thumbnail_asset_id) on app.media_assets to fact_runtime;
grant insert,delete on app.fact_media to fact_runtime;
grant update(counterpart_media_id) on app.fact_media to fact_runtime;
grant update(photo_media_id) on app.puzzle_texts to fact_runtime;
grant update(solvable_without_picture,credit_reveals_answer) on app.puzzle_versions to fact_runtime;
revoke all on function private.stored_file(text,text) from public,anon,authenticated,service_role;
grant execute on function private.stored_file(text,text) to fact_runtime;

create function private.stored_files(p_bucket text) returns setof text language sql stable security definer set search_path='' as $$
 select o.name from storage.objects o where o.bucket_id=p_bucket
$$;
revoke all on function private.stored_files(text) from public,anon,authenticated,service_role;
grant execute on function private.stored_files(text) to fact_runtime;

grant create on schema private to fact_runtime;
set local role fact_runtime;

-- 3. Wächter -------------------------------------------------------------------
-- Rumpf wie 20261021225158, neu sind die zwei markierten Stellen.
create or replace function private.guard_media() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(779100);
 -- P128: Ein fertiges Bild lässt sich sperren, sonst nichts. Zurück geht es nicht.
 if tg_op='UPDATE' and old.state='ready' and new.state='blocked' and (to_jsonb(new)-'state')=(to_jsonb(old)-'state') then return new; end if;
 if tg_op<>'INSERT' and old.frozen_at is not null then raise exception using errcode='55000',message='frozen media is immutable'; end if;
 if tg_op='DELETE' then return old; end if;
 if tg_op='UPDATE' and new.id<>old.id then raise exception using errcode='55000',message='media identity is immutable'; end if;
 -- P128: Fertig wird nur, was im Speicher liegt und so groß ist wie gemessen.
 if (new.state='ready' or new.frozen_at is not null) and
  (new.state<>'ready' or new.frozen_at is null or new.width is null or new.height is null or new.mime_type is distinct from 'image/jpeg' or
   private.stored_file(new.storage_bucket,new.storage_path) is distinct from new.byte_size) then
  raise exception using errcode='0A000',message='trusted storage finalization required'; end if;
 if new.thumbnail_asset_id is not null and exists(
  with recursive links(id,thumbnail_asset_id) as (
   select id,thumbnail_asset_id from app.media_assets where id=new.thumbnail_asset_id
   union select m.id,m.thumbnail_asset_id from app.media_assets m join links l on m.id=l.thumbnail_asset_id
  ) select 1 from links where id=new.id
 ) then raise exception using errcode='23514',message='thumbnail cycle'; end if;
 return new;
end $$;

-- Texte gehören zum Bild und sind mit ihm fest.
create function private.guard_media_text() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op<>'INSERT' or not exists(select 1 from app.media_assets where id=new.media_id and state='draft') then
  raise exception using errcode='55000',message='media texts are immutable'; end if;
 return new;
end $$;

-- Die Ausnahmen von guard_fact_child: Titelbild und Damals-Bild kommen auch an einen
-- veröffentlichten Fakt, und ein gesperrtes Bild geht wieder weg. Text und Rätsel des
-- Fakts bleiben unveränderlich.
create function private.takes_picture(p_fact_id bigint,p_role text) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(p_role in ('hero','historical') and exists(select 1 from app.facts where id=p_fact_id and status='published'),false)
$$;
create function private.drops_picture(p_fact_id bigint,p_media_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from app.facts where id=p_fact_id and status='published') and exists(select 1 from app.media_assets where id=p_media_id and state='blocked')
$$;

create function private.guard_puzzle_region() returns trigger language plpgsql security definer set search_path='' as $$
declare v_state text;
begin
 if tg_op='UPDATE' then raise exception using errcode='55000',message='replace the region instead'; end if;
 select state into v_state from app.puzzle_versions where id=case when tg_op='DELETE' then old.puzzle_version_id else new.puzzle_version_id end for update;
 if v_state is distinct from 'draft' then raise exception using errcode='55000',message='published puzzle version is immutable'; end if;
 if tg_op='DELETE' then return old; end if; return new;
end $$;

-- 4. Die Fläche ------------------------------------------------------------------
-- Gerechnet wird in Promille der längeren Seite. Sonst wäre der Rand in einem
-- Querbild oben und unten ein anderer als links und rechts.
create function private.region_point(p_x integer,p_y integer,p_width integer,p_height integer) returns extensions.geometry
language sql immutable security invoker set search_path='' as $$
 select extensions.st_makepoint(p_x*p_width/greatest(p_width,p_height)::double precision,p_y*p_height/greatest(p_width,p_height)::double precision)
$$;
create function private.region_shape(p_polygons jsonb,p_width integer,p_height integer) returns extensions.geometry
language sql immutable security invoker set search_path='' as $$
 select extensions.st_union(ring.shape) from (
  select extensions.st_makepolygon(extensions.st_addpoint(line,extensions.st_startpoint(line))) as shape
  from jsonb_array_elements(p_polygons) p(corners)
  cross join lateral (select extensions.st_makeline(array_agg(private.region_point((c.value->>0)::integer,(c.value->>1)::integer,p_width,p_height) order by c.ordinality)) as line
   from jsonb_array_elements(p.corners) with ordinality c) l
 ) ring
$$;

-- Lehnt eine Fläche ab, die man blind trifft oder mit dem Finger nicht trifft.
create function private.check_puzzle_region(p_polygons jsonb,p_margin integer,p_width integer,p_height integer) returns void
language plpgsql stable security invoker set search_path='' as $$
declare share double precision;
begin
 if jsonb_typeof(p_polygons) is distinct from 'array' then raise exception using errcode='23514',message='region polygons required'; end if;
 if jsonb_array_length(p_polygons) not between 1 and 5 then raise exception using errcode='23514',message='region needs 1 to 5 polygons'; end if;
 if p_margin is null or p_margin not between 0 and 100 then raise exception using errcode='23514',message='region margin must be 0 to 100'; end if;
 if exists(select 1 from jsonb_array_elements(p_polygons) p where jsonb_typeof(p.value)<>'array' or jsonb_array_length(case jsonb_typeof(p.value) when 'array' then p.value else '[]' end) not between 3 and 40) then
  raise exception using errcode='23514',message='region polygon needs 3 to 40 corners'; end if;
 if exists(select 1 from jsonb_array_elements(p_polygons) p cross join lateral jsonb_array_elements(p.value) c where c.value::text !~ '^\[([0-9]{1,3}|1000), ([0-9]{1,3}|1000)\]$') then
  raise exception using errcode='23514',message='region corners must be whole per mille from 0 to 1000'; end if;
 if exists(select 1 from jsonb_array_elements(p_polygons) p where not extensions.st_isvalid(private.region_shape(jsonb_build_array(p.value),p_width,p_height))) then
  raise exception using errcode='23514',message='region polygon must not cross itself'; end if;
 share:=extensions.st_area(extensions.st_intersection(
   extensions.st_buffer(private.region_shape(p_polygons,p_width,p_height),p_margin,64),
   extensions.st_makeenvelope(0,0,1000.0*p_width/greatest(p_width,p_height),1000.0*p_height/greatest(p_width,p_height))))
  /(1000.0*p_width/greatest(p_width,p_height)*1000.0*p_height/greatest(p_width,p_height));
 if round(share::numeric,6) not between 0.01 and 0.15 then
  raise exception using errcode='23514',message='region with margin must cover 1 to 15 percent of the picture',detail=round(share::numeric*100,2)::text; end if;
end $$;

-- 5. Bilder der Redaktion ----------------------------------------------------------
-- Legt ein Bild mit Nachweis und Texten an, noch ohne Datei. Aufgerufen von der Edge
-- Function editor-pictures mit dem Token der Redaktion. file_sha256 gehört zur Quittung:
-- dieselbe Kennung mit einer anderen Datei ist ein Widerspruch und kein zweites Bild.
-- Der Nachweis wird hier geprüft und nicht nur im Werkzeug: Eine Fundstelle braucht jedes
-- Bild, CC BY und CC BY-SA auch Urheber und Lizenztext. NC und ND gehen nicht, denn die App
-- ist ein Geschäft und schneidet zu. Dieselben Namen kennt licenseAddressOf in der App.
create function private.register_picture(p_payload jsonb,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; tr jsonb; m app.media_assets; langs text[]:='{}'; missing text;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('payload',p_payload);
 cached:=private.command_begin(p_operation,'register_picture',args); if cached is not null then return cached; end if;
 perform private.editor_object(p_payload,array['file_sha256','title','author','license','license_url','source_url','year','view_lat','view_lng','view_bearing','texts'],array['file_sha256','license','texts']);
 perform private.editor_text_fields(p_payload,array['file_sha256','title','author','license','license_url','source_url'],2048);
 if octet_length(p_payload::text)>32768 or coalesce(p_payload->>'file_sha256','') !~ '^[0-9a-f]{64}$' or jsonb_typeof(p_payload->'texts') is distinct from 'array' or
  exists(select 1 from jsonb_each(p_payload) e where e.key in ('view_lat','view_lng') and jsonb_typeof(e.value) not in ('number','null')) then
  raise exception using errcode='22023',message='picture fingerprint and texts required'; end if;
 if coalesce(p_payload->>'source_url','') !~ '^https://' or coalesce(p_payload->>'license','') !~ '^(CC0|Public domain|CC BY(-SA)? [1-4]\.[0-9]( [a-z]{2})?)$' or
  (p_payload->>'license' like 'CC BY%' and (btrim(coalesce(p_payload->>'author',''))='' or p_payload->>'license_url' is null)) then
  raise exception using errcode='22023',message='picture credit incomplete or licence not allowed'; end if;
 m.id:=gen_random_uuid();
 insert into app.media_assets(id,storage_bucket,storage_path,title,attribution,license,license_url,source_url,year,view_lat,view_lng,view_bearing,provenance)
 values(m.id,'published-media',m.id||'_1600.jpg',p_payload->>'title',nullif(btrim(p_payload->>'author'),''),p_payload->>'license',p_payload->>'license_url',p_payload->>'source_url',
  private.editor_integer(p_payload->'year',1000,2100,true),(p_payload->>'view_lat')::double precision,(p_payload->>'view_lng')::double precision,private.editor_integer(p_payload->'view_bearing',0,359,true),'editorial')
 returning * into m;
 for tr in select value from jsonb_array_elements(p_payload->'texts') loop
  perform private.editor_object(tr,array['language_code','alt_text','caption','year_label','changes_note'],array['language_code','alt_text']);
  perform private.editor_text_fields(tr,array['language_code','alt_text','caption','year_label','changes_note'],2048);
  if coalesce(tr->>'language_code','')<>all(private.app_languages()) or tr->>'language_code'=any(langs) or btrim(coalesce(tr->>'alt_text',''))='' then
   raise exception using errcode='22023',message='unique app-language picture texts required'; end if;
  langs:=array_append(langs,tr->>'language_code');
  insert into app.media_texts(media_id,language_code,alt_text,caption,year_label,changes_note)
  values(m.id,tr->>'language_code',btrim(tr->>'alt_text'),tr->>'caption',tr->>'year_label',tr->>'changes_note');
 end loop;
 select string_agg(l,',' order by l) into missing from unnest(private.app_languages()) l where l<>all(langs);
 if missing is not null then raise exception using errcode='22023',message='alt text required in every app language',detail=missing; end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes)
 values(private.request_actor(),'register','media',m.id::text,p_operation,jsonb_build_object('license',m.license,'source_url',m.source_url));
 return private.command_finish(p_operation,'register_picture',args,null,jsonb_build_object('media_id',m.id));
exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
 raise exception using errcode='22023',message='invalid picture value';
end $$;

-- Setzt das Bild auf fertig, mit den Werten, die der Server an der Datei gemessen hat.
-- guard_media sieht noch einmal im Speicher nach. Zweimal rufen schadet nicht.
create function private.finish_picture(p_media_id uuid,p_large jsonb,p_small jsonb) returns text
language plpgsql security definer set search_path='' as $$
declare m app.media_assets; v_small uuid;
begin
 select * into m from app.media_assets where id=p_media_id and provenance='editorial' for update;
 if not found then raise exception using errcode='22023',message='registered picture required'; end if;
 if m.state<>'draft' then return m.state; end if;
 insert into app.media_assets(storage_bucket,storage_path,provenance) values(m.storage_bucket,m.id||'_800.jpg','editorial') returning id into v_small;
 update app.media_assets a set state='ready',frozen_at=clock_timestamp(),mime_type='image/jpeg',content_sha256=f.file->>'sha256',
  byte_size=(f.file->>'byte_size')::bigint,width=(f.file->>'width')::integer,height=(f.file->>'height')::integer,
  thumbnail_asset_id=case when a.id=m.id then v_small end
 from (values(m.id,p_large),(v_small,p_small)) f(id,file) where a.id=f.id;
 return 'ready';
end $$;

-- Sperrt ein Bild und löst es von seinen Fakten. Ab da liefert es keine Funktion mehr
-- aus, die Dateien löscht danach die Edge Function. Ein gesperrtes Bild kommt nicht zurück,
-- es wird neu eingespielt. Bliebe es an einem Entwurf hängen, ließe der sich nie mehr
-- veröffentlichen (E-972). Wo es hing, steht im Protokoll unter attach_media.
create function private.withdraw_picture(p_media_id uuid,p_reason text,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; m app.media_assets;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('media_id',p_media_id,'reason',p_reason);
 cached:=private.command_begin(p_operation,'withdraw_picture',args); if cached is not null then return cached; end if;
 if p_reason is null or btrim(p_reason)='' or length(p_reason)>4000 then raise exception using errcode='22023',message='withdrawal reason required'; end if;
 -- Erst die Fakten, dann das Bild, wie attach_fact_media.
 perform 1 from app.facts where id in (select fact_id from app.fact_media where media_id=p_media_id) order by id for update;
 select * into m from app.media_assets where id=p_media_id and provenance='editorial' for update;
 if not found or m.state<>'ready' or m.thumbnail_asset_id is null then raise exception using errcode='40001',message='ready picture required'; end if;
 update app.media_assets set state='blocked' where id in (m.id,m.thumbnail_asset_id);
 delete from app.fact_media fm using app.facts f where fm.media_id=m.id and f.id=fm.fact_id and f.status in ('draft','published');
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id) values(private.request_actor(),'withdraw','media',m.id::text,p_reason,p_operation);
 return private.command_finish(p_operation,'withdraw_picture',args,null,jsonb_build_object('media_id',m.id,'state','blocked'));
end $$;

-- Hängt ein fertiges Bild an einen Fakt. Je Fakt ein Titelbild und ein Damals-Bild.
-- Derselbe Aufruf mit einem Heute-Bild ergänzt es am vorhandenen Damals-Bild.
create function private.attach_fact_media(p_fact_id bigint,p_media_id uuid,p_role text,p_counterpart_media_id uuid,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; v_known uuid;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('fact_id',p_fact_id,'media_id',p_media_id,'role',p_role,'counterpart_media_id',p_counterpart_media_id);
 cached:=private.command_begin(p_operation,'attach_fact_media',args); if cached is not null then return cached; end if;
 if p_role is null or p_role not in ('hero','historical') then raise exception using errcode='22023',message='role must be hero or historical'; end if;
 if p_counterpart_media_id is not null and (p_role<>'historical' or p_counterpart_media_id=p_media_id) then raise exception using errcode='22023',message='a picture of today belongs to a historical one'; end if;
 perform 1 from app.facts where id=p_fact_id and status in ('draft','published') for update;
 if not found then raise exception using errcode='22023',message='draft or published fact required'; end if;
 -- Sperrt gegen ein gleichzeitiges withdraw_picture.
 perform 1 from app.media_assets where id=p_media_id and state='ready' and provenance='editorial' and thumbnail_asset_id is not null for share;
 if not found then raise exception using errcode='55000',message='ready picture required'; end if;
 perform 1 from app.media_assets where id=p_counterpart_media_id and state='ready' and provenance='editorial' and thumbnail_asset_id is not null for share;
 if not found and p_counterpart_media_id is not null then raise exception using errcode='55000',message='ready picture required'; end if;
 select media_id into v_known from app.fact_media where fact_id=p_fact_id and role=p_role;
 if not found then
  insert into app.fact_media(fact_id,media_id,role,position,counterpart_media_id) values(p_fact_id,p_media_id,p_role,1,p_counterpart_media_id);
 elsif v_known<>p_media_id then
  raise exception using errcode='55000',message='fact already has a picture in this role',detail=v_known::text;
 else
  update app.fact_media set counterpart_media_id=p_counterpart_media_id where fact_id=p_fact_id and role=p_role;
 end if;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes)
 values(private.request_actor(),'attach_media','fact',p_fact_id::text,p_operation,args-'fact_id');
 return private.command_finish(p_operation,'attach_fact_media',args,null,args);
end $$;

-- Gibt einem Rätselentwurf ein Bild, mit p_region auch die gesuchte Stelle. Der Entwurf
-- kommt aus save_editor_puzzle_draft, bei einer Bildstelle als Auswahl: Das ist die Liste.
-- p_media_id null nimmt das Bild wieder weg, dann ist der Entwurf dort wieder änderbar.
create function private.set_puzzle_picture(p_id uuid,p_expected_version bigint,p_media_id uuid,p_region jsonb,p_solvable_without_picture boolean,p_credit_reveals_answer boolean,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; p app.puzzles; v app.puzzle_versions; m app.media_assets;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('id',p_id,'expected_version',p_expected_version,'media_id',p_media_id,'region',p_region,'solvable_without_picture',p_solvable_without_picture,'credit_reveals_answer',p_credit_reveals_answer);
 cached:=private.command_begin(p_operation,'set_puzzle_picture',args); if cached is not null then return cached; end if;
 if p_solvable_without_picture is null or p_credit_reveals_answer is null or (p_media_id is null and p_region is not null) then
  raise exception using errcode='22023',message='picture and both flags required'; end if;
 select * into p from app.puzzles where id=p_id for update;
 if not found or p.current_version_id is not null or p.archived_at is not null or p.version is distinct from p_expected_version then
  raise exception using errcode='40001',message='new puzzle draft state/version conflict'; end if;
 select * into v from app.puzzle_versions where puzzle_id=p.id and revision_no=1 and state='draft' for update;
 if not found then raise exception using errcode='40001',message='initial puzzle draft required'; end if;
 if p_media_id is not null then
  select * into m from app.media_assets where id=p_media_id and state='ready' and provenance='editorial' and thumbnail_asset_id is not null for share;
  if not found then raise exception using errcode='55000',message='ready picture required'; end if;
 end if;
 delete from private.puzzle_regions where puzzle_version_id=v.id;
 if p_region is not null then
  if v.evaluation_type not in ('choice','region') then raise exception using errcode='22023',message='a region needs a puzzle with choices'; end if;
  perform private.editor_object(p_region,array['polygons','margin'],array['polygons','margin']);
  perform private.check_puzzle_region(p_region->'polygons',private.editor_integer(p_region->'margin',0,100,false),m.width,m.height);
  insert into private.puzzle_regions(puzzle_version_id,polygons,margin) values(v.id,p_region->'polygons',(p_region->>'margin')::integer);
 end if;
 update app.puzzle_texts set photo_media_id=p_media_id where puzzle_version_id=v.id;
 update app.puzzle_versions set solvable_without_picture=p_solvable_without_picture,credit_reveals_answer=p_credit_reveals_answer,
  evaluation_type=case when p_region is not null then 'region' when evaluation_type='region' then 'choice' else evaluation_type end where id=v.id;
 update app.puzzles set version=version+1 where id=p.id returning * into p;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,operation_id,changes)
 values(private.request_actor(),'set_picture','puzzle',p.id::text,p_operation,jsonb_build_object('version',p.version,'puzzle_version_id',v.id,'media_id',p_media_id));
 return private.command_finish(p_operation,'set_puzzle_picture',args,p.version,jsonb_build_object('puzzle_id',p.id,'puzzle_version_id',v.id));
end $$;

-- Rumpf aus 20261222110000, neu ist „picture“: Sonst sähe die Redaktion ihre eigene Fläche nicht.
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
   from app.puzzle_texts t where t.puzzle_version_id=v.id),
  'picture',(select jsonb_build_object('media_id',t.photo_media_id,'region',(select jsonb_build_object('polygons',r.polygons,'margin',r.margin) from private.puzzle_regions r where r.puzzle_version_id=v.id))
   from app.puzzle_texts t where t.puzzle_version_id=v.id and t.photo_media_id is not null limit 1));
end $$;

-- Dateien, auf die kein Bild mehr zeigt: gesperrt oder abgebrochen eingespielt. Ein Entwurf
-- hat einen Tag Zeit und wird dann gesperrt. Erst das macht das Löschen sicher: Ein später
-- Wiederholer bekommt von finish_picture „blocked“ und nie ein fertiges Bild ohne Datei.
create function private.unused_picture_files() returns text[] language plpgsql security definer set search_path='' as $$
begin
 update app.media_assets set state='blocked' where provenance='editorial' and state='draft' and created_at<now()-interval '1 day';
 return coalesce((select array_agg(f.path) from (
  select path from private.stored_files('published-media') path
  where not exists(select 1 from app.media_assets m where m.storage_bucket='published-media' and m.storage_path=path and m.state='ready')
   and not exists(select 1 from app.media_assets m where m.id::text=split_part(path,'_',1) and m.state='draft') limit 500) f),'{}');
end $$;

-- 6. Lesen ---------------------------------------------------------------------
-- Pfade statt Adressen: SQL kennt die Adresse des Projekts nicht, die App schon.
create function private.picture_json(p_media_id uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('small',s.storage_bucket||'/'||s.storage_path,'large',m.storage_bucket||'/'||m.storage_path,'width',m.width,'height',m.height,
  'title',m.title,'author',m.attribution,'license',m.license,'license_url',m.license_url,'source_url',m.source_url)
 from app.media_assets m join app.media_assets s on s.id=m.thumbnail_asset_id and s.state='ready'
 where m.id=p_media_id and m.state='ready'
$$;

-- Nur veröffentlichte Fakten, und keine Geschichte einer blockierten Person.
create function private.fact_picture(p_fact_id bigint,p_role text) returns app.fact_media language sql stable security definer set search_path='' as $$
 select fm from app.fact_media fm join app.facts f on f.id=fm.fact_id join app.cities c on c.id=f.city_id
 where fm.fact_id=p_fact_id and fm.role=p_role and f.status='published' and c.status='live'
  and (f.origin<>'community' or not private.story_blocked(f.id))
$$;

create function private.media_texts_json(p_media_id uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_object_agg(t.language_code,to_jsonb(t)-'media_id'-'language_code') from app.media_texts t where t.media_id=p_media_id
$$;

create function private.get_fact_media(p_fact_id bigint) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(private.picture_json(fm.media_id)||jsonb_build_object('role',r.role,'texts',private.media_texts_json(fm.media_id),
   'view_lat',m.view_lat,'view_lng',m.view_lng,'view_bearing',m.view_bearing,
   'today',private.picture_json(fm.counterpart_media_id)||jsonb_build_object('texts',private.media_texts_json(fm.counterpart_media_id))) order by r.role),'[]'::jsonb)
 from (values('hero'),('historical')) r(role) cross join lateral private.fact_picture(p_fact_id,r.role) fm
 join app.media_assets m on m.id=fm.media_id and m.state='ready'
$$;

-- Das Titelbild in der Form, die FactMapper seit P15 liest. Ein flacher Rumpf statt
-- fact_picture und picture_json: Die View ruft das je Fakt mit Bild, und die Schachtelung
-- kostete 4 ms je Bild. Wer den Fakt sehen darf, hat die View schon entschieden.
create function private.fact_hint_media(p_fact_id bigint) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('url',m.storage_bucket||'/'||m.storage_path,'thumb_url',s.storage_bucket||'/'||s.storage_path,'width',m.width,'height',m.height,
  'title',m.title,'source_url',m.source_url,'license',m.license,'license_url',m.license_url,'attribution',m.attribution,'year',m.year,
  -- Alle Sprachen wie in get_fact_media. Eine deutsche Unterschrift allein stünde auch in der englischen App (E-542).
  'texts',(select jsonb_object_agg(t.language_code,to_jsonb(t)-'media_id'-'language_code') from app.media_texts t where t.media_id=m.id))
 from app.fact_media fm join app.facts f on f.id=fm.fact_id and f.status='published'
 join app.media_assets m on m.id=fm.media_id and m.state='ready' join app.media_assets s on s.id=m.thumbnail_asset_id and s.state='ready'
 where fm.fact_id=p_fact_id and fm.role='hero'
$$;

create function private.get_fact_picture_puzzles(p_fact_id bigint,p_language text) returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object(
   'puzzle_id',p.id,'puzzle_version_id',v.id,'language',p_language,
   'languages',(select jsonb_agg(l.language_code order by l.language_code) from app.puzzle_texts l where l.puzzle_version_id=v.id),
   'question',t.question,'type',v.presentation_type,'evaluation_type',v.evaluation_type,'difficulty',v.difficulty,
   'quality',v.quality,'findability',v.findability,'gpsRadius',v.gps_radius_m,'choices',c.labels,'choice_ids',c.ids,
   'image',i.picture||jsonb_build_object('alt_text',mt.alt_text,'changes_note',mt.changes_note,
    'credit_reveals_answer',v.credit_reveals_answer,'solvable_without_picture',v.solvable_without_picture)
  ) order by p.id),'[]'::jsonb)
 from app.facts f
 join app.cities ci on ci.id=f.city_id and ci.status='live'
 join app.puzzles p on p.fact_id=f.id and p.archived_at is null
 join app.puzzle_versions v on v.id=p.current_version_id and v.state='published'
 join app.puzzle_texts t on t.puzzle_version_id=v.id and t.language_code=p_language
 join app.media_texts mt on mt.media_id=t.photo_media_id and mt.language_code=p_language
 cross join lateral (select private.picture_json(t.photo_media_id) as picture) i
 cross join lateral (select coalesce(jsonb_agg(ch.label order by ch.position,ch.choice_id),'[]'::jsonb) as labels,coalesce(jsonb_agg(ch.choice_id order by ch.position,ch.choice_id),'[]'::jsonb) as ids
  from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language) c
 where f.id=p_fact_id and f.status='published' and (f.origin<>'community' or not private.story_blocked(f.id)) and i.picture is not null
$$;

-- 7. Antworten -------------------------------------------------------------------
-- Rumpf aus 20261216160000. Bei region entscheidet der Weg: zwei Versuche im Bild, einer
-- in der Liste. Beide Wege zusammen gibt es in 24 Stunden nicht, dafür sorgt submit_puzzle_answer.
create or replace function private.puzzle_state(p_actor uuid,p_puzzle uuid,p_version app.puzzle_versions,p_at timestamptz,
 out solved boolean,out allowed integer,out used integer,out locked_until timestamptz)
language sql stable security invoker set search_path='' as $$
 select s.solved,s.allowed,w.used,case when not s.solved then w.attempts[s.allowed]+interval '24 hours' end
 from (select count(*)::integer as used,array_agg(attempted_at order by attempted_at desc) as attempts,coalesce(bool_or(route='list'),false) as by_list
  from app.puzzle_attempts where user_id=p_actor and puzzle_id=p_puzzle and attempted_at>p_at-interval '24 hours') w
 cross join lateral (select exists(select 1 from app.puzzle_attempts where user_id=p_actor and puzzle_id=p_puzzle and correct) as solved,
   case when p_version.evaluation_type='choice' or p_version.presentation_type='kompass' or (p_version.evaluation_type='region' and w.by_list) then 1 else 2 end as allowed) s
$$;

-- Rumpf aus 20261216110000, neu ist nur region.
create or replace function private.puzzle_is_correct(p_version app.puzzle_versions,p_language text,p_answer text) returns boolean
language plpgsql stable security definer set search_path='' as $$
declare sol private.puzzle_solutions; given text; number_given numeric; region private.puzzle_regions; media app.media_assets;
begin
 select * into strict sol from private.puzzle_solutions where puzzle_version_id=p_version.id and language_code=p_language;
 if p_version.evaluation_type='region' and private.puzzle_route(p_version,p_answer)='point' then
  if p_answer !~ '^([0-9]{1,3}|1000);([0-9]{1,3}|1000)$' then return null; end if;
  select * into strict region from private.puzzle_regions where puzzle_version_id=p_version.id;
  select m.* into strict media from app.puzzle_texts t join app.media_assets m on m.id=t.photo_media_id where t.puzzle_version_id=p_version.id and t.language_code=p_language;
  -- Genau auf dem Rand zählt, auch wenn die Rechnung in der zwölften Stelle danebenliegt.
  return extensions.st_dwithin(private.region_shape(region.polygons,media.width,media.height),
   private.region_point(split_part(p_answer,';',1)::integer,split_part(p_answer,';',2)::integer,media.width,media.height),region.margin+1e-6);
 elsif p_version.evaluation_type in ('choice','region') then
  if not exists(select 1 from app.puzzle_choices where puzzle_version_id=p_version.id and language_code=p_language and choice_id=p_answer) then return null; end if;
  return p_answer=sol.correct_choice_id;
 elsif p_version.evaluation_type='text' then
  given:=private.puzzle_normalize(p_answer);
  if given='' then return null; end if;
  return exists(select 1 from unnest(sol.accepted_texts) a where private.puzzle_normalize(a)=given
   or (p_version.presentation_type='kompass' and private.puzzle_compass_code(a)=private.puzzle_compass_code(p_answer)));
 elsif p_version.evaluation_type in ('number','count','estimate') then
  number_given:=private.puzzle_number(p_answer,p_language);
  if number_given is null then return null; end if;
  -- Ohne Angabe darf man sich beim Zählen um eins vertun, wie in der PWA.
  return abs(number_given-sol.expected_number)<=coalesce(sol.tolerance,case when p_version.evaluation_type='count' then 1 else 0 end);
 end if;
 raise exception using errcode='0A000',message='evaluation type not activated';
end $$;

-- Eine Kennung der Liste enthält nie ein Semikolon (save_editor_puzzle_draft).
create function private.puzzle_route(p_version app.puzzle_versions,p_answer text) returns text language sql immutable security invoker set search_path='' as $$
 select case when p_version.evaluation_type='region' then case when strpos(p_answer,';')>0 then 'point' else 'list' end end
$$;

-- Rumpf aus 20261223090000, neu sind die drei mit P128 markierten Stellen.
create or replace function private.submit_puzzle_answer(p_puzzle_version_id uuid,p_language text,p_answer text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 args jsonb; cached jsonb; result jsonb; actor uuid:=private.request_actor();
 v_puzzle uuid; v_fact bigint; v_city uuid; v_current uuid; ver app.puzzle_versions;
 is_correct boolean; was_solved boolean; answered_at timestamptz; st record;
 rule private.reward_cause_versions; pays boolean:=false; v_source uuid; v_claim uuid; balance bigint; total_xp bigint; total_score bigint;
 hints integer; coins bigint:=0; v_rule uuid; v_route text; other_until timestamptz;
begin
 args:=jsonb_build_object('puzzle_version_id',p_puzzle_version_id,'language',p_language,'answer',p_answer);
 cached:=private.command_begin(p_operation,'submit_puzzle_answer',args); if cached is not null then return cached; end if;
 if p_puzzle_version_id is null or p_language is null or p_answer is null or octet_length(p_answer)>1000 then raise exception using errcode='22023',message='puzzle version, language and bounded answer required'; end if;
 -- Reihenfolge der Sperren wie in collect_fact: Stadt, Fakt, Rätsel, Regel, Konto.
 select p.id,p.fact_id,f.city_id into v_puzzle,v_fact,v_city from app.puzzle_versions v join app.puzzles p on p.id=v.puzzle_id join app.facts f on f.id=p.fact_id where v.id=p_puzzle_version_id and v.state='published';
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.cities where id=v_city and status='live' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 perform 1 from app.facts where id=v_fact and status='published' for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 select current_version_id into v_current from app.puzzles where id=v_puzzle and archived_at is null for share;
 if not found then raise exception using errcode='22023',message='published puzzle required'; end if;
 if v_current is distinct from p_puzzle_version_id then raise exception using errcode='40001',message='puzzle version is no longer current'; end if;
 select * into strict ver from app.puzzle_versions where id=p_puzzle_version_id;
 -- Kein Ersatz durch Deutsch: wer auf Englisch spielt, wird auf Englisch geprüft (E-08).
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=ver.id and language_code=p_language) then raise exception using errcode='22023',message='puzzle not available in this language'; end if;
 is_correct:=private.puzzle_is_correct(ver,p_language,p_answer);
 if is_correct is null then raise exception using errcode='22023',message='answer does not fit this puzzle'; end if;
 v_route:=private.puzzle_route(ver,p_answer);
 select rule_version_id into v_rule from private.reward_cause_current where cause_code='puzzle_solved' for share;
 select * into rule from private.reward_cause_versions where id=v_rule and active;
 pays:=found;

 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||actor::text,0));
 answered_at:=clock_timestamp();
 st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 was_solved:=st.solved;
 pays:=pays and is_correct and not was_solved;
 -- J30: unter der Sperre gezählt, die auch buy_puzzle_hint nimmt.
 hints:=private.puzzle_hints_used(actor,v_puzzle);
 if pays then coins:=private.puzzle_reward_coins(rule.coins,hints,rule.hint_deduction,rule.minimum_coins); end if;
 if not was_solved then
  if st.locked_until is not null then raise exception using errcode='55000',message='puzzle attempts exhausted',detail=to_char(st.locked_until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'); end if;
  -- P128: Der erste Versuch in 24 Stunden legt den Weg fest. Sonst addierten sich die Chancen.
  select max(attempted_at)+interval '24 hours' into other_until from app.puzzle_attempts
  where user_id=actor and puzzle_id=v_puzzle and attempted_at>answered_at-interval '24 hours' and route<>v_route;
  if other_until is not null then raise exception using errcode='55000',message='puzzle answer route already chosen',detail=to_char(other_until at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"'); end if;
  insert into app.puzzle_attempts(user_id,puzzle_id,attempt_no,puzzle_version_id,language_code,correct,attempted_at,operation_id,route)
  values(actor,v_puzzle,(select coalesce(max(attempt_no),0)+1 from app.puzzle_attempts where user_id=actor and puzzle_id=v_puzzle),ver.id,p_language,is_correct,answered_at,p_operation,v_route);
  st:=private.puzzle_state(actor,v_puzzle,ver,answered_at);
 end if;
 if pays and coins>0 then
  insert into app.wallet_balances(user_id,coin_balance) values(actor,coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
 end if;
 if pays and (rule.xp>0 or rule.score>0) then
  insert into app.progress_totals(user_id,xp,score) values(actor,rule.xp,rule.score)
  on conflict(user_id) do update set xp=progress_totals.xp+excluded.xp,score=progress_totals.score+excluded.score,version=progress_totals.version+1,updated_at=clock_timestamp();
 end if;
 select coin_balance into balance from app.wallet_balances where user_id=actor;
 select xp,score into total_xp,total_score from app.progress_totals where user_id=actor;
 result:=private.command_finish(p_operation,'submit_puzzle_answer',args,null,jsonb_build_object(
  'puzzle_id',v_puzzle,'puzzle_version_id',ver.id,'language',p_language,'correct',is_correct,'already_solved',was_solved,
  'attempts_left',case when not is_correct and not was_solved then st.allowed-st.used end,
  'locked_until',case when not is_correct and not was_solved then st.locked_until end,
  -- Die Erklärung nennt meist die Lösung. Nach einer falschen Antwort bleibt sie weg.
  'explanation',case when is_correct then (select explanation from private.puzzle_solutions where puzzle_version_id=ver.id and language_code=p_language) end,
  'rewarded',pays,'credited_coins',coins,'credited_xp',case when pays then rule.xp else 0 end,'credited_score',case when pays then rule.score else 0 end,
  'hints_used',hints,
  'coin_balance',coalesce(balance,0),'xp',coalesce(total_xp,0),'score',coalesce(total_score,0))
  -- P128: Für die gesuchte Fläche gilt dasselbe wie für die Erklärung.
  ||case when is_correct and v_route is not null then jsonb_build_object('region',(select polygons from private.puzzle_regions where puzzle_version_id=ver.id)) else '{}'::jsonb end);
 -- Anlass und Journal hängen an der Quittung, deshalb erst nach command_finish.
 if pays then
  insert into private.reward_sources(cause_code,source_kind,puzzle_id,command_name,command_actor,command_operation)
  values('puzzle_solved','puzzle',v_puzzle,'submit_puzzle_answer',actor,p_operation) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id) values(actor,'puzzle_solved',v_source,rule.id) returning id into v_claim;
  if coins>0 then insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(actor,'reward','puzzle_solved:'||v_claim::text,v_claim,coins); end if;
  if rule.xp>0 or rule.score>0 then insert into private.progress_entries(user_id,cause_claim_id,xp_delta,score_delta) values(actor,v_claim,rule.xp,rule.score); end if;
 end if;
 return result;
end $$;

-- 8. Veröffentlichen --------------------------------------------------------------
-- Rumpf aus 20261216140000. Neu: region wird wie choice geprüft und braucht Fläche und
-- fünf Einträge, und ein Bild gehört zur ganzen Fassung, nicht zu einer Sprache.
create or replace function private.validate_puzzle(p_version uuid) returns void language plpgsql security definer set search_path='' as $$
declare v app.puzzle_versions; t record; s private.puzzle_solutions; n integer; reference_ids text[]; ids text[]; reference_correct text; missing text; region private.puzzle_regions;
begin
 select * into strict v from app.puzzle_versions where id=p_version for update;
 if not exists(select 1 from app.puzzle_texts where puzzle_version_id=p_version) then raise exception using errcode='23514',message='puzzle requires a playable language'; end if;
 -- P91, J75: die Frage in jeder Sprache der App.
 select string_agg(l,',' order by l) into missing from unnest(private.app_languages()) l
 where not exists(select 1 from app.puzzle_texts where puzzle_version_id=p_version and language_code=l);
 if missing is not null then raise exception using errcode='23514',message='puzzle text required in every app language',detail=missing; end if;
 -- P91, J75: jeder Hinweis, den es in irgendeiner Sprache gibt, in jeder Sprache der App.
 select string_agg(distinct h.hint_index::text||':'||l,',') into missing
 from (select distinct hint_index from private.puzzle_hints where puzzle_version_id=p_version) h cross join unnest(private.app_languages()) l
 where not exists(select 1 from private.puzzle_hints x where x.puzzle_version_id=p_version and x.hint_index=h.hint_index and x.language_code=l);
 if missing is not null then raise exception using errcode='23514',message='every hint required in every app language',detail=missing; end if;
 -- P76, D9: kein Fragetext verrät die Lösung über einen bekannten Marker.
 select string_agg(language_code,',' order by language_code) into missing from app.puzzle_texts
 where puzzle_version_id=p_version and private.puzzle_question_has_solution_marker(question);
 if missing is not null then raise exception using errcode='23514',message='puzzle question must not contain a solution marker',detail=missing; end if;
 -- Combination AST evaluation/manual evidence rules are not implemented in A. No pretend validation.
 if v.evaluation_type in ('combination','manual') then raise exception using errcode='0A000',message='evaluation type not activated'; end if;
 if v.presentation_type in ('photo','image','foto') and exists(select 1 from app.puzzle_texts where puzzle_version_id=p_version and photo_media_id is null) then
 raise exception using errcode='23514',message='image puzzle requires frozen media'; end if;
 -- P128: ein Bild für alle Sprachen, bei region mit gültiger Fläche.
 if (select count(distinct photo_media_id)>1 or (count(photo_media_id)>0 and count(photo_media_id)<count(*)) from app.puzzle_texts where puzzle_version_id=p_version) then
  raise exception using errcode='23514',message='all languages must share one picture'; end if;
 if v.evaluation_type='region' then
  select * into region from private.puzzle_regions where puzzle_version_id=p_version;
  if not found then raise exception using errcode='23514',message='region polygons required'; end if;
  perform private.check_puzzle_region(region.polygons,region.margin,m.width,m.height)
  from app.puzzle_texts x join app.media_assets m on m.id=x.photo_media_id where x.puzzle_version_id=p_version;
  if not found then raise exception using errcode='23514',message='image puzzle requires frozen media'; end if;
 end if;
 for t in select * from app.puzzle_texts where puzzle_version_id=p_version order by language_code loop
  select * into s from private.puzzle_solutions where puzzle_version_id=p_version and language_code=t.language_code;
  if not found then raise exception using errcode='23514',message='missing solution for playable language'; end if;
  select count(*),array_agg(choice_id order by choice_id) into n,ids from app.puzzle_choices where puzzle_version_id=p_version and language_code=t.language_code;
  if v.evaluation_type in ('choice','region') then
   if v.evaluation_type='region' and n<5 then raise exception using errcode='23514',message='region puzzle requires at least five options'; end if;
   if n<2 or s.correct_choice_id is null or s.accepted_texts is not null or s.expected_number is not null or s.tolerance is not null or s.combination_rule is not null then
    raise exception using errcode='23514',message='choice puzzle requires at least two options and only a correct option solution'; end if;
   if reference_ids is null then reference_ids:=ids; reference_correct:=s.correct_choice_id;
   elsif ids is distinct from reference_ids or s.correct_choice_id is distinct from reference_correct then
    raise exception using errcode='23514',message='choice IDs and correct choice must agree across languages'; end if;
  elsif v.evaluation_type='text' then
   if s.accepted_texts is null or exists(select 1 from unnest(s.accepted_texts) a where btrim(a)='') or s.correct_choice_id is not null or s.expected_number is not null or s.tolerance is not null or s.combination_rule is not null or n<>0 then
    raise exception using errcode='23514',message='invalid text solution'; end if;
  elsif v.evaluation_type in ('number','count','estimate') then
   if s.expected_number is null or s.accepted_texts is not null or s.correct_choice_id is not null or s.combination_rule is not null or n<>0 then
    raise exception using errcode='23514',message='invalid numeric solution'; end if;
   if v.evaluation_type='count' and (s.expected_number<0 or s.expected_number<>trunc(s.expected_number) or coalesce(s.tolerance,0)<>trunc(coalesce(s.tolerance,0))) then
    raise exception using errcode='23514',message='count requires nonnegative integer expected value and integer tolerance'; end if;
  end if;
  if t.photo_media_id is not null then
   -- Row lock serializes media state changes with this publication.
   perform 1 from app.media_assets m where m.id=t.photo_media_id and m.state='ready' and m.frozen_at is not null and m.storage_path is not null for share;
   if not found then raise exception using errcode='23514',message='media finalization required'; end if;
  end if;
 end loop;
end $$;

revoke all on function private.guard_media_text(),private.takes_picture(bigint,text),private.drops_picture(bigint,uuid),private.guard_puzzle_region(),private.region_point(integer,integer,integer,integer),
 private.region_shape(jsonb,integer,integer),private.check_puzzle_region(jsonb,integer,integer,integer),private.puzzle_route(app.puzzle_versions,text),
 private.picture_json(uuid),private.media_texts_json(uuid),private.fact_picture(bigint,text),private.fact_hint_media(bigint),
 private.get_fact_picture_puzzles(bigint,text),private.get_fact_media(bigint),private.register_picture(jsonb,uuid),private.withdraw_picture(uuid,text,uuid),
 private.attach_fact_media(bigint,uuid,text,uuid,uuid),private.set_puzzle_picture(uuid,bigint,uuid,jsonb,boolean,boolean,uuid),
 private.finish_picture(uuid,jsonb,jsonb),private.unused_picture_files() from public,anon,authenticated,service_role;
grant execute on function private.get_fact_picture_puzzles(bigint,text),private.get_fact_media(bigint),private.fact_hint_media(bigint) to anon,authenticated;
grant execute on function private.register_picture(jsonb,uuid),private.withdraw_picture(uuid,text,uuid),private.attach_fact_media(bigint,uuid,text,uuid,uuid),
 private.set_puzzle_picture(uuid,bigint,uuid,jsonb,boolean,boolean,uuid) to authenticated;
grant execute on function private.finish_picture(uuid,jsonb,jsonb),private.unused_picture_files() to service_role;
-- postgres legt unten die Trigger an, und beim Entfernen einer Geschichte löscht es selbst.
grant execute on function private.guard_media_text(),private.guard_fact_child(),private.takes_picture(bigint,text),private.drops_picture(bigint,uuid),private.guard_puzzle_region() to postgres;

set local role postgres;
revoke create on schema private from fact_runtime;

drop trigger fact_media_guard on app.fact_media;
create trigger fact_media_guard before insert on app.fact_media for each row
 when (not private.takes_picture(new.fact_id,new.role)) execute function private.guard_fact_child();
create trigger fact_media_guard_update before update on app.fact_media for each row
 when ((new.fact_id,new.media_id,new.role) is distinct from (old.fact_id,old.media_id,old.role) or not private.takes_picture(new.fact_id,new.role)) execute function private.guard_fact_child();
create trigger fact_media_guard_delete before delete on app.fact_media for each row
 when (not private.drops_picture(old.fact_id,old.media_id)) execute function private.guard_fact_child();
create trigger media_text_guard before insert or update or delete on app.media_texts for each row execute function private.guard_media_text();
create trigger puzzle_region_guard before insert or update or delete on private.puzzle_regions for each row execute function private.guard_puzzle_region();

-- 9. Öffentliche Funktionen und Rechte ----------------------------------------------
-- Rumpf aus 20261216160000, neu ist nur „ohne Bild“: Eine App, die keine Bilder kennt,
-- zeigte sonst unter „Tippe auf die Stelle“ ein leeres Textfeld. puzzle_fit liest mit.
create or replace function public.get_fact_puzzles(p_fact_id bigint,p_language text default 'de') returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_agg(q.payload order by q.puzzle_id,q.puzzle_version_id),'[]'::jsonb)
 from (
  select p.id as puzzle_id,v.id as puzzle_version_id,
   jsonb_build_object(
    'puzzle_id',p.id,'puzzle_version_id',v.id,'language',p_language,'languages',t.languages,
    'question',t.question,'type',v.presentation_type,'difficulty',v.difficulty,
    'quality',v.quality,'findability',v.findability,'gpsRadius',v.gps_radius_m,
    'choices',coalesce((select jsonb_agg(ch.label order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language),'[]'::jsonb),
    'choice_ids',coalesce((select jsonb_agg(ch.choice_id order by ch.position,ch.choice_id) from app.puzzle_choices ch where ch.puzzle_version_id=v.id and ch.language_code=p_language),'[]'::jsonb)
   ) as payload
  from app.facts f
  join app.cities c on c.id=f.city_id and c.status='live'
  join app.puzzles p on p.fact_id=f.id and p.archived_at is null
  join app.puzzle_versions v on v.id=p.current_version_id and v.puzzle_id=p.id and v.state='published'
  cross join lateral (select jsonb_agg(l.language_code order by l.language_code) as languages,max(l.question) filter(where l.language_code=p_language) as question,
    count(l.photo_media_id) as pictures
   from app.puzzle_texts l where l.puzzle_version_id=v.id) t
  where f.id=p_fact_id and f.status='published' and t.question is not null and t.pictures=0
 ) q;
$$;

create function public.get_fact_picture_puzzles(p_fact_id bigint,p_language text) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_fact_picture_puzzles(p_fact_id,p_language) $$;
create function public.get_fact_media(p_fact_id bigint) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_fact_media(p_fact_id) $$;
create function public.register_picture(p_payload jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.register_picture(p_payload,p_operation) $$;
create function public.withdraw_picture(p_media_id uuid,p_reason text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.withdraw_picture(p_media_id,p_reason,p_operation) $$;
create function public.attach_fact_media(p_fact_id bigint,p_media_id uuid,p_role text,p_counterpart_media_id uuid,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.attach_fact_media(p_fact_id,p_media_id,p_role,p_counterpart_media_id,p_operation) $$;
create function public.set_puzzle_picture(p_id uuid,p_expected_version bigint,p_media_id uuid,p_region jsonb,p_solvable_without_picture boolean,p_credit_reveals_answer boolean,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.set_puzzle_picture(p_id,p_expected_version,p_media_id,p_region,p_solvable_without_picture,p_credit_reveals_answer,p_operation) $$;
create function public.finish_picture(p_media_id uuid,p_large jsonb,p_small jsonb) returns text language sql security invoker set search_path='' as $$ select private.finish_picture(p_media_id,p_large,p_small) $$;
create function public.unused_picture_files() returns text[] language sql security invoker set search_path='' as $$ select private.unused_picture_files() $$;

revoke all on function public.get_fact_picture_puzzles(bigint,text),public.get_fact_media(bigint),public.register_picture(jsonb,uuid),public.withdraw_picture(uuid,text,uuid),
 public.attach_fact_media(bigint,uuid,text,uuid,uuid),public.set_puzzle_picture(uuid,bigint,uuid,jsonb,boolean,boolean,uuid),public.finish_picture(uuid,jsonb,jsonb),public.unused_picture_files()
 from public,anon,authenticated,service_role;
grant execute on function public.get_fact_picture_puzzles(bigint,text),public.get_fact_media(bigint) to anon,authenticated;
grant execute on function public.register_picture(jsonb,uuid),public.withdraw_picture(uuid,text,uuid),public.attach_fact_media(bigint,uuid,text,uuid,uuid),
 public.set_puzzle_picture(uuid,bigint,uuid,jsonb,boolean,boolean,uuid) to authenticated;
grant execute on function public.finish_picture(uuid,jsonb,jsonb),public.unused_picture_files() to service_role;
grant usage on schema private to service_role;
-- get_fact_puzzles läuft mit den Rechten des Lesers und fragt jetzt, ob ein Bild dranhängt.
grant select(photo_media_id) on app.puzzle_texts to anon,authenticated;

-- 10. Das Titelbild in public.facts, Rumpf aus 20261222180000, neu ist die letzte Spalte.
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
 case when f.origin='community' then private.story_author_name(f.id) end as author_name,
 case when exists(select 1 from app.fact_media fm where fm.fact_id=f.id and fm.role='hero') then private.fact_hint_media(f.id) end as hint_media
from app.facts f join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
-- offset 0 hält den Planer davon ab, die Funktion für jede Verwendung neu zu rechnen.
cross join lateral (select private.fact_first_hints(f.id) as hints offset 0) h
where f.status='published' and (f.origin<>'community' or not private.story_blocked(f.id));
comment on column public.facts.hint_media is 'P128: das Titelbild der Redaktion. url und thumb_url sind Pfade im Speicher, die App setzt die Adresse davor. texts nennt alt_text, caption, year_label und changes_note je Sprache.';
commit;
