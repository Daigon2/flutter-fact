begin;
-- P79: ein Konto löschen, nach dem Vertrag aus P105 und Dairens Entscheidung D10.
-- Entscheidungen, Einspielen und die Liste der Daten: docs/rebuild/p79-vorschlag-konto-loeschen.md.
--
-- 1. close_my_account schließt das eigene Konto, wenn die Anmeldung frisch ist. Ab da kann
--    es nichts mehr, auch mit einem noch gültigen Token nicht, und Name und Platz in der
--    Rangliste sind weg.
-- 2. Die Edge Function delete-account löscht die Dateien, ruft erase_closed_account,
--    löscht den Login über die Admin-API und ruft finish_account_erasure.
-- 3. Bricht das ab, holt es ein stündlicher Lauf nach (Abschnitt 6, list_open_erasures).
--
-- Stehen bleibt eine leere Profilzeile. Veröffentlichte Geschichten und die Arbeit
-- in der Redaktion zeigen weiter auf sie, zu einer Person führt sie nicht mehr. Will die
-- Person auch ihre Geschichten entfernen, bleibt von ihnen nur eine leere Nummer, an der
-- hängt, was andere dort gesammelt haben.
--
-- Rückweg, solange kein Konto geschlossen ist: die Rümpfe von is_registered,
-- command_begin, append_only, guard_fact, guard_fact_child und guard_initial_username aus
-- ihren früheren Dateien einspielen, die elf Trigger aus Abschnitt 2 ohne
-- Argument anlegen, den Fremdschlüssel profiles_id_fkey wieder anlegen, dann den
-- Trigger an auth.users, den Auftrag delete-accounts (cron.unschedule), die neuen
-- Funktionen, private.account_closures und profiles.closed_at löschen. Danach gibt es für
-- schon Gelöschte keinen Rückweg mehr.

-- 1. Zustand ----------------------------------------------------------------------------
alter table app.profiles add column closed_at timestamptz;
alter table app.profiles add constraint closed_profile_is_hidden check(closed_at is null or (username is null and not show_in_rankings));
-- Sonst ließe sich der Login nicht löschen, solange die leere Zeile steht. Dass kein
-- Login ohne die Daten verschwindet, prüft statt dessen guard_login_deletion.
alter table app.profiles drop constraint profiles_id_fkey;
grant update(closed_at,public_handle) on app.profiles to fact_runtime;

-- Wer sein Konto gelöscht hat, ohne Namen und Adresse. Sie wird gebraucht, solange es
-- Sicherungen gibt: nach einer Wiederherstellung werden diese Konten wieder geschlossen.
create table private.account_closures (
 user_id uuid primary key references app.profiles on delete restrict,
 closed_at timestamptz not null default clock_timestamp(),
 -- app: in der App. request: Auftrag per E-Mail. restore: nach einer Wiederherstellung.
 via text not null check(via in ('app','request','restore')),
 -- Wann der Auftrag kam, für die Frist von einem Monat.
 requested_on date,
 -- Ob auch die veröffentlichten Geschichten gehen. Die Wahl steht hier, damit sie einen
 -- Abbruch übersteht.
 remove_stories boolean not null default false,
 last_run_at timestamptz,
 erased_at timestamptz,
 login_deleted_at timestamptz,
 -- Woran der letzte Lauf scheiterte. sign_in_log hält nichts auf: dann durfte die Datenbank
 -- das Anmeldeprotokoll nicht leeren, und jemand muss es im Dashboard abschalten.
 problem text check(problem in ('files','data','login','finish','sign_in_log')),
 -- Wann jemand die gebliebenen Geschichten auf Hinweise zur Person gelesen hat.
 stories_read_on date,
 check(login_deleted_at is null or erased_at is not null)
);
create index account_closures_open on private.account_closures(last_run_at) where login_deleted_at is null;
alter table private.account_closures enable row level security;
revoke all on private.account_closures from public,anon,authenticated,service_role;
grant select,insert,update(last_run_at,problem) on private.account_closures to fact_runtime;
create policy runtime_account_closures on private.account_closures to fact_runtime using(true) with check(true);

-- 2. Wächter ----------------------------------------------------------------------------
-- Ändern darf hier weiter niemand etwas. Löschen geht nur dort, wo der Trigger sagt, in
-- welchen Feldern ein Konto steht, und nur für Zeilen eines geschlossenen Kontos. Die
-- Ausnahme hängt am Konto, nicht an der Rolle: für ein offenes gibt es keinen Weg.
create or replace function private.append_only() returns trigger language plpgsql set search_path='' as $$
begin
 if tg_op='DELETE' and tg_nargs>0 and exists(select 1 from unnest(tg_argv) field
  join app.profiles p on p.id=(to_jsonb(old)#>>string_to_array(field,','))::uuid where p.closed_at is not null) then return old; end if;
 raise exception using errcode='55000',message='append-only record';
end $$;
-- Ein Anlass nennt bei Geschichten die Redakteurin und nicht, wer bezahlt wurde. Weg darf
-- er, wenn niemand mehr etwas daraus bekommen hat; Ansprüche schützt append_only.
create function private.guard_reward_source() returns trigger language plpgsql set search_path='' as $$
begin
 if tg_op='DELETE' and not exists(select 1 from private.reward_cause_claims c where c.source_id=old.id) then return old; end if;
 raise exception using errcode='55000',message='append-only record';
end $$;
-- Eine veröffentlichte Geschichte, die ihre Verfasserin mit dem Konto entfernt haben will.
create function private.story_is_removed(p_fact bigint) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from app.facts f join private.account_closures c on c.user_id=f.author_id where f.id=p_fact and f.origin='community' and c.remove_stories)
$$;
-- An einer Fassung ändert sich nie etwas, außer dass ihr Inhalt mit so einer Geschichte geht.
create function private.guard_revision() returns trigger language plpgsql set search_path='' as $$
begin
 if tg_op='UPDATE' and new.snapshot='{}'::jsonb and to_jsonb(new)-'snapshot'=to_jsonb(old)-'snapshot' and private.story_is_removed(old.fact_id) then return new; end if;
 raise exception using errcode='55000',message='append-only record';
end $$;
revoke execute on function private.guard_reward_source(),private.guard_revision(),private.story_is_removed(bigint) from public,anon,authenticated,service_role;
grant execute on function private.story_is_removed(bigint) to fact_runtime;
drop trigger revision_append_only on private.fact_revisions;
create trigger revision_append_only before update or delete on private.fact_revisions for each row execute function private.guard_revision();

drop trigger audit_append_only on private.audit_log;
create trigger audit_append_only before update or delete on private.audit_log for each row execute function private.append_only('actor_id','changes,player_id');
drop trigger receipts_append_only on private.command_receipts;
create trigger receipts_append_only before update or delete on private.command_receipts for each row execute function private.append_only('actor_id');
drop trigger reward_claim_immutable on private.reward_claims;
create trigger reward_claim_immutable before update or delete on private.reward_claims for each row execute function private.append_only('user_id');
drop trigger reward_cause_claims_immutable on private.reward_cause_claims;
create trigger reward_cause_claims_immutable before update or delete on private.reward_cause_claims for each row execute function private.append_only('user_id');
drop trigger wallet_journal_immutable on private.wallet_entries;
create trigger wallet_journal_immutable before update or delete on private.wallet_entries for each row execute function private.append_only('user_id');
drop trigger progress_journal_immutable on private.progress_entries;
create trigger progress_journal_immutable before update or delete on private.progress_entries for each row execute function private.append_only('user_id');
drop trigger daily_answer_immutable on app.daily_answers;
create trigger daily_answer_immutable before update or delete on app.daily_answers for each row execute function private.append_only('user_id');
drop trigger puzzle_attempt_immutable on app.puzzle_attempts;
create trigger puzzle_attempt_immutable before update or delete on app.puzzle_attempts for each row execute function private.append_only('user_id');
drop trigger puzzle_hint_purchase_immutable on app.puzzle_hint_purchases;
create trigger puzzle_hint_purchase_immutable before update or delete on app.puzzle_hint_purchases for each row execute function private.append_only('user_id');
drop trigger reward_sources_immutable on private.reward_sources;
create trigger reward_sources_immutable before update or delete on private.reward_sources for each row execute function private.guard_reward_source();

grant create on schema private to fact_runtime;
set local role fact_runtime;
-- Rumpf aus 20261021225158, neu ist closed_at. Daran hängt jede schreibende Funktion.
create or replace function private.is_registered() returns boolean language sql stable security definer set search_path='' as $$
 select private.request_actor() is not null and not coalesce((private.request_claims()->>'is_anonymous')::boolean,false)
 and exists(select 1 from app.profiles p where p.id=private.request_actor() and p.closed_at is null)
$$;
-- Rumpf aus 20261021225158, neu ist die erste Sperre: ein laufender Befehl hält das
-- Schließen auf, und einer, der dahinter wartet, findet das Konto geschlossen.
create or replace function private.command_begin(p_operation uuid,p_command text,p_payload jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare r private.command_receipts;
begin
 perform pg_catalog.pg_advisory_xact_lock_shared(pg_catalog.hashtextextended('fact.account:'||private.request_actor()::text,0));
 if not private.is_registered() then raise exception using errcode='42501',message='registered account required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(private.request_actor()::text||p_operation::text,0));
 select * into r from private.command_receipts where actor_id=private.request_actor() and operation_id=p_operation;
 if found then
  if r.command<>p_command or r.payload_hash is distinct from encode(sha256(convert_to(p_payload::text,'UTF8')),'hex') then raise exception using errcode='22023',message='operation_id payload conflict'; end if;
  return r.result;
 end if;
 return null;
end $$;
-- Rumpf aus 20261222120000, neu ist der erste Block.
create or replace function private.guard_initial_username() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.closed_at is not null then
  if new.username is not null then raise exception using errcode='55000',message='account closed'; end if;
  return new;
 end if;
 if old.username is not null then raise exception using errcode='55000',message='username already assigned; rename disabled'; end if;
 if new.username is null or lower(new.username) !~ '^[a-z0-9_]{3,24}$' then raise exception using errcode='22023',message='username requires 3-24 ASCII letters, digits or underscore'; end if;
 if not private.username_allowed(new.username) then raise exception using errcode='23514',message='username not allowed'; end if;
 new.username:=lower(new.username);
 new.username_set_at:=clock_timestamp(); new.username_changed_at:=null;
 new.updated_at:=clock_timestamp(); new.version:=old.version+1;
 return new;
end $$;
-- Rümpfe aus 20261021225158, neu ist je die Ausnahme für entfernte Geschichten: ihre Texte,
-- Quellen, Hinweise und Bilder lassen sich löschen, und der Ort lässt sich leeren.
create or replace function private.guard_fact() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='DELETE' then
  if old.status<>'draft' then raise exception using errcode='55000',message='archive published facts instead'; end if; return old;
 end if;
 if tg_op='INSERT' and new.status<>'draft' then raise exception using errcode='55000',message='insert a fact draft first'; end if;
 if tg_op='UPDATE' then
  if new.id<>old.id then raise exception using errcode='55000',message='fact identity is immutable'; end if;
  if old.status='archived' and new.location is null and private.story_is_removed(old.id)
   and (to_jsonb(new)-'location'-'version'-'updated_at')=(to_jsonb(old)-'location'-'version'-'updated_at') then return new; end if;
  if old.status<>'draft' then
   if old.status<>'published' or new.status<>'archived' or
    (to_jsonb(new)-'status'-'version'-'updated_at') is distinct from (to_jsonb(old)-'status'-'version'-'updated_at') then
    raise exception using errcode='55000',message='published fact edits not activated'; end if;
  elsif new.status='published' then
   if (to_jsonb(new)-'status'-'published_revision'-'published_at'-'version'-'updated_at') is distinct from (to_jsonb(old)-'status'-'published_revision'-'published_at'-'version'-'updated_at') then
    raise exception using errcode='55000',message='save fact content before publication'; end if;
   perform private.validate_fact(old.id);
  elsif new.status<>'draft' then raise exception using errcode='55000',message='invalid fact state transition';
  end if;
 end if;
 return new;
end $$;
create or replace function private.guard_fact_child() returns trigger language plpgsql security definer set search_path='' as $$
declare v_id bigint; v_status text;
begin
 v_id:=case when tg_op='DELETE' then old.fact_id else new.fact_id end;
 if tg_op='UPDATE' and new.fact_id<>old.fact_id then raise exception using errcode='55000',message='fact child identity is immutable'; end if;
 select status into v_status from app.facts where id=v_id for update;
 if v_status is distinct from 'draft' and not (tg_op='DELETE' and private.story_is_removed(v_id)) then raise exception using errcode='55000',message='published fact edits require a new reviewed revision; not activated'; end if;
 if tg_op='DELETE' then return old; end if; return new;
end $$;
-- Hält fest, was vorher der Fremdschlüssel tat: „Delete user“ im Dashboard geht nur für
-- ein geleertes Konto, sonst bliebe alles andere unbemerkt liegen.
create function private.guard_login_deletion() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if exists(select 1 from app.profiles p where p.id=old.id) and not exists(select 1 from private.account_closures c where c.user_id=old.id and c.erased_at is not null) then
  raise exception using errcode='55000',message='close and erase the account first'; end if;
 return old;
end $$;
revoke execute on function private.guard_login_deletion() from public;
grant execute on function private.guard_login_deletion() to postgres;
set local role postgres;
create trigger fact_auth_deletion before delete on auth.users for each row execute function private.guard_login_deletion();
set local role fact_runtime;
revoke execute on function private.guard_login_deletion() from postgres;
set local role postgres;

-- 3. Schließen --------------------------------------------------------------------------
-- Löschen verlangt eine frische Anmeldung. Ein Token gilt nach dem Abmelden oder einem
-- Passwortwechsel noch bis zu seinem Ablauf, und eine Sitzung lässt sich monatelang
-- verlängern. Deshalb muss es die Sitzung noch geben, und sie muss gerade erst entstanden
-- sein. Das steht hier in der Tabelle; amr im Token ist laut Supabase nur optional.
create function private.is_fresh_session(p_user uuid,p_session uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from auth.sessions s where s.id=p_session and s.user_id=p_user and s.created_at>clock_timestamp()-interval '10 minutes'
  and (s.not_after is null or s.not_after>clock_timestamp()))
$$;
-- Beendet alle Sitzungen und sperrt den Login, bis er gelöscht ist. Sonst käme man bis dahin
-- in ein Konto, das nichts mehr kann. Ohne das Recht an auth geht es ohne Sperre weiter.
create function private.lock_login(p_user uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 update auth.users set banned_until=clock_timestamp()+interval '100 years' where id=p_user;
 delete from auth.sessions where user_id=p_user;
exception when insufficient_privilege then null;
end $$;
revoke execute on function private.is_fresh_session(uuid,uuid),private.lock_login(uuid) from public,anon,authenticated,service_role;
grant execute on function private.is_fresh_session(uuid,uuid),private.lock_login(uuid) to fact_runtime;
-- Der eine Weg, auf dem ein Konto zugeht. Antwortet mit einem Wort statt einem Fehler,
-- weil ihn auch ein Mensch im SQL-Editor ruft: closed, already closed, active role
-- (erst die Rolle entziehen) oder no account. Nach einer Wiederherstellung gehen Rollen von
-- selbst mit: diese Konten waren schon gelöscht, die Rolle kommt nur aus der Sicherung.
create function private.close_account(p_user uuid,p_via text default 'request',p_requested_on date default null,p_remove_stories boolean default false) returns text language plpgsql security invoker set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.account:'||p_user::text,0));
 if exists(select 1 from private.account_closures where user_id=p_user) then return 'already closed'; end if;
 if not exists(select 1 from app.profiles where id=p_user) then return 'no account'; end if;
 if p_via='restore' then update private.user_roles set revoked_at=clock_timestamp() where user_id=p_user and revoked_at is null; end if;
 if exists(select 1 from private.user_roles where user_id=p_user and revoked_at is null) then return 'active role'; end if;
 -- Aus der Warteschlange der Redaktion, sonst erschiene noch, was gerade gelöscht wird.
 -- Wartet auf eine Freigabe, die schon läuft. Vor dem Profil, in deren Reihenfolge.
 update app.fact_submissions set state='withdrawn',version=version+1,updated_at=clock_timestamp() where author_id=p_user and state='submitted';
 update app.profiles set closed_at=clock_timestamp(),username=null,username_set_at=null,
  show_in_rankings=false,public_handle=gen_random_uuid(),version=version+1,updated_at=clock_timestamp() where id=p_user;
 insert into private.account_closures(user_id,via,requested_on,remove_stories) values(p_user,p_via,p_requested_on,coalesce(p_remove_stories,false));
 perform private.lock_login(p_user);
 return 'closed';
end $$;
revoke execute on function private.close_account(uuid,text,date,boolean) from public,anon,authenticated,service_role;
grant execute on function private.close_account(uuid,text,date,boolean) to fact_runtime;

set local role fact_runtime;
create function private.close_my_account(p_operation uuid,p_remove_stories boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); outcome text; c private.account_closures; v_run boolean;
begin
 if actor is null or coalesce((private.request_claims()->>'is_anonymous')::boolean,false) then raise exception using errcode='42501',message='account required'; end if;
 if p_operation is null then raise exception using errcode='22023',message='operation_id required'; end if;
 -- Zuerst die Sperre: wer hinter dem eigenen zweiten Gerät wartet, findet das Konto zu und
 -- seine Sitzung beendet. Ein schon geschlossenes Konto fragt deshalb nicht nach ihr.
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.account:'||actor::text,0));
 if exists(select 1 from app.profiles where id=actor and closed_at is null) and not private.is_fresh_session(actor,(private.request_claims()->>'session_id')::uuid) then
  raise exception using errcode='42501',message='recent sign-in required'; end if;
 outcome:=private.close_account(actor,'app',null,p_remove_stories);
 if outcome='no account' then raise exception using errcode='42501',message='account required'; end if;
 if outcome='active role' then raise exception using errcode='55000',message='active role must be revoked before account deletion'; end if;
 select * into c from private.account_closures where user_id=actor for update;
 -- Höchstens ein Lauf je 15 Sekunden und Konto. Wer öfter fragt, bekommt nur den Stand.
 v_run:=c.login_deleted_at is null and (c.last_run_at is null or c.last_run_at<clock_timestamp()-interval '15 seconds');
 if v_run then update private.account_closures set last_run_at=clock_timestamp() where user_id=actor; end if;
 return jsonb_build_object('api_version',1,'server_time',clock_timestamp(),'data',jsonb_build_object(
  'account_id',actor,'state',case when c.login_deleted_at is null then 'closed' else 'deleted' end,'run',v_run));
end $$;
-- Nimmt die offenen Fälle, nicht nur zum Lesen: wer sie bekommt, hat fünf Minuten Zeit.
-- Zuletzt Versuchte stehen hinten, damit ein hängender Fall die anderen nicht aufhält.
create function private.list_open_erasures() returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 with due as (
  select user_id from private.account_closures
  where login_deleted_at is null and (last_run_at is null or last_run_at<clock_timestamp()-interval '5 minutes')
  order by last_run_at nulls first,closed_at limit 20 for update skip locked
 ), taken as (update private.account_closures c set last_run_at=clock_timestamp() from due where c.user_id=due.user_id returning c.user_id)
 select coalesce(jsonb_agg(user_id),'[]'::jsonb) into result from taken;
 return result;
end $$;
-- Woran es hing, ohne Text aus einer Fehlermeldung.
create function private.note_erasure_problem(p_user uuid,p_problem text) returns void language sql security definer set search_path='' as $$
 update private.account_closures set problem=p_problem where user_id=p_user and login_deleted_at is null
$$;
revoke execute on function private.close_my_account(uuid,boolean),private.list_open_erasures(),private.note_erasure_problem(uuid,text) from public,anon,authenticated,service_role;
grant execute on function private.close_my_account(uuid,boolean) to authenticated;
grant execute on function private.list_open_erasures(),private.note_erasure_problem(uuid,text) to service_role;
set local role postgres;
revoke create on schema private from fact_runtime;

-- 4. Leeren ------------------------------------------------------------------------------
-- Diese Funktionen gehören postgres, damit fact_runtime, unter der alle Befehle der App
-- laufen, weiter nirgends im Journal löschen darf.

-- In diesen Spalten darf die leere Kontonummer stehen bleiben. Jede andere mit einem
-- Verweis auf ein Konto muss nach dem Leeren leer sein, auch eine, die es heute noch
-- nicht gibt. Wer hier etwas einträgt, entscheidet, was wir der Person versprechen:
-- docs/legal/konto-loeschen.de.md.
create function private.account_columns_kept() returns text[] language sql immutable set search_path='' as $$
 select array[
  -- Der Eintrag über das Löschen selbst.
  'private.account_closures.user_id',
  -- Veröffentlichte Geschichten bleiben, samt Bild und ihrer Einreichung ohne Inhalt,
  -- auf die ihre erste Fassung zeigt.
  'app.facts.author_id','app.media_assets.owner_id','app.fact_submissions.author_id',
  -- Arbeit in der Redaktion: was geschah, bleibt nachvollziehbar, wer es war, nicht.
  'private.fact_revisions.published_by','app.fact_submissions.reviewer_id','app.content_reports.resolved_by',
  'app.daily_stories.created_by','app.daily_story_versions.created_by','app.daily_schedule.planned_by',
  'private.audit_log.actor_id','private.user_roles.user_id','private.user_roles.granted_by',
  -- An der Quittung einer Freigabe hängen die Münzen einer anderen Person.
  'private.command_receipts.actor_id','private.reward_sources.command_actor',
  -- Gehört zur Rallye (20261223130000), wieder Arbeit in der Redaktion.
  'app.rally_member_reports.resolved_by'
 ]
$$;
create function private.account_leftovers(p_user uuid) returns setof text language plpgsql stable security invoker set search_path='' as $$
declare r record; hit boolean;
begin
 for r in select distinct n.nspname,c.relname,a.attname from pg_catalog.pg_constraint k
   join pg_catalog.pg_class c on c.oid=k.conrelid join pg_catalog.pg_namespace n on n.oid=c.relnamespace
   join pg_catalog.pg_attribute a on a.attrelid=k.conrelid and a.attnum=any(k.conkey)
  where k.contype='f' and n.nspname in ('app','private') and k.confrelid in ('app.profiles'::regclass,'auth.users'::regclass)
   and concat_ws('.',n.nspname,c.relname,a.attname)<>all(private.account_columns_kept()) order by 1,2,3 loop
  execute format('select exists(select 1 from %I.%I where %I=$1)',r.nspname,r.relname,r.attname) into hit using p_user;
  if hit then return next concat_ws('.',r.nspname,r.relname,r.attname); end if;
 end loop;
end $$;

-- Hier hängen sich die anderen Teile der App ein. Ein Teil bringt eine Funktion
-- private.<name>(p_user uuid) mit, die nur seine eigenen Tabellen leert, prüft nicht, ob
-- das Konto zu ist, und darf beliebig oft laufen. Ihr Name kommt in diese Liste. Sie läuft
-- vor allem anderen, Einreichungen, Quittungen und Münzen stehen dann noch. Die vier
-- Namen gehören zu Kommentaren, Fotos, Rallye und Ortsfragen, die nach dieser Datei kommen;
-- solange es eine Funktion nicht gibt, wird sie übergangen. Gehört sie fact_runtime, gibt
-- ihre Migration postgres das Recht, sie auszuführen. Fehlt es, bricht das Leeren laut ab.
create function private.erase_feature_data(p_user uuid) returns void language plpgsql security invoker set search_path='' as $$
declare step text;
begin
 for step in select unnest(array['erase_account_comments','erase_photo_person','rally_erase_person','erase_account_place_questions']) loop
  if to_regprocedure(format('private.%I(uuid)',step)) is not null then execute format('select private.%I($1)',step) using p_user; end if;
 end loop;
end $$;

create function private.erase_closed_account(p_user uuid) returns void language plpgsql security definer set search_path='' as $$
declare sources uuid[]; stories bigint[]; left_over text;
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.account:'||p_user::text,0));
 if not exists(select 1 from private.account_closures where user_id=p_user) then raise exception using errcode='55000',message='account not closed'; end if;
 -- Wartet auf Blocks und Meldungen anderer, die gerade entstehen.
 perform 1 from app.profiles where id=p_user for update;
 perform private.erase_feature_data(p_user);

 delete from app.user_blocks where blocker_id=p_user or blocked_id=p_user;
 delete from app.content_reports where reporter_id=p_user or player_id=p_user;
 delete from app.user_equipment where user_id=p_user;
 delete from app.user_cosmetic_items where user_id=p_user;
 delete from app.user_medal_showcase where user_id=p_user;
 delete from app.user_medals where user_id=p_user;
 delete from app.player_customizations where user_id=p_user;
 delete from app.puzzle_hint_purchases where user_id=p_user;
 delete from app.puzzle_attempts where user_id=p_user;
 delete from app.daily_answers where user_id=p_user;
 delete from app.daily_account_settings where user_id=p_user;
 delete from app.collected_facts where user_id=p_user;
 delete from app.saved_facts where user_id=p_user;

 delete from app.wallet_balances where user_id=p_user;
 delete from app.progress_totals where user_id=p_user;
 delete from private.progress_entries where user_id=p_user;
 delete from private.wallet_entries where user_id=p_user;
 -- Rallye: ein bezahltes Ergebnis hängt an seiner Buchung und geht erst nach ihr.
 if to_regclass('app.rally_round_results') is not null then execute 'delete from app.rally_round_results where user_id=$1' using p_user; end if;
 delete from private.reward_claims where user_id=p_user;
 sources:=array(select source_id from private.reward_cause_claims where user_id=p_user);
 delete from private.reward_cause_claims where user_id=p_user;
 delete from private.reward_sources s where s.id=any(sources) and not exists(select 1 from private.reward_cause_claims c where c.source_id=s.id);

 delete from private.story_author_credits where fact_id in (select id from app.facts where author_id=p_user);
 -- Eine Fassung ist unveränderlich und zeigt auf ihre Einreichung. Deshalb bleibt von
 -- einer freigegebenen die Zeile, ihr Inhalt geht.
 update app.fact_submissions s set draft_payload='{}',review_note=null
  where s.author_id=p_user and exists(select 1 from private.fact_revisions r where r.submission_id=s.id);
 delete from app.fact_submissions s where s.author_id=p_user and not exists(select 1 from private.fact_revisions r where r.submission_id=s.id);
 -- Die Nummer der Geschichte bleibt, denn Funde, Münzen und Rätsel anderer hängen an ihr.
 stories:=array(select id from app.facts where author_id=p_user and status<>'draft' and private.story_is_removed(id));
 update app.facts set status='archived',version=version+1,updated_at=clock_timestamp() where id=any(stories) and status='published';
 update app.facts set location=null,version=version+1,updated_at=clock_timestamp() where id=any(stories) and location is not null;
 delete from app.fact_texts where fact_id=any(stories);
 delete from app.fact_sources where fact_id=any(stories);
 delete from app.fact_navigation_hints where fact_id=any(stories);
 delete from app.fact_media where fact_id=any(stories);
 update private.fact_revisions set snapshot='{}' where fact_id=any(stories) and snapshot<>'{}'::jsonb;

 -- Hochgeladenes, das nirgends verwendet wird. Bilder einer Redakteurin gehören zum Bestand.
 delete from app.media_assets m where m.owner_id=p_user and m.frozen_at is null and not exists(select 1 from private.user_roles where user_id=p_user)
  and not exists(select 1 from app.fact_media f where f.media_id=m.id) and not exists(select 1 from app.puzzle_texts t where t.photo_media_id=m.id)
  and not exists(select 1 from app.media_assets t where t.thumbnail_asset_id=m.id);

 delete from private.command_receipts r where r.actor_id=p_user
  and not exists(select 1 from private.reward_sources s where s.command_actor=r.actor_id and s.command_operation=r.operation_id);
 -- Wer nie eine Rolle hatte, verliert jeden Eintrag. Sonst bleibt, was Redaktion war.
 delete from private.audit_log a where a.actor_id=p_user and (not exists(select 1 from private.user_roles where user_id=p_user)
  or a.entity_type='account_preferences' or (a.entity_type='submission' and a.action in ('submit','withdraw')));
 delete from private.audit_log a where a.entity_type='content_report' and a.changes->>'player_id'=p_user::text;
 delete from app.account_preferences where user_id=p_user;
 update app.profiles set created_at=closed_at,updated_at=clock_timestamp() where id=p_user;

 -- Lieber gar nichts löschen als „gelöscht“ sagen, und etwas steht noch da.
 select string_agg(l,', ') into left_over from private.account_leftovers(p_user) l;
 if left_over is not null then raise exception using errcode='55000',message='account data left: '||left_over; end if;
 update private.account_closures set erased_at=clock_timestamp() where user_id=p_user;
end $$;

-- Dateien, die dem Konto gehören, je Bucket höchstens 1000 zusammen. Löschen kann sie nur
-- die Storage-API. In der CI läuft kein Dateispeicher, dann gibt es auch keine Dateien.
create function private.account_files(p_user uuid) returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare result jsonb;
begin
 if to_regclass('storage.objects') is null then return '{}'; end if;
 execute 'select coalesce(jsonb_object_agg(bucket_id,names),''{}'') from (select bucket_id,jsonb_agg(name order by name) as names
  from (select bucket_id,name from storage.objects where owner_id=$1::text or owner=$1 order by bucket_id,name limit 1000) o group by bucket_id) b' into result using p_user;
 return result;
end $$;
create function private.list_account_files(p_user uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from private.account_closures where user_id=p_user) then raise exception using errcode='55000',message='account not closed'; end if;
 return private.account_files(p_user);
end $$;

-- Was der Anmeldedienst über den gelöschten Login hinaus behält: im Protokoll die Adresse,
-- auch in der Zeile über das Löschen selbst, und offene Anläufe zu einem neuen Passwort.
-- Ob davon nichts mehr da ist. Darf die Datenbank dort nicht löschen, heißt es nein.
create function private.clear_sign_in_log(p_user uuid) returns boolean language plpgsql security invoker set search_path='' as $$
begin
 delete from auth.flow_state where user_id=p_user;
 delete from auth.audit_log_entries where p_user::text in (payload->>'actor_id',payload#>>'{traits,user_id}');
 return not exists(select 1 from auth.audit_log_entries where payload::text like '%'||p_user::text||'%');
exception when insufficient_privilege then return false;
end $$;
create function private.finish_account_erasure(p_user uuid) returns void language plpgsql security definer set search_path='' as $$
declare v_clear boolean;
begin
 if not exists(select 1 from private.account_closures where user_id=p_user and erased_at is not null) then raise exception using errcode='55000',message='account data not erased'; end if;
 if exists(select 1 from auth.users where id=p_user) then raise exception using errcode='55000',message='login still exists'; end if;
 if private.account_files(p_user)<>'{}'::jsonb then raise exception using errcode='55000',message='files left'; end if;
 v_clear:=private.clear_sign_in_log(p_user);
 update private.account_closures set login_deleted_at=coalesce(login_deleted_at,clock_timestamp()),problem=case when not v_clear then 'sign_in_log' end where user_id=p_user;
end $$;

revoke execute on function private.account_columns_kept(),private.account_leftovers(uuid),private.erase_feature_data(uuid),private.erase_closed_account(uuid),
 private.account_files(uuid),private.list_account_files(uuid),private.clear_sign_in_log(uuid),private.finish_account_erasure(uuid) from public,anon,authenticated,service_role;
-- service_role darf in private weiter keine Tabelle lesen, nur diese fünf Funktionen ausführen.
grant usage on schema private to service_role;
grant execute on function private.erase_closed_account(uuid),private.list_account_files(uuid),private.finish_account_erasure(uuid) to service_role;

-- 5. Vertrag -----------------------------------------------------------------------------
create function public.close_my_account(p_operation uuid,p_remove_stories boolean default false) returns jsonb language sql security invoker set search_path='' as $$ select private.close_my_account(p_operation,p_remove_stories) $$;
create function public.note_erasure_problem(p_user uuid,p_problem text) returns void language sql security invoker set search_path='' as $$ select private.note_erasure_problem(p_user,p_problem) $$;
create function public.erase_closed_account(p_user uuid) returns void language sql security invoker set search_path='' as $$ select private.erase_closed_account(p_user) $$;
create function public.finish_account_erasure(p_user uuid) returns void language sql security invoker set search_path='' as $$ select private.finish_account_erasure(p_user) $$;
create function public.list_open_erasures() returns jsonb language sql security invoker set search_path='' as $$ select private.list_open_erasures() $$;
create function public.list_account_files(p_user uuid) returns jsonb language sql stable security invoker set search_path='' as $$ select private.list_account_files(p_user) $$;
comment on function public.close_my_account(uuid,boolean) is 'P79: schließt das Konto aus dem Token, endgültig. Die App ruft das nie selbst, sondern die Edge Function delete-account. 42501 account required ohne Konto oder als Gast, 42501 recent sign-in required, wenn die Sitzung beendet oder älter als zehn Minuten ist, 55000 mit aktiver Rolle, 22023 ohne operation_id. p_remove_stories nimmt auch die veröffentlichten Geschichten mit. Wiederholen ist harmlos; state ist closed oder deleted, run sagt, ob dieser Aufruf den Rest erledigen soll.';
comment on function public.note_erasure_problem(uuid,text) is 'P79, nur für den Server: hält fest, an welchem Schritt ein offener Fall hängt (files, data, login oder finish).';
comment on function public.erase_closed_account(uuid) is 'P79, nur für den Server: löscht alles, was ein geschlossenes Konto hinterlassen hat, in einer Transaktion und beliebig oft. 55000, wenn das Konto offen ist oder in einer unbekannten Spalte noch etwas steht.';
comment on function public.finish_account_erasure(uuid) is 'P79, nur für den Server: schließt den Fall ab. 55000, solange Daten, Login oder Dateien da sind.';
comment on function public.list_open_erasures() is 'P79, nur für den Server: nimmt bis zu 20 offene Fälle, deren letzter Lauf mindestens fünf Minuten her ist.';
comment on function public.list_account_files(uuid) is 'P79, nur für den Server: bis zu 1000 Dateien eines geschlossenen Kontos, je Bucket eine Liste.';
revoke execute on function public.close_my_account(uuid,boolean),public.erase_closed_account(uuid),public.finish_account_erasure(uuid),
 public.list_open_erasures(),public.list_account_files(uuid),public.note_erasure_problem(uuid,text) from public,anon,authenticated,service_role;
grant execute on function public.close_my_account(uuid,boolean) to authenticated;
grant execute on function public.erase_closed_account(uuid),public.finish_account_erasure(uuid),public.list_open_erasures(),public.list_account_files(uuid),public.note_erasure_problem(uuid,text) to service_role;

-- 6. Nachlauf ----------------------------------------------------------------------------
-- Den Login und die Dateien löscht nur die Edge Function, deshalb ruft die Datenbank sie
-- jede Stunde. Adresse und Schlüssel stehen im Vault (supabase/config.toml, [db.vault]).
-- Der Schlüssel ist der öffentliche der App: pg_net legt jeden Aufruf lesbar in seine
-- Warteschlange, und der Lauf fasst nur Konten an, die ihre Besitzer geschlossen haben.
create extension if not exists pg_cron with schema pg_catalog;
create extension if not exists pg_net with schema extensions;
-- Antwortet mit einem Wort, weil man den Lauf damit auch von Hand auslöst und prüft: sent
-- oder not set up. Lokal und in der CI ist der Vault leer, dann passiert nichts.
create function private.request_deletion_sweep() returns text language plpgsql security invoker set search_path='' as $$
declare v_address text; v_key text;
begin
 select decrypted_secret into v_address from vault.decrypted_secrets where name='project_url';
 select decrypted_secret into v_key from vault.decrypted_secrets where name='publishable_key';
 if coalesce(v_address,'')='' or coalesce(v_key,'')='' then return 'not set up'; end if;
 perform net.http_post(url:=rtrim(v_address,'/')||'/functions/v1/delete-account',body:='{"action":"sweep"}'::jsonb,
  headers:=jsonb_build_object('apikey',v_key,'content-type','application/json'),timeout_milliseconds:=60000);
 return 'sent';
end $$;
revoke execute on function private.request_deletion_sweep() from public,anon,authenticated,service_role;
select cron.schedule('delete-accounts','17 * * * *','select private.request_deletion_sweep()');
commit;
