# P79: deleting an account, a proposal (D10)

For Dairen, 24.12.2026. **A proposal. Nothing is accepted and nothing is live.** Merging it to `main` applies
`supabase/migrations/20261223180000_account_deletion.sql` to production, so please merge only after your yes. The app stays on
"delete by e-mail" until `inAppAccountDeletionLive` is true, and even then it first asks the server whether it can. The contract is
`p105-vertrag-konto-loeschen.md`. Deletion without the app, in small steps: `docs/operations/konto-loeschen-von-hand.md`.

## How it works

1. **Close.** The account loses its name, player card and rank, and waiting stories are withdrawn. From here on every command and
   private read refuses, also with an old token.
2. **Files** the person uploaded go through the Storage API.
3. **Erase.** One transaction empties everything that points to the account. If any column with a foreign key to an account still
   holds it and is not on a list of 16 exceptions, nothing is erased and the error names the column.
4. **Login** goes through the Admin API. **Finish** then checks data, files and login once more.

The Edge Function `delete-account` does all four in one call, 0.14 seconds locally. If a step fails it answers 202 "closed", and an
hourly run does the rest. Every step can be repeated.

| Data | Fate |
|---|---|
| Name, card, rank, settings, collection, saved facts, coins, points, medals, items, answers, hints | deleted, with the journals |
| Drafts, waiting, rejected and withdrawn stories | deleted |
| Published stories | stay without an author name; the submission behind them stays as an empty row |
| Own reports, reports about the person and the log line about them, all blocks in both directions | deleted |
| Receipts and log lines | deleted; for former editors, their editorial work stays under the bare number |
| Login, sessions, files | deleted |
| Profile | one row: number, day of closing, a new random handle |

## Your four questions from the contract

**D74. May `append_only()` let rows of a closed account go?** Recommendation: yes. Only `delete`, only on ten triggers that name the
account column. `fact_revisions` and the configuration tables stay strict. *If no:* journals, answers and receipts stay under the
number, and the privacy page has to say so.

**D75. May the foreign key from `profiles` to `auth.users` go?** Recommendation: yes. A new trigger refuses to delete a login whose
data is still there, also from the dashboard. *If no:* the login cannot be deleted, only overwritten.

**D76. Who runs the hourly job, and where does the list for restores live?** Recommendation: Supabase Cron with the publishable key,
as in #125, because the run only touches accounts their owners have closed. Supabase now suggests the secret key from the Vault, but
`pg_net` would keep it readable in its queue. The list is one query, stored next to the nightly dump (J73).

**D77. How long do backups and logs live?** The privacy page needs the numbers. One finding: after a deletion the address was still in
**four rows of `auth.audit_log_entries`**, and we promise the opposite. Recommendation: turn off "Write audit logs to the database"
under Authentication, Audit Logs, and decide about the rows already there.

## New ones

**D78. Is the bare account number acceptable at published stories?** Their first revision points to the submission and cannot change,
so number and row stay. Nothing leads from the number to a person. Recommendation: yes, and the privacy page says it. *If no:*
revisions need an exception too.

**D79. Three rules for the other proposals.** Recommendation: yes to all.
- A feature that stores something about a person brings `private.<name>(p_user uuid)`, lets `postgres` execute it, and adds its name in
  `erase_feature_data`. The names from #119, #121, #125 and #126 are in there.
- A command that guests may use checks for a closed account itself. **#121 does not:** see below.
- An upload policy checks `is_registered()`. Without it, an old token could still upload in a test. #125 checks it.

## Where the contract was wrong

- Approved submissions cannot be deleted (see D78). An editor's receipts and reward sources carry **other people's** coins, so they stay.
- A decision about a reported player keeps that player's number inside `audit_log.changes`, where no foreign key shows it.
- A command checked just before closing could write after erasing. `command_begin` and `close_account` now share a lock per account.
- A story already submitted could still have been approved after closing. The guard for names refused to remove one.
- According to Supabase's documentation, a user who owns files cannot be deleted. Locally it worked and left the files, so they go first.
- Errors are `{"error": …}` like in the other functions, not `{"code": …}`. `close_account_for` became `private.close_account`, only for the
  SQL editor, with a date instead of a reason, so no address can slip in. The data export (section 6) is not in here.

## Together with the six open proposals

Tried with #124, #119, #127, #121, #125, #126 and then this one: 2,394 database tests, 168 function tests and 196 contract tests are green,
with **two lines changed elsewhere**.

- **#121**, `private.rally_actor`: a closed account counts as a guest there and could still join a round. Add to the condition
  `or exists(select 1 from app.profiles p where p.id=private.request_actor() and to_jsonb(p)->>'closed_at' is not null)`.
- **#126**, `99_ortsfragen.test.sql`, I14: the test also has to set `show_in_rankings = false`, because a closed profile is always hidden.

Merge conflicts: only `00_katalog.test.sql`, `config.toml` and `server_contract.dart`, each a list. A new table without a decision about
deletion turns `99_konto_loeschen_weg.test.sql` red. The tables of the six are already in it.

## What was attacked

107 database tests compare every row before and after. 33 of 34 deliberate defects were caught; the last one changes nothing, a foreign
key already refuses it. Two sessions at once: close twice, erase twice, two runs, a command, an approval and a block against closing. With
the locks nothing was left over, without them a saved fact was. Through the real Auth service: three deletions at once, old token, refresh,
sign-in, a forced crash, the same address signing up again.

## What is risky

- **Not checked: the hosted project.** Auth, Storage and Edge Runtime were the local versions.
- **Blocks against a deleted author go too**, as we promise. Whoever had blocked them sees their stories again.
- **A name inside a published text stays** until someone reads it. The page for doing it by hand has the query.

## Before it goes live, by hand

1. Merge, then `supabase functions deploy delete-account`. It needs no secret of its own, the platform provides the keys.
2. Turn off the audit log in the database (D77).
3. Create the job, with the address and publishable key of the project:

```sql
create extension if not exists pg_cron; create extension if not exists pg_net;
select cron.schedule('delete-accounts', '17 * * * *', $$ select net.http_post(
  url := 'https://PROJECT.supabase.co/functions/v1/delete-account', body := '{"action":"sweep"}'::jsonb, timeout_milliseconds := 60000,
  headers := '{"apikey":"PUBLISHABLE_KEY","content-type":"application/json"}'::jsonb) $$);
```

4. Delete one test account in the live project. Then set `inAppAccountDeletionLive` to true and publish the legal pages.

**Undo:** set the switch to false and remove the job with `cron.unschedule('delete-accounts')`; the e-mail way is back. The migration
can only be undone while no account is closed, because a deleted login leaves a profile the old foreign key would refuse.

**Try it in five minutes:**

```
npx supabase@2.116.0 start
npx supabase@2.116.0 test db supabase/tests/database/99_konto_loeschen_weg.test.sql
node --test "supabase/functions/tests/delete-account-test.ts"
flutter test test/server_contract/server_contract.dart --name "Konto löschen"
```
