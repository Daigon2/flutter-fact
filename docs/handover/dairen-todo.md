# Dairen: to-do list

As of 29.12.2026. Older history, unchanged: `docs/protocol/dairen-todo-archive-2026-12.md` (references like "Must 5" point there).

## Start here

Paste this into Codex:

> Read AGENTS.md and docs/handover/dairen-todo.md, then start with the first open task in part A: show me your plan and wait for
> my yes before you touch the live Supabase project, GitHub settings or `main`.

**Where we are.** The app is largely built. New areas sit behind switches that are off. Live Supabase had no accounts and no
content at the last record in the repository. Launch city is Munich, Weimar shortly after.

**Rules.** A merge to `main` may reach production: treat it that way. Schema changes are new migration files with pgTAP
(ADR-011). Never edit a live file. Never run `supabase config push`. Secrets never go into chat, issues or this public repository.

**Reading IDs.** `D-05` is a task here. `D38` (no hyphen) is a question in `docs/rebuild/fragen.md` or a plan in `docs/rebuild/`.
"Owner" is Janek. Mark a task `[done]` in the same change that finishes it.

## Decided 29.12.2026 (for background; E22 and E23 in `docs/rebuild/queue.md`)

- **Map first:** Discover is a sheet over the map, not its own tab. The app still shows a tab today, Claude changes that.
- Places are searchable, not only cities. Any story or small place can go into an own tour.
- First 30 Munich texts, then curated tours, 15 to 20 or more in the end. One continuous recording per tour.
- Riddles from the sofa were planned for the launch. On hold since 31.12.2026, see D-11. The riddle of the week is dropped.
- A quiz question for every story, serious ones too. It is written later, from the finished stories.
- City wish is pulled forward. Small places pause until Munich is written.
- Rally and scavenger hunt move to version 2.

## A) Build the database now (in this order; D-12 may move up)

### D-01 Local database from zero [done 30.12.2026]
- Why: every later task is tested here first.
- Read: `CLAUDE.md`, `docs/operations/dev-setup.md`, `docs/engineering/quality-gates.md`, `docs/decisions/adr/ADR-011-backend-schema-dairen.md`.
- Do: `npx supabase@2.116.0 db start`, `db reset`, `test db`.
- Done: `db start`, `db reset` and `test db` passed locally on 30.12.2026
  (42 migrations, 36 test files, 1,692 assertions). Decides: you. Blocks: D-06 to D-13.

### D-02 Check the live project (read only)
- Why: documents disagree on the last live file (`20261223118000` or `20261223119500`).
- Read: `supabase/migrations/`, `docs/rebuild/p91-einspielbarer-stand.md`.
- Do: compare the live migration list with the folder. Run security and performance advisors. Review the files that went live without
  your SQL review (from `20261222090000` on; new coin policies in `20261222190000`) and the CI gates 5d and 5e. Open checks: D73 and
  the D14 to D22 and D29 notes (archive "Must before T0" 4).
  Close draft PR #97 (its change is in `main`). Verify direct database login for `pg_dump`.
- Done: list matches, findings noted, #97 closed. Fixes only as new files. Decides: you. Blocks: D-03, D-05.

  **Audit 30.12.2026:** live and repository each contain the same 42 migrations
  through `20261223119500`; PR #97 was closed as obsolete. Production still has
  zero users, facts, media objects and account closures. Local Gates 5d and 5f
  passed. See `docs/handover/dairen-audit-2026-12-30.md` for findings and the
  remaining direct database login check. D-02 stays open until those are resolved.

### D-03 Deploy `editor-pictures`
- Why: no cover or story picture can be published without it.
- Read: `docs/rebuild/p128-bilder-der-redaktion.md` ("Einspielen").
- Decision 30.12: the image bucket must be private and use short-lived signed
  links. The current public bucket conflicts with this. Deploy only after the
  new migration, URL contract and tests have been reviewed in a PR.
- Do: `npx supabase@2.116.0 functions deploy editor-pictures --project-ref <ref>`.
- Done: a test upload with an editor account works. Decides: you (owner approved the feature). Blocks: D-09.

### D-04 Editor role for the owner
- Why: without it no story goes live.
- Read: archive "Must before T0" 6, `docs/rebuild/p93-redaktionsvertraege.md`, `docs/rebuild/p122-stammdaten-und-faktenweg.md`.
- Do: after he signs up (needs D-20), add role `admin` for his account in `private.user_roles`. `admin` passes every editor and moderator check.
- Done: `select role from private.user_roles` shows it; `tool/import_pipeline_facts.dart` can save a draft. Blocks: first content.

### D-05 Nightly encrypted backup
- Why: the free plan has no daily backup, and it must run before the first real account or content.
- Read: `docs/operations/sicherung.md`, `tool/backup/`.
- Decision 30.12: use a private GitHub repository and retain encrypted dumps
  for 30 days. Repository, keys and secrets still need setup.
- Do: decide D127 (own backup role; recommended yes) and D128 (CI runs a real restore; recommended yes). Owner picks the storage
  place (J374) and keys. Set up the job. Restore once. Before any `db reset --linked` read the three SQL lines there (E-1000).
- Done: one night ran and its restore was tested. Blocks: real content.

### D-06 Story tone (serious stories)
- Why: serious stories must be told soberly and must not be turned into a game, and the flag must be fixable after publishing.
- Read: `database-proposal-2026-12-29.md` section 7, `docs/rebuild/p147-walk-notices.md` section 6.
- Do: decide D125 (recommended yes, three values), migration, pgTAP.
- Done: `test db` green, `tone` in `public.facts`. Blocks: walk notices.

### D-07 Editor corrections
- Why: a published story can only be archived today, while readers can already report mistakes.
- Read: archive section "Three questions" and "Four short ones", `docs/rebuild/p121-geschichten-danach.md`, `fragen.md` D38, D39.
- Do: decide and build: D71/D39 `correct_published_fact` as a new revision (before launch), D38 walking hints in the editor
  contract, D70 `reopen_submission` and `restore_fact`, D72 overlapping report and takedown rights.
- Done: pgTAP for each. Claude writes drafts if you prefer to review. Blocks: D38 before the pipeline import of hints.

### D-08 Small places and search
- Why: people search for places, not only cities, and the map gets short entries for places.
- Read: proposal sections 1 and 2.
- New since 31.12.2026: every point is checked against OpenStreetMap. Only confirmed places may be shown (1,416 of 1,772 so
  far). Import only those, or add a flag that the public read respects. Our local file marks them as `auf_karte`.
- Do: answer D132 (own table recommended), create tables, RPCs, trigram indexes, batch import, pgTAP. Check the database size limit of the plan first.
- **New since 01.01.2027, read this first:** `places-proposal-2027-01-01.md` joins D-08, D-34 and the places outside a FACT city
  (D27, D36) into one model and one search. It replaces section 2 of the December proposal. Nine decisions, each with a
  recommendation; answer them with yes or no, then start with its step 1. The search was measured in a local Postgres.
- Done: search finds "Muenchen" and "München"; area query uses the index as `anon`. Blocks: small places in the app, own tours with places (D-13).

### D-09 Curated tours, themes, quarters
- Why: the Discover sheet shows sample content until these exist.
- Read: `discover-content-proposal.md` (eight decisions, section 6), draft PR #127, `docs/rebuild/p125-vorschlag-themenrouten.md`
  on its branch `vorschlag/p125-themenrouten`, `lib/features/discover_home/domain/`.
- Do: answer D133, D40, D66. Extend the #127 file, give it a timestamp after the last applied migration, add themes and quarters.
  Bless the public `DiscoverRepository` contract.
- Done: views readable as guest, pgTAP green. Claude then connects the app. Blocks: D-10 tour audio, real tours.

### D-10 Audio tracks and storage
- Why: curated tours get one continuous recording with a start time per stop.
- Read: proposal sections 4 and 5, Discover proposal 3.5.
- Do: tables, bucket `published-audio`, upload function, chapter rules. Watch the free plan limits.
- Done: one test track published and read through `public.tour_routes`. Blocks: audio in the app.

### D-11 Quiz and progress: ON HOLD, do not build yet
- **On hold since 31.12.2026.** The riddle of the week is dropped for good (E25), skip proposal section 8. The owner now
  separates two kinds: city riddles for home, not tied to a story, and riddles on site for the scavenger hunt. Both need
  research first, so the tables will look different. We send a new proposal. The rest below is background only.
- Why: riddles from the sofa are part of the launch, for guests too.
- Read: proposal sections 6, 8, 9.
- Do: quiz on the existing puzzle tables, guest reveal function, weekly riddle table, one small table for solved
  riddles per account ("Munich 34 of 120" counts riddles, not collected stories).
- Done: a guest answers a quiz; an on-site puzzle solution stays secret. Owner decides coins (recommended none). Blocks: quiz in the app.

### D-12 City wish (small, can go right after D-01)
- Why: the owner pulled it forward; it shows where people want stories.
- Read: proposal section 10, `docs/rebuild/queue.md` P176.
- Do: table, `wish_city`, limit, pgTAP including account deletion.
- Done: `test db` green. The owner still wants to see a sketch of the screen. Decides: you (table), owner (guests).

### D-13 Own tours and Weimar
- Why: own tours are planned at home; Weimar comes shortly after Munich.
- Read: proposal sections 3 and 11.
- Do: own tour tables (may follow launch), Weimar city rows as `draft`.
- Done: pgTAP including account deletion. Own tours with small places need D-08.

## B) Accounts and DevOps (only you)

### D-20 Mail in production
- Why: without it no tester gets a confirmation or reset mail.
- Read: `docs/rebuild/p74-p81-kennung-und-ruecksprung.md`, `supabase/templates/`, archive "Must before T0" 5.
- Do: owner enters SMTP values (sender name "FACT") if his dashboard access allows it. You set site URL (page still open, J121),
  redirect `com.factguide.app://passwort-neu` exactly, and paste both templates, keeping `{{ .ConfirmationURL }}`.
- Done: a real reset mail opens the app on Android and iOS. Blocks: D-04, tests. Order: first in B.

### D-21 Check the routing key and functions
- Why: "Weg zeigen" draws a straight line while `ORS_API_KEY` is wrong (last record 24.12.2026).
- Read: `docs/rebuild/p41-fussweg.md`. Do: owner re-enters the value; you check.
- Done: the line above the map says "zu Fuß".

### D-22 App on your iPhone and the owner's iPhone
- Why: the app never ran on a real iPhone.
- Read: `.github/workflows/ios.yml`, `docs/store/release-builds.md` (iOS), `docs/operations/handytest.md`.
- Today: GitHub builds unsigned and starts it in the simulator. It runs on `claude/**` pushes that touch `ios/`, `pubspec.*` or
  the workflow, and by hand. No signing exists. Bundle id `com.factguide.app`, iPhone only, iOS 15 or later.
- Needs from owner: the Apple Developer account (missing), then an App Store Connect API key.
- Do (recommended): signed build job with that key, upload to TestFlight, add both of you as testers. Store the key in the
  `release` environment (D-24). On an individual account you may only get App Store Connect access, not the team (not verified).
- Fallback without the account: if you have a Mac, install by cable with a free Apple ID; such installs expire after about 7 days
  (Apple rule, not verified in this repository).
- At the first signed build: privacy report, `sentry-cocoa` resolves, Swift channel `fact/photo_backup` (D97), `NSPhotoLibraryAddUsageDescription`,
  App Store screenshots (`docs/rebuild/p87-screenshots.md`).
- Done: both phones run a build that talks to the live backend.

### D-23 App on your Android phone and device check
- Why: the owner has no Android phone, and several things cannot be tested in an emulator.
- Do: `flutter build apk --release --dart-define-from-file=env.json` (debug-signed, own device only). Run `handytest.md`.
  Check privacy link, password reset return, location age (P72, P74, P77). Consider being one of the 12 Google testers.
- Done: results noted as "gut" or what happened.

### D-24 GitHub environment `release` and release pipeline
- Why: no store build without it. There is no environment yet (checked 29.12.2026).
- Read: `docs/store/release-builds.md`, `docs/store/go-live.md`.
- Do: protected environment, secrets (names below), AAB workflow. Claude writes workflow files if you want.
  Owner creates the upload key and holds Play App Signing.
- Done: a signed AAB comes out of CI. Also measure 16 KB alignment on it (E-253).

| Secret | Where | Value from |
|---|---|---|
| `ORS_API_KEY` | Supabase function secrets | owner |
| SMTP host, port, user, password | Supabase auth settings | owner, mail provider |
| `SENTRY_DSN` | `release` environment, never print it | owner, once the Sentry project exists |
| `ANDROID_UPLOAD_KEYSTORE_BASE64`, `_STORE_PASSWORD`, `_KEY_ALIAS`, `_KEY_PASSWORD` (each with prefix `ANDROID_UPLOAD_`) | `release` environment | owner |

### D-25 How `main` reaches production after first content
- Why: agreed on 22.12.2026: automatic only while the database holds no real content, then reviewed deploys.
- Do: decide the "Deploy to production" switch and the path (D2). Deploys apply every missing file in order.
- Done: written down in this repository. Also: say who watches logs and failures. Blocks: real content.

### D-26 Account deletion, finishing
- Why: both stores test it, and the privacy page needs numbers.
- Read: `docs/rebuild/p79-vorschlag-konto-loeschen.md`.
- Do: turn off "Write audit logs to the database" (D77, E-712). Delete a real test account (owner creates it). Give the owner the
  retention time of backups and logs. Say who handles deletion requests without the app and keeps the re-delete list after a restore.
- Done: test account gone, numbers handed over. Before store submission.

**When D-02 to D-05 and D-20 are done, tell the owner.** Claude then runs a short live test (mails, sign-up, Edge Functions).

## C) Decisions and sign-offs we need from you

### D-30 Location "always" after the first "Losspazieren"
- Why: the notification when you walk past a story is the core feature and part of the first release.
- Read: `docs/rebuild/p147-walk-notices.md`, `fragen.md` J401.
- Decide: ask "always" after the first walk (stage 2). Until then "while in use", only during a walk or tour. The concept was
  written for "while in use", so privacy texts, `Info.plist`, Android background location and the Google declaration change.
- Also from that concept: D126 radius per place, D130 footpath file per city, D131 new feature `walk`, one IANA zone per city
  (`app.cities.timezone` exists, the app does not read it yet), collect until midnight as a second server path, one location stream.
- Recommendation: yes to all, stage 2 after real phone tests. Done: answer noted in `fragen.md`. Blocks: walk notices.

### D-31 Packages
- `just_audio`, `audio_service`, `audio_session` (audio with a locked phone): recommended yes. Blocks audio in the app.
- `flutter_local_notifications`: owner approved it, your blessing belongs to D-30.

### D-32 Smaller points (none blocks the launch database; answer in one go)
- D34: store proof of age 16? Recommendation: later, with versioned terms.
- D92 `get_my_roles()`: yes. D93 final rejection `is_final`: yes. D94 editors approve own stories: keep while there are two of you.
- D129 `has_author` in `public.facts`: propose yes, not urgent.
- E-270: the map draws the Marienplatz underground level as a building. Fix in OpenStreetMap or in our style?
- D37 statistics for four small tables: SQL in `docs/rebuild/p113-echter-server.md`.
- D74, D75, D76, D78, D79 (account deletion) were built as recommended: object if you disagree.

### D-33 Map host contract for "map first"
- Why: the sheet covers part of the map, and the owner wants to tap a tour line like in Komoot.
- Read: `docs/rebuild/p173-karte-zuerst.md` section 6 (D1 to D4), E24 in `docs/rebuild/queue.md`.
- Decide: (1) a bottom inset in `MapViewport`, or moving the map with the sheet in Flutter; (2) a `lineTaps` stream on the map
  host plus a "tappable" flag on route lines, balloons win over lines; (3) detail routes under `/map`, the discover branch goes
  away; (4) keep the default Android embedding of the map.
- Recommendation: yes to 2, 3 and 4. For 1 wait for the prototype, Claude reports which way looks right on a phone.
- Done: answer noted in `fragen.md`. Blocks: the final look of the map screen, not the database.

### D-34 A picture for every town in Germany (P177)
- Why: whoever types a town into the search must see a picture of it, never an empty page.
- Do: answer decisions 6 to 8 in `places-proposal-2027-01-01.md`, together with D-08. Pictures can follow later, towns and
  search do not wait for them. Claude prepares the data.
- Size, measured on 100 places on 30.12.2026: 14,666 places (municipalities and city districts), one picture
  each. About one in three shows the neighbouring place, so the row also needs its name and distance.

## D) Later (do not start now)

- **Draft PRs, each needs your yes, `main` goes live.** Comments #119 (D48, D53, D54), photos #125 (D46, D60 to D62, D95, D96,
  D99, D100, D102, D103, D120), questions about a place to an AI #126 (D49, D63, D64), rally #121 (version 2; D42 to D45, D51,
  D55 to D57, D80, D81, D90, D104 to D122; details `docs/rebuild/nv1-rallye.md`). Before any merge give the migration a
  timestamp after the last applied one, or `db push` refuses it. Keep the function lists in `00_katalog.test.sql` together.
  Each erase function needs a grant to `postgres` (E-968).
- Two simultaneous reports can pass the daily limit of 10 (E-485); the fix sits in draft #119 and can be taken alone.
- D62: Pro plan. **Decided by Janek on 29.12.2026, he pays the 25 dollars a month.** Nothing is switched yet: do it together
  right before the first real photo upload (facts and town pictures, about 4 GB for all towns), and leave the spend cap on.
- D36 stories outside our cities (`docs/rebuild/p106-orte-ausserhalb.md`).
- D123 extra tour fields (with D-09 when the owner decides P150). D124 package `camera` for "then and now".
- Stay signed in on a new Android device (Google requirement from April 2027).
- Idea, **not decided:** paywall for audio tours, first old town tour free.
- AI check of submitted stories: idea only.

## What Claude does meanwhile (so nothing is done twice)

- The app: map with the Discover sheet, search, own tours, quiz screens, audio screens (after D-31), connecting to your views and RPCs.
- Content: stories, small places (removes the four event entries first, E-1023), quiz questions, tour scripts, pictures.
- Claude does **not** write migrations for D-06 to D-13 unless you ask, and never deploys your drafts. It reviews your PRs on request.
- Queue: `docs/rebuild/queue.md`. State: `HANDOFF.md`.
- With the owner: store texts, legal pages, tester list, reviewer account (`docs/store/prueferpaket.md`; never delete that account).
