begin;
-- 029 (P84): Melden, Blockieren und ein Filter für Benutzernamen. Beide Stores
-- verlangen das für nutzererstellte Inhalte (Google UGC, Apple 1.2). Vertrag
-- und Begründung: docs/rebuild/p84-melden-blockieren.md, Freigabe als D35.
--
-- 1. app.content_reports: eine Meldung zu einer Geschichte (Fakt) oder einer
--    Spielerin (Konto hinter der öffentlichen Kennung). Grund aus fester
--    Liste, Begründung höchstens 500 Zeichen. Je Konto und Ziel höchstens
--    eine offene Meldung; wer nachlegt, landet auf der offenen. Höchstens zehn
--    neue Meldungen je Konto in 24 Stunden (54000).
-- 2. app.user_blocks: zwei getrennte Arten. 'player' blendet Rangliste und
--    Spielerkarte aus, 'stories' die Geschichten der Verfasserin. Getrennt,
--    weil eine Geschichte ohne Benutzernamen erscheint (Nutzungsbedingungen
--    8.4): blendete ein Block beides aus, verriete der Vergleich vorher und
--    nachher, wer sie geschrieben hat. Die Plätze der Rangliste bleiben die
--    echten, es fehlt nur die Zeile.
-- 3. Moderation: list_open_reports und resolve_report für moderator und
--    admin, mit Protokollzeile. Wer gemeldet hat, erfährt die Moderation
--    nicht über die Liste.
-- 4. private.username_blocked_terms: verbotene Namensteile, geprüft im
--    Trigger, über den jeder Name gesetzt wird (set_username und das direkte
--    Schreiben der App), und in check_username. Fehler 23514.
-- 5. Nur Konten: ein Gast ohne Konto hat kein Profil und meldet nicht
--    (42501). Keine Tabelle ist für anon oder authenticated lesbar; alles
--    läuft über Funktionen, die als fact_runtime laufen.
-- 6. Konto löschen (P79): jeder Verweis auf ein Profil bleibt on delete
--    restrict wie überall (J67, 60_konto_loeschen). Der künftige Löschweg muss
--    Blocks in beide Richtungen und Meldungen des Kontos selbst entfernen. Am
--    Fakt hängen beide mit on delete cascade, damit das Entfernen der
--    Teststadt nicht an einer Meldung scheitert; sonst wird kein Fakt gelöscht.

create table app.content_reports (
 id uuid primary key default gen_random_uuid(),
 reporter_id uuid not null references app.profiles on delete restrict,
 target_type text not null check(target_type in ('fact','player')),
 fact_id bigint references app.facts on delete cascade,
 player_id uuid references app.profiles on delete restrict,
 reason text not null check(reason in ('offensive','sexual','violence','spam','personal_data','impersonation','other')),
 details text check(details is null or (btrim(details)<>'' and length(details)<=500)),
 status text not null default 'open' check(status in ('open','resolved','dismissed')),
 created_at timestamptz not null default clock_timestamp(),
 resolved_at timestamptz, resolved_by uuid references app.profiles on delete restrict,
 resolution_note text check(resolution_note is null or (btrim(resolution_note)<>'' and length(resolution_note)<=4000)),
 check((target_type='fact' and fact_id is not null and player_id is null) or (target_type='player' and player_id is not null and fact_id is null)),
 check(player_id is distinct from reporter_id),
 check((status='open' and resolved_at is null and resolved_by is null and resolution_note is null) or (status<>'open' and resolved_at is not null and resolution_note is not null))
);
create unique index content_reports_open_fact on app.content_reports(reporter_id,fact_id) where status='open' and fact_id is not null;
create unique index content_reports_open_player on app.content_reports(reporter_id,player_id) where status='open' and player_id is not null;
create index content_reports_queue on app.content_reports(created_at) where status='open';
create index content_reports_reporter on app.content_reports(reporter_id,created_at);
create index content_reports_fact on app.content_reports(fact_id) where fact_id is not null;
create index content_reports_player on app.content_reports(player_id) where player_id is not null;
create index content_reports_resolver on app.content_reports(resolved_by) where resolved_by is not null;

create table app.user_blocks (
 id uuid primary key default gen_random_uuid(),
 blocker_id uuid not null references app.profiles on delete restrict,
 blocked_id uuid not null references app.profiles on delete restrict,
 scope text not null check(scope in ('player','stories')),
 via_fact_id bigint references app.facts on delete cascade,
 created_at timestamptz not null default clock_timestamp(),
 unique(blocker_id,blocked_id,scope),
 check(blocker_id<>blocked_id),
 check((scope='player' and via_fact_id is null) or (scope='stories' and via_fact_id is not null))
);
create index user_blocks_blocked on app.user_blocks(blocked_id);
create index user_blocks_fact on app.user_blocks(via_fact_id) where via_fact_id is not null;

-- Ein Eintrag ist ein Namensteil aus Kleinbuchstaben und Ziffern. whole_word:
-- nur als eigener Teil des Namens (zwischen Unterstrichen, Ziffern
-- weggelassen), sonst überall im Namen. Die Liste ist vorläufig (P84) und
-- wächst über eine Migration oder durch Dairen direkt in der Tabelle.
create table private.username_blocked_terms (
 term text primary key check(term ~ '^[a-z0-9]{3,24}$'),
 whole_word boolean not null default false,
 added_at timestamptz not null default now()
);
insert into private.username_blocked_terms(term,whole_word) values
 -- Extremismus
 ('hitler',false),('nazi',false),('siegheil',false),('heilhitler',false),('1488',false),('kkk',false),('untermensch',false),
 -- Herabsetzung
 ('nigger',false),('nigga',false),('neger',false),('kanake',false),('kanacke',false),('schwuchtel',false),('faggot',false),
 ('tranny',false),('retard',false),('spast',false),('zigeuner',false),('missgeburt',false),
 -- Sexuelles und Beleidigung
 ('fuck',false),('fick',false),('porn',false),('hure',false),('nutte',false),('wichser',false),('wixxer',false),('fotze',false),
 ('schlampe',false),('bitch',false),('pussy',false),('penis',false),('dildo',false),('blowjob',false),('cumshot',false),
 ('hentai',false),('arschloch',false),('asshole',false),('vergewaltig',false),
 ('rape',true),('cunt',true),('sex',true),('anal',true),('cock',true),('dick',true),('tits',true),
 -- Anschein, zum Team zu gehören
 ('factteam',false),('teamfact',false),('factguide',false),('factadmin',false),('factsupport',false),('factofficial',false),
 ('factstaff',false),('moderator',false),
 ('admin',true),('administrator',true),('support',true),('official',true),('offiziell',true),('staff',true),
 -- Werbung und Adressen
 ('http',false),('www',true);

alter table app.content_reports enable row level security;
alter table app.user_blocks enable row level security;
alter table private.username_blocked_terms enable row level security;
revoke all on app.content_reports,app.user_blocks,private.username_blocked_terms from public,anon,authenticated,service_role;
grant select,insert,update on app.content_reports to fact_runtime;
grant select,insert,delete on app.user_blocks to fact_runtime;
grant select on private.username_blocked_terms to fact_runtime;
create policy runtime_reports on app.content_reports to fact_runtime using(true) with check(true);
create policy runtime_blocks on app.user_blocks to fact_runtime using(true) with check(true);
create policy runtime_blocked_terms on private.username_blocked_terms for select to fact_runtime using(true);

-- Bausteine --------------------------------------------------------------------

-- Hat das Konto aus dem Token p_user in dieser Art blockiert? Ohne Anmeldung nie.
create function private.actor_blocks(p_user uuid,p_scope text) returns boolean language sql stable security definer set search_path='' as $$
 select p_user is not null and exists(select 1 from app.user_blocks b
  where b.blocker_id=private.request_actor() and b.blocked_id=p_user and b.scope=p_scope)
$$;
-- Ist die Geschichte p_fact für das Konto aus dem Token ausgeblendet? Liest
-- author_id, das anon und authenticated nicht lesen dürfen.
create function private.story_blocked(p_fact bigint) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from app.facts f join app.user_blocks b on b.blocked_id=f.author_id
  where f.id=p_fact and f.origin='community' and b.blocker_id=private.request_actor() and b.scope='stories')
$$;
-- Darf p_username vergeben werden? Kleingeschrieben, ohne Unterstriche und mit
-- Ziffern als Buchstaben gelesen (0 o, 1 i, 3 e, 4 a, 5 s, 7 t, 8 b).
create function private.username_allowed(p_username text) returns boolean language sql stable security definer set search_path='' as $$
 with n as (select replace(lower(coalesce(p_username,'')),'_','') as raw),
 m as (select raw,translate(raw,'0134578','oieastb') as leet from n),
 parts as (
  select regexp_replace(part,'[0-9]','','g') as word from regexp_split_to_table(lower(coalesce(p_username,'')),'_') part
  union select translate(part,'0134578','oieastb') from regexp_split_to_table(lower(coalesce(p_username,'')),'_') part
  union select raw from m union select leet from m)
 select not exists(select 1 from private.username_blocked_terms t,m
   where not t.whole_word and (position(t.term in m.raw)>0 or position(t.term in m.leet)>0))
  and not exists(select 1 from private.username_blocked_terms t join parts p on p.word=t.term where t.whole_word)
$$;
-- Der Grund ist einer der Liste.
create function private.report_reason_valid(p_reason text) returns boolean language sql immutable set search_path='' as $$
 select p_reason is not null and p_reason in ('offensive','sexual','violence','spam','personal_data','impersonation','other')
$$;

-- Melden -----------------------------------------------------------------------

create function private.report_content(p_target_type text,p_target_id text,p_reason text,p_details text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); v_fact bigint; v_player uuid; v_details text:=nullif(btrim(p_details),'');
 v_id uuid; v_duplicate boolean:=false;
begin
 args:=jsonb_build_object('target_type',p_target_type,'target_id',p_target_id,'reason',p_reason,'details',p_details);
 cached:=private.command_begin(p_operation,'report_content',args); if cached is not null then return cached; end if;
 if not private.report_reason_valid(p_reason) then raise exception using errcode='22023',message='report reason not in list'; end if;
 if v_details is not null and length(v_details)>500 then raise exception using errcode='22023',message='report details at most 500 characters'; end if;
 if p_target_type='fact' then
  if p_target_id is null or p_target_id !~ '^[0-9]{1,18}$' then raise exception using errcode='22023',message='fact id required'; end if;
  select f.id into v_fact from app.facts f where f.id=p_target_id::bigint and f.status='published';
  if v_fact is null then raise exception using errcode='22023',message='published fact required'; end if;
  select r.id into v_id from app.content_reports r where r.reporter_id=actor and r.fact_id=v_fact and r.status='open';
 elsif p_target_type='player' then
  if p_target_id is null or p_target_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception using errcode='22023',message='player handle required'; end if;
  select p.id into v_player from app.profiles p where p.public_handle=p_target_id::uuid and p.username is not null;
  if v_player is null then raise exception using errcode='22023',message='player with username required'; end if;
  if v_player=actor then raise exception using errcode='22023',message='own account cannot be reported'; end if;
  select r.id into v_id from app.content_reports r where r.reporter_id=actor and r.player_id=v_player and r.status='open';
 else
  raise exception using errcode='22023',message='target type fact or player required';
 end if;
 if v_id is not null then
  v_duplicate:=true;
 else
  if (select count(*) from app.content_reports r where r.reporter_id=actor and r.created_at>clock_timestamp()-interval '24 hours')>=10 then
   raise exception using errcode='54000',message='report limit reached: 10 per 24 hours';
  end if;
  insert into app.content_reports(reporter_id,target_type,fact_id,player_id,reason,details)
  values(actor,p_target_type,v_fact,v_player,p_reason,v_details) returning id into v_id;
 end if;
 return private.command_finish(p_operation,'report_content',args,1,jsonb_build_object('report_id',v_id,'status','open','duplicate',v_duplicate));
end $$;
create function public.report_content(p_target_type text,p_target_id text,p_reason text,p_details text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.report_content(p_target_type,p_target_id,p_reason,p_details,p_operation) $$;
comment on function public.report_content(text,text,text,text,uuid) is 'P84: meldet eine veröffentlichte Geschichte (target_type fact, target_id die Fakt-ID) oder eine Spielerin (player, die öffentliche Kennung). Grund aus offensive, sexual, violence, spam, personal_data, impersonation, other; Begründung höchstens 500 Zeichen. Nur mit Konto. Je Konto und Ziel eine offene Meldung (duplicate true), höchstens 10 neue in 24 Stunden (54000). data: report_id, status, duplicate.';

-- Blockieren -------------------------------------------------------------------

create function private.block_user(p_target_type text,p_target_id text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; actor uuid:=private.request_actor(); v_blocked uuid; v_scope text; v_fact bigint; b app.user_blocks;
begin
 args:=jsonb_build_object('target_type',p_target_type,'target_id',p_target_id);
 cached:=private.command_begin(p_operation,'block_user',args); if cached is not null then return cached; end if;
 if p_target_type='player' then
  if p_target_id is null or p_target_id !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then raise exception using errcode='22023',message='player handle required'; end if;
  select p.id into v_blocked from app.profiles p where p.public_handle=p_target_id::uuid and p.username is not null;
  v_scope:='player';
 elsif p_target_type='fact' then
  if p_target_id is null or p_target_id !~ '^[0-9]{1,18}$' then raise exception using errcode='22023',message='fact id required'; end if;
  select f.id,f.author_id into v_fact,v_blocked from app.facts f where f.id=p_target_id::bigint and f.status='published' and f.origin='community';
  v_scope:='stories';
 else
  raise exception using errcode='22023',message='target type fact or player required';
 end if;
 if v_blocked is null then raise exception using errcode='22023',message='nobody to block behind this target'; end if;
 if v_blocked=actor then raise exception using errcode='22023',message='own account cannot be blocked'; end if;
 select * into b from app.user_blocks where blocker_id=actor and blocked_id=v_blocked and scope=v_scope;
 if not found then
  if (select count(*) from app.user_blocks where blocker_id=actor)>=500 then raise exception using errcode='54000',message='block limit reached: 500'; end if;
  insert into app.user_blocks(blocker_id,blocked_id,scope,via_fact_id) values(actor,v_blocked,v_scope,v_fact)
  on conflict (blocker_id,blocked_id,scope) do nothing returning * into b;
  if b.id is null then select * into b from app.user_blocks where blocker_id=actor and blocked_id=v_blocked and scope=v_scope; end if;
 end if;
 return private.command_finish(p_operation,'block_user',args,1,jsonb_build_object('block_id',b.id,'scope',b.scope));
end $$;
create function public.block_user(p_target_type text,p_target_id text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.block_user(p_target_type,p_target_id,p_operation) $$;
comment on function public.block_user(text,text,uuid) is 'P84: blockiert eine Spielerin (target_type player, öffentliche Kennung; blendet Rangliste und Spielerkarte aus) oder die Verfasserin einer veröffentlichten Geschichte (fact, Fakt-ID; blendet ihre Geschichten in public.facts aus). Beides getrennt, kein Block verrät den Namen hinter einer Geschichte. Nur mit Konto, höchstens 500 Blocks. data: block_id, scope (player oder stories).';

create function private.unblock_user(p_block_id uuid,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; n integer;
begin
 args:=jsonb_build_object('block_id',p_block_id);
 cached:=private.command_begin(p_operation,'unblock_user',args); if cached is not null then return cached; end if;
 if p_block_id is null then raise exception using errcode='22023',message='block id required'; end if;
 delete from app.user_blocks where id=p_block_id and blocker_id=private.request_actor();
 get diagnostics n=row_count;
 return private.command_finish(p_operation,'unblock_user',args,1,jsonb_build_object('block_id',p_block_id,'removed',n>0));
end $$;
create function public.unblock_user(p_block_id uuid,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.unblock_user(p_block_id,p_operation) $$;
comment on function public.unblock_user(uuid,uuid) is 'P84: hebt einen eigenen Block auf. Ein fremder oder unbekannter Block ändert nichts (removed false). data: block_id, removed.';

create function private.get_my_blocks() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('block_id',b.id,'scope',b.scope,'created_at',b.created_at,
   'username',case when b.scope='player' then p.username end,
   'fact_id',b.via_fact_id,
   'fact_titles',case when b.scope='stories' then (select jsonb_object_agg(t.language_code,t.title) from app.fact_texts t
     where t.fact_id=b.via_fact_id and t.translation_status='approved' and t.title is not null) end)
  order by b.created_at desc,b.id)
  from app.user_blocks b join app.profiles p on p.id=b.blocked_id where b.blocker_id=private.request_actor()),'[]'::jsonb);
end $$;
create function public.get_my_blocks() returns jsonb language sql stable security invoker set search_path='' as $$ select private.get_my_blocks() $$;
comment on function public.get_my_blocks() is 'P84: die eigenen Blocks, neueste zuerst. Je Eintrag block_id, scope, created_at; bei player der username, bei stories fact_id und die Titel der Geschichte je Sprache, nie ein Name. Nur mit Konto.';

-- Moderation -------------------------------------------------------------------

create function private.list_open_reports(p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 if p_limit is null or p_limit not between 1 and 200 then raise exception using errcode='22023',message='limit 1..200 required'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object('report_id',r.id,'target_type',r.target_type,'reason',r.reason,'details',r.details,
   'created_at',r.created_at,'fact_id',r.fact_id,
   'fact_title',(select t.title from app.fact_texts t where t.fact_id=r.fact_id and t.language_code='de'),
   'fact_origin',(select f.origin from app.facts f where f.id=r.fact_id),
   'player_handle',p.public_handle,'player_username',p.username,
   'open_on_target',(select count(*) from app.content_reports o where o.status='open'
     and o.target_type=r.target_type and o.fact_id is not distinct from r.fact_id and o.player_id is not distinct from r.player_id))
  order by r.created_at,r.id)
  from (select * from app.content_reports where status='open' order by created_at,id limit p_limit) r
  left join app.profiles p on p.id=r.player_id),'[]'::jsonb);
end $$;
create function public.list_open_reports(p_limit integer) returns jsonb language sql stable security invoker set search_path='' as $$ select private.list_open_reports(p_limit) $$;
comment on function public.list_open_reports(integer) is 'P84, Moderation: die ältesten offenen Meldungen, höchstens p_limit (1 bis 200). Verlangt moderator oder admin. Ohne die Kennung der meldenden Person.';

create function private.resolve_report(p_report_id uuid,p_status text,p_note text,p_operation uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare args jsonb; cached jsonb; r app.content_reports;
begin
 if not private.has_role(array['moderator','admin']) then raise exception using errcode='42501',message='moderator role required'; end if;
 args:=jsonb_build_object('report_id',p_report_id,'status',p_status,'note',p_note);
 cached:=private.command_begin(p_operation,'resolve_report',args); if cached is not null then return cached; end if;
 if p_status is null or p_status not in ('resolved','dismissed') then raise exception using errcode='22023',message='status resolved or dismissed required'; end if;
 if p_note is null or btrim(p_note)='' or length(p_note)>4000 then raise exception using errcode='22023',message='resolution note required'; end if;
 select * into r from app.content_reports where id=p_report_id for update;
 if not found or r.status<>'open' then raise exception using errcode='40001',message='report not open'; end if;
 update app.content_reports set status=p_status,resolved_at=clock_timestamp(),resolved_by=private.request_actor(),resolution_note=btrim(p_note)
 where id=p_report_id returning * into r;
 insert into private.audit_log(actor_id,action,entity_type,entity_id,reason,operation_id,changes)
 values(private.request_actor(),case when p_status='resolved' then 'resolve_report' else 'dismiss_report' end,'content_report',p_report_id::text,
  btrim(p_note),p_operation,jsonb_build_object('status',r.status,'target_type',r.target_type,'fact_id',r.fact_id,'player_id',r.player_id));
 return private.command_finish(p_operation,'resolve_report',args,1,jsonb_build_object('report_id',r.id,'status',r.status));
end $$;
create function public.resolve_report(p_report_id uuid,p_status text,p_note text,p_operation uuid) returns jsonb language sql security invoker set search_path='' as $$ select private.resolve_report(p_report_id,p_status,p_note,p_operation) $$;
comment on function public.resolve_report(uuid,text,text,uuid) is 'P84, Moderation: schließt eine offene Meldung als resolved oder dismissed, mit Notiz (1 bis 4000 Zeichen) und Protokollzeile. Was mit dem Inhalt geschieht (archive_fact, Sperre), ist ein eigener Schritt. data: report_id, status.';

-- Rechte und Besitzer ----------------------------------------------------------
revoke execute on function private.actor_blocks(uuid,text),private.story_blocked(bigint),private.username_allowed(text),private.report_reason_valid(text),
 private.report_content(text,text,text,text,uuid),public.report_content(text,text,text,text,uuid),
 private.block_user(text,text,uuid),public.block_user(text,text,uuid),private.unblock_user(uuid,uuid),public.unblock_user(uuid,uuid),
 private.get_my_blocks(),public.get_my_blocks(),private.list_open_reports(integer),public.list_open_reports(integer),
 private.resolve_report(uuid,text,text,uuid),public.resolve_report(uuid,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function private.report_content(text,text,text,text,uuid),public.report_content(text,text,text,text,uuid),
 private.block_user(text,text,uuid),public.block_user(text,text,uuid),private.unblock_user(uuid,uuid),public.unblock_user(uuid,uuid),
 private.get_my_blocks(),public.get_my_blocks(),private.list_open_reports(integer),public.list_open_reports(integer),
 private.resolve_report(uuid,text,text,uuid),public.resolve_report(uuid,text,text,uuid) to authenticated;
-- public.facts läuft mit den Rechten des Lesers und fragt story_blocked; die
-- Rangliste läuft als fact_public_reader und fragt actor_blocks.
grant execute on function private.story_blocked(bigint) to anon,authenticated;
grant execute on function private.actor_blocks(uuid,text) to fact_public_reader;
grant create on schema private to fact_runtime;
alter function private.actor_blocks(uuid,text) owner to fact_runtime;
alter function private.story_blocked(bigint) owner to fact_runtime;
alter function private.username_allowed(text) owner to fact_runtime;
alter function private.report_reason_valid(text) owner to fact_runtime;
alter function private.report_content(text,text,text,text,uuid) owner to fact_runtime;
alter function private.block_user(text,text,uuid) owner to fact_runtime;
alter function private.unblock_user(uuid,uuid) owner to fact_runtime;
alter function private.get_my_blocks() owner to fact_runtime;
alter function private.list_open_reports(integer) owner to fact_runtime;
alter function private.resolve_report(uuid,text,text,uuid) owner to fact_runtime;

-- Namensfilter an beiden Stellen, die Namen setzen oder prüfen. Sonst sind die
-- Rümpfe die aus 20261022102402 und 20261021225158.
set local role fact_runtime;
create or replace function private.guard_initial_username() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.username is not null then raise exception using errcode='55000',message='username already assigned; rename disabled'; end if;
 if new.username is null or lower(new.username) !~ '^[a-z0-9_]{3,24}$' then raise exception using errcode='22023',message='username requires 3-24 ASCII letters, digits or underscore'; end if;
 if not private.username_allowed(new.username) then raise exception using errcode='23514',message='username not allowed'; end if;
 new.username:=lower(new.username);
 new.username_set_at:=clock_timestamp(); new.username_changed_at:=null;
 new.updated_at:=clock_timestamp(); new.version:=old.version+1;
 return new;
end $$;
create or replace function private.check_username(p_username text) returns boolean language plpgsql stable security definer set search_path='' as $$
begin
 if p_username is null or lower(p_username) !~ '^[a-z0-9_]{3,24}$' then raise exception using errcode='22023',message='invalid username'; end if;
 if not private.username_allowed(p_username) then raise exception using errcode='23514',message='username not allowed'; end if;
 return exists(select 1 from app.profiles p where p.username=lower(p_username));
end $$;
set local role postgres;
revoke create on schema private from fact_runtime;

-- Rangliste und Spielerkarte: ein Spieler-Block nimmt die Zeile heraus, die
-- Plätze bleiben die echten. Sonst sind die Rümpfe die aus 20261218110000 und
-- 20261023094152.
grant create on schema private to fact_public_reader;
set local role fact_public_reader;
create or replace function private.ranking_board(p_city uuid,p_period text,p_limit integer,p_at timestamptz) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 perform private.ranking_check(p_city,p_period);
 if p_limit is null or p_limit<1 or p_limit>100 then raise exception using errcode='22023',message='ranking limit must be 1-100'; end if;
 with ranked as materialized (
  select s.user_id,p.public_handle,p.username,s.score,rank() over(order by s.score desc) as player_rank
  from private.ranking_scores(p_city,p_period,p_at) s join app.profiles p on p.id=s.user_id
 ), limited as (select * from ranked r where not private.actor_blocks(r.user_id,'player') order by score desc,username,public_handle limit p_limit)
 select coalesce(jsonb_agg(private.ranking_row(l.user_id,l.public_handle,l.username,l.score,l.player_rank)
  order by l.score desc,l.username,l.public_handle),'[]'::jsonb) into result from limited l;
 return result;
end $$;
create or replace function private.get_leaderboard(p_limit integer) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin
 if p_limit is null or p_limit<1 or p_limit>100 then raise exception using errcode='22023',message='leaderboard limit must be 1-100'; end if;
 with visible as (
 select p.id as user_id,p.public_handle,p.username,coalesce(t.score,0)::bigint as score
 from app.profiles p left join app.progress_totals t on t.user_id=p.id
 where p.username is not null and p.show_in_rankings
), ranked as materialized (
 select v.*,rank() over(order by v.score desc) as player_rank from visible v
), limited as (select * from ranked r where not private.actor_blocks(r.user_id,'player') order by score desc,username,public_handle limit p_limit)
 select coalesce(jsonb_agg(jsonb_build_object('public_handle',p.public_handle,'username',p.username,'score',p.score,'rank',p.player_rank,
 'equipment',coalesce((select jsonb_agg(jsonb_build_object('slot',e.slot_id,'item_key',i.key,'label',i.label) order by e.slot_id)
  from app.user_equipment e join app.cosmetic_items i on i.id=e.item_id and i.slot_id=e.slot_id join app.cosmetic_slots slot on slot.id=e.slot_id where e.user_id=p.user_id),'[]'::jsonb),
 'medals',coalesce((select jsonb_agg(jsonb_build_object('key',m.key,'title',m.title) order by showcase.position)
  from app.user_medal_showcase showcase join app.medal_definitions m on m.id=showcase.medal_id where showcase.user_id=p.user_id),'[]'::jsonb)) order by p.score desc,p.username,p.public_handle),'[]'::jsonb) into result from limited p;
 return result;
end $$;
create or replace function private.get_player_card(p_public_handle uuid) returns jsonb language sql stable security definer set search_path='' as $$
 with visible as (
 select p.id as user_id,p.public_handle,p.username,coalesce(t.score,0)::bigint as score
 from app.profiles p left join app.progress_totals t on t.user_id=p.id
 where p.username is not null and p.show_in_rankings
), ranked as materialized (
 select v.*,rank() over(order by v.score desc) as player_rank from visible v
)
 select jsonb_build_object('public_handle',p.public_handle,'username',p.username,'score',p.score,'rank',p.player_rank,
 'equipment',coalesce((select jsonb_agg(jsonb_build_object('slot',e.slot_id,'item_key',i.key,'label',i.label) order by e.slot_id)
  from app.user_equipment e join app.cosmetic_items i on i.id=e.item_id and i.slot_id=e.slot_id join app.cosmetic_slots slot on slot.id=e.slot_id where e.user_id=p.user_id),'[]'::jsonb),
 'medals',coalesce((select jsonb_agg(jsonb_build_object('key',m.key,'title',m.title) order by showcase.position)
  from app.user_medal_showcase showcase join app.medal_definitions m on m.id=showcase.medal_id where showcase.user_id=p.user_id),'[]'::jsonb))
 from ranked p where p.public_handle=p_public_handle and not private.actor_blocks(p.user_id,'player')
$$;
set local role postgres;
revoke create on schema private from fact_public_reader;

-- Geschichten: eine Geschichte der blockierten Verfasserin fehlt in der Karte.
-- Sonst ist die View die aus 20261216160000.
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
 case when h.hints ? 'de' then array[h.hints->>'de'] end as next_hints
from app.facts f join app.fact_texts t on t.fact_id=f.id and t.language_code='de' and t.translation_status='approved'
join app.cities c on c.id=f.city_id and c.status='live' join app.city_texts ct on ct.city_id=c.id and ct.language_code='de'
join app.category_texts cat on cat.category_id=f.category_id and cat.language_code='de'
left join app.city_zones z on z.id=f.zone_id and z.city_id=f.city_id
-- offset 0 hält den Planer davon ab, die Funktion für jede Verwendung neu zu rechnen.
cross join lateral (select private.fact_first_hints(f.id) as hints offset 0) h
where f.status='published' and (f.origin<>'community' or not private.story_blocked(f.id));
grant select on public.facts to anon,authenticated;
commit;
