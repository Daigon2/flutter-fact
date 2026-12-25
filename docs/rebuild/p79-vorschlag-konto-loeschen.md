# P79: deleting an account, as built (D10)

As of 24.12.2026. Janek decided to go ahead without waiting for a review and to take the recommendations for D74 to D79. **Built, not
live yet:** the steps are at the end. The migration is `supabase/migrations/20261223119000_account_deletion.sql`, so it goes before the
six open proposals. The contract is `p105-vertrag-konto-loeschen.md`. Doing it by hand: `docs/operations/konto-loeschen-von-hand.md`.

## How it works

0. **In the app** the person reads what goes, chooses about published stories and enters the password. That is a real new sign-in.
1. **Close.** Needs a sign-in of the last ten minutes. The account loses its name, player card and rank, and waiting stories are
   withdrawn. All sessions end and the login is locked. From here on every command and private read refuses, also with an old token.
2. **Files** the person uploaded go through the Storage API.
3. **Erase.** One transaction empties everything that points to the account. If any column with a foreign key to an account still
   holds it and is not on a list of exceptions, nothing is erased and the error names the column.
4. **Login** goes through the Admin API. **Finish** then empties the sign-in log and checks data, files and login once more.

The Edge Function `delete-account` does 1 to 4 in one call and checks its secret key before it closes anything. If a step fails it answers
202 "closed", notes the step in `account_closures.problem`, and an hourly run does the rest. Every step can be repeated.

| Data | Fate |
|---|---|
| Name, card, rank, settings, collection, saved facts, coins, points, medals, items, answers, hints | deleted, with the journals |
| Drafts, waiting, rejected and withdrawn stories | deleted |
| Published stories, left in the app (default) | stay without an author name; the submission behind them stays as an empty row |
| Published stories, removed on request | archived; text, sources, place, hints, pictures and the content of every revision are deleted. An empty number stays, because other people's finds and coins hang on it |
| Own reports, reports about the person and the log line about them, all blocks in both directions | deleted |
| Receipts and log lines | deleted; for former editors, their editorial work stays under the bare number |
| Login, sessions, files, lines in the sign-in log | deleted |
| Profile | one row: number, day of closing, a new random handle |

## Decisions

- **D74.** `append_only()` lets rows of a closed account go: only `delete`, only on nine triggers that name the account column. A revision
  can only be emptied, and only for a story its author wanted removed.
- **D75.** The foreign key from `profiles` to `auth.users` is gone. A trigger refuses to delete a login whose data is still there.
- **D76.** The database starts the hourly run itself (`pg_cron`, `pg_net`). Address and **publishable** key are in the Vault. Supabase
  suggests the secret key, but `pg_net` keeps every request readable in its queue. The run only touches accounts their owners have closed,
  so the public key is enough. Without the two values the run does nothing and says so.
- **D77.** Turn off "Write audit logs to the database". The rows of a deleted account go in any case. Still open: how long backups and
  the provider's logs live.
- **D78.** The bare number stays at published stories, and the privacy page says so.
- **D79.** A feature that stores something about a person brings `private.<name>(p_user uuid)`, **grants it to `postgres` in its own
  migration**, and adds its name in `erase_feature_data`. A command for guests checks for a closed account itself. An upload policy checks
  `is_registered()`.
- **J346.** The person chooses about published stories, off by default. The choice is stored when the account closes, so it survives an
  abort and cannot be changed afterwards.

**Why the sign-in is checked in the database.** `close_my_account` can be called without the Edge Function, so a check there would not
help. The session has to exist in `auth.sessions` and be younger than ten minutes. Refreshing a token does not change that time. The claim
`amr` would say something similar, but Supabase documents it as optional.

## What the independent review found

| Finding | Now |
|---|---|
| A token from an ended session, from before a password change or from a 200 day old session deleted the account | `42501 recent sign-in required`, tested against the real Auth service |
| The address stayed in `auth.audit_log_entries`, the number in `auth.flow_state` | emptied in the last step; if `postgres` may not, the case ends with `problem = 'sign_in_log'` |
| A secret key that does not work closed accounts and never emptied them | checked before closing |
| A faked sender was enough by e-mail | always ask at the address stored in the account |
| After a lost answer the app said "still there" and forgot | "not sure yet", it asks again after a minute and on every return |
| A closed account could sign in and hung | sessions end, sign-in says the account is being deleted |
| The hourly run said `done` even if nothing worked | `{"state":"open","open":n}` and the step per case |
| An error while cleaning the device left the app locked | caught, the next start goes on |
| After a restore, a former editor could not be closed again | `restore` takes the role along |

## Together with the open proposals

Built with all six in the order of their timestamps, `p128-bilder` as `20261223119500`. 2,451 database tests and 170 function tests are
green, but only after changes in four branches:

- **p128** needs an exception in `guard_fact_media`. Without it, a story with a picture cannot be removed and the account never empties.
- **p129f, p127, p130d** each need `grant execute … to postgres` for their erasing function. Without it **every** deletion fails.
- **p127** also has to name its files in `private.account_files`, because the server uploads them without an owner.

A new table without a decision about deletion turns `99_konto_loeschen_weg.test.sql` red. The tables of the six are already in it.

## What stays risky

- **The hosted project is not checked.** Auth, Storage and Edge Runtime were the local versions. Whether `postgres` may empty the sign-in
  log there shows with the first test account.
- **A stolen token that is still valid can set a new password** without the old one (`secure_password_change = false`) and then delete the
  account. Whoever can do that owns the account anyway.
- **Blocks against a deleted author go too.** Whoever had blocked them sees their stories again.
- **A name inside a published text stays** until someone reads it. The page for doing it by hand has the query.
- **No mail says "done".** That would need our own mail service.

## Going live

With the CLI, from an up to date `main`:

1. Set `FACT_PROJECT_URL` (`https://PROJECT.supabase.co`) and `FACT_PUBLISHABLE_KEY` as environment variables of this one shell, then
   `npx supabase@2.116.0 db push`. It applies the migration and puts both values into the Vault. **It does the second only if a migration is
   pending.** Without the variables nothing breaks, the hourly run just answers `not set up`.
2. `npx supabase@2.116.0 functions deploy delete-account --use-api --project-ref PROJECT`. It needs no secret of its own.
3. `select private.request_deletion_sweep();` has to say `sent`, and `net._http_response` 200 with `{"state":"done","open":0}`.
4. Sign up a test account in the app, publish nothing, delete it. `login_deleted_at` has to be set and `problem` empty.

In the dashboard: **Authentication**, **Audit Logs**, turn off **Write audit logs to the database**.

The app needs no further step. It asks the function whether it is ready and stays on "delete by e-mail" until it says yes.

**Undo:** `functions delete delete-account` brings the e-mail way back at once, and `select cron.unschedule('delete-accounts');` ends the
run. The migration can only be undone while no account is closed, because a deleted login leaves a profile the old foreign key would refuse.

**Try it in five minutes:**

```
npx supabase@2.116.0 start
npx supabase@2.116.0 test db supabase/tests/database/99_konto_loeschen_weg.test.sql
node --test "supabase/functions/tests/delete-account-test.ts"
flutter test test/server_contract/server_contract.dart --name "Konto löschen"
```
