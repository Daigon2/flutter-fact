# P129f: comments and hearts, a database proposal (D48)

For Dairen, 23.12.2026. **A proposal. Nothing is accepted and nothing is live.** The file is
`supabase/migrations/20261223120000_comments.sql`. Merging it to `main` applies it to production, so please merge only
after your yes. The app side is finished behind the switch `comments`. Rules and cases:
`nv1-kommentare-und-guide.md` (sections 4 and 5) and `nv1-kommentare-faelle.md` (part 1, tests F0 to F23).

## What it adds

| Part | Content |
|---|---|
| Tables | `app.fact_comments`, `app.fact_likes`, `app.comment_news_seen`, `private.comment_settings` (one row), `private.comment_review_terms` |
| Changed table | `app.content_reports` gets the target `comment`, `comment_id` and `reported_text` |
| Functions for the app | `get_fact_comments` (also for guests), `post_comment`, `delete_comment`, `set_fact_like`, `get_my_comments`, `get_comment_news`, `mark_comment_news_seen` |
| Functions for moderators | `list_comments_for_review`, `decide_comment` |
| Replaced bodies | `report_content`, `block_user`, `list_open_reports`, `validate_reward_source`, `reward_cause_activation_pending` |
| Coins | cause `comment_visible`, 2 coins, once per account and story, only after a visit the server has checked |

After the migration both features are **off**. Turning them on is one line:
`update private.comment_settings set comments_enabled=true, likes_enabled=true;`

A new account's comment waits for a moderator. After three approvals it appears at once, unless it contains a listed
word, an `@` or a phone number. Receipts and the audit log never contain the text, because neither can be deleted.

## Decisions for you

1. **D48, the contract.** Are the tables and functions fine as they are? Recommendation: yes. Three points differ from
   the plan or from what you are used to:
   - The reward cause has `command_name = 'show_comment'`, an event like `reach_level`. A cause holds one command name,
     but two commands can pay: `post_comment` and `decide_comment`. The source still points to the real receipt.
   - `decided_at` and `decided_by` are missing. `private.audit_log` already has both, and this way there is one reference
     to an account less to clean up.
   - The limits (3 per story, 10 a day, 500 characters) are constants in the functions, like your 10 reports a day. Only
     what the product owners may still change sits in `comment_settings`.
2. **D53, who cleans up after six months?** Texts of refused comments and copies in closed reports must go then. Today
   `private.forget_old_comment_decisions()` runs with every moderator decision, so in a quiet month nothing is removed.
   Recommendation: call it from the scheduled run that P105 needs anyway.
3. **D54, comments and account deletion: answered by P79**, which is live since 24.12.2026. `erase_closed_account` calls
   `private.erase_account_comments(user)`, which removes comments, hearts, the seen state and all reports on those comments, and
   then deletes the `private.reward_sources` behind them. The step runs as `postgres`, so this migration now grants it the
   function. Without that line every account deletion fails, with or without comments (E-968). The comments go with the
   erasing, normally in the same call that closes the account. If that call breaks off, they stay visible without a name
   until the hourly run.

Not included: source addresses in `public.facts` (E-422), which `dairen-todo.md` lists in the same row.

## What is risky

- **The coin path.** The trigger `wallet_cause_writer_pending` is recreated so that comment claims go to their own
  trigger, and `fact_runtime` gets one more way to pay a different account. It copies `20261222190000_story_reward.sql`.
  Please read section 2 of the file most carefully.
- **Existing report limit.** Two requests at the same moment got past "10 reports a day": 11 rows, measured with two
  connections on the current schema (E-485). `report_content` and `block_user` now take a lock per account. You may want
  this even if you reject the rest.
- **Later migrations** that replace one of the five bodies must start from this file.
- **The word list** is a first draft, chosen for few false alarms. A hit only sends a comment to review.
- `private.command_receipts` keeps a SHA-256 of the arguments, so someone with database access could guess a very short
  comment after its deletion. The account deletion (P79) deletes receipts with the account.

## What was measured

Two real connections, each holding its transaction open for 1.5 seconds:

| Case | With the lock | Without |
|---|---|---|
| 9 comments today, two more at once (limit 10) | 10 | 11 |
| 2 at this story, two more at once (limit 3) | 3 | 4 |
| 4 paid today, two more at once (limit 5) | 2 coins | 4 coins |
| 9 reports today, two more at once (limit 10) | 10 | 11 |

10,000 comments on one story, 50,000 in total, for a reader who blocks 500 of the authors:

```
Limit (actual time=0.140..0.826 rows=21)
  -> Nested Loop Anti Join
       -> Index Only Scan Backward using fact_comments_page (rows=521)
            Index Cond: fact_id = 11 AND ROW(visible_at, id) < ROW(...)
       -> Index Scan using user_blocks_blocked (loops=521)
```

A page 9,900 comments down takes 0.3 ms with the same index, the count 5 ms, the whole call 18 to 28 ms. The moderators'
list "visible, not yet looked at" took 0.2 s with 45,000 entries.

## Try it in five minutes

Docker must run. If Windows blocks the ports, see "Port 54322 gesperrt" in `docs/operations/dev-setup.md`.

```
npx supabase@2.116.0 db start
npx supabase@2.116.0 test db supabase/tests/database/99_kommentare.test.sql
```

That is 162 tests, six of them delete an account with comments the whole way. To run the app's own adapters against it (20 contract tests plus two):

```
npx supabase@2.116.0 stop
npx supabase@2.116.0 start
flutter test test/server_contract/server_contract.dart --name "Kommentare:"
```

Undo: the header of the migration says which older files hold the previous function bodies.
