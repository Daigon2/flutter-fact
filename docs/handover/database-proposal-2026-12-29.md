# Database proposal, 29.12.2026

**PROPOSAL. Nothing here is live. No migration file exists for it. Dairen decides the schema.**

This extends `docs/handover/discover-content-proposal.md` (tours, themes, quarters, audio sketch; "D133") and the small places
table (D132, archived list). It does not repeat their columns. SQL below is a sketch, not tested against a database.
Questions numbered "D38" are questions from `docs/rebuild/fragen.md` and the plans; "D-08" is a task in `dairen-todo.md`.

## 0. Rules for every table here

Taken from the existing migrations and ADR-011.

- Tables in `app` (server-only in `private`), RLS on, `revoke all` from `public, anon, authenticated, service_role`.
- `public` holds only views and invoker functions. Privileged work sits in `private`, owned by `fact_runtime`.
- Writes only through commands with `operation_id`, `expected_version`, receipts and `audit_log`. No direct client writes.
- Texts per language in a `*_texts` table with `app.language_code`. Publishing requires every language in `private.app_languages()` (de, en).
- Multi-city: a city is data. Nothing may assume Munich.
- New `anon` functions and views go into `supabase/tests/database/00_katalog.test.sql`.
- Editorial content carries no author column; the actor is in `private.audit_log`.
- Every table with personal data joins account deletion. An erase function must grant `execute` to `postgres` (E-968).

## 1. Small places ("Kurz erklärt")

**Purpose.** A short text about a place, with its source as a small line (E22). No collecting, no coins, own pin. Meant for all of
Germany, later the world. The Munich set exists outside this repository (1,059 rows, four of them events that must be removed first, E-1023).
Further batches of texts pause until Munich stories are written (E23); the table can be built before that.

**Differences to the D132 table:** texts move to a texts table (repository style), `city_id` is optional (E19), `status` replaces
`is_published`, `part_of` and `coordinate_source` are added.

```sql
create table app.small_places (
  id uuid primary key default gen_random_uuid(),
  wikidata_id text not null unique check (wikidata_id ~ '^Q[0-9]+$'),   -- stable key for re-imports
  city_id uuid references app.cities on delete restrict,                -- null outside our cities
  country_code text not null check (country_code ~ '^[A-Z]{2}$'),
  part_of uuid references app.small_places on delete restrict,
  kind text not null check (kind in ('church','palace','museum','art','fountain','memorial','park',
                                     'square','cemetery','structure','house','inn')),
  tier text not null check (tier in ('known','small')),
  sensitive_kind text check (sensitive_kind in ('victims','perpetrators','accident')),
  sensitive boolean not null default false,
  location extensions.geography(point,4326) not null,
  coordinate_source text not null,
  status text not null default 'draft' check (status in ('draft','published','archived')),
  version bigint not null default 1,
  updated_at timestamptz not null default now());

create table app.small_place_texts (
  place_id uuid not null references app.small_places on delete cascade,
  language_code app.language_code not null,
  title text not null check (btrim(title) <> ''),
  body text not null check (length(btrim(body)) between 1 and 600),
  source_url text not null check (source_url ~ '^https://'),   -- the article in this language, or the one used
  source_title text not null,
  source_revision text,                                        -- article version the text was checked against
  source_license text not null,                                -- 'CC BY-SA 4.0'
  checked_at date not null,
  primary key (place_id, language_code));
```

**Indexes:** `gist (location) where status='published'`; btree on `city_id`, `part_of`; the search index from section 2.

**Loading by map area.**

```sql
public.get_small_places_in_area(p_south, p_west, p_north, p_east double precision,
                                p_language text, p_tier text default null, p_limit int default 500)
  -- returns id, title, kind, tier, sensitive, lat, lng
public.get_small_place(p_id uuid, p_language text)
  -- returns title, body, source_url, source_title, source_license
```

The app asks in fixed grid cells so results can be cached and used offline. Below a zoom level it asks for `tier='known'` only,
further out for nothing. The function refuses boxes larger than a set size (`22023`) and caps the limit. Guests have a 3 s
statement timeout, so keep each call small.

**RLS in words.** Guests and accounts read published places. A place in a city is visible only if that city is live; a place
without a city is visible when published. Nobody writes from a client.

**Who writes.** The content pipeline with its own account (role `editor`) through a batch command
`import_small_places(p_rows jsonb, p_operation uuid)`, at most 500 rows per call, upsert by `wikidata_id`. No service-role import.

**Tests.** Draft invisible to guests; publish without `en` or without source and licence fails; place in a draft city invisible;
place without city visible; box over the limit refused; same batch twice changes nothing; `EXPLAIN` shows the gist index for `anon`.

**Storage estimate (my arithmetic, not measured).** About 1.5 KB per place with two languages and indexes. Munich about 2 MB.
Germany (about 137,000 source articles, roughly half shown, so about 70,000 rows) about 100 MB, about 200 MB if all are loaded.
World scale means millions of rows and several GB. No document in this repository states the database size limit of our plan:
check it in the dashboard before the Germany import. The known limits are in `docs/rebuild/p128-bilder-der-redaktion.md`
(free: 1 GB file storage, 5 GB transfer, database traffic counts into the same 5 GB, exceeding leads to error 402 everywhere).

**Open question.** Own table or a type on `app.facts`? **Recommendation:** own table. Facts are immutable once published, carry
rewards and collections, and need a city.

## 2. Search across cities, stories and small places

**Purpose.** One search box. Typo tolerant, works with and without umlauts, both languages, across all cities.

| Option | For | Against |
|---|---|---|
| Full-text search (`tsvector`) | word stems, good for long text | no typo tolerance, one configuration per language, weak for proper names |
| Trigram (`pg_trgm`) | typos, parts of words, language independent, fits names | weak below 3 characters, no stems |

**Recommendation:** trigram over names and titles only. Full text of story bodies can come later and does not change this contract.

Umlauts: `unaccent` alone turns "ü" into "u", so "Muenchen" would miss. Normalise both sides the same way:

```sql
create extension if not exists pg_trgm  with schema extensions;
create extension if not exists unaccent with schema extensions;

create function private.search_norm(p text) returns text language sql immutable parallel safe set search_path='' as $$
  select extensions.unaccent('extensions.unaccent'::regdictionary,
         replace(replace(replace(replace(lower(p),'ä','ae'),'ö','oe'),'ü','ue'),'ß','ss')) $$;

create index on app.small_place_texts using gin (private.search_norm(title) extensions.gin_trgm_ops);
create index on app.fact_texts        using gin (private.search_norm(coalesce(title,'')||' '||coalesce(place,'')) extensions.gin_trgm_ops);
create index on app.city_texts        using gin (private.search_norm(name) extensions.gin_trgm_ops);
create index on app.city_aliases      using gin (private.search_norm(alias) extensions.gin_trgm_ops);
```

"Munchen" still matches "muenchen" by trigram similarity.

**Contract.** `public.search_places(p_query text, p_language text, p_lat double precision default null,
p_lng double precision default null, p_limit int default 20)` returns `type` (`city`, `story`, `place`), `id`, `title`,
`city_slug`, `lat`, `lng`. Query of 2 to 60 characters; below 3 characters prefix match only.

**Ranking.** Exact title, then prefix, then `word_similarity`. On equal score: city before story before small place, then
distance if a point was sent. The app sends the map centre, not the position of the person.

**Visibility.** Published only, city live, stories of blocked authors left out (`private.story_blocked`, as in `public.facts`).
The function is `security definer` owned by `fact_runtime`, with an invoker wrapper in `public`. Reason: with RLS applied to the
caller, Postgres may not use a trigram index. Check this with `EXPLAIN` as `anon`.

**Tests.** "Muenchen", "München", "Munchen" find the city; an alias works; English title found with `en`; draft, archived and
blocked entries absent; one letter returns nothing; under 3 s with 100,000 generated places.

**Open question.** Match titles only, or body text too? **Recommendation:** titles only. It also keeps a story that is meant to
be heard first from being read through the search.

## 3. Own tours (made of stories and small places)

**Purpose.** A person puts any story or small place into an own tour, also at home, and walks it later.

**What exists.** The app already plans and walks a tour from stories on the phone (`docs/rebuild/nv1-rundgang.md`);
`walking-route` accepts up to 21 points. Draft PR #127 holds editor routes only. Draft #121 stores rally plans, a different thing.
Proposal D40 keeps the *walked* tour on the phone. A *planned* list is not a movement profile.

| Table | Columns |
|---|---|
| `app.user_tours` | `id uuid` (from the phone), `user_id` fk profiles, `title` (1 to 60), `planned_on date null`, `version`, `created_at`, `updated_at` |
| `app.user_tour_stops` | `tour_id` cascade, `position`, `fact_id null`, `place_id null`, `check (num_nonnulls(fact_id, place_id) = 1)`, pk `(tour_id, position)`, no duplicate item per tour |

**Indexes:** `user_tours (user_id, updated_at desc)`; stops on `fact_id` and `place_id`.
**RLS in words.** Only the owner reads. Nobody else, no editor. Writes through `save_my_tour(p_tour jsonb, p_expected_version,
p_operation)` and `delete_my_tour(...)`; read through `get_my_tours()`. Limits: 50 tours per account, 1 to 20 stops (`54000`).
**Who writes.** Registered users. Guests keep tours on the phone; the app uploads them after sign-up.
**Deletion.** Rows go with the account. Add an erase function (rule in section 0).
**Tests.** Other account sees nothing; stop limits; a stop with both or neither target fails; archived fact is returned as
"gone" and keeps the tour; account deletion removes the rows; replay of the same operation.
**Open question.** Server sync at launch? **Recommendation:** yes for accounts. Planning at home and walking with the phone is
fine on one device too, so this task may follow after launch if time is short.

## 4. Curated tours with one audio recording

**Purpose.** 15 to 20 or more tours made by us, after the texts. Each has stops and **one continuous recording with a start time per stop**.

**Tables:** as in the Discover proposal, sections 3.1 (extend the #127 file) and 3.5 (audio). Changes:

- `audio_chapters`: primary key `(track_id, position)`, `position` equals the stop position of the route. Columns `fact_id`, `start_ms`.
- Publishing a tour track requires exactly one chapter per stop, same order, `start_ms` rising and below `duration_ms`.
- Editing the stops of a route hides its tracks until the chapters match again.
- Curated stops stay stories (`fact_id`). Small places are only in own tours.
- Before arrival a stop shows a short note about the place, the special story only on site (E22). Use
  `tour_stop_texts.intro_line` for it and allow about two sentences.
- One "Einführung" per quarter (audio kind `district`) is planned next to one or two tours per quarter (E23).

**RLS, writers, indexes:** as in the Discover proposal section 5. Read through `public.tour_routes`, with a column `audio`
(per language: `path`, `bytes`, `duration_ms`, `sha256`, `chapters`).
**Tests:** those of the Discover proposal, plus the three chapter rules above.
**Open question.** May a curated tour contain small places? **Recommendation:** not at launch.

The paid model for audio tours (first old town tour free) was talked about and is **not decided**. Nothing here builds it.

## 5. Audio file storage

| Point | Proposal |
|---|---|
| Bucket | `published-audio`, public, MIME `audio/mp4` (AAC, 64 kbit/s mono), file limit 20 MB |
| Path | `<track_id>/<sha256>.m4a`, never overwritten, a new recording is a new file |
| Upload | Edge Function `editor-audio` built like `editor-pictures`, role `editor`; no user session owns a file |
| Rows | `audio_tracks` references the path, checksum and size; `published-media` stays JPEG only |

**Estimate (my arithmetic).** About 10 MB per 20 minutes. 20 tours in two languages: about 400 MB of the 1 GB on the free plan.
5 GB transfer a month is about 500 downloads of one tour, shared with pictures and database. A plan change costs money and is
the owner's decision.

**Open question.** Public bucket? **Recommendation:** yes for launch. A later paid model needs a private bucket and signed
addresses, so the app should take the address from the server and never build it itself.

## 6. Quiz questions per story

**On hold since 31.12.2026,** the owner is rethinking the riddles. Do not build, see D-11 in `dairen-todo.md`.

**Purpose.** A question with three answers per story, serious stories included (decision E23), playable from the sofa, also by guests.

**Reuse instead of new tables:** `app.puzzles` (has `fact_id`), `puzzle_versions` with `evaluation_type='choice'`,
`puzzle_texts`, `puzzle_choices`, solutions in `private`. Mark quiz items with `presentation_type='quiz'`. Editors use the
existing puzzle draft and publish commands (P93).

- Added rule in `validate_puzzle`: a quiz has exactly 3 choices, in every language.
- New `public.reveal_quiz_answer(p_version uuid, p_language text, p_choice text)` for guests and accounts, like
  `reveal_daily_guess`: returns `correct`, `correct_choice_id`, `explanation`; stores nothing (progress of accounts: section 9); works only for `quiz`.
- New read `public.get_quiz(p_city_slug text, p_language text, p_exclude uuid[], p_limit int)`.
- `public.get_fact_puzzles` and `public.facts.puzzle_fit` must not treat quiz items as on-site puzzles.
- `submit_puzzle_answer` refuses quiz versions.

**RLS:** as for puzzles today; solutions never readable.
**Tests:** guest can reveal a quiz answer; cannot reveal an on-site puzzle; four choices refused; quiz never shows in a hunt; no coins booked.
**Open question.** Coins or score for quiz answers? **Recommendation:** none at launch. Puzzles pay 10 coins today; paying for a
question that any guest can reveal is open to abuse. This is a reward decision for the owner.

## 7. Serious stories

**Purpose.** Sober presentation: no hunt, no rally, no confetti, and optionally no notification (D125 and D58 in one column).
The walk notices concept also says "no puzzle". The newer decision E23 wants a quiz question for serious stories too and
sorts out later. So the column does not block quiz items; editors can archive single ones.

`app.facts.tone text not null default 'normal' check (tone in ('normal','serious','serious_silent'))`, shown as `tone` in
`public.facts` and set in the editor draft. It must stay changeable after publishing: new command `set_fact_tone(p_fact_id,
p_tone, p_expected_version, p_reason, p_operation)`, and `private.guard_fact` allows a change of this one column.
Small places already have `sensitive`.

**Tests:** editor only; audit row; change on a published fact works and nothing else can change; on-site puzzles of a serious story are not offered in a hunt.
**Open question.** Three values or a simple flag? **Recommendation:** three, as in the walk notices concept.

## 8. Riddle of the week

**Dropped (E25, 29.12.2026).** Do not build. The text stays as a record.

| Table | Columns |
|---|---|
| `app.weekly_riddles` | `week_start date` (Monday, check), `city_id null` (null = everywhere), `puzzle_id` fk puzzles, `unique nulls not distinct (week_start, city_id)` |

Read: `public.get_weekly_riddle(p_city_slug, p_language)` returns the city row of the current week, else the global one. Week
boundary in the time zone of the city, Europe/Berlin without a city. Guests answer with `reveal_quiz_answer`. Editors write
through `plan_weekly_riddle`. RLS: future weeks are not readable. The daily riddle already exists (`daily_stories`), and
endless play is `get_quiz`. The form of the weekly riddle is still open (the owner likes "Where is this?"): a picture can
use the existing `puzzle_texts.photo_media_id`.

**Tests:** future row invisible; fallback to global; wrong weekday refused.
**Open question.** One per city or one for all? **Recommendation:** one for all at launch.

## 9. City progress ("Munich 34 of 120")

**On hold since 31.12.2026,** together with section 6.

**Purpose.** Someone plays the riddles of a city from the sofa and sees how many are solved. Later idea from the call of
29.12.2026: a city counts as passed once all its riddles are solved, shown as its own book next to the travel book. This is
**not** the number of collected stories: `get_my_medals()` counts those and stays as it is.

| Table | Columns |
|---|---|
| `app.user_quiz_answers` | `user_id` fk profiles, `puzzle_id` fk puzzles, `is_solved`, `first_answered_at`, `updated_at`; pk `(user_id, puzzle_id)` |

**Total** is the number of published quiz items of the city, `have` the solved ones among them. A solved item stays solved.
**RLS in words.** Only the person reads their own rows. **Who writes.** Accounts through `answer_quiz(p_version, p_language,
p_choice, p_operation)`: it checks on the server, stores the row and returns the same answer as `reveal_quiz_answer`. Guests keep
their progress on the phone; it is not uploaded after sign-up, because the server never checked it.
**Read:** `public.get_my_quiz_progress()` returns `city_slug`, `have`, `total`.
**Deletion.** Rows go with the account (rule in section 0).
**Tests:** other account sees nothing; wrong answer first, right answer later counts once; archived quiz leaves both numbers; a
second city has its own numbers; account deletion removes the rows; no coins booked.
**Open question.** Table at launch, or progress only on the phone? **Recommendation:** table at launch, otherwise progress is lost
with the phone. If time is short, the phone alone is enough for the first weeks.

## 10. City wish

**Purpose.** "No stories here yet. Wish for this city." One small table. Pulled forward by the owner (E23, P176).
Not built in the app; he wants a sketch of the screen first.

| Table | Columns |
|---|---|
| `app.city_wishes` | `id`, `name_norm`, `name`, `country_code`, `user_id null`, `created_at`; unique `(user_id, name_norm, country_code)` |

`public.wish_city(p_name text, p_country text)`, name 2 to 80 characters. **Abuse limit:** accounts only, at most 5 wishes per
account, `54000` above. Guests can not write (an open `anon` insert is easy to flood). No coordinates are stored. Editors read
counts through `list_city_wishes`. Rows go with the account.

**Tests:** guest refused; sixth wish refused; same city twice stores once; only editors read; deletion removes rows.
**Open question.** May guests wish too? **Recommendation:** no.

## 11. Weimar

Weimar follows shortly after Munich. It needs rows only: `app.cities` and `app.city_texts` (de, en), like
`20261223110000_base_data.sql`. Keep it `draft` until enough stories are published.
