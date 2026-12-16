---
id: DEC-OPEN
status: accepted
owner: architecture
scope:
  - decisions
load_when:
  - planning
  - architecture_review
---

# Open Architecture Decisions

| ID | Decision | Impact | Decide no later than | Dependencies |
|---|---|---|---|---|
| OD-001 | Guest mode and guest-to-account migration | Product, identity, sync | Before auth implementation | Product |
| OD-002 | Local database technology | Offline, migrations, performance | Before offline collection implementation | Query spike |
| OD-003 | Detailed sync protocol and outbox schema | Correctness | Before offline writes | OD-002 |
| OD-004 | Result/failure implementation | All layers | Before first production feature | Small code spike |
| OD-005 | `freezed` usage boundary | Models/build tooling | Before model standardization | Build workflow |
| OD-006 | Analytics vendor and taxonomy | Privacy/product metrics | Before beta | Consent design |
| OD-007 | Crash-reporting vendor | Operations/privacy | Before beta | Environment setup |
| OD-008 | Push provider and campaign tooling | Engagement | Before push feature | Product roadmap |
| OD-009 | Map tile and media caching | Offline/storage cost | Before downloadable tours | Map provider terms |
| OD-010 | Background sync strategy | Offline reliability | Before background sync | iOS/Android constraints |
| OD-011 | Progression economy and reward ledger | Domain correctness | Before gamification implementation | Product |
| OD-012 | Account deletion/export workflow | Compliance | Before public launch | Backend schema |
| OD-013 | Content language fallback | UX/data model | Before second language/city | Content pipeline |
| OD-014 | Universal link/app link domains | Routing/release | Before external sharing | Domain ownership |

Partial answers from 2026-12-15 (see below): OD-001 (guests discover and
collect locally, coins need an account; guest-to-account migration still open),
OD-012 (account deletion is required for v1; workflow still open), OD-013
(German and English are both base languages of every fact; fallback for
further languages still open).

## Accepted decisions, 2026-12-15

Accepted by Janek on 2026-12-15. The working copy with context is
`docs/rebuild/queue.md`, section "Entscheidungen vom 15.12.2026". The labels
E1 to E8 are those of the queue. **They are not entries of the findings
register E-01 to E-83 in `REBUILD_STATUS.md`**; cite them as "E1 (15.12.2026)"
to avoid the clash.

| ID | Decision | Consequence |
|---|---|---|
| E1 | Server first: connect existing features to Dairen's RPCs before building new screens. | Queue packages P06 to P11 come before new UI. |
| E2 | Proximity: 150 m stays the "nearby" hint; a fact is collected from 50 m and at GPS accuracy of 30 m or better, as the server checks. The app shows the remaining distance. | `collect_fact` is the rule; the client only displays it. |
| E3 | Version 1 ships without group hunt, teams, tours, AI guide, comments, ratings and rally. They stay in the plan, after v1. | Steps 40 to 44 and the tour, AI and comment parts are marked "nach v1" in `docs/rebuild/steps.md`. |
| E4 | **Changed 2026-12-16 by Janek:** test data may live in production, as a removable test city. No separate test project. | Package P45 in `docs/rebuild/queue.md`; must be removed before store release |
| E5 | Docker Desktop on Janek's machine; migrations are tested locally. | `supabase db reset` and `supabase test db` before every database PR. |
| E6 | Janek merges every PR himself; Dairen reviews when needed. | Replaces the rule "Grün heißt hochladen" from 28.08.2026 (merge to `main` without asking). |
| E7 | Documentation rebuild: short HANDOFF, plan as a table, history in an archive. | `HANDOFF.md`, `docs/rebuild/steps.md`, `docs/protocol/`. |
| E8 | German and English are both base languages of every fact. | Queue package P16: publishing requires de **and** en. |
| R2-1 | Guests may discover and collect locally; coins only with an account (schema semantics). | Partial answer to OD-001. |
| R2-2 | A username is set once, as in the schema. | Queue package P06. |
| R2-3 | Photo puzzles are not in v1. | Affects steps 28 and 50. |
| R2-4 | Account deletion is mandatory for v1. | Queue package P14; partial answer to OD-012. |

Rows R2-1 to R2-4 are "Runde 2" in the queue, accepted on the same day as
recommended.

## Decision policy

An open decision becomes an ADR when it:

- adds or replaces a framework;
- changes persistence or synchronization semantics;
- affects multiple features;
- changes security/privacy behavior;
- changes a public route or backend contract;
- creates a long-lived constraint.
