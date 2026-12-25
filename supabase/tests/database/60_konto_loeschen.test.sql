-- Vom ersten Weg, ein Konto zu löschen, ist nichts übrig (P91, Dairen D10).
--
-- Bis 21.12.2026 stand hier der Test für delete_my_account (P14). Dairen hat
-- diesen Weg für die Produktion abgelehnt: er löschte direkt in auth.*, umging
-- über die Rolle fact_eraser fünfzehn Wächter und suchte keinen Freitext ab.
-- Weil keine der Dateien je live war, ist 20261216120000_delete_account.sql
-- leer und 20261216130000_puzzle_hints.sql ohne den Löschteil. Dieser Test
-- hält fest, dass davon nichts übrig ist und alle Wächter wieder für jeden
-- gelten. Den Weg über die Admin-API prüft 99_konto_loeschen_weg (P79).
--
-- Braucht keine Testdaten. Alles verschwindet mit dem rollback.

begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

-- 1. Keine Funktion, keine Rolle, keine Zeilenregel ----------------------------
select ok(to_regprocedure('public.delete_my_account()') is null, 'die App findet keine Löschfunktion');
select ok(to_regprocedure('private.delete_my_account()') is null, 'auch intern gibt es keine');
select ok(to_regprocedure('private.erase_auth_account()') is null, 'und nichts, das in auth löscht');
select ok(not exists (select 1 from pg_roles where rolname = 'fact_eraser'), 'die Rolle fact_eraser gibt es nicht');
select is_empty($$ select polrelid::regclass, polname from pg_policy where polname like 'erase%' $$, 'keine Zeilenregel für eine Löschrolle');
select is_empty($$ select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('app', 'private', 'public') and p.prosrc ~ '(fact_eraser|delete_my_account|erase_auth_account)' $$,
  'keine Funktion nennt den alten Weg');

-- 2. Die Wächter gelten für alle -------------------------------------------------
select is_empty($$ select tgrelid::regclass, tgname from pg_trigger where not tgisinternal and pg_get_triggerdef(oid) ~ 'fact_eraser' $$,
  'kein Trigger nimmt eine Rolle aus');
-- Die fünfzehn Wächter aus dem alten Löschweg und der für die Hinweiskäufe.
select is_empty($$ select v.tbl, v.trg from (values
    ('private.audit_log', 'audit_append_only'), ('private.command_receipts', 'receipts_append_only'), ('private.fact_revisions', 'revision_append_only'),
    ('private.reward_claims', 'reward_claim_immutable'), ('private.wallet_entries', 'wallet_journal_immutable'), ('private.progress_entries', 'progress_journal_immutable'),
    ('private.reward_sources', 'reward_sources_immutable'), ('private.reward_cause_claims', 'reward_cause_claims_immutable'),
    ('app.daily_answers', 'daily_answer_immutable'), ('app.puzzle_attempts', 'puzzle_attempt_immutable'),
    ('app.facts', 'fact_guard'), ('app.media_assets', 'media_guard'),
    ('app.daily_stories', 'daily_story_identity'), ('app.daily_story_versions', 'daily_version_freeze'), ('app.daily_schedule', 'daily_schedule_freeze'),
    ('app.puzzle_hint_purchases', 'puzzle_hint_purchase_immutable')) v(tbl, trg)
  left join pg_trigger t on t.tgrelid = v.tbl::regclass and t.tgname = v.trg
  where t.oid is null or pg_get_triggerdef(t.oid) ~ ' WHEN ' $$,
  'alle sechzehn Wächter sind da und ohne Ausnahme');

-- 3. Was nur der alte Löschweg gelockert hatte, ist wieder streng ---------------
select col_not_null('private', 'fact_revisions', 'published_by', 'eine Fassung nennt weiter, wer sie veröffentlicht hat');
select col_not_null('app', 'daily_stories', 'created_by', 'eine Tagesgeschichte nennt weiter ihre Verfasserin');
select col_not_null('app', 'daily_story_versions', 'created_by', 'ihre Fassungen auch');
select col_not_null('app', 'daily_schedule', 'planned_by', 'und der Plan, wer ihn gemacht hat');
-- Jeder Verweis auf ein Konto bleibt „on delete restrict“. Dass das Dashboard
-- keinen Login löscht, dessen Daten noch da sind (J67), prüft P79 am Trigger.
select is_empty($$ select c.conrelid::regclass, c.conname from pg_constraint c join pg_namespace n on n.oid = c.connamespace
    where c.contype = 'f' and n.nspname in ('app', 'private') and c.confrelid in ('app.profiles'::regclass, 'auth.users'::regclass)
      and c.confdeltype <> 'r' $$,
  'kein Verweis auf ein Konto löscht oder leert sich mit');

select * from finish();
rollback;
