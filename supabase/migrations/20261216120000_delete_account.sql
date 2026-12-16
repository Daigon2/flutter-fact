begin;
-- 016 (P14): Konto löschen, ausgelöst vom Konto selbst. Tabellenverzeichnis,
-- Vertrag und offene Fragen: docs/rebuild/p14-konto-loeschen.md.
--
-- Alle Verweise auf ein Konto stehen auf „on delete restrict“ und bleiben so:
-- eine neue Tabelle, die hier fehlt, lässt das Löschen scheitern, statt Daten
-- still liegen zu lassen. 60_konto_loeschen.test.sql findet sie vorher.

-- Die einzige Ausnahme von „nur anhängen“ ist diese Rolle. Sie besitzt genau
-- eine Funktion, und ihre Zeilenregeln lassen nur das Konto aus dem Token zu.
create role fact_eraser nologin noinherit nobypassrls;
grant fact_eraser to postgres with set true;
grant fact_eraser to postgres with inherit false;
grant usage on schema app,private to fact_eraser;
set local role fact_runtime;
grant execute on function private.request_claims(),private.request_actor() to fact_eraser,postgres;
reset role;

-- Inhalte überleben ihr Konto. Diese Spalten waren Pflicht, weil ein Konto nie
-- verschwand; leer heißt ab jetzt „Konto gelöscht“.
alter table private.fact_revisions alter column published_by drop not null;
alter table app.daily_stories alter column created_by drop not null;
alter table app.daily_story_versions alter column created_by drop not null;
alter table app.daily_schedule alter column planned_by drop not null;
alter table app.fact_submissions drop constraint fact_submissions_check1;
alter table app.fact_submissions add constraint submission_review_state check(
 (state in ('approved','rejected') and reviewed_at is not null) or
 (state not in ('approved','rejected') and reviewer_id is null and reviewed_at is null));

-- Ohne diese drei liest das Löschen jeder Quittung, jedes Anlasses und jeder
-- Einreichung die ganze Tabelle, um den Fremdschlüssel zu prüfen.
create index reward_source_command_fk on private.reward_sources(command_actor,command_operation);
create index reward_cause_claim_source_fk on private.reward_cause_claims(cause_code,source_id);
create index reward_source_submission_fk on private.reward_sources(submission_id) where submission_id is not null;

-- Die Wächter bleiben wortgleich und gelten für alle außer der Löschrolle.
-- current_user im WHEN ist die Rolle der Anweisung, auch wenn der Wächter
-- selbst unter einer anderen läuft.
do $$ declare r record; def text; fn regprocedure; lent boolean; begin
 for r in select * from (values
  ('private.audit_log','audit_append_only'),('private.command_receipts','receipts_append_only'),('private.fact_revisions','revision_append_only'),
  ('private.reward_claims','reward_claim_immutable'),('private.wallet_entries','wallet_journal_immutable'),('private.progress_entries','progress_journal_immutable'),
  ('private.reward_sources','reward_sources_immutable'),('private.reward_cause_claims','reward_cause_claims_immutable'),
  ('app.daily_answers','daily_answer_immutable'),('app.puzzle_attempts','puzzle_attempt_immutable'),
  ('app.facts','fact_guard'),('app.media_assets','media_guard'),
  ('app.daily_stories','daily_story_identity'),('app.daily_story_versions','daily_version_freeze'),('app.daily_schedule','daily_schedule_freeze')
 ) v(tbl,trg) loop
  select pg_get_triggerdef(oid),tgfoid into strict def,fn from pg_trigger where tgrelid=r.tbl::regclass and tgname=r.trg;
  if def not like '% FOR EACH ROW EXECUTE FUNCTION %' then raise exception 'unexpected trigger %: %',r.trg,def; end if;
  -- Einen Trigger legt nur an, wer seine Funktion ausführen darf. Manche gehören
  -- fact_runtime; das Recht wird nur für diese eine Anweisung geliehen.
  lent:=not has_function_privilege(fn,'execute');
  if lent then set local role fact_runtime; execute format('grant execute on function %s to postgres',fn); reset role; end if;
  execute regexp_replace(replace(def,' FOR EACH ROW EXECUTE ',' FOR EACH ROW WHEN (current_user<>''fact_eraser'') EXECUTE '),'^CREATE TRIGGER','CREATE OR REPLACE TRIGGER');
  if lent then set local role fact_runtime; execute format('revoke execute on function %s from postgres',fn); reset role; end if;
 end loop;
end $$;

-- Was dem Konto gehört, wird gelöscht.
do $$ declare r record; begin
 for r in select * from (values
  ('app.profiles','id'),('app.account_preferences','user_id'),('private.user_roles','user_id'),('private.audit_log','actor_id'),('private.command_receipts','actor_id'),
  ('app.fact_submissions','author_id'),('app.media_assets','owner_id'),('app.collected_facts','user_id'),('app.saved_facts','user_id'),
  ('private.reward_claims','user_id'),('private.wallet_entries','user_id'),('private.progress_entries','user_id'),('app.wallet_balances','user_id'),('app.progress_totals','user_id'),
  ('private.reward_sources','command_actor'),('private.reward_cause_claims','user_id'),
  ('app.user_cosmetic_items','user_id'),('app.player_customizations','user_id'),('app.user_equipment','user_id'),('app.user_medals','user_id'),('app.user_medal_showcase','user_id'),
  ('app.daily_account_settings','user_id'),('app.daily_answers','user_id'),('app.puzzle_attempts','user_id')
 ) v(tbl,owner_column) loop
  execute format('grant select(%I),delete on %s to fact_eraser',r.owner_column,r.tbl);
  execute format('create policy erase_own on %s for delete to fact_eraser using(%I=(select private.request_actor()))',r.tbl,r.owner_column);
 end loop;
end $$;
-- Was bleiben muss, verliert nur den Verweis: die Spalte darf geleert, nie
-- umgeschrieben werden.
do $$ declare r record; begin
 for r in select * from (values
  ('app.facts','author_id'),('app.fact_submissions','reviewer_id'),('app.media_assets','owner_id'),('private.user_roles','granted_by'),('private.audit_log','actor_id'),
  ('app.daily_stories','created_by'),('app.daily_story_versions','created_by'),('app.daily_schedule','planned_by')
 ) v(tbl,reference_column) loop
  execute format('grant select(%I),update(%I) on %s to fact_eraser',r.reference_column,r.reference_column,r.tbl);
  execute format('create policy erase_reference on %s for update to fact_eraser using(%I=(select private.request_actor())) with check(%I is null)',r.tbl,r.reference_column,r.reference_column);
 end loop;
end $$;
-- Lesen darf die Rolle die Zeilen, die sie sucht. Für geleerte Verweise verlangt
-- Postgres, dass auch die neue Zeile lesbar ist, deshalb ohne Einschränkung;
-- die Spaltenrechte begrenzen, was sie sieht.
do $$ declare t regclass; begin
 for t in select distinct polrelid::regclass from pg_policy where polname in ('erase_own','erase_reference') loop
  execute format('create policy erase_read on %s for select to fact_eraser using(true)',t);
 end loop;
end $$;
grant select(id) on app.facts,app.fact_submissions,app.media_assets to fact_eraser;
grant select(revoked_at) on private.user_roles to fact_eraser;
grant select(action) on private.audit_log to fact_eraser;
grant select(media_id) on app.fact_media to fact_eraser;
create policy erase_read on app.fact_media for select to fact_eraser using(true);
-- SELECT FOR UPDATE braucht ein UPDATE-Recht; ändern lässt die Policy nichts.
grant update(id) on app.profiles to fact_eraser;
create policy erase_lock on app.profiles for update to fact_eraser using(id=(select private.request_actor())) with check(false);
-- Eine Fassung nennt das Konto bis zu dreimal: wer veröffentlicht hat, die
-- Einreichung und im Abzug den Verfasser.
grant select(fact_id,submission_id,published_by,snapshot),update(submission_id,published_by,snapshot) on private.fact_revisions to fact_eraser;
create policy erase_read on private.fact_revisions for select to fact_eraser using(true);
create policy erase_reference on private.fact_revisions for update to fact_eraser using(
 published_by=(select private.request_actor()) or
 exists(select 1 from app.fact_submissions s where s.id=submission_id and s.author_id=(select private.request_actor())) or
 exists(select 1 from app.facts f where f.id=fact_id and f.author_id=(select private.request_actor()))
) with check(published_by is distinct from (select private.request_actor()) and snapshot->'fact'->>'author_id' is distinct from (select private.request_actor())::text);

-- auth gehört Supabase. Nur postgres darf dort löschen und kann das Recht nicht
-- weitergeben, deshalb läuft dieser Teil als eigener, kleiner Schritt unter
-- postgres. Aufrufen darf ihn nur die Löschrolle. Sitzungen, Identitäten,
-- Einmalcodes und MFA hängen mit „on delete cascade“ an auth.users.
do $$ declare t text; begin
 foreach t in array array['auth.users','auth.refresh_tokens','auth.flow_state','auth.audit_log_entries'] loop
  if not (has_table_privilege(current_user,t,'select') and has_table_privilege(current_user,t,'delete')) then raise exception 'account deletion needs select and delete on %',t; end if;
 end loop;
 if current_user<>'postgres' then raise exception 'account deletion must be owned by postgres'; end if;
end $$;
create function private.erase_auth_account() returns boolean language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor();
begin
 if actor is null then raise exception using errcode='42501',message='registered account required'; end if;
 -- Dateien löscht nur die Storage-API; eine Zeile hier zu löschen ließe die
 -- Datei liegen. Heute gibt es keinen Speicher (Frage D10).
 if exists(select 1 from storage.objects where owner_id=actor::text) then raise exception using errcode='0A000',message='account owns stored files'; end if;
 delete from auth.audit_log_entries where payload->>'actor_id'=actor::text or payload->'traits'->>'user_id'=actor::text;
 delete from auth.flow_state where user_id=actor;
 delete from auth.refresh_tokens where user_id=actor::text;
 delete from auth.users where id=actor;
 return found;
end $$;
revoke execute on function private.erase_auth_account() from public,anon,authenticated,service_role,fact_runtime;
grant execute on function private.erase_auth_account() to fact_eraser;

-- Keine operation_id und keine Quittung: die Quittung wäre selbst ein Rest des
-- Kontos. Wiederholbar ist der Aufruf trotzdem, denn ein gelöschtes Konto ist
-- schon der gewünschte Zustand.
create function private.delete_my_account() returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=private.request_actor(); had_profile boolean; had_login boolean;
begin
 if actor is null or coalesce((private.request_claims()->>'is_anonymous')::boolean,false) then raise exception using errcode='42501',message='registered account required'; end if;
 -- Wartet auf laufende Aufrufe des Kontos und hält neue auf: jede neue Zeile
 -- braucht für ihren Fremdschlüssel genau diese Profilzeile.
 perform 1 from app.profiles where id=actor for update;
 had_profile:=found;
 if had_profile then
  if exists(select 1 from private.user_roles where user_id=actor and revoked_at is null) then raise exception using errcode='55000',message='active role must be revoked before account deletion'; end if;
  -- Veröffentlichtes und Redaktionsarbeit bleiben, ohne Person.
  update private.fact_revisions r set
   published_by=nullif(r.published_by,actor),
   submission_id=case when exists(select 1 from app.fact_submissions s where s.id=r.submission_id and s.author_id=actor) then null else r.submission_id end,
   snapshot=case when r.snapshot->'fact'->>'author_id'=actor::text then jsonb_set(r.snapshot,'{fact,author_id}','null') else r.snapshot end
  where r.published_by=actor or r.submission_id in (select s.id from app.fact_submissions s where s.author_id=actor) or r.fact_id in (select f.id from app.facts f where f.author_id=actor);
  update app.facts set author_id=null where author_id=actor;
  update app.daily_stories set created_by=null where created_by=actor;
  update app.daily_story_versions set created_by=null where created_by=actor;
  update app.daily_schedule set planned_by=null where planned_by=actor;
  update app.media_assets m set owner_id=null where m.owner_id=actor and exists(select 1 from app.fact_media fm where fm.media_id=m.id);
  update app.fact_submissions set reviewer_id=null where reviewer_id=actor;
  update private.user_roles set granted_by=null where granted_by=actor;
  -- Redaktionshandlungen bleiben nachvollziehbar, alles übrige geht.
  update private.audit_log set actor_id=null where actor_id=actor and action in ('approve','reject','publish','save_draft','daily_draft','daily_publish','daily_plan');
  delete from private.audit_log where actor_id=actor;
  -- Kinder vor Eltern.
  delete from app.user_equipment where user_id=actor;
  delete from app.user_cosmetic_items where user_id=actor;
  delete from app.user_medal_showcase where user_id=actor;
  delete from app.user_medals where user_id=actor;
  delete from app.player_customizations where user_id=actor;
  delete from app.wallet_balances where user_id=actor;
  delete from app.progress_totals where user_id=actor;
  delete from private.wallet_entries where user_id=actor;
  delete from private.progress_entries where user_id=actor;
  delete from private.reward_claims where user_id=actor;
  delete from private.reward_cause_claims where user_id=actor;
  delete from private.reward_sources where command_actor=actor;
  delete from app.puzzle_attempts where user_id=actor;
  delete from app.daily_answers where user_id=actor;
  delete from app.daily_account_settings where user_id=actor;
  delete from app.collected_facts where user_id=actor;
  delete from app.saved_facts where user_id=actor;
  delete from app.fact_submissions where author_id=actor;
  delete from app.media_assets where owner_id=actor;
  delete from private.command_receipts where actor_id=actor;
  delete from private.user_roles where user_id=actor;
  delete from app.account_preferences where user_id=actor;
  delete from app.profiles where id=actor;
 end if;
 had_login:=private.erase_auth_account();
 return jsonb_build_object('api_version',1,'server_time',clock_timestamp(),'data',jsonb_build_object('deleted',true,'already_deleted',not (had_profile or had_login)));
end $$;
create function public.delete_my_account() returns jsonb language sql security invoker set search_path='' as $$ select private.delete_my_account() $$;
comment on function public.delete_my_account() is 'Vertrag zur App: löscht das Konto aus dem Token, endgültig. 42501 ohne Konto, 55000 solange eine Rolle aktiv ist, 0A000 bei eigenen Dateien. Wiederholen ist harmlos.';
revoke execute on function private.delete_my_account(),public.delete_my_account() from public,anon,authenticated,service_role;
grant execute on function private.delete_my_account(),public.delete_my_account() to authenticated;
grant create on schema private to fact_eraser;
alter function private.delete_my_account() owner to fact_eraser;
revoke create on schema private from fact_eraser;
commit;
