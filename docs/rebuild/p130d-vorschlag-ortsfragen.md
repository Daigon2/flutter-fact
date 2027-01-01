# P130d: questions about a place to an AI, a database proposal (D49)

For Dairen, 24.12.2026. **A proposal. Nothing is accepted and nothing is live.** The file is
`supabase/migrations/20261223160000_place_questions.sql`. Merging it to `main` applies it to production, so please merge only
after your yes. After that it is still off: `enabled` is false, there is no text to answer from, the Edge Function `ask-place`
has no key, and the app hides the feature behind its own switch. Rules and cases: `nv1-kommentare-und-guide.md`, sections 4, 5
and 11, and group I in `nv1-kommentare-faelle.md`. No existing table or database function changes.

**Brought up to date on 25.12.2026.** The fix for `ask-place`, which did not start (E-578), is on `main` by now, so this branch only
holds the database part. It also fits the account deletion (P79), which is live since 24.12.2026.

## How it works

1. **We write a place sheet** per fact and language: checked background text with sources. Editors save and publish it.
2. **A person agrees** to sending questions to the provider. Every agreement is a row with version, start and end.
3. **`begin`** checks everything, reserves one question and the highest possible price, and hands texts to the Edge Function.
4. **The Edge Function** asks the AI and keeps only sentences that quote our text.
5. **`finish`** books the real price. Only an answer costs the person a question. No answer, an error or a lost connection does not.

Five questions a week are free, from Monday 00:00 Europe/Berlin. A pack of five costs 300 coins, at most two a week.

| Part | Content |
|---|---|
| Tables | `private.place_sheets`, `place_questions`, `place_question_attempts`, `place_question_purchases`, `place_question_settings`, `place_answer_reports`, and `app.account_consents` |
| For the app | `get_place_question_status` (guests too), `set_consent`, `buy_place_questions`, `report_place_answer` |
| Only for `ask-place` | `begin_place_question`, `finish_place_question` |
| For editors | `save_editor_place_sheet`, `publish_place_sheet`, `get_editor_place_sheets` |
| For moderators | `list_place_answer_reports`, `decide_place_answer_report`, `get_place_question_health` |
| Called by the account deletion (P79) | `private.erase_account_place_questions(user)` |
| Not called by anything yet | `private.forget_old_place_questions(time)`, `private.retire_place_questions(reason, operation)` |

## Decisions for you

**1. D49: accept these tables and functions?** Recommendation: yes. The numbers are one row in the settings table and can change
without a migration: 2 dollars a day, 20 dollars a month, 10 attempts an hour, 20 a day (the last two are in the code).

**2. D63: who may turn it on, and with what in front of it?** Recommendation: you set `ANTHROPIC_API_KEY` as a function secret in
its own workspace at the provider, with a spending limit of 20 dollars there too. Our budget counts what the provider reports. A
second lock outside our code catches our own mistakes. `ASK_PLACE_FIXED_ANSWER` must never be set in production: with it every
answer is a fixed test sentence.

**3. D64: cleanup.** The cleanup runs with every question. If nobody asks for a long time, nothing runs, so it should also be a line
in the scheduled run from D48 and D61. Recommendation: yes. The other half of this question, account deletion, is answered by P79:
`erase_closed_account` calls `private.erase_account_place_questions(user)`, which removes questions, purchases, agreements and
reports. If the person also takes their published stories along, the place sheets of those stories go too. The prices stay, without a
link to the person, otherwise deleting accounts would refill the budget. The step runs as `postgres`, so this migration grants it the
function. Without that line every account deletion fails, with or without questions (E-968).

## Where it leaves the plan and your patterns

- **No table for the balance.** The plan had one next to the purchases. Two numbers for the same thing can only disagree. The balance is
  now the sum of `questions_left`.
- **Editor functions for the sheets.** The plan had only the table, so a sheet could only have come in with full rights, unchecked.
  They refuse invisible characters, because an order to the AI could hide in them.
- **A sheet names its sources itself** instead of pointing to `fact_sources`. It may use more than the fact lists, and a corrected
  fact gets new source ids.
- **Cleanup for everybody, not only for the person asking.** With the plan's version, rows of people who never come back would stay forever.
- **A report withdraws exactly the sheet that answered.** If it was corrected in the meantime, it stays.
- `service_role` gets `usage` on `private`, as in the other proposals (D59 there), and can execute two functions in it.
- `closed_at` from P105 is read in a way that works before and after that migration.
- **Texts of the community never reach the AI.** `begin` leaves them out, so the Edge Function cannot forget it.
- The text of a question or answer is stored only in a report. No other table, receipt or log holds it or its checksum: a short
  question could be guessed from that.

| Data | Kept for |
|---|---|
| who asked about which fact when, without text | 60 days |
| price and tokens per attempt, without account | 13 months |
| question and answer in a report | 6 months after the decision, at most 12 |
| purchases that are used up | 60 days |
| agreements | until the account is deleted |

## Cost and traffic

Prices of Haiku 5.5: 0.10 dollars per million input tokens, 0.50 for output. An attempt costs at most 0.155 cents and usually about
0.06. **20 dollars are at least 12,900 attempts.** 1,000 people with three questions a week cost 8 to 20 dollars a month. When the
budget is gone, the feature says "paused" to everybody until the next day or month. For the phone, a question is
one request with a few kilobytes back. The status is one small request per opened fact page.

If a request ever had more than 8,000 input tokens, its price would be above the reserved one. It is booked as it was, and
`get_place_question_health` shows the highest number. Sheets and stories are limited to 16,000 characters together to prevent it.

## What was attacked

236 database tests, 163 tests of the Edge Functions, and `ask-place` itself on a local stack with a fixed answer. **No AI was
asked, there was no key and no cost.** 73 of 74 deliberate defects in the migration were caught. The last one changes nothing, because an
existing trigger already refuses what it would let through.

| At the same moment | With locks | Same code without locks |
|---|---|---|
| last question from two phones | 1 reserved | 2 |
| two attempts when one is left in the hour | 10 | 11 |
| 12 people, budget for 3 | 3 accepted, 0.47 cents | 12 accepted, 1.86 cents |
| three purchases, two allowed | 2 packs | 3 |
| same id twice, two people with one id, `finish` twice, two reports | counted once | counted once |
| shutdown while the provider blocks us | no deadlock, coins right | the same |

Through the running function: off gives 503, without an account 401, not collected and no sheet 409, no agreement 403, a foreign
id 400, the sixth question "no questions left", the eleventh attempt 429 with the time to wait. Eight questions at once: five
answers, three refusals. An app that calls `begin` or `finish` directly gets 42501.

With 13,000 attempts in the month, the status took 5 ms, `begin` 8 ms, `finish` 5 ms. A whole question took 103 ms without the
provider. All on a laptop under load.

## What is risky

- **No real answer has ever been seen.** Whether the answers are good enough is measured in P130c, after the owner's yes (J155).
- **One lock for the budget** lets all questions pass one after the other. At 8 ms each that is far above any expected use.
- **What a person reports comes from their phone.** It is a hint, not proof, because we do not keep the text.
- **The setting `consent_version` must go up** when provider or wording changes. Nothing checks that.
- Not checked: the hosted Edge Runtime. Locally it was version 1.74.3.

## Order, undo and a five-minute try-out

The migration needs no other proposal. Whoever merges second adds the new name to the list of public functions in
`00_katalog.test.sql`. To turn the feature off, set `enabled` to false. To remove it for good, run
`private.retire_place_questions`, which pays unused questions back in coins, then drop the functions and tables of the file.

```
npx supabase@2.116.0 start
npx supabase@2.116.0 db reset
npx supabase@2.116.0 test db supabase/tests/database/99_ortsfragen.test.sql
node --test "supabase/functions/tests/*-test.ts"
```

**Missing until it can go live:** your yes to the above, the owner's yes to a real AI (J155), the measurement (P130c), then the
app's connection to the server, the purchase in the kiosk, the review page, the tool for sheets and the legal texts (P130e).
