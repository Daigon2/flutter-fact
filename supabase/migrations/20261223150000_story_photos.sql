begin;
-- P127 (F9, D46): ein Foto zur eigenen Geschichte.
-- Begleittext: docs/rebuild/p127-vorschlag-fotos.md
--
-- 1. Reservieren: Zu einer eigenen, noch nicht eingereichten Geschichte gibt es einen
--    Platz im privaten Eingang submission-photos, 24 Stunden lang.
-- 2. Hochladen: genau eine Datei auf genau diesen Platz. Danach kann niemand sie
--    ersetzen, lesen oder löschen, auch die Person selbst nicht.
-- 3. Prüfen: Die Edge Function submission-photo liest die Datei, nimmt Ort und Kamera
--    heraus, legt die saubere Fassung in story-photos ab und löscht den Eingang.
-- 4. Entscheiden: Die Redaktion gibt frei, lehnt ab, stellt wieder her oder entfernt.
-- 5. Lesen: story-photos ist privat. Jede Anfrage fragt nach, ob das Foto gerade
--    gezeigt werden darf. Eine Sperre gilt damit auch für bekannte Adressen.
--
-- Die Datei verlangt nichts aus dem Vorschlag P128 und umgekehrt.
--
-- Abweichungen vom bisherigen Muster:
-- * Eigene Tabelle statt app.media_assets. Ein fertiges Bild dort ist unveränderlich und
--   hängt an einem festen Fakt. Ein Nutzerfoto muss jederzeit weg können.
-- * Eigene Meldungen statt app.content_reports: Wer die Geschichte schon gemeldet hat,
--   muss das Foto trotzdem melden können, und zwei Gründe blenden sofort aus.
-- * Zwei Regeln auf storage.objects, die ersten in diesem Projekt.
-- * photo_file_size und photo_files gehören postgres: fact_runtime hat auf den Speicher
--   keine Rechte und soll keine bekommen.
-- * finish_photo_check und due_photo_files sind für service_role freigegeben und
--   werden nur von der Edge Function gerufen. Dafür braucht er usage auf private.
--
-- Rückweg: beide Regeln auf storage.objects, die neuen Funktionen und die zwei Tabellen
-- löschen, danach die beiden Speicher über die Storage-API leeren und löschen, und
-- private.account_files aus 20261223119000 wieder einspielen. Sonst ändert diese Datei
-- an bestehenden Tabellen und Funktionen nichts.

-- 1. Speicher -----------------------------------------------------------------
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('submission-photos','submission-photos',false,2097152,array['image/jpeg']),
 ('story-photos','story-photos',false,2097152,array['image/jpeg']);

create function private.photo_file_size(p_name text) returns bigint language sql stable security definer set search_path='' as $$
 select (o.metadata->>'size')::bigint from storage.objects o where o.bucket_id='story-photos' and o.name=p_name and o.metadata->>'mimetype'='image/jpeg'
$$;
create function private.photo_files(p_bucket text) returns setof text language sql stable security definer set search_path='' as $$
 select o.name from storage.objects o where o.bucket_id=p_bucket and p_bucket in ('submission-photos','story-photos')
$$;
revoke all on function private.photo_file_size(text),private.photo_files(text) from public,anon,authenticated,service_role;
grant execute on function private.photo_file_size(text),private.photo_files(text) to fact_runtime;

-- 2. Tabellen --------------------------------------------------------------------
create table app.submission_photos (
 id uuid primary key default gen_random_uuid(),
 -- Leer erst nach dem Löschen des Kontos, bis auch die Datei weg ist.
 submission_id uuid references app.fact_submissions on delete restrict,
 owner_id uuid references app.profiles on delete restrict,
 state text not null default 'reserved' check(state in ('reserved','uploaded','published','hidden','rejected','removed')),
 upload_sha256 text not null check(upload_sha256 ~ '^[0-9a-f]{64}$'),
 upload_bytes integer not null check(upload_bytes between 1 and 2097152),
 rights_version text not null check(btrim(rights_version)<>'' and length(rights_version)<=40),
 width integer check(width between 600 and 1600), height integer check(height between 600 and 1600),
 byte_size integer check(byte_size>0), content_sha256 text check(content_sha256 ~ '^[0-9a-f]{64}$'),
 alt_texts jsonb check(jsonb_typeof(alt_texts)='object'),
 reject_reason text check(reject_reason in ('person','plate','wrong_place','not_own','blurry','unsuitable')),
 reviewed_by uuid references app.profiles on delete restrict,
 restored_at timestamptz,
 created_at timestamptz not null default clock_timestamp(),
 expires_at timestamptz not null default clock_timestamp()+interval '24 hours',
 changed_at timestamptz not null default clock_timestamp(),
 check((submission_id is not null and owner_id is not null) or state='removed'),
 check(state in ('reserved','removed') or num_nulls(width,height,byte_size,content_sha256)=0),
 check(state not in ('published','hidden') or alt_texts is not null),
 check(state<>'rejected' or reject_reason is not null)
);
comment on column app.submission_photos.rights_version is 'P127: Fassung des Wortlauts „Ich habe das Foto selbst gemacht …“, den die Person bestätigt hat. Der Zeitpunkt ist created_at.';
create unique index submission_photos_one on app.submission_photos(submission_id) where state in ('reserved','uploaded','published','hidden');
create index submission_photos_submission on app.submission_photos(submission_id) where submission_id is not null;
create index submission_photos_owner on app.submission_photos(owner_id,created_at) where owner_id is not null;
create index submission_photos_reviewer on app.submission_photos(reviewed_by) where reviewed_by is not null;
create index submission_photos_queue on app.submission_photos(changed_at) where state in ('uploaded','hidden');

create table app.submission_photo_reports (
 id uuid primary key default gen_random_uuid(),
 photo_id uuid not null references app.submission_photos on delete cascade,
 reporter_id uuid references app.profiles on delete restrict,
 reason text not null check(reason in ('depicts_me','my_photo','offensive','sexual','violence','spam','personal_data','impersonation','other')),
 details text check(btrim(details)<>'' and length(details)<=500),
 status text not null default 'open' check(status in ('open','closed')),
 created_at timestamptz not null default clock_timestamp(),
 closed_at timestamptz,
 check((status='open')=(closed_at is null))
);
create unique index submission_photo_reports_open on app.submission_photo_reports(photo_id,reporter_id) where status='open';
create index submission_photo_reports_photo on app.submission_photo_reports(photo_id);
create index submission_photo_reports_reporter on app.submission_photo_reports(reporter_id,created_at) where reporter_id is not null;

alter table app.submission_photos enable row level security;
alter table app.submission_photo_reports enable row level security;
revoke all on app.submission_photos,app.submission_photo_reports from public,anon,authenticated,service_role;
grant select,insert,update,delete on app.submission_photos,app.submission_photo_reports to fact_runtime;
create policy runtime_photos on app.submission_photos to fact_runtime using(true) with check(true);
create policy runtime_photo_reports on app.submission_photo_reports to fact_runtime using(true) with check(true);

grant create on schema private to fact_runtime;
set local role fact_runtime;

-- 3. Wer darf was sehen -------------------------------------------------------------
-- Die Geschichte, an der das Foto für das Konto aus dem Token gerade öffentlich steht.
create function private.photo_fact(p_submission uuid) returns bigint language sql stable security definer set search_path='' as $$
 select f.id from private.fact_revisions r join app.facts f on f.id=r.fact_id join app.cities c on c.id=f.city_id
 where r.submission_id=p_submission and f.status='published' and f.origin='community' and c.status='live' and not private.story_blocked(f.id) limit 1
$$;
-- Die Bibliothek des Speichers nennt den Weg der Anfrage. Erlaubt ist je nur einer:
-- Eine signierte Adresse gälte sonst weiter, nachdem das Foto gesperrt ist, und eine
-- signierte zum Hochladen länger als die Reservierung.
create function private.storage_way(p_way text) returns boolean language sql stable security invoker set search_path='' as $$
 select regexp_replace(coalesce(current_setting('storage.operation',true),''),'^storage\.','')=p_way
$$;
create function private.may_upload_photo(p_name text) returns boolean language sql stable security definer set search_path='' as $$
 select private.is_registered() and private.storage_way('object.upload') and exists(select 1 from app.submission_photos p
  where p.owner_id=private.request_actor() and p.id||'.jpg'=p_name and p.state='reserved' and p.expires_at>clock_timestamp())
$$;
create function private.may_read_photo(p_name text) returns boolean language sql stable security definer set search_path='' as $$
 select private.storage_way('object.get_authenticated') and exists(select 1 from app.submission_photos p
  where p.id=case when p_name ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\.jpg$' then left(p_name,36)::uuid end
   and p.state in ('uploaded','published','hidden')
   and (p.owner_id=private.request_actor()
    or (p.state='published' and private.photo_fact(p.submission_id) is not null)
    or (private.has_role(array['editor','admin']) and exists(select 1 from app.fact_submissions s where s.id=p.submission_id and s.state<>'draft'))))
$$;

-- 4. Für die App ----------------------------------------------------------------------
create function private.reserve_submission_photo(p_submission_id uuid,p_byte_size integer,p_sha256 text,p_rights_version text,p_operation uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); s app.fact_submissions; p app.submission_photos;
begin
 args:=jsonb_build_object('submission_id',p_submission_id,'byte_size',p_byte_size,'sha256',p_sha256,'rights_version',p_rights_version);
 cached:=private.command_begin(p_operation,'reserve_submission_photo',args); if cached is not null then return cached; end if;
 select * into s from app.fact_submissions where id=p_submission_id for update;
 if not found or s.author_id<>actor then raise exception using errcode='42501',message='submission not accessible'; end if;
 if s.state<>'draft' then raise exception using errcode='55000',message='submission is no longer a draft'; end if;
 if s.target_fact_id is not null then raise exception using errcode='22023',message='only new stories have a photo'; end if;
 if p_byte_size is null or p_byte_size not between 1 and 2097152 or coalesce(p_sha256,'') !~ '^[0-9a-f]{64}$' or coalesce(btrim(p_rights_version),'')='' or length(p_rights_version)>40 then
  raise exception using errcode='22023',message='photo up to 2 MB with checksum and rights version required'; end if;
 -- Reiht gleichzeitige Reservierungen eines Kontos, sonst zählten zwei dieselben neun.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('submission_photo:'||actor,0));
 if (select count(*) from app.submission_photos where owner_id=actor and created_at>clock_timestamp()-interval '24 hours')>=10 then
  raise exception using errcode='54000',message='photo limit reached: 10 per 24 hours'; end if;
 -- Das neue Foto ersetzt das alte. Dessen Datei geht beim nächsten Aufräumen.
 update app.submission_photos set state='removed',changed_at=clock_timestamp() where submission_id=s.id and state in ('reserved','uploaded','published','hidden');
 insert into app.submission_photos(submission_id,owner_id,upload_sha256,upload_bytes,rights_version) values(s.id,actor,p_sha256,p_byte_size,btrim(p_rights_version)) returning * into p;
 return private.command_finish(p_operation,'reserve_submission_photo',args,null,jsonb_build_object('media_id',p.id,'path',p.id||'.jpg','expires_at',p.expires_at));
end $$;

-- Womit die Edge Function die Prüfung beginnt, mit dem Token der Person. Kein Befehl mit
-- Quittung: Die Prüfung ändert nur reserved nach uploaded, und das geht nur einmal.
create function private.photo_to_check(p_media_id uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare p app.submission_photos;
begin
 select * into p from app.submission_photos where id=p_media_id and owner_id=private.request_actor() and private.is_registered();
 if not found then raise exception using errcode='42501',message='photo not accessible'; end if;
 if p.state<>'reserved' then return jsonb_build_object('state',p.state); end if;
 if p.expires_at<=clock_timestamp() then raise exception using errcode='40001',message='photo reservation expired'; end if;
 return jsonb_build_object('state',p.state,'path',p.id||'.jpg','byte_size',p.upload_bytes,'sha256',p.upload_sha256);
end $$;

create function private.get_my_submission_photos() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('media_id',p.id,'submission_id',p.submission_id,
   -- Freigegeben, aber die Geschichte noch nicht: Dafür gibt es einen eigenen Satz.
   'state',case when p.state='published' and f.id is null then 'approved' else p.state end,
   'reject_reason',case when p.state in ('rejected','removed') then p.reject_reason end,
   'reserved_until',case when p.state='reserved' then p.expires_at end,
   'replaced_by_editors',p.state='published' and private.fact_has_hero(f.id)) order by p.created_at desc)
  from (select distinct on (submission_id) * from app.submission_photos where owner_id=private.request_actor() order by submission_id,created_at desc) p
  left join lateral (select private.photo_fact(p.submission_id) as id) f on true
  -- Selbst entfernt oder verfallen ist für die Person dasselbe wie nie gewählt.
  where (p.state<>'removed' or p.reject_reason is not null) and (p.state<>'reserved' or p.expires_at>now())),'[]'::jsonb);
end $$;
create function private.fact_has_hero(p_fact_id bigint) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from app.fact_media fm join app.media_assets m on m.id=fm.media_id where fm.fact_id=p_fact_id and fm.role='hero' and m.state='ready')
$$;

create function private.remove_submission_photo(p_media_id uuid,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; p app.submission_photos;
begin
 args:=jsonb_build_object('media_id',p_media_id);
 cached:=private.command_begin(p_operation,'remove_submission_photo',args); if cached is not null then return cached; end if;
 select * into p from app.submission_photos where id=p_media_id and owner_id=private.request_actor() for update;
 if not found then raise exception using errcode='42501',message='photo not accessible'; end if;
 update app.submission_photos set state='removed',changed_at=clock_timestamp() where id=p.id and state<>'removed';
 update app.submission_photo_reports set status='closed',closed_at=clock_timestamp() where photo_id=p.id and status='open';
 return private.command_finish(p_operation,'remove_submission_photo',args,null,jsonb_build_object('media_id',p.id,'state','removed'));
end $$;

-- Eine überarbeitete Geschichte hat eine neue Nummer. Ohne das hinge das Foto an der alten.
create function private.carry_submission_photo(p_from uuid,p_to uuid,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); v_to app.fact_submissions; v_id uuid;
begin
 args:=jsonb_build_object('from',p_from,'to',p_to);
 cached:=private.command_begin(p_operation,'carry_submission_photo',args); if cached is not null then return cached; end if;
 -- Reihenfolge wie in require_single_revision: erst die neue Fassung, dann die alte.
 select * into v_to from app.fact_submissions where id=p_to and author_id=actor for update;
 if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
 perform 1 from app.fact_submissions where id=p_from and author_id=actor for update;
 if not found then raise exception using errcode='42501',message='submission not accessible'; end if;
 if v_to.draft_payload->>'revises_submission_id' is distinct from p_from::text then raise exception using errcode='22023',message='a revision of the same story required'; end if;
 if v_to.state<>'draft' or exists(select 1 from app.submission_photos where submission_id=p_to and state in ('reserved','uploaded','published','hidden')) then
  raise exception using errcode='55000',message='a draft without a photo required'; end if;
 update app.submission_photos set submission_id=p_to,changed_at=clock_timestamp() where submission_id=p_from and state in ('uploaded','published') returning id into v_id;
 if not found then raise exception using errcode='55000',message='no photo to carry'; end if;
 return private.command_finish(p_operation,'carry_submission_photo',args,null,jsonb_build_object('media_id',v_id,'submission_id',p_to));
end $$;

-- Das Foto zu einer Geschichte, null ohne. Ein Titelbild der Redaktion geht vor.
create function private.get_story_photo(p_fact_id bigint) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('media_id',p.id,'path','story-photos/'||p.id||'.jpg','width',p.width,'height',p.height,'alt_texts',p.alt_texts,'author_name',private.story_author_name(p_fact_id))
 from private.fact_revisions r join app.submission_photos p on p.submission_id=r.submission_id and p.state='published'
 where r.fact_id=p_fact_id and private.photo_fact(p.submission_id)=p_fact_id and not private.fact_has_hero(p_fact_id) limit 1
$$;

create function private.report_submission_photo(p_media_id uuid,p_reason text,p_details text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); p app.submission_photos; r app.submission_photo_reports;
 v_details text:=nullif(btrim(p_details),''); v_urgent boolean:=p_reason in ('depicts_me','my_photo'); v_duplicate boolean:=false;
begin
 args:=jsonb_build_object('media_id',p_media_id,'reason',p_reason,'details',p_details);
 cached:=private.command_begin(p_operation,'report_submission_photo',args); if cached is not null then return cached; end if;
 if v_urgent is null or not (v_urgent or private.report_reason_valid(p_reason)) then raise exception using errcode='22023',message='report reason not in list'; end if;
 if length(v_details)>500 then raise exception using errcode='22023',message='report details at most 500 characters'; end if;
 select * into p from app.submission_photos where id=p_media_id for update;
 if not found or p.state<>'published' or private.photo_fact(p.submission_id) is null then raise exception using errcode='22023',message='published photo required'; end if;
 if p.owner_id=actor then raise exception using errcode='22023',message='own photo cannot be reported'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('submission_photo:'||actor,0));
 select * into r from app.submission_photo_reports where photo_id=p.id and reporter_id=actor and status='open';
 v_duplicate:=found;
 if not found then
  -- Eine Grenze für alles, was gemeldet wird (P84).
  if (select count(*) from app.submission_photo_reports where reporter_id=actor and created_at>clock_timestamp()-interval '24 hours')
    +(select count(*) from app.content_reports where reporter_id=actor and created_at>clock_timestamp()-interval '24 hours')>=10 then
   raise exception using errcode='54000',message='report limit reached: 10 per 24 hours'; end if;
  insert into app.submission_photo_reports(photo_id,reporter_id,reason,details) values(p.id,actor,p_reason,v_details) returning * into r;
 elsif v_urgent and r.reason not in ('depicts_me','my_photo') then
  -- Der schwerere Grund ersetzt den leichteren, sonst ginge er als Wiederholung unter.
  update app.submission_photo_reports set reason=p_reason,details=coalesce(v_details,details) where id=r.id;
 end if;
 -- Nach einer Wiederherstellung entscheidet die Redaktion, nicht die nächste Meldung.
 v_urgent:=v_urgent and p.restored_at is null;
 if v_urgent then update app.submission_photos set state='hidden',changed_at=clock_timestamp() where id=p.id; end if;
 return private.command_finish(p_operation,'report_submission_photo',args,null,jsonb_build_object('report_id',r.id,'duplicate',v_duplicate,'hidden',v_urgent));
end $$;

-- 5. Für die Redaktion ----------------------------------------------------------------------
-- Was auf eine Entscheidung wartet: neue Fotos eingereichter Geschichten, ausgeblendete und
-- gemeldete, das Dringende zuerst.
create function private.list_submission_photos(p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 if p_limit is null or p_limit not between 1 and 200 then raise exception using errcode='22023',message='limit 1-200 required'; end if;
 return coalesce((select jsonb_agg(to_jsonb(q)-'rank' order by q.rank,q.changed_at) from (
  select p.id as media_id,p.submission_id,s.state as submission_state,p.state,'story-photos/'||p.id||'.jpg' as path,p.width,p.height,p.alt_texts,p.restored_at,p.changed_at,
   coalesce(r.reports,'[]'::jsonb) as reports,case p.state when 'hidden' then 0 when 'published' then 1 else 2 end as rank
  from app.submission_photos p join app.fact_submissions s on s.id=p.submission_id
  left join lateral (select jsonb_agg(jsonb_build_object('reason',x.reason,'details',x.details,'created_at',x.created_at) order by x.created_at) as reports
   from app.submission_photo_reports x where x.photo_id=p.id and x.status='open') r on true
  where (p.state='uploaded' and s.state in ('submitted','approved')) or p.state='hidden' or (p.state='published' and r.reports is not null)
  order by rank,p.changed_at limit p_limit) q),'[]'::jsonb);
end $$;

-- approve und reject nur für ein geprüftes, noch nicht entschiedenes Foto. restore stellt ein
-- ausgeblendetes wieder her oder erledigt die Meldungen zu einem sichtbaren. remove ist endgültig.
create function private.review_submission_photo(p_media_id uuid,p_decision text,p_reason text,p_texts jsonb,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; p app.submission_photos; s app.fact_submissions; v_state text; v_texts jsonb; v_open boolean;
begin
 if not private.has_role(array['editor','admin']) then raise exception using errcode='42501',message='editor role required'; end if;
 args:=jsonb_build_object('media_id',p_media_id,'decision',p_decision,'reason',p_reason,'texts',p_texts);
 cached:=private.command_begin(p_operation,'review_submission_photo',args); if cached is not null then return cached; end if;
 v_state:=case p_decision when 'approve' then 'published' when 'restore' then 'published' when 'reject' then 'rejected' when 'remove' then 'removed' end;
 if v_state is null then raise exception using errcode='22023',message='decision must be approve, reject, restore or remove'; end if;
 if (p_decision in ('reject','remove') and (p_reason is null or p_reason not in ('person','plate','wrong_place','not_own','blurry','unsuitable'))) or (p_decision not in ('reject','remove') and p_reason is not null) then
  raise exception using errcode='22023',message='photo reason not in list'; end if;
 select * into p from app.submission_photos where id=p_media_id for update;
 if not found then raise exception using errcode='22023',message='photo required'; end if;
 select * into s from app.fact_submissions where id=p.submission_id;
 v_open:=exists(select 1 from app.submission_photo_reports where photo_id=p.id and status='open');
 if s.state is null or s.state='draft' or not (case p_decision when 'restore' then p.state='hidden' or (p.state='published' and v_open)
   when 'remove' then p.state in ('published','hidden') else p.state='uploaded' end) then
  raise exception using errcode='40001',message='photo state conflict',detail=p.state; end if;
 if p_decision='approve' then
  if jsonb_typeof(p_texts) is distinct from 'array' or octet_length(p_texts::text)>16384 then raise exception using errcode='22023',message='alt text required in every app language'; end if;
  select jsonb_object_agg(t->>'language_code',btrim(t->>'alt_text')) into v_texts from jsonb_array_elements(p_texts) t
   where t->>'language_code'=any(private.app_languages()) and btrim(coalesce(t->>'alt_text',''))<>'';
  if (select count(*) from jsonb_object_keys(coalesce(v_texts,'{}'::jsonb)))<>cardinality(private.app_languages()) then
   raise exception using errcode='22023',message='alt text required in every app language'; end if;
 end if;
 update app.submission_photos set state=v_state,reject_reason=p_reason,alt_texts=coalesce(v_texts,alt_texts),reviewed_by=private.request_actor(),changed_at=clock_timestamp(),
  restored_at=case when p_decision='restore' then clock_timestamp() else restored_at end where id=p.id;
 update app.submission_photo_reports set status='closed',closed_at=clock_timestamp() where photo_id=p.id and status='open';
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),p_decision,'submission_photo',p.id::text,p_reason,p_operation,jsonb_build_object('from',p.state,'to',v_state,'submission_id',p.submission_id));
 return private.command_finish(p_operation,'review_submission_photo',args,null,jsonb_build_object('media_id',p.id,'state',v_state));
end $$;

-- 6. Für den Server ---------------------------------------------------------------------------
-- Hält fest, was die Edge Function gemessen hat. Zweimal rufen schadet nicht.
create function private.finish_photo_check(p_media_id uuid,p_measured jsonb) returns text language plpgsql security definer set search_path='' as $$
declare p app.submission_photos;
begin
 select * into p from app.submission_photos where id=p_media_id for update;
 if not found then raise exception using errcode='22023',message='photo required'; end if;
 if p.state<>'reserved' then return p.state; end if;
 -- Ohne diese Grenze könnte das Aufräumen die Datei löschen, während sie hier fertig wird.
 if p.expires_at<=clock_timestamp() then raise exception using errcode='40001',message='photo reservation expired'; end if;
 if private.photo_file_size(p.id||'.jpg') is distinct from (p_measured->>'byte_size')::bigint then raise exception using errcode='22023',message='checked file required'; end if;
 update app.submission_photos set state='uploaded',width=(p_measured->>'width')::integer,height=(p_measured->>'height')::integer,
  byte_size=(p_measured->>'byte_size')::integer,content_sha256=p_measured->>'sha256',changed_at=clock_timestamp() where id=p.id;
 return 'uploaded';
exception when check_violation then raise exception using errcode='22023',message='invalid photo measurement';
end $$;

-- Setzt um, was fällig ist, und nennt die Dateien, die danach niemand mehr braucht:
--   verfallene Reservierung, Geschichte zurückgezogen, 30 Tage nach einer Ablehnung (des
--   Fotos oder der Geschichte), 30 Tage an einer nie eingereichten Geschichte, entfernt.
-- Löschen kann nur die Storage-API. Scheitert sie, nennt der nächste Aufruf sie wieder.
create function private.due_photo_files() returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 update app.submission_photos p set state='removed',changed_at=clock_timestamp() from app.fact_submissions s
 where s.id=p.submission_id and p.state in ('reserved','uploaded','published','hidden') and (
  (p.state='reserved' and p.expires_at<clock_timestamp()-interval '1 hour') or s.state='withdrawn'
  or (p.state<>'reserved' and s.state in ('draft','rejected') and greatest(p.changed_at,s.updated_at)<clock_timestamp()-interval '30 days'));
 select jsonb_build_object(
  'submission-photos',coalesce((select jsonb_agg(f.name) from (select name from private.photo_files('submission-photos') name
   where not exists(select 1 from app.submission_photos p where p.id||'.jpg'=name and p.state='reserved') limit 500) f),'[]'::jsonb),
  'story-photos',coalesce((select jsonb_agg(f.name) from (select name from private.photo_files('story-photos') name
   where not exists(select 1 from app.submission_photos p where p.id||'.jpg'=name and (p.state in ('reserved','uploaded','published','hidden')
    or (p.state='rejected' and p.changed_at>clock_timestamp()-interval '30 days'))) limit 500) f),'[]'::jsonb)) into result;
 -- Die Zeile geht erst nach der Datei, und nie, solange sie für die Tagesgrenze zählt.
 delete from app.submission_photos p where p.state='removed' and p.changed_at<clock_timestamp()-interval '30 days' and private.photo_file_size(p.id||'.jpg') is null;
 return result;
end $$;

-- Ein Schritt der Kontolöschung (P79), erase_closed_account ruft ihn über
-- erase_feature_data. Danach zeigt hier nichts mehr auf das Konto. Die Dateien hat die
-- Edge Function dann schon gelöscht, private.account_files nennt sie ihr. Bliebe doch
-- eine liegen, nimmt sie das nächste Aufräumen mit.
create function private.erase_photo_person(p_user uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 update app.submission_photos set state='removed',owner_id=null,submission_id=null,changed_at=clock_timestamp() where owner_id=p_user;
 update app.submission_photos set reviewed_by=null where reviewed_by=p_user;
 update app.submission_photo_reports set reporter_id=null where reporter_id=p_user;
end $$;

revoke all on function private.photo_fact(uuid),private.storage_way(text),private.may_upload_photo(text),private.may_read_photo(text),private.fact_has_hero(bigint),
 private.reserve_submission_photo(uuid,integer,text,text,uuid),private.photo_to_check(uuid),private.get_my_submission_photos(),private.remove_submission_photo(uuid,uuid),
 private.carry_submission_photo(uuid,uuid,uuid),private.get_story_photo(bigint),private.report_submission_photo(uuid,text,text,uuid),private.list_submission_photos(integer),
 private.review_submission_photo(uuid,text,text,jsonb,uuid),private.finish_photo_check(uuid,jsonb),private.due_photo_files(),private.erase_photo_person(uuid) from public,anon,authenticated,service_role;
grant execute on function private.may_read_photo(text),private.get_story_photo(bigint) to anon,authenticated;
grant execute on function private.may_upload_photo(text),private.reserve_submission_photo(uuid,integer,text,text,uuid),private.photo_to_check(uuid),private.get_my_submission_photos(),
 private.remove_submission_photo(uuid,uuid),private.carry_submission_photo(uuid,uuid,uuid),private.report_submission_photo(uuid,text,text,uuid),private.list_submission_photos(integer),
 private.review_submission_photo(uuid,text,text,jsonb,uuid) to authenticated;
grant execute on function private.finish_photo_check(uuid,jsonb),private.due_photo_files() to service_role;
-- erase_closed_account (P79) läuft als postgres. Ohne dieses Recht scheitert jede Kontolöschung (E-980).
grant execute on function private.erase_photo_person(uuid) to postgres;

set local role postgres;
revoke create on schema private from fact_runtime;

-- P79: „gelöscht“ heißt auch, dass die Fotos weg sind. Der Server legt sie in story-photos
-- ohne Eigentümer ab, deshalb nennt sie hier die Zeile dazu. Neu ist nur der zweite Teil.
create or replace function private.account_files(p_user uuid) returns jsonb language sql stable security invoker set search_path='' as $$
 select coalesce(jsonb_object_agg(bucket_id,names),'{}') from (select bucket_id,jsonb_agg(name order by name) as names from (
  select o.bucket_id,o.name from storage.objects o where o.owner_id=p_user::text or o.owner=p_user
   or (o.bucket_id='story-photos' and o.name in (select p.id||'.jpg' from app.submission_photos p where p.owner_id=p_user))
  order by o.bucket_id,o.name limit 1000) f group by bucket_id) b
$$;
grant usage on schema private to service_role;

-- 7. Regeln im Speicher ---------------------------------------------------------------------------
create policy fact_photo_upload on storage.objects for insert to authenticated with check(bucket_id='submission-photos' and private.may_upload_photo(name));
create policy fact_photo_read on storage.objects for select to anon,authenticated using(bucket_id='story-photos' and private.may_read_photo(name));

-- 8. Öffentliche Funktionen -----------------------------------------------------------------------
create function public.reserve_submission_photo(p_submission_id uuid,p_byte_size integer,p_sha256 text,p_rights_version text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.reserve_submission_photo(p_submission_id,p_byte_size,p_sha256,p_rights_version,p_operation) $$;
create function public.photo_to_check(p_media_id uuid) returns jsonb language sql stable security invoker set search_path='' as $$ select private.photo_to_check(p_media_id) $$;
create function public.get_my_submission_photos() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_submission_photos() $$;
create function public.remove_submission_photo(p_media_id uuid,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.remove_submission_photo(p_media_id,p_operation) $$;
create function public.carry_submission_photo(p_from uuid,p_to uuid,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.carry_submission_photo(p_from,p_to,p_operation) $$;
create function public.get_story_photo(p_fact_id bigint) returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_story_photo(p_fact_id) $$;
create function public.report_submission_photo(p_media_id uuid,p_reason text,p_details text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.report_submission_photo(p_media_id,p_reason,p_details,p_operation) $$;
create function public.list_submission_photos(p_limit integer default 50) returns jsonb language sql stable security invoker set search_path='' as $$ select private.list_submission_photos(p_limit) $$;
create function public.review_submission_photo(p_media_id uuid,p_decision text,p_reason text,p_texts jsonb,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.review_submission_photo(p_media_id,p_decision,p_reason,p_texts,p_operation) $$;
create function public.finish_photo_check(p_media_id uuid,p_measured jsonb) returns text language sql security invoker set search_path='' as $$ select private.finish_photo_check(p_media_id,p_measured) $$;
create function public.due_photo_files() returns jsonb language sql security invoker set search_path='' as $$ select private.due_photo_files() $$;

revoke all on function public.reserve_submission_photo(uuid,integer,text,text,uuid),public.photo_to_check(uuid),public.get_my_submission_photos(),public.remove_submission_photo(uuid,uuid),
 public.carry_submission_photo(uuid,uuid,uuid),public.get_story_photo(bigint),public.report_submission_photo(uuid,text,text,uuid),public.list_submission_photos(integer),
 public.review_submission_photo(uuid,text,text,jsonb,uuid),public.finish_photo_check(uuid,jsonb),public.due_photo_files() from public,anon,authenticated,service_role;
grant execute on function public.get_story_photo(bigint) to anon,authenticated;
grant execute on function public.reserve_submission_photo(uuid,integer,text,text,uuid),public.photo_to_check(uuid),public.get_my_submission_photos(),public.remove_submission_photo(uuid,uuid),
 public.carry_submission_photo(uuid,uuid,uuid),public.report_submission_photo(uuid,text,text,uuid),public.list_submission_photos(integer),
 public.review_submission_photo(uuid,text,text,jsonb,uuid) to authenticated;
grant execute on function public.finish_photo_check(uuid,jsonb),public.due_photo_files() to service_role;

comment on function public.reserve_submission_photo(uuid,integer,text,text,uuid) is 'P127: ein Platz für ein Foto an einer eigenen, noch nicht eingereichten Geschichte. JPEG, höchstens 2 MB, Prüfsumme der Datei, Fassung der bestätigten Rechteerklärung. data: media_id, path im Speicher submission-photos, expires_at. 42501 fremd, 55000 schon eingereicht, 54000 mehr als 10 in 24 Stunden. Danach hochladen und die Edge Function submission-photo rufen.';
comment on function public.get_story_photo(bigint) is 'P127: das Foto zu einer erschienenen Geschichte oder null: media_id, path, width, height, alt_texts je Sprache, author_name nur mit Zustimmung. Die Datei liegt hinter /storage/v1/object/authenticated/<path> und braucht apikey und, mit Konto, das Token.';
comment on function public.report_submission_photo(uuid,text,text,uuid) is 'P127: meldet ein sichtbares Foto. Gründe wie report_content, dazu depicts_me und my_photo: Diese blenden es sofort aus, nach einer Wiederherstellung nicht noch einmal. data: report_id, duplicate, hidden.';
comment on function public.review_submission_photo(uuid,text,text,jsonb,uuid) is 'P127, Redaktion: approve mit Alternativtexten in allen App-Sprachen, reject und remove mit einem Grund aus person, plate, wrong_place, not_own, blurry, unsuitable, restore ohne. 40001, wenn schon entschieden ist.';
commit;
