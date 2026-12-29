# Dairen: open items

Maintained by the Claude sessions in this repository; reviewed against the
sources on 21.12.2026. Last updated 24.12.2026 (P121, P125 to P130, P133). Each item says what to do, why,
and where the detail lives. Only items that need your project access, your
admin rights or your schema judgement are here. Everything Claude or Janek can
do is done by them and only comes to you as a PR to review.

## Start here: what is open right now (24.12.2026)

In this order. Everything below this section is detail and background.

| # | What | Why it matters | Detail |
|---|---|---|---|
| 1 | Janek's account needs the role `admin` in `private.user_roles`, once Janek has signed up in the app. One role is enough, every editor and moderator check also accepts `admin`. Janek can run the statement in the SQL editor; you only step in if that access is missing | without it no facts can go live | Must before T0, 6 |
| 2 | Mail: Janek enters the SMTP values (sender name "FACT") if the dashboard access allows it. Yours: site URL, redirect `com.factguide.app://passwort-neu`, and paste the two mail templates | without it no tester gets a confirmation mail | Must before T0, 5 |
| 3 | Nightly encrypted backup: Claude has written the scripts and restored a local database with them (`docs/operations/sicherung.md`, in German). Yours: D127, D128, and the database access once Janek has chosen the place (J374) | the only backup without the Pro plan | Must before T0, 3 |
| 4 | Nothing to decide for **account deletion** and **pictures of the editors** any more. Janek approved both on 24.12.2026; both migrations and the function `delete-account` are live since 25.12.2026, `editor-pictures` is not deployed yet (`p79-vorschlag-konto-loeschen.md`, `p128-bilder-der-redaktion.md`). They replace the drafts #130 and #124. New on the live project: pg_cron, pg_net and two values in Vault (project address and publishable key) | tell us if you object | "Update 25.12.2026" |
| 5 | GitHub: protected environment `release` and its secrets, as soon as Janek hands you the values | needed for the first store build | Must before store, 2 |
| 6 | Nothing for macOS: the iOS app builds on GitHub since 25.12.2026 (`ios.yml`, unsigned, starts in the simulator). Open are signing and a real iPhone, both need the Apple account | the first signed build | Must before store, 3 |
| 7 | Nothing to deploy: `walking-route` (with the field `stops`) and `place-search` are live since 24.12.2026. The value of `ORS_API_KEY` still has to be corrected, Janek does that | until then the app shows the straight line instead of the footpath | done, except the key |
| 8 | Look over the migrations you have not reviewed, run the advisors, close PR #97 | they are live since 23.12.2026; fixes only as new files | "Update 23.12.2026" |
| 9 | **D132** (26.12.2026): sign off or change a proposed table for "small places" on the map. Proposal only, nothing is live, no migration written | the app cannot show them without a table | "Coming up for your sign-off: small places" |
| 10 | **D133** (28.12.2026): sign off or change the proposed tables for the Discover tab (tours, themes, quarters). Proposal only, nothing is live, no migration written. Eight decisions with a recommendation each | until then the tab shows sample content | `docs/handover/discover-content-proposal.md` |

Can wait until after launch: D36 (P106) and D37. Janek answered his part of D36: a city reaches 100 km, same country only (J95).

**Good to know:** submitted stories will probably be checked by an AI agent later, not by people. No decision yet and
nothing to build. The agent would sign in with its own account and the role `editor`, so `reviewer_id` keeps working.

**Three questions, the first two best answered before the first facts go live (P122):**

- **D38:** `app.fact_navigation_hints` has no editor contract, so the walking hints of the
  pipeline are lost on import. Proposal: `hints` as an optional field per language in
  `save_editor_fact_draft`, like `hook`, and a flag on the puzzle that keeps it out of the
  hunt until someone checked the spot.
- **D39:** how is a published fact corrected? It can only be archived, and its external id
  stays with the archived fact, so a corrected version cannot reuse it. Proposal: a new
  revision of the same fact, as `published_revision` already suggests.

  **More urgent since 24.12.2026:** readers can now report "Das stimmt nicht", and without a
  correction the only answer is to take the story down. See D71.

**Four short ones from the final test (24.12.2026),** all in part 2 of
`docs/rebuild/p121-geschichten-danach.md`. Part 1 there describes the migration
`20261223115000_story_followup.sql`: the editors can list open submissions, and there are limits per day.
It is live since 24.12.2026 (database was empty, dump taken before). The drafts contain it already.
`20261223116000_reserved_names.sql` (24.12.2026) only adds eight blocked user names, such as `redaktion` and `fact`.
`20261223117000_answer_quotes.sql` (24.12.2026) replaces one function, see D98.
`20261223118000_kiosk_levels.sql` (24.12.2026) lowers the minimum level of three shop items, because nobody could reach them
(Janek's decision J203). Prices stay. Both are live since 24.12.2026 (database was empty, dump taken before).

- **D70:** undo a decision, `reopen_submission` and `restore_fact`. Recommendation: both, with a
  reason and an audit entry.
- **D71:** `correct_published_fact`, a new revision with texts and source only. Recommendation: before launch.
- **D72:** reports need `moderator`, taking a story down needs `editor`. Recommendation: each may do
  the matching half of the other. Until then give the same people both roles.
- **D73:** two effects of the migration to check. The reason in `archive_fact` is now readable by the
  author, and a story more than 30 km from the centre of a city can no longer be approved for it,
  which closes the shortcut "if a place is urgent" in section 6 of P106. Recommendation: keep both.

**Six about deleting an account,** decided as recommended, for information:

- **D74:** may the append-only guard let rows of a closed account go? Recommendation: yes.
- **D75:** may the foreign key from `profiles` to `auth.users` go? A trigger protects the login instead. Recommendation: yes.
- **D76:** who runs the hourly job, and where does the list for restores live? Recommendation: Supabase Cron, and next to the dump.
- **D77:** how long do backups and logs live? The privacy page needs the numbers. Please also turn off "Write audit
  logs to the database": the e-mail address stayed in `auth.audit_log_entries` after a deletion (E-712).
- **D78:** may the bare account number stay at published stories? Recommendation: yes.
- **D79:** three rules for the other drafts (own erase function, check for closed accounts, `is_registered()` in
  upload policies). Recommendation: yes. The six drafts already fit.

**Two for the planned rally, not urgent.** The migration for it comes after #121 is decided; full text in section 9 of
`docs/rebuild/nv1-rallye.md`.

- **D80:** may unfinished plans be stored? Recommendation: yes, check the minimums only when a round is opened.
- **D81:** how does the app read one plan? Recommendation: `rally_list_plans` with an optional id.

- **D58:** a flag for grave stories? The final test found confetti under a story about the
  pogrom of 9 November 1938. The app now shows a calm line under every story, so nothing is
  urgent. A column such as `tone` (`normal`, `grave`) on `app.facts`, in the editor contract, the
  import and the views would only be needed if cheerful stories should celebrate again.
  Recommendation: not now.

**Coming to you, not urgent and not needed for version 1.** Since 23.12.2026 Claude also
builds what the prototype has beyond version 1, behind switches that are off. The database
parts will arrive as separate draft PRs, one per topic. They never go to `main` without your
yes, because `main` goes live. If you want to steer early, read section 5 of a plan in
`docs/rebuild/`:

| Topic | Plan | Your questions |
|---|---|---|
| Walking tour: start points and themed routes as content | `p125-vorschlag-themenrouten.md` in draft PR #127 | D40, D41, D66 |
| Rally and quick game with friends, guest sessions, Realtime | `p126-vorschlag-rallye.md` in draft PR #121 | D42, D43, D51, D55 to D57 |
| Pictures of the editors, picture puzzles, then and now | built: `p128-bilder-der-redaktion.md` | D47, D59 |
| Photos of users with their own story | `p127-vorschlag-fotos.md` in draft PR #125, on top of the pictures of the editors | D46, D60 to D62 |
| Comments, hearts, source addresses in `public.facts` | `p129f-vorschlag-kommentare.md` in draft PR #119 | D48, D53, D54 |
| Questions about a place to an AI | `p130d-vorschlag-ortsfragen.md` in draft PR #126 | D49, D63, D64 |

**26.12.2026, decision by Janek:** the whole "Play" area (tab, scavenger hunt, puzzles, rally) moves to
version 2. It sits behind the new switch `play`, off by default; `rally` and `picture-puzzles` only count
together with it. Nothing changes on the server. Build with `--dart-define=NEW_FEATURES=play` to see it.

The most important one is D42 (guests without an account), because it touches sign-in.
**The first proposal is ready: comments and hearts, draft PR #119.** Start with its two-page cover
text, it contains the three decisions with a recommendation. The app side is finished and
switched off, so everything can be tried on a local stack in five minutes. Please do not merge
before you have decided: `main` goes live. One part is worth taking even without the rest
(E-485): today two simultaneous reports get past the limit of 10 a day.

**The second proposal is ready too: rally with friends, draft PR #121.** Again start with the cover
text. Both drafts can be accepted alone and in either order. The question that needs the most
thought is D42 there.

**One more is ready: photos of users (draft PR #125).** It builds on the pictures of the editors, which
are no draft any more. All drafts can be accepted one by one. Whoever merges a second one joins the lists of
functions in `supabase/tests/database/00_katalog.test.sql` (15 functions with all five).

- **D59:** a public bucket for editorial pictures, and `usage` on schema `private` for `service_role`? The bucket is
  served from the cache, so a withdrawn picture can stay readable for up to 24 hours. The usage lets the
  Edge Function call the server-only functions granted to it, nothing else. Recommendation: yes to both.
- **D60:** user photos in their own table `app.submission_photos` and in a private bucket that asks the database on
  every request? No signed addresses, because they would outlive a block. The price is one database call
  per photo and no shared cache. Recommendation: yes.
- **D61:** who runs the cleanup of photo files? Recommendation: Supabase Cron, once an hour, calling the Edge Function
  `submission-photo` with `{"action":"sweep"}` and the publishable key. No secret is needed.
- **D62:** two things before user photos go on. May account deletion (P105) call
  `private.erase_photo_person(user)` before the delete in `auth.users`? And may the project move to the Pro plan first,
  because an exceeded quota on the free plan stops the whole app? Recommendation: yes to both.

**Two more proposals: questions about a place (draft PR #126, text `docs/rebuild/p130d-vorschlag-ortsfragen.md`) and
start points and themed routes for the walking tour (draft PR #127, text `docs/rebuild/p125-vorschlag-themenrouten.md`).**
Both can be accepted alone and in any order with the other four. Whoever merges a second one adjusts the lists in
`supabase/tests/database/00_katalog.test.sql`. The tours are small and need no service. The questions cost money for every answer
once they are on, so they need more thought.

- **D49:** accept the tables and functions for questions about a place? Limits are 2 dollars a day, 20 dollars a month, 10 attempts
  an hour and 20 a day per person. Recommendation: yes. Nothing is asked until D63 is done and Janek has said yes to a real AI (J155).
- **D63:** who turns the AI on? Recommendation: you set `ANTHROPIC_API_KEY` as a function secret in its own workspace, with a spending limit
  of 20 dollars at the provider as a second lock. `ASK_PLACE_FIXED_ANSWER` must never be set in production.
- **D64:** may account deletion (P105) call `private.erase_account_place_questions(user)` before the delete in `auth.users`, and may the
  scheduled run from D48 and D61 also call `private.forget_old_place_questions(now())`? Recommendation: yes to both.
- **D40:** start points and themed routes as content in five tables, and no server state for the tour of a person? The row "Tours" in
  `docs/architecture/offline-and-sync.md` should then say "on the phone only". Recommendation: yes. The column
  `emoji` is gone from the draft since 24.12.2026, the app draws its own symbols (P140).
- **D41:** the new field `stops` in `walking-route`: a whole tour in one request, not up to twelve. The old question works as
  before. Janek decided on 24.12.2026 to use it (J161, P142): the code is in `main` and deployed, the draft #127 no longer needs
  to carry it. Nothing to do.
- **D66:** where should "this is a highlight of the city" live? The new design of the tour setup (P133) needs it, and it is in no proposal yet.
  Recommendation: a flag at the fact with its own editor command, in a small migration once the design is final.
  The design is final since 24.12.2026 (`p133-einrichten.md`, section 5). Until the field exists, the app ships a short list.
- **D92:** may the app ask which roles an account holds? Recommendation: yes, a small `get_my_roles()`. Today every ordinary
  account makes one refused call per app start.
- **D93:** a final "no" for a submitted story, so that advertising is not invited to try again. Recommendation: yes, `is_final`
  and an action `decline`.
- **D94:** editors may approve their own stories, including the coins. Recommendation: keep it while there are two of you, write
  it into the audit row, add a switch later. Drafts for D92 to D94: `docs/rebuild/p141-redaktion.md`.
- **D95 (draft #125):** please keep `photo_to_check` granted to `authenticated`. The app asks it before every retry, because a
  refused upload keeps the connection open (E-536).
- **D96 (draft #125):** the server deletes photos of drafts that were never submitted after 30 days, the app counts on 28.
  Please tell us before making that shorter.
- **D97:** at the first iOS build, check the Swift channel `fact/photo_backup` and the privacy report for photos.
- **D98 (done, for information):** `20261223117000_answer_quotes.sql` makes `private.puzzle_normalize` ignore apostrophes and
  quotation marks. iPhones type ’ where the solution has ', and a right answer was refused.
- **D99 (draft #125):** please add `title` (original language), `fact_id` (null before approval) and `is_mine` to
  `list_submission_photos`. Today the editor cannot tell which place a reported photo should show. The app ignores unknown fields.
- **D100 (draft #125):** `carry_submission_photo` also moves `published` photos to the revised submission, but the list does not
  return them, so an editor approves the new version without seeing its photo. Proposal: return `published` photos while their
  submission is `submitted`. The app needs a small change first, please tell us before shipping.
- **D102 (draft #125):** `report_submission_photo` raises 22023 for four cases (photo gone, own photo, unknown reason, text
  too long). The app tells them apart by the message. Proposal: a stable `detail` value for "photo gone".
- **D103 (draft #125):** please confirm that `remove_submission_photo` works for the author after publication, and that
  `get_story_photo` and the file stop being served at once. The app needs it for a "Remove photo" button.
- **D120 (draft #125, removing the own photo, the app side is built):** details in `docs/rebuild/nv1-fotos.md`,
  section "Stand von E-816".
  1. `remove_submission_photo` should clear `reject_reason` when the owner removes the photo.
  2. Please guarantee when the file is deleted: with the hourly sweep from D61, at most one hour later.
  3. Please keep as promises: every state is accepted, also `published` and `hidden` and for withdrawn or archived
     stories; a second call with a new `p_operation` is fine; the answer is `data.state = 'removed'`; from then on
     `may_read_photo` and `get_story_photo` refuse the photo.
- **D90:** may a rally with friends last 120 minutes? `private.rally_open_quick` in draft PR #121 accepts 30, 60 and 90 only.
  Recommendation: yes, add 120 in the draft before the merge.
- **D104 to D106 (rally, not in draft #121 yet, nothing is live):** full text in `docs/rebuild/nv1-rallye.md`, 5.7.
  - **D104:** extra columns and calls for planned rounds: `audience` and `lead_plays` on `rally_rounds`, `p_guests` and
    `p_name` on `rally_open_planned`, `p_take_over` on `rally_choose_team`, new error `22023 appointment in the past`.
    Recommendation: yes.
  - **D105:** one bonus per team, paid to the account whose phone holds the team when the round ends. Recommendation: yes.
  - **D106:** delete the guest list in the closing transaction instead of after 30 days, also when a round is cancelled.
    Recommendation: yes. The app already tells people that the list is gone after the rally.
- **D107 to D109 (rally, leading a round underway, not in draft #121 yet, nothing is live):** full text in
  `docs/rebuild/nv1-rallye.md`, 5.8.
  - **D107:** one append-only table `app.rally_news` for messages, extensions, closed stations and corrections, with
    `news_read` on members and teams. Recommendation: yes.
  - **D108:** corrections and closed stations change the score only through the server's own calculation, and `extend`
    carries its number so two leads cannot extend twice at once. Recommendation: yes.
  - **D109:** up to three leads (account required, creator protected), and immediate deletion that pays open coins first,
    with a receipt that outlives the round. Recommendation: yes.
- **D110 to D112 (rally, the finale, not in draft #121 yet, nothing is live):** full text in
  `docs/rebuild/nv1-rallye.md`, 5.9.
  - **D110:** the server calculates the steps of the finale and sends only the current one. The round stores a counter
    (`reveal_step`), later values, guesses and places never leave the server early. Recommendation: yes.
  - **D111:** the decision who gets coins is fixed when the finale starts, in the same transaction. Recommendation: yes.
  - **D112:** members may turn the pages after 30 minutes without a lead, and end the rally once everything is shown.
    Recommendation: yes.
- **D113 to D115 (rally, the planner, not in draft #121 yet, nothing is live):** full text in
  `docs/rebuild/nv1-rallye.md`, 5.10.
  - **D113:** add `occasion`, `people`, `naming`, `starts_on` and `starts_at` to `app.rally_plans`, all nullable.
    Recommendation: yes, otherwise the app asks the same questions twice.
  - **D114:** `rally_save_plan` accepts incomplete plans and past dates and refuses only limits, `rally_open_planned`
    stays strict. Recommendation: yes.
  - **D115:** autosave sends the whole plan about a second after the last change. Rate limit of roughly 30 calls a
    minute per account. Recommendation: yes.
- **D116 to D119 (rally, own questions and "save this route", not in draft #121 yet, nothing is live):** full text in
  `docs/rebuild/nv1-rallye.md`, 5.11.
  - **D116:** a second, more generous answer check for own questions. FACT puzzles keep
    `private.puzzle_answer_is_right`. Recommendation: yes, phone and server must agree on answers that waited offline.
  - **D117:** a report keeps the reported wording after the round is erased, copied by the server and deleted with the
    report. Recommendation: yes, otherwise a lead can erase the evidence.
  - **D118:** `rally_create_plan_from_round(p_round, p_title, p_language, p_operation)` as its own function, because the
    phone does not know the puzzle ids of a round. Recommendation: yes.
  - **D119:** text and own questions may be in the snapshot before arrival, needed offline. The message comes only after
    settling, the solution only after the end. Recommendation: yes.
- **D121 (rally, appointments in the past, nothing is live):** `rally_list_plans` returns `city_offset`, the distance of
  the city to UTC, and the server refuses an appointment that is over at the meeting point with
  `22023 appointment in the past`. Without the field the app uses the clock of the phone. Recommendation: yes.
- **D122 (rally, messages, nothing is live):** if someone who leads the rally also plays, the server counts their own
  team as "read" as soon as they send a message. Otherwise it stays at "2 of 3" forever (E-951). The contract test is in
  `test/features/rally/support/planned_lead_contract.dart`. Recommendation: yes.

That makes five drafts. **Order:** #119
(comments), #121 (rally), #125 (user photos), #126 (questions to an AI), #127 (tours). This is the order of
their time stamps and the only one tested: all five together pass 2,504 pgTAP tests on a local database.

**Before each merge, check the time stamp of the migration.** `supabase db push` refuses a file
that sorts before the last one applied. In the order above nothing needs a new time stamp. If you
choose another order, or `main` gets a newer migration first, the drafts need later ones. Claude can do
that in the draft, a comment there is enough.

For the first iOS build: `Info.plist` has a new `NSPhotoLibraryAddUsageDescription` (add only),
because the story of the day can be shared as a picture and iOS needs the text for "Save Image".
It does not change the App Store privacy form: no
photo leaves the phone and nothing is read.

Done on 23.12.2026: production had no city and no categories, they only existed in the
local seed. `20261223110000_base_data.sql` added eleven categories and München and is live;
no schema change. Facts of the pipeline come in through `tool/import_pipeline_facts.dart`, which
only calls your P93 contracts as a signed-in editor. Details:
`docs/rebuild/p122-stammdaten-und-faktenweg.md`.

New since the call of 22.12.2026: the migrations are live, and the mail templates and
both Edge Functions are ready in the repository.

## The situation in one paragraph

The Flutter app is about 90 % feature-complete. Production Supabase
(`ulnhwlynoecztcykbqtj`) runs every migration in `main` up to
`20261223100000_story_revisions.sql` since 23.12.2026, 02:08, and holds no content
and no accounts yet. **The launch date depends on one day: the backend is live and
has content (T0).** What is missing for it: mail delivery, the editor role and the
first facts. Google Play
needs a 14-day closed test with 12 testers on Janek's personal account, and
that test is only meaningful from T0 on. Store plan: `docs/store/go-live.md`.
Rules for any change: `CLAUDE.md` (applies to Codex too), rules at the top of
`docs/rebuild/queue.md`, `docs/ai/escalation.md`.

## Call of 22.12.2026, Dairen and Janek

What the two of you agreed, so nobody has to ask again:

- **Migrations: approved.** They may go live automatically from `main` as long as
  the database holds no real content. From the first real content on, every
  deploy gets reviewed first (D2). Update 23.12.2026: Janek
  asked Claude to run this first deploy, see the next section.
- **Backups can wait** while the database is empty. Before the first real
  content the dump and the restore drill are due (Must 3).
- **Mail is Janek's job:** SMTP provider and the support mailbox. You only enter
  the SMTP values if Janek has no access to the auth settings.
- **Own stories (E-260): yes.** Built as `is_mine` in `public.facts` (P108).
- **Age 16 (D34):** the checkbox stays as it is. Whether the server stores a
  proof is decided later, together with the terms.
- **Places outside a city (D36):** a story belongs to the actual town or village.
  In the travel book it appears with the nearest larger FACT city. The proposal
  is ready for your review: `docs/rebuild/p106-orte-ausserhalb.md` (P106).
- **Account deletion (D10):** required by both stores. The draft contract is
  ready for your review: `docs/rebuild/p105-vertrag-konto-loeschen.md`, four
  questions in section 10. Nothing is built before your yes.
- **Secrets:** Janek hands you the values, you store them. Names below. Never by
  chat, in an issue or in this repository, which is public.

| Name | Where it belongs | Who has the value |
|---|---|---|
| `ORS_API_KEY` | Supabase, Edge Function secrets | the name is there, the value is still wrong (24.12.2026), Janek enters the key again |
| `SENTRY_DSN` | GitHub, protected environment `release` | Janek, once the Sentry project exists |
| `ANDROID_UPLOAD_KEYSTORE_BASE64`, `ANDROID_UPLOAD_STORE_PASSWORD`, `ANDROID_UPLOAD_KEY_ALIAS`, `ANDROID_UPLOAD_KEY_PASSWORD` | GitHub, protected environment `release` | Janek creates the upload key |
| SMTP host, port, user, password | Supabase, Authentication, SMTP settings | Janek, from the mail provider |

The Anthropic key is not needed: the Flutter app has no chat with a fact today.

## Update 23.12.2026: the migrations are live

- **Deployed on 23.12.2026, 02:08,** by Claude at Janek's request, with
  `supabase db push` from `main` (fec4017): 23 files, exit code 0. Before that the
  database had no accounts and no content; structure and settings were dumped first.
- **Checked afterwards:** the migration list has all 35 files; a schema dump of
  production and one of a local full reset are identical line by line; every table in
  `app`, `private` and `public` has row level security; guests can only read
  `public.cities` and `public.facts`. Rules in force: puzzle 10/3/1, story 50.
- **Your next steps here:** close PR #97, look over the files you have not reviewed
  yet, run the advisors once in the dashboard. Decide whether "Deploy to production"
  goes back on. There is nothing pending, so switching it on changes nothing by itself.

- **Your PR #97 is in.** Its commits were taken over with you as author, your branch
  was not touched. You can close the PR. Its text about gates and the restore drill is
  superseded by this section: the database was still empty (no accounts, no rows), and
  in the call you agreed that backups can wait until real content arrives.
- **Two fixes on top:** the test city looked for the old two-argument
  `puzzle_reward_coins`, and a rule change during an answer lost the reward
  (E-297, reproduced with two sessions, 0 coins before, 20 after).
- **Rehearsed locally** from 20261212084716 with all 23 files, once as `postgres` and
  once as the CLI's login role. Schema, owners, grants, policies and migration rows
  match a full reset (`docs/rebuild/p91-einspielbarer-stand.md`, section 10).
- These files are live and must not be edited any more, only followed by
  new ones. New migrations end a role block with `set local role postgres`, not
  `reset role` (checked by `test/tool/migrations_test.dart`).

## Update 25.12.2026: account deletion and pictures

- **Every draft with its own erase function must grant it to `postgres`** (E-968). Without that line every
  account deletion fails with 42501. Fixed in #119, #125 and #126 on 25.12.2026; all five drafts
  now contain `main` and a test that deletes an account the whole way.
- **D127:** a role of its own for the nightly backup (`fact_backup`, `pg_read_all_data` and `bypassrls`, no write access)
  instead of the main password? Recommendation: yes, checked locally.
- **D128:** should the CI also back up and restore a real database on each run? Today it only checks that the scripts
  refuse broken files. Recommendation: yes.
- **D129:** the app cannot tell that the author of a story deleted the account, so "block author" stays visible
  (E-1015, minor). Proposal: a boolean in `public.facts`, for example `has_author`. Not urgent, objections welcome.
- **Never run `supabase db reset --linked` without the three lines of SQL in `docs/operations/sicherung.md`** (E-1000).
- Hourly clean-up runs in the database (`delete-accounts`, pg_cron). It calls the Edge Function
  `delete-account` with the publishable key only. The secret key stays out, because pg_net
  stores its requests in readable form.
- Editors never upload pictures with their own session, only through `editor-pictures`. Otherwise
  the file would belong to them and go with their account.

## Must before T0

1. **Database access.** The Supabase connector successfully read the live
   migration history and selected schema objects on 22.12.2026; its earlier
   `28P01` error was not reproducible in those calls. Direct/pooler login for
   `pg_dump` and the deploy path still needs its own verification.
2. **Deploy path (D2).** The first deploy ran by hand on 23.12.2026. Still open: how
   `main` reaches production from the first real content on. Note: the integration applies every missing
   file in order, so the repository must be deployable as a whole (see 4).
3. **Backups without the Pro plan, for now** (Janek, 21.12.2026: no 25 USD per
   month until public launch). Two free measures instead:
   - a full `pg_dump` by hand right before the deploy in item 4, plus a restore
     drill into a local or throwaway database;
   - a nightly automated `pg_dump`, encrypted, stored somewhere private. **Not**
     as an artifact or file of this public repository: it would contain
     testers' accounts.

   Whether and when to switch to Pro (daily backups) Janek decides later,
   possibly not even at public launch. Until then the nightly dump is the only
   backup, so it must run reliably and its restore must be tested. Note: free
   projects pause after about a week without activity.
4. **Review the SQL state. The deploy itself is done (23.12.2026).** Dairen's read-only audit
   and product answers are in `docs/rebuild/antworten-dairen-2026-12-22.md`.
   Language, puzzle reward, level bonuses and kiosk prices are confirmed.
   D32 is implemented: hint deduction and minimum are immutable parameters of
   each puzzle reward rule version (initially 3/1).
   Deploying "everything except
   `20261216120000_delete_account.sql`" does not work:
   `20261216130000_puzzle_hints.sql` (lines 59, 154–156) depends on the
   `fact_eraser` role from that file and replaces `private.delete_my_account`.
   Since neither file was ever live, Claude rebuilds both in the repository so
   the in-app deletion path is not deployed, and bundles in one PR what must be
   live before real content arrives: puzzle solution markers (P76, D9), the
   language rule cleanup (one testable rule instead of trigger plus function,
   your point in PR #72; the requirement itself stays, see Should 1), and the
   matching pgTAP changes (`60_konto_loeschen`). **Built in P91 (22.12.2026),
   details in `docs/rebuild/p91-einspielbarer-stand.md`:** the deletion file is
   now intentionally empty, `fact_eraser` exists nowhere, the language rule
   lives once in `private.app_languages()`, `validate_puzzle` rejects solution
   markers, and the new `20261222090000_puzzle_reward_hints.sql` pays 10/7/4/1
   coins depending on hints used (Janek, J30; hints themselves are free). Also
   E-211 (without the old role the lint prints 15 "permission denied", the
   gate stays green). You review that PR against a fresh database, then deploy
   once. While reviewing, check these points that are already built into the
   pending files:
   - D20 daily feed: everything scheduled up to today plus unscheduled reserve;
     guests guess via `reveal_daily_guess` without storage. Rate limit needed?
   - D21 medals: triggers on `collected_facts` and `puzzle_attempts`, tiers only
     rise. Check `fact_runtime` rights on `user_medals` and write load.
   - D22 weekly ranking computed live; switch to a stored table if "city total"
     exceeds about 300 ms. Check that `fact_public_reader` reads the journal
     only as intended (security relevant).
   - D14, D16, D17, D29: built as recommended in `docs/rebuild/fragen.md`.
5. **Auth in production.** Custom SMTP (the default sender only mails team
   members, so testers would get no confirmation or reset mails), site URL,
   mail templates in German and English. A paid SMTP provider is Janek's
   decision. Add the redirect `com.factguide.app://passwort-neu` (D5; app id decided 22.12.2026, J71) once the
   final app id is fixed (J71).
   **App side built in P74/P81 (22.12.2026):** the app id is now
   `com.factguide.app` on Android and iOS, "Forgot?" sends
   `resetPasswordForEmail` with `redirectTo: com.factguide.app://passwort-neu`,
   and the app redeems the PKCE code itself (expired, other-device and offline
   links show a message; links carrying a ready `access_token` are refused).
   What you need to do: in Authentication, URL Configuration, Redirect URLs of
   the production project add exactly
   `com.factguide.app://passwort-neu` (no trailing slash, no wildcard). Without
   it GoTrue falls back to the site URL and the link cannot be redeemed. Then,
   once SMTP works, test with one real reset mail on Android and iOS, as you
   asked in your D5 answer. Details: `docs/rebuild/p74-p81-kennung-und-ruecksprung.md`.
   **Mail templates are ready (P117, 23.12.2026).** Paste them by hand under
   Authentication, Emails, Templates:
   - "Confirm signup": `supabase/templates/confirmation.html`, subject
     `FACT: E-Mail bestätigen / Confirm your email`
   - "Reset password": `supabase/templates/recovery.html`, subject
     `FACT: Neues Passwort / New password`

   Keep `{{ .ConfirmationURL }}`; `{{ .TokenHash }}` or `{{ .Token }}` do not match
   how the app redeems the link. Set the SMTP sender name to "FACT". **Never run
   `supabase config push`**: it would also push the local site URL and the loose
   local limits. The page behind the site URL is still open (J121, Janek).
   Details: `docs/rebuild/p117-konto-und-funkloch.md`.
6. **Editor role and content path.** Give Janek's account the editor role in
   production so pipeline facts can go through the normal draft and approve
   path (no service-role import, your answer in PR #72). The editor contracts
   for hook, translation, puzzle and hint (D3, D11) are needed for that.
   **Built in P93 (22.12.2026), yes or adjust:** contract table at the top of
   `docs/rebuild/p93-redaktionsvertraege.md`, migration
   `20261222110000_editor_contracts.sql`, four choices of mine in D33.
7. **After the deploy:** compare the migration list with the repository, run the
   Supabase advisors, smoke-test with Janek's and your real accounts, and decide
   who watches logs and failures.

**When this list is done, please tell Janek.** Claude then runs a second, short round
of the final test (P121) against the live project: real mails, sign-up, the two Edge
Functions. The first, large round runs before that on an emulator with a local Supabase.

## Must before store submission

1. **New account deletion path (D10).** Admin API step plus JWT revocation,
   storage ownership, no claims script (your answer in PR #72). Both stores test
   deletion during review, end to end, including submitted stories. Until then
   the app sends deletion requests by email (P73). Claude's draft contract
   (name, inputs, error codes, what is deleted when) is
   `docs/rebuild/p105-vertrag-konto-loeschen.md`. **It is built, see "Update 25.12.2026"** (SQL,
   Edge Function `delete-account`, app side, still switched off). Deletion without the app (J67) also needs:
   who processes requests, log retention, and a list to re-delete after a
   restore.
2. **Release pipeline, admin part.** Claude writes the workflow files (AAB build,
   later iOS). You set what needs admin rights on `Daigon2/flutter-fact`:
   GitHub secrets and a protected environment for release jobs. The upload key
   and Play App Signing belong to Janek as account holder.
   **P82 (22.12.2026):** release signing reads the uncommitted
   `android/key.properties` (template `android/key.properties.example`);
   `bundleRelease` refuses to run without it. Key creation, the four CI
   secrets and the SDK path without spaces (E-252) are in
   `docs/store/release-builds.md`.
3. **iOS build environment.** The iOS app has never been built. Choose macOS
   access (a Mac or a cloud runner such as Codemagic or GitHub macOS runners,
   Xcode 26) and run a first build early: first builds almost always need fixes
   (pods, plugins, signing). Janek enrolls at Apple as an individual; on an
   individual account you cannot join the developer team, so Janek creates the
   App Store Connect API key for signing **[unverified]**.
4. **Report and block review.** Both stores require reporting of content and
   users and blocking for public user content (stories, leaderboard names).
   **Built in P84 (22.12.2026), decision D35:** migration
   `20261222120000_report_block.sql`, pgTAP `99_melden_blockieren.test.sql`
   (82 checks), details in `docs/rebuild/p84-melden-blockieren.md`. Review list:
   - two tables in `app` (`content_reports`, `user_blocks`) and the term list
     `private.username_blocked_terms` (61 entries, editable without migration);
     RLS on all three, no grants to API roles, only `fact_runtime`;
   - profile FKs are `on delete restrict` like yours (J67), so the P79 deletion
     path must delete the account's blocks (both directions) and reports;
     fact FKs cascade so `entfernen.sql` of the test city is not blocked;
   - two block scopes: `player` hides the person in `ranking_board`,
     `get_leaderboard`, `get_player_card` (ranks stay real), `stories` hides
     their community facts in `public.facts`. Kept apart on purpose: one block
     for both would reveal who wrote an unnamed story;
   - `public.facts` recreated with one extra condition, body otherwise
     identical to `20261216160000`; the three ranking functions replaced as
     `fact_public_reader`;
   - `guard_initial_username` and `check_username` replaced as `fact_runtime`,
     both reject with `23514`;
   - moderators and admins get `list_open_reports` and `resolve_report`
     (audit log); the reporter is never in the list;
   - limits: 10 reports per 24 h, 500 blocks, `54000` when exceeded.
   Deploy together with P91. The app shows "not available yet" until then
   (PGRST202). Since P98 the app also calls `get_my_blocks` and `unblock_user`
   (profile, "Blocked people"), exactly as they are in the migration.
   **Two read paths closed (E-275, P103):** `private.get_my_archived_facts()` and
   `public.get_fact_text` now check `private.story_blocked`, in
   `20261222170000_blocked_stories_submission_languages.sql`. The same file
   rejects submissions in an unsupported language with `22023` when saving,
   submitting and approving, as you decided in D33. Bodies otherwise unchanged,
   no table touched. Details: `docs/rebuild/p103-blocks-und-sprachen.md`.
5. **Reviewer demo account, after T0** (P85, `docs/store/prueferpaket.md`
   section 3). Janek creates it in production through the normal sign-up and
   fills it by really playing in Munich (12 collected facts, puzzles, kiosk
   items, a story under review). Your part: confirmation mails must work
   ("Must before T0", item 5), and nobody deletes or alters the account in cleanups. No role, no
   SQL seeding, no location exception. Credentials live only in the password
   manager and the two store consoles, never in the repository.
6. **Android check.** Janek has no Android phone. Please test P72 (privacy
   link), P74 (password reset return) and the fix-age evidence of P77 on a
   real device, and consider being one of the 12 testers.

7. **Own stories are not recognisable (E-260, P97).** `public.facts` does not
   expose `created_by`, so the app shows "block author" under the user's own
   story, and tapping it ends in a wrong "no longer exists" message. You agreed
   on 22.12.2026 that the server may say so. Built with P108: a boolean
   `is_mine`, never the raw author id; live since 23.12.2026.

## Should, can wait until after launch

1. **Language rule, for information.** Janek decided (21.12.2026, final): every
   fact, puzzle and hint exists in every app language, today German and
   English; everyone sees everything in their own language. No per-fact
   exceptions, no German fallback (D11 fallback dropped). So the requirement in
   `20261216140000_base_languages.sql` stays; please do not remove it. Nothing
   to do unless you object.
2. **ORS account (P41).** Free plan, key only in the Edge Function environment,
   host `api.heigit.org`. The two functions `walking-route` and `place-search` are
   deployed since 24.12.2026 (Janek approved it). Still open:
   1. Janek enters the value of `ORS_API_KEY` again. No new deployment is needed.
   2. After a change of the code: `npx supabase@2.116.0 functions deploy walking-route place-search --use-api --project-ref ulnhwlynoecztcykbqtj`
   3. In the app tap "Weg zeigen". The line above the map must say "zu Fuß" instead of
      "Luftlinie".

   `verify_jwt` is off for both on purpose: guests have no session, and the
   publishable keys are no JWTs. The functions check the `apikey` header themselves.
   Until then the app shows the straight line, nothing breaks.
3. **Proof of the age 16 confirmation (D34).** P90 added a sign-up checkbox
   "I am at least 16"; the app sends nothing for it, and nothing exists in the
   schema. Recommendation: later, together with accepting the terms (E-241),
   store terms version and timestamp via sign-up metadata and the `auth.users`
   trigger, no birth date. In the call of 22.12.2026 you left this open on
   purpose: nothing to do until the terms are final.
4. **Stories outside any FACT city (D36, D27, P106).** Proposal ready for your
   review: `docs/rebuild/p106-orte-ausserhalb.md`, five questions in section 11.
   Nothing is built, and nothing will be before launch. In short: places are rows
   in `app.cities` with `kind = 'place'` and a fixed `near_city_id`;
   `facts.city_id` stays mandatory; collecting, puzzles and pipeline contracts
   stay unchanged; `public.cities` keeps listing real cities only; approval
   derives the city from the coordinates (closes E-279). One deviation to check:
   within 30 km a story still counts as the city itself (Dachau as Munich).
   Needs one new right: `fact_runtime` may insert places through `create_place`.
   Until then such stories stay "in review".
5. **Stay signed in on a new Android device.** Google Play requires this from April 2027
   for apps with sign-in (help article 17492799, "Restore Credentials"). Open question for
   you: does Supabase Auth accept these keys, or do we need our own server function? Copying
   the session token does not work well, our refresh tokens rotate. Not needed for launch,
   it is the first larger update after it.

## Coming up for your sign-off: FACT notifies you as you walk past a story (P147)

Janek calls this the core feature and wants it in the first store release (25.12.2026). Nothing
is built yet. **The concept in English:** `docs/rebuild/p147-walk-notices.md`. What will need your judgement:

- a new package for local notifications (`flutter_local_notifications`) and a small native
  module each for iOS and Android;
- location while the phone is locked: iOS background mode `location` with "while in use"
  permission; Android with a location service that shows the current destination and its distance. The
  black-screen mode is dropped (Janek, 25.12.2026). Which use case to declare to Google is still open;
- **D130:** walking routes calculated on the device from a footpath network per city, because a new route at every
  change of destination does not fit into the free openrouteservice plan (section 9 of the concept).
  Recommendation: yes, one file per city in storage, built by a script every three months with a check of all bridges;
- **D131:** the rules exist as pure Dart in a new feature `lib/features/walk/` (domain only, connected to nothing,
  section 10 of the concept). Please confirm the feature boundary. The day ends at midnight in the city, and cities
  have no time zone field yet. Recommendation: add one IANA zone name per city;
- a second server path next to `collect_fact`: whoever was within 50 m may still collect until
  midnight, with coins. The device keeps the measurement and sends it when the user taps;
- one shared location stream for map and walk;
- **D125:** a new field per story with three values: normal, serious, serious without notification. It must stay
  editable after publishing. Serious stories get no puzzle, no hunt and no rally. Recommendation: yes;
- **D126:** an optional radius per place, so that large buildings count from their facade. Recommendation: yes.

Two more ideas of Janek, concept ready, he has not decided yet:

- **D123 (tours by FACT, P150):** draft PR #127 misses fields for this: a linking sentence per stop (German and
  English), walked duration and length, daylight only, step-free (yes, no, not checked), serious, end point, date of the
  last walk. Recommendation: add them before the draft is accepted.
- **D124 (then and now with the camera, P151):** the package `camera` and the camera permission. Its Android
  part also asks for the microphone, which must be removed. Recommendation: yes, after a test on real phones.

## Coming up for your sign-off: small places on the map (D132)

**This is a proposal only. Nothing is live and no migration has been written.**

Next to the stories, the map will show "small places" (Janek, 26.12.2026, E17): two sentences and a link to
Wikipedia, with their own pin. There is no collecting and there are no coins. The Munich set has 1,059 places
in German and English. It was produced outside this repository and is in neither the app nor the database.

**Update, 26.12.2026 afternoon (E19).** The places are now meant for all of Germany, later worldwide, not city by
city. Please read the table below with these changes:

- `city_id` must **not** be required: places lie outside every city we run. `wikidata_id` then has to be unique
  on its own, not per city, and public access cannot depend only on an active city.
- A link `part_of` is needed (a place is part of a larger place).
- The position is needed as `lat`, `lon` together with its source (the `location` column can hold the values,
  plus a source column). Today the coordinates come from Wikidata.
- About two sentences per text, sometimes a third one (at most 50 words).
- The volume is not 996 rows but, in the long run, six digits (Germany-wide, about 137,000 source articles,
  roughly half shown).

**Note, 27.12.2026.** The Munich set still contains four articles about events (two attacks, a plane crash, an
exhibition). They are not places and will be removed before anything is handed over: 1,055 places, not 1,059.
Nothing for you to do.

**Note, 27.12.2026, evening.** Janek has decided the layout: two tabs, a separate "Discover" tab next to the map
(decision E20 in `docs/rebuild/queue.md`). No pull-up sheet over the map. Nothing for you to do yet. What will
follow here as proposals: tables for tours, themes, quarters and audio, and packages for local notifications and
background audio. One question is coming your way with them: Janek wants the walk-by notification to work even
when the user has not started anything. That needs location access while the app is closed ("always"), so it
is your call on privacy and store review. Until then the app only notifies during a tour or a started walk.

Proposed table, scoped by city like everything else:

| column | type | note |
|---|---|---|
| `id` | uuid, pk | |
| `city_id` | fk to cities | multi-city from the start |
| `wikidata_id` | text | unique per city, stable key for re-runs |
| `title` | text | |
| `kind` | text, check | church, palace, museum, art, fountain, memorial, park, square, cemetery, structure, house, inn |
| `tier` | text, check | `known` or `small` (drives the pin) |
| `sensitive` | boolean | sober presentation |
| `sensitive_kind` | text, null, check | `victims`, `perpetrators`, `accident` |
| `location` | geography(Point, 4326) | |
| `text_de`, `text_en` | text | two sentences each; both required before publishing |
| `source_url` | text | the Wikipedia article |
| `source_license` | text | `CC BY-SA 4.0` |
| `checked_at` | date | when the text was last checked against the source |
| `is_published` | boolean, default false | |

Access: everyone may read a row when it is published and its city is active. Writes happen only through the
service side, never from the client. There are no coins, no collecting and no moderation flow, which is why
this is proposed as a table of its own rather than as rows in the facts table.

Questions for you:

1. A table of its own, or a type on an existing one?
2. Should `kind` be an enum?
3. How should the rows arrive (1,059 for Munich, far more later): as a seed migration or as an import?

## What Claude builds next (so nothing is done twice)

Full queue with details, in German: `docs/rebuild/queue.md`, section "Nach
Dairens Antworten" and "Go-live in den Stores". Top open packages, in order:

| Package | What | Needs you |
|---|---|---|
| P91 | Deploy-ready SQL state: rebuild delete_account/puzzle_hints so the old deletion path is not deployed, solution markers, one testable language rule, puzzle reward 10/7/4 with hints | review, then deploy (Must 4) |
| P92 | Archive RPC for facts: built (`20261222100000_archive_fact.sql`, `docs/rebuild/p92-archivieren.md`), also touches `daily_available`, `daily_feed`, `daily_today` and `get_my_medals` | review |
| P93 | Editor contracts (hook, translation, puzzle, hint, external id): built, `docs/rebuild/p93-redaktionsvertraege.md` | built, yes or adjust (Must 6, D33) |
| P94 | Share as link (`share_plus 13.3.1`): built, `docs/rebuild/p94-teilen.md`; links `www.fact-guide.com/fact/<id>` and `/daily/<id>`, website pages still missing (J80) | no |
| P95 | City intro images bundled with the app: built, `docs/rebuild/p95-stadtbilder.md`. 16 JPEGs in `assets/city/`, about 2.9 MB more per build, no request to Wikimedia any more; fonts and three.js now appear on the licence page | no |
| P74 | Password reset return to the app, app id `com.factguide.app`: built (P74 and P81, `docs/rebuild/p74-p81-kennung-und-ruecksprung.md`) | redirect entry and real-mail test (Must 5) |
| P75 | `pruefen.sh` in throwaway CI: built (22.12.2026) as your D12 answer says. New step "Gate 5d" at the end of job `schema` in `.github/workflows/gates.yml`, after `supabase test db`: runs `supabase/teststadt/ziel_test.sh` (guard test, no DB, no network) and `pruefen.sh` (load and remove inside one rolled-back transaction, under 3 s locally). No secrets, no new actions, nothing new pinned. The guard `ziel.sh` refuses any container other than `supabase_db_*` and any Docker endpoint other than localhost/127.0.0.1/::1 with exit 3 before Docker is contacted; `pruefen.sql` also aborts unless the server address is socket or loopback. Script headers now say "never against production" (D12). Details: `docs/rebuild/p45-teststadt.md`, section 6 | review the workflow change (you own CI) |
| P76 | Puzzle solution markers (part of P91) | review |
| P77 | Built 22.12.2026: `geolocator_android` only passes `Location.getTime()`, so `age_ms` is not reliable on Android; contract `p_measured_at` kept, the app re-measures once on an implausible age, no migration. Open for you under D13: an iPhone with a wrong clock is still rejected (E-237). See `docs/rebuild/p77-messalter.md` | review |
| P88 | Crash reports with Sentry: built, `docs/rebuild/p88-absturzberichte.md`. Off unless the build gets `--dart-define=SENTRY_DSN=...`; only a DSN on `ingest.de.sentry.io` is accepted. iOS deployment target is now 15.0 (required by `sentry_flutter` 10.9.0, Swift Package Manager only, E-263) | Once Janek has the Sentry project: add the secret `SENTRY_DSN` to the protected `release` environment and pass it in the release job, never print it. On the first macOS build: check that Swift Package Manager resolves `sentry-cocoa`, then look at the privacy report |
| P98 | List to undo blocks in the profile, and reduced motion: built 22.12.2026, `docs/rebuild/p98-blocks-aufheben.md`. No migration | no, E-275 is closed with P103 |
| P107 | New story creator in the app: built 22.12.2026, `docs/rebuild/p107-ort-suche.md`. No migration. New payload key in use: `revises_submission_id` (P108). Until P108 is live the app hides own stories on the map, reading and revising. `city_id` and `category_id` stay optional. Address search runs on the public Photon server (komoot) for testing only; before launch it moves to openrouteservice behind an Edge Function with the `ORS_API_KEY` you store anyway (P109) | nothing now |
| P108 | Server part of the new story creator: built 22.12.2026, contract in `docs/rebuild/p108-creator-server.md`. `20261222180000_creator_stories.sql`: `is_mine`, editor corrections at approval, optional author name, revising a rejected story, title and place in `list_my_submissions`. `20261222190000_story_reward.sql`: 50 coins per approved story, separate file so it can be left out | review both. In the second file: four new row policies let `fact_runtime` book coins for the author of a story the editor just approved; until now an account only booked for itself. Applies with and without PR #97. In the first file: blocking an author with a visible name hides their unnamed stories too, so a reader could link them; recommendation: keep it and say so next to the switch |
| P115 | The whole app was played on an Android emulator with real accounts against a local Supabase (23.12.2026, `docs/rebuild/p115-durchlauf-emulator.md`). No crash, five app fixes, no migration. Seen there: confirmation and reset mails use the English default templates, and the confirmation link lands on the site URL | nothing new, it confirms Must 5; the mail templates are in `supabase/templates/` since P117 |
| P113 | The real app code runs against a local Supabase, 61 scenarios, new Gate 5e in the `schema` job: built 23.12.2026, `docs/rebuild/p113-echter-server.md`. No migration. Found: guests have a 3 s statement timeout, and `public.facts` with `OFFSET` ran into it at offset 4000 with 10,000 facts (E-322). Fixed in the app the same day (P114): it pages by `id > last`, slowest page 0.7 s | D37: may four small lookup tables get statistics after every change? SQL is in the document, no hurry |
| P111 | Author name switch and coin amount in the app: built 23.12.2026, `docs/rebuild/p111-name-und-muenzen.md`. Uses `get_story_terms`, `set_story_author_name`, `show_author_name`, `author_name`. No migration. For the deletion path (P105): the name is read live from `app.profiles`, so the story must lose its link to the profile, a mere login lock is not enough. The deletion path must also cover `private.command_receipts`: every `set_story_author_name` that turns the name on stores the plain username in `result.data.author_name`. That table is append-only (trigger `receipts_append_only`) and other tables reference it with `on delete restrict`, so deleting the profile leaves those copies behind | keep in mind for P105 |
| P41, P109 | Walking route and address search as Edge Functions with their own tests (`node --test`, Gate 4b in CI): built 23.12.2026, `docs/rebuild/p41-fussweg.md`. No migration | set the key and deploy, see above |
| P110 | One revision per returned story, `revised_by` in `list_my_submissions` and `get_my_submission`, new error `23505`: built 23.12.2026, `docs/rebuild/p110-eigene-einreichungen.md`. `20261223090000_reward_rule_after_lock.sql`, `20261223100000_story_revisions.sql` | look over both files |
| P101, P104 | Puzzle tip button names the 3-coin step, a collected balloon reopens the sheet, no report or block on own stories (`is_mine`): built 23.12.2026, `docs/rebuild/p101-kleinteile.md`. No migration | no |
| P105 | Draft contract for account deletion, `docs/rebuild/p105-vertrag-konto-loeschen.md`. Nothing built | your yes or changes, four questions in section 10 |
| P103 | Archived stories of blocked authors, unsupported submission languages: built 22.12.2026, `docs/rebuild/p103-blocks-und-sprachen.md` | review with the deploy |
| P99 | Pick the place of an own story on the map: built 22.12.2026, `docs/rebuild/p99-ort-waehlen.md`. No migration, payload keys unchanged | D36 (Should 4) |
| P89, P90, P84, P83, P82, P81, P86, P85 | Store packages: legal pages, age 16 confirmation, report and block, imprint and licences, release build prep, app id, store texts, reviewer kit | P84 review, P82 secrets (Submission 2) |
| P87 | Store screenshots: built 22.12.2026, `docs/rebuild/p87-screenshots.md`. One command (`dart run tool/store_screenshots.dart`, needs a running Android emulator, uses no Supabase). About 6 MB of PNGs in `docs/store/screenshots/google-play/`; the App Store set is git-ignored. Not part of CI, only quick widget and file checks run there | E-270: our map draws the underground level of the Marienplatz station as a building on the square. Say if you prefer a fix in OpenStreetMap or in our style. On the first macOS build, please capture the App Store set in the simulator |

## Note, 27.12.2026, night: Discover tab, step 1

- The Discover tab exists behind the switch `discover` (off by default) with sample content only. Nothing
  for you to do yet.
- Update 28.12.2026: the proposal for the tables is written, `docs/handover/discover-content-proposal.md` (D133).
  It extends our open draft PR #127 (P125) instead of adding a second tour model, names the existing `city_zones` for
  quarters, and adds only themes. The stage and the news line need no table.
- The repository contract `DiscoverRepository` in `lib/features/discover_home/domain/` is new and public. Please
  look at it together with the tables; it needs your blessing before real data.
- Update 29.12.2026: cities, the reading row and the story of the day now come from data the app already loads (P171),
  with no extra request. Tours, themes and quarters still show samples until D133 is decided.
- New key on the device: `fact_discover_mix` (a counter and a timestamp, no personal data).
- Janek approved the package `flutter_local_notifications` (local notifications). He wants `just_audio`,
  `audio_service` and `audio_session` (audio while the phone is locked) as a proposal to you: yes or no?

## Nothing needed from you

- Archiving facts: Claude built the RPC with P92 (see the table above). Janek
  decided (21.12.2026): whoever collected an archived fact keeps it and its
  coins.
- Reviewer access: store reviewers prepare nothing remote; Janek prepares a
  reviewer account on site plus a video. No server bypass of the location check.
- Open questions decided without you or deferred: D15, D25, D30 (no server
  change); D19 (new package, Janek); after launch: D18, D23, D24, D26, D27,
  D28, D31. D2 to D13 were answered in PR #72 except D2, D3, D10, D11, which
  are covered above.
