# P126: rally with friends, stage 1, a database proposal (D42 to D45, D51)

For Dairen, 23.12.2026. **A proposal. Nothing is accepted and nothing is live.** The file is
`supabase/migrations/20261223130000_rally.sql`. Merging it to `main` applies it to production, so please merge only after
your yes. The app is finished behind the switch `rally`. Rules and cases: `nv1-rallye-faelle.md` (wins) and
`nv1-rallye.md` (sections 5 and 8). It does not depend on the comments proposal: both orders pass all 1,556 tests.

## What it adds

| Part | Content |
|---|---|
| Tables | seven `app.rally_*` for a round, `app.rally_round_results` (survives the round), `private.rally_receipts`, `private.rally_wrong_codes`, `private.rally_settings` (one row) |
| Functions for the app | `rally_preview`, `rally_open_quick`, `rally_join`, `rally_current`, `rally_get_round`, `rally_act` |
| For moderators | `rally_list_reports`, `rally_resolve_report` |
| Changed | `wallet_entries` gets `rally_result_id`, its check `wallet_claim_source_kind` is rewritten; `medal_values` gets `group_rounds` |
| On `auth.users` | a trigger that creates the profile when an anonymous account becomes a real one (E-404) |
| On `realtime.messages` | one read policy: members hear their round, nobody may send |
| Called by the account deletion (P79) | `private.rally_erase_person(user)` |
| Not called by anything yet | `private.rally_sweep()` |

After the migration everything is **off**, and guests have a second switch:
`update private.rally_settings set enabled=true;` and later `guests_allowed=true`.

Not covered yet: rounds planned for a date (stage 2, R14 and R16 to R18 on `main`). The app side is built and tested against a
simulated server, the adapter answers "none" for them. What the database would need is in `nv1-rallye.md` 5.7 to 5.10
(D104 to D115) and comes as its own proposal. That also holds for messages from the lead, so there is nothing to build here for D122: a
lead who plays counts their own team as "read" when they send one. The rule stands in 5.8, its test in
`test/features/rally/support/planned_lead_contract.dart`.

## Decisions for you

**1. D42: may guests join without an account?** This is the big one, because it touches sign-in.

| Option | Abuse | Cost |
|---|---|---|
| **A. Anonymous Supabase accounts** (built, recommended) | A script can create accounts. Supabase allows 30 an hour per address by default, and a captcha can be added. Each account gets 10 wrong codes in 10 minutes | Every guest counts as a monthly active user. We must delete them ourselves |
| B. A secret per participation, checked by every function | No limit per person, because there is no person. `anon` gets writing functions, and private Realtime channels do not work | a second kind of sign-in to maintain |
| C. Accounts only | the least | Invited friends must register in the street, and most will not |

Guessing with option A: 30 accounts, 10 codes each, 33.5 million codes. With 100 open rounds, one address needs about
1,100 hours for one hit, and the hit shows a start point and a head count, never a name. A guest can join, play and
report a name. Opening a round and coins need an account. A test walks the catalogue and fails if any other function
that signed-in people may call accepts an anonymous one. Today none does.
**If you say no**, change nothing. Guests are refused, accounts play, and Realtime works. The contract test passes that way too.
If yes, switch on anonymous sign-ins in the dashboard and in `config.toml`. The app still needs its own step (R9).

**2. D51 and D43, the form.** Recommendation: yes. Where it leaves your patterns, and why:

- **One function `rally_act` for 15 actions.** The order of the checks (receipt, member, due changes, state, role, content)
  is part of the contract, and this way it exists once. Its arguments are listed in the function comment.
- **Own receipts.** `command_receipts` needs a profile, and storing the answer would keep other people's names past the
  30 days. They hold only the outcome; a repeated call returns today's state.
- **`rally_get_round` and `rally_current` write**: a sign of life, and whatever is due. So no timer has to run each minute.
- **"Not found" is an answer, `{"found": false}`.** An exception would roll back the count of wrong codes (E-460).
- **Own reports table**, because guests may report and `content_reports` needs a profile.
- `rally_signal` runs as `postgres`, since only that role may call `realtime.send`.

**3. D55, the coins (was D45).** 20 coins, claimed by the person, once per account and day in the city's time zone. A
unique index enforces the day. The plan was a new cause in `reward_causes`. Built is a direct reference from the
journal to the paid result, with its own trigger, because a cause needs a receipt with a profile and every new cause
rewrites the same check lists. Recommendation: accept it. If you want one path for all coins, only `rally_claim` changes.

**4. D56, who runs the cleanup?** `rally_sweep()` closes forgotten rounds, deletes rounds 30 days after their end and
removes unused anonymous accounts from `auth.users`. The migration schedules nothing. Recommendation: Supabase Cron, once an
hour, before the switch goes on. Without it rounds still end on time when somebody looks, but names stay forever.

**5. D57, account deletion: answered by P79**, which is live since 24.12.2026. `erase_closed_account` calls `rally_erase_person(user)`, which
leaves the running round, passes on the lead and empties the name. The answers stay with the team. Paid results belong to the coin
journal and go with it. The step runs as `postgres`, who owns this function, so it needs no extra right.

## Realtime

Changes send only `{"version": 17}`, and the phone then reads. Measured for 8 phones, 2 teams and 8 stations: **40 signals**,
so 360 messages at most, not the 225 of the plan. The free 2 million cover about 5,500 such rounds a month, and the
200 connections cover 25 full rounds at once. Without Realtime the phone asks every 15 seconds and every rule still
holds. CI runs it that way.

The reads weigh more than the signals. A state is about 5 KB with short test questions, so such a round reads 320 times
after signals and up to 480 times as a sign of life, together **about 4 MB** at most (E-496). Please check that against the
plan's outgoing traffic. An answer "nothing new" would save about half and can be added later.

## What is risky

- **`auth.users`.** The new trigger runs on every change from anonymous to registered. If `create_profile` fails, so does
  the registration, as it already does today for a new account.
- **`wallet_claim_source_kind` and `medal_values`** are replaced. Later migrations must start from this file.
- **A round reveals solutions (E-463).** Alone, with "we are here", people can try answers without the lock of
  `submit_puzzle_answer` and then earn 10 coins there. The fix belongs to that function and to the owner's
  decision J165, so it is not in here. Decide it before the switch goes on.
- **Blocking works between host and guest only.** Two blocked players can meet in a third person's round, as the plan says.
  Telling them would reveal the block.

## What was attacked

Real parallel requests through PostgREST:

| Attack | Result |
|---|---|
| 24 people join at once | 7 get in beside the host, 17 "round full", no name twice, 0.4 s |
| 60 wrong codes at once from one person | 10 counted, 50 refused |
| one account opens 5 rounds at once | 1 |
| two answers at once, 20 rounds | always one counts, the other learns who was faster |
| two people switch rounds crosswise, 40 times, while both hosts act | no deadlock, never in two rounds |
| 20 claims at once for two rounds of one day | 20 coins |
| all four leave at once | round over, no lead left |
| read as a stranger or removed member, answer for the other team, act after the end | refused, see `99_rallye.test.sql` |
| host gone | after 3 minutes anyone may start; if the host leaves, the oldest account leads |

Under that load a read took 46 ms (median, 8 at once) and an action 16 ms, on a laptop.

## Try it in five minutes

Docker must run. If Windows blocks the ports, see "Port 54322 gesperrt" in `docs/operations/dev-setup.md`.

```
npx supabase@2.116.0 start
npx supabase@2.116.0 db reset
npx supabase@2.116.0 test db supabase/tests/database/99_rallye.test.sql
flutter test test/server_contract/server_contract.dart --name "Runde:"
```

That is 108 database tests, ten of them delete two accounts from rounds the whole way, then the 97 tests of the app's contract through the real adapter. The second part takes about
five minutes, and CI gets that much slower. With the committed `config.toml` the five guest cases are skipped; set `enable_anonymous_sign_ins = true` to see them.

Undo: the header of the migration says what to drop and which file holds the previous `medal_values`.
