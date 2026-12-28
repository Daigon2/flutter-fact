# Discover tab: content tables and read contract (proposal)

For Dairen, 28.12.2026. **Proposal only.** No migration, no code, nothing live. Sections marked "read" state what is in the
repository today, everything else is a suggestion.

## 1. Purpose

The Discover tab (E20, E21 in `docs/rebuild/queue.md`) shows sample content today, behind the switch `discover`.
It needs curated tours, themes, quarters and their pictures, in German and English, published by editors and readable by guests.
The stage, the news line and the other rows can be built from these and from what already exists.
Most of the tour part is in your queue already as draft PR #127 (P125), so this proposal extends that file instead of adding a second tour model.
Audio is sketched so that nothing here blocks it later, but it should not be built now.

## 2. What already exists and is reused

Read, paths under `supabase/migrations/` unless noted.

| What | Where | Used for |
|---|---|---|
| Cities with `status` draft, live, archived; texts per language | `20261021225153_foundation.sql:23-30`; view `public.cities` in `20261216100000_public_cities.sql:23` | city of every item, "other city" card |
| App languages de and en, checked at publication | `private.app_languages()`, `20261216140000_base_languages.sql:25` | same rule for all new texts |
| Facts draft, published, archived; published facts cannot be edited | `20261021225153_foundation.sql:104`; guard in `20261021225158_editorial_puzzles.sql:249`; `20261222100000_archive_fact.sql` | stops and theme members |
| Numbered zones per city, `facts.zone_id`, `public.facts.zone` (the code) | `20261021225153_foundation.sql:37`; policy `public_zone`, `20261021225158_editorial_puzzles.sql:427` | quarters (6.2) |
| Pictures with licence, author, source, alt text in de and en; bucket `published-media`, JPEG up to 1 MB | `20261021225158_editorial_puzzles.sql:25`; `20261223119500_editorial_pictures.sql:38-66, 214-249, 393-409` | covers, no new media pipeline |
| Editor commands: `has_role`, `operation_id`, `expected_version`, `audit_log`, receipts | `foundation.sql:87`; `editorial_puzzles.sql:262, 325` | all writes |
| `fact_runtime` owns privileged functions; `public` holds only views and invoker functions | ADR-011; `supabase/tests/database/00_katalog.test.sql` | contract shape |
| **Not on `main`:** `app.tour_starts`, `tour_routes`, texts and `tour_route_stops`, views `public.tour_starts` and `public.tour_routes`, editor commands | branch `origin/vorschlag/p125-themenrouten`, `20261223170000_tour_content.sql`, text `docs/rebuild/p125-vorschlag-themenrouten.md` | base for tours (D40) |

I found no tables or drafts for themes, named quarters or audio. The rally draft (#121) is a separate subject and is not touched.
D123 (`docs/handover/dairen-todo.md`) already notes that #127 lacks an end point, duration, length and linking sentences.

## 3. Proposed tables

All in `app`, RLS on, `status` draft, published, archived as in #127, no author columns (the actor is in `private.audit_log`,
so account deletion needs no change).

### 3.1 Tours: changes to the #127 file before it is merged

It has never been live, so it can be rewritten in place, as was done with `20261216140000`.

| Table | Added | Why |
|---|---|---|
| `tour_routes` | `cover_media_id uuid references app.media_assets` | picture with author and licence |
| `tour_routes` | `minutes smallint check (10..600)`, `length_m integer check (> 0)` | the card shows them; nothing computes them, the editor enters the walked values |
| `tour_routes` | `end_location geography(point,4326)` | start is the existing `tour_start_id`, the end is its own point |
| `tour_routes` | `published_at timestamptz`, set on first publication only | "new tour"; `updated_at` changes on every save |
| `tour_route_texts` | `question text` (leading question), `end_name text` | per language; `name` and `description` exist |
| new `tour_stop_texts` | `route_id, position, language_code`, `intro_line text null`, `linking text null`; FK to the stop, cascade | the one line before a stop (E20) and the sentence to the next one (D123, Janek has not decided it) |

Kept from #127: 3 to 20 stops, `unique(route_id,fact_id)`, `fact_id ... on delete restrict`, facts of the route's own city.

Publication additionally requires: ready cover, `minutes`, `length_m`, end point at least 50 m from the start point, `question` and
`end_name` in every app language, and each optional stop text in all languages or in none.

**Archived fact in a tour.** The stop row stays, the view leaves it out, the route disappears below 3 visible stops (as in #127).
The stored minutes and length then are slightly off, so `get_editor_tour_content` should show the route as "needs a look"
(`shown_stops` is already there). A running tour on a phone skips the stop; that is app work. Account deletion keeps the fact row
of a removed story and archives it (`20261223119000_account_deletion.sql:382-388`), so the restrict key does not block it.

### 3.2 Themes

| Table | Columns | Keys and checks |
|---|---|---|
| `themes` | `id`, `city_id null`, `slug`, `cover_media_id`, `sort_order`, `status`, `version`, `published_at`, `updated_at` | `slug` unique and fixed; `city_id` null means across cities |
| `theme_texts` | `theme_id`, `language_code`, `name`, `question` | PK `(theme_id, language_code)`, cascade |
| `theme_facts` | `theme_id`, `fact_id`, `position` | PK `(theme_id, fact_id)`, `fact_id` restrict |
| `theme_routes` | `theme_id`, `route_id`, `position` | PK `(theme_id, route_id)` |

Publication requires texts in all languages, a ready cover, at least 3 published facts, and for a city theme only facts and
routes of that city. The link tables exist because a fact cannot be edited after publication and can belong to several themes.

### 3.3 Quarters: the existing `city_zones`, given names

| Table | Added or new | Note |
|---|---|---|
| `city_zones` | add `slug`, `cover_media_id`, `sort_order`, `status` default draft, `version`, `published_at` | existing rows stay invisible in the new view |
| new `city_zone_texts` | `zone_id`, `language_code`, `name`, `question` | the old `label` has no language and stays unused |

No link tables. A fact belongs to a quarter through `facts.zone_id` (the editor contract accepts it already). A tour is listed
in a quarter when at least half of its visible stops lie there. Catch: `zone_id` must be set **before** a fact is published.
What the zone numbers of the legacy import meant I did not check; I assume no old codes need to survive.

### 3.4 Stage, news line, rows: no table

| Item | Derived from |
|---|---|
| Story of the day, guess question | `get_daily_feed` |
| Tour, theme, other city | the new views and `public.cities` |
| Five cards, mixing, ranking of news | app (`lib/features/discover_home/domain/`) |
| "New tour" | `tour_routes.published_at` |
| "Yesterday", "Continue" | on the device |
| Then and now nearby | historical pictures of facts, location stays on the device |
| Medal | `get_my_medals` (accounts only) |
| "To read", games, story counts | `public.facts`, existing puzzles, length of the id lists |

"New city" cannot be derived: `app.cities` has no date for going live. I would leave that occasion out for now.

### 3.5 Audio: prepared, not to be built now

| Table | Columns | Rules |
|---|---|---|
| `audio_tracks` | `id`, `kind` (`place`, `tour`, `theme`, `district`), one of `fact_id`, `route_id`, `theme_id`, `zone_id`, `language_code`, `storage_path`, `byte_size`, `duration_ms`, `content_sha256`, `voice`, `status`, `version` | exactly one target matching `kind`; one published track per target and language |
| `audio_chapters` | `track_id`, `position`, `fact_id`, `start_ms` | tour: one per stop, `start_ms` rising and below `duration_ms`; theme and quarter: the stories the recording tells |

`theme` and `district` are included because E21 keeps a piece per theme or quarter next to the tour. A separate bucket is needed
(`published-media` allows JPEG up to 1 MB), and `guard_media` only finalises JPEG, so audio should not go into `media_assets`.
A track is hidden as soon as one of its chapter facts is archived: a recording cannot be trimmed, and the reason may be that the
story is wrong. At 64 kbit/s mono a 2 minute piece is about 1 MB and a 20 minute tour about 10 MB per language (my arithmetic,
no recording exists). The migration comment on the bucket gives 1 GB for the free plan.

## 4. Read contract

Three views built like `public.cities` (`security_invoker`, `_i18n`, no German fallback in the app), plus `tour_starts` from #127.
The app loads them once, filters by `city_slug` itself and can cache them for offline use. No RPC, no per-user data.

| View | Columns | Row is visible when |
|---|---|---|
| `public.tour_routes` | as #127 (`id, slug, city_slug, start_slug, sort_order, fact_ids, _i18n`) plus `minutes, length_m, end_lat, end_lng, stops, cover, published_at` | route and start published, city live, 3 visible stops |
| `public.themes` | `id, slug, city_slug, sort_order, fact_ids, route_ids, cover, published_at, _i18n` | published, city live if set, at least 1 visible fact |
| `public.districts` | `id, slug, city_slug, zone, sort_order, route_ids, cover, published_at, _i18n` | published, city live, at least 1 visible fact |

"Visible fact" means published and not hidden by the reader's block list (`private.story_blocked`, as in `public.facts`).

```json
{ "id": "uuid", "slug": "muc-example", "city_slug": "muenchen", "start_slug": "muc-marienplatz",
  "minutes": 75, "length_m": 2400, "end_lat": 0.0, "end_lng": 0.0,
  "fact_ids": [11, 12, 13],
  "stops": [{ "fact_id": 11, "_i18n": { "de": { "intro_line": "...", "linking": null },
                                        "en": { "intro_line": "...", "linking": null } } }],
  "cover": { "small": "published-media/..._800.jpg", "large": "published-media/..._1600.jpg",
             "width": 1600, "height": 1067, "author": "...", "license": "CC BY-SA 4.0",
             "license_url": "https://...", "source_url": "https://...",
             "texts": { "de": { "alt_text": "..." }, "en": { "alt_text": "..." } } },
  "_i18n": { "de": { "name": "...", "question": "...", "description": "...", "end_name": "..." },
             "en": { "name": "...", "question": "...", "description": "...", "end_name": "..." } } }
```

`cover` comes from one definer function in `private`, keyed by kind and owner id, which returns null unless the owner is
published and the picture is ready. It reuses `private.picture_json` and `private.media_texts_json`. A withdrawn picture then
gives `cover: null` and the app shows its placeholder.

## 5. RLS and grants

- Every new table: RLS on, `revoke all` from `public, anon, authenticated, service_role`.
- `anon` and `authenticated`: `select` on the new tables, with policies "parent is published and city is live (or null)". The
  schema `app` is not exposed by the API, the views are the contract. Same pattern as #127.
- `city_zones` already has a policy that shows every zone of a live city to everyone. It should get `status='published'` too.
  `public.facts` only reads `code` from the table (`20261223119500_editorial_pictures.sql:739`), so this needs a test that
  `zone` is still filled for facts in unpublished zones, or the policy stays and only the view filters.
- `fact_runtime`: `select, insert, update` on parents, `select, insert, delete` on texts and links, `runtime_access` policies.
- Writes only through `save_editor_*`, `publish_*`, `archive_*` for tours (#127), themes and quarters, requiring `editor` or
  `admin`. The content pipeline signs in with its own account with the role `editor`. No direct table writes by clients.
- `00_katalog.test.sql`: add the views to the list of relations `anon` may read (line 60). No new `anon` function in `public`.
- pgTAP: drafts and archived rows invisible to guests, both languages required, archived fact in a route and a theme,
  blocked story, no write for guests and normal accounts, `operation_id` replay.

## 6. Decisions for you

1. **Base for tours.** (a) Extend the #127 file before merging. (b) Merge #127 as is and add a second migration. (c) New model.
   Recommendation: (a), nothing from #127 is live, and its branch already has an app adapter for the views.
2. **Quarters.** (a) Extend `city_zones`, membership through `facts.zone_id`. (b) New `districts` plus `district_facts`, which
   allows assigning published facts later and more than one quarter per fact. Recommendation: (a) if the pipeline sets the zone
   at import; otherwise (b).
3. **The next stop of a running tour.** The app wants it closed until arrival (E20), but `public.facts` gives every published
   text and position to every guest. (a) Rule of the app only. (b) The server withholds stop texts, which needs server state per
   walker, breaks offline use and clashes with "read anywhere". Recommendation: (a). It is a game rule, not protection, and
   nothing here should be described as secret.
4. **Editing published tours and themes.** (a) As #127: saving makes a draft, so the item is gone until published again.
   (b) Separate draft versions, as with puzzles. Recommendation: (a) for launch.
5. **Minutes and length.** (a) Entered by the editor. (b) Computed with the `walking-route` function at publication.
   Recommendation: (a), no new server dependency; the pipeline can compute and pass them.
6. **More D123 fields** (daylight only, step-free, serious, date of last walk). (a) Now as nullable columns. (b) When Janek has
   decided P150. Recommendation: (b), adding nullable columns later is cheap.
7. **Audio.** (a) Tables later, after the listening test. (b) Now, empty. Recommendation: (a). Open before that, and Janek's call:
   one continuous recording per tour with time marks (what Claude recommends after the listening samples), or a tour assembled
   from one piece per place. Section 3.5 covers the first; the second would need only `place` tracks and no tour track.
8. **Audio packages** (already asked): `just_audio`, `audio_service`, `audio_session` for playback with a locked phone, yes or no?

## 7. Deliberately left out

- A table for stage cards, news, mixing order or pinned highlights. If editors later want to pin a card, that is one small table.
- Server state of a walked tour, progress or listening position. It stays on the phone (D40 in #127).
- Search, likes, user-made tours, prices or coins for tours and audio.
- Small places (D132, separate proposal), rally (#121), walk-by notifications and background location.
- Audio upload, the storage finaliser and the generation of recordings.
- Covers depend on the Edge Function `editor-pictures`, which is not deployed yet (open item 4 in `dairen-todo.md`). Until
  then nothing with a required cover can be published.
