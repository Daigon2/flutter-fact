---
id: ADR-011
status: accepted
owner: architecture
scope:
  - decision
  - backend
load_when:
  - relevant_decision
  - implementation
  - review
  - migration
---

# ADR-011: The Backend Follows Dairen's Schema, and Changes Only Through Git

Status: **Accepted**
Date: 2026-12-15
Accepted by: Janek (owner), on the basis of the schema designed and deployed by
Maestro Dairen

Supersedes [ADR-010](ADR-010-database-rebuild-in-repository.md), which was
never accepted. Amends ADR-001 only in where its rule "schema changes are
versioned migrations" is enforced; ADR-001 itself stands.

## Context

ADR-010 (2026-09-03) proposed rebuilding the database in this repository from
eight migrations written here, checked by a catalogue script
`supabase/tests/zusicherungen.sql` running as "Gate 5c". It stayed `proposed`.

What happened instead, verified on 2026-12-15:

- **Maestro Dairen rebuilt the database himself** on 21.–23.10.2026 in the
  Supabase project `ulnhwlynoecztcykbqtj` and extended it on 09.–12.12.2026.
- **Twelve migrations** under `supabase/migrations/` (from
  `20261021225153_foundation.sql` to `20261212084716_my_submissions_read.sql`)
  match the live database byte for byte. The comparison was an md5 checksum per
  migration against the live migration history, read-only.
- **The schema has a different shape from ADR-010's.** Data lives in the
  schemas `app` and `private` (puzzle solutions, journals, roles). The role
  `fact_runtime` (`nologin noinherit nobypassrls`) is the identity under which
  server functions touch data. `public` holds no tables: only the views
  `facts`, `profiles`, `saved_facts`, `collected_facts`, `wallet_balance`,
  `progress_totals` (all `security_invoker = true`) and RPCs such as
  `collect_fact`, `record_offline_collection`, `set_saved`,
  `get_fact_puzzles`, `get_leaderboard`, `check_username`, `set_username`,
  `set_account_preferences`.
- **The live database is intentionally empty.** Facts are regenerated later by
  Janek; nothing from the old PWA project is migrated.
- **The September schema and ADR-010's approach were dropped** when the
  September branch was merged on 2026-12-15 (`f978c84`). The client work of that
  branch (steps 18, 20, 22, 25, 26, 31, 45 to 47) was kept.
- **One repository file did not build from zero** on 2026-12-15 (`revoke … to`
  instead of `from` in `discovery_rewards`), and nobody had noticed, because
  nothing applied the migrations to an empty database. This is the measured
  reason for the gate below.

The open question was therefore no longer "which schema", but who owns it and
how it may change.

## Decision

1. **The schema follows Dairen's design.** `app` and `private` hold data,
   `fact_runtime` runs server logic, `public` is the client contract. New work
   extends this design and does not reintroduce ADR-010's tables, ledger shape
   or naming.

2. **`public` is the versioned client contract.** The Flutter app reads and
   writes only through views and RPCs in `public`. Their names, columns,
   parameters and error codes are a public contract in the sense of
   `docs/ai/escalation.md`: an incompatible change needs approval and a
   matching client change in the same release.

3. **Database changes happen only as migration files in Git.** A change is a
   new file in `supabase/migrations/`, reviewed in a pull request to `main`.
   Janek merges (decision E6, 2026-12-15). Nobody writes to the live database
   directly; the Supabase MCP connection is used read-only. Claude may write
   migrations on top of Dairen's schema, each with pgTAP tests in the same PR.

4. **Every pull request proves the schema in CI.** The job `schema` in
   `.github/workflows/gates.yml`:
   - **Gate 5:** `supabase db start` applies all migrations to an empty
     database;
   - **Gate 5b:** `supabase db lint --level warning` over the result;
   - **Gate 5c:** `supabase test db` runs the pgTAP tests in
     `supabase/tests/database/`.
   The CLI is pinned (`supabase@2.116.0`) so CI and local runs use the same
   tool. Locally the same commands run against Docker Desktop.

5. **Drift between repository and live database will be checked
   (planned, not built).** The intended check compares the migration files
   against the live `supabase_migrations.schema_migrations` table. Until it
   exists, drift is caught only by a manual read-only comparison like the one
   on 2026-12-15.

## Consequences

**Good.**

- The state of the database is readable from the repository and rebuilt from
  zero on every pull request. ADR-001's rule about versioned migrations is
  enforced by a machine for the first time.
- The client has exactly one backend contract to bind to, and it is small.
- Rewards, collection radius and GPS accuracy are checked by the server
  (`collect_fact`), which matches `docs/engineering/security.md` and the
  answers to E-19 and E-49.

**Costs and open points, stated plainly.**

- **The client does not use the contract yet.** Thirty-five steps are marked
  done, but collecting, saving and coins are local only. Decision E1 puts
  wiring these to the RPCs before any new screens (`docs/rebuild/queue.md`,
  P06 to P11).
- **The contract has gaps the client needs:** no public city list, no puzzle
  answer evaluation, no hint purchase, no medal awarding, no account deletion,
  no storage for creator photos. Each becomes a migration with pgTAP on this
  schema (queue P12 to P16, P23, P24), not a workaround in the client.
- **The pgTAP suite is thin.** `00_katalog.test.sql` checks six catalogue
  properties. Behavioural assertions (rights, `collect_fact`, idempotency,
  private solutions, leaderboard, username, daily, editorial) are package P04.
- **Whether a merged migration deploys itself is unknown.** The Supabase
  GitHub integration is connected to `Daigon2/flutter-fact`; which project and
  whether "deploy to production" is enabled is question D2 in
  `docs/rebuild/fragen.md`. Until answered, every database PR is treated as if
  merging deploys it live.
- **Test data needs its own project** (decision E4). Until Dairen restarts
  "FACT disposable database tests" (question D1), the fallback is a removable
  test city in production.
- **Historical documents describe a different schema.** ADR-010,
  `docs/handover/dairen-schema-2026-09-03.md` and
  `docs/operations/supabase-migrations/` carry a banner saying so. The findings
  register E-xx in `REBUILD_STATUS.md` still describes the old PWA backend
  correctly; it does not describe this schema.

## Rules

- No table in `public`. New data goes to `app` or `private`, exposed through a
  view or RPC in `public`.
- No `SECURITY DEFINER` function in `public` (asserted by
  `00_katalog.test.sql`).
- `anon` executes exactly the functions on the allow-list in
  `00_katalog.test.sql`. Widening it means editing that list in the same PR.
- Every migration PR adds or updates pgTAP tests and runs
  `supabase db reset` and `supabase test db` locally before CI.
- Never apply SQL to the live project outside a merged migration.

## Review triggers

- Dairen changes the schema outside this repository, or the drift check finds a
  difference.
- The GitHub integration turns out to deploy `main` automatically (D2), which
  changes how database PRs are staged.
- A client feature cannot be expressed through `public` views and RPCs without
  exposing a table.
- The old PWA project is retired or re-pointed, which changes which backend the
  findings register refers to.
