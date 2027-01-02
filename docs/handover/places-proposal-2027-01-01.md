# Places and search: one proposal for three models, 01.01.2027

**PROPOSAL for Dairen. Nothing here is live and no migration file exists.** The tables are a sketch that was not run. The
search idea was measured in a throwaway Postgres 17 (section 3). Say yes or no per decision in section 1, then Codex can build
section 7 step by step.

It joins D-08 (small places and search), D-34 (a picture for every town, P177) and D36/D27 (stories outside a FACT city, P106).
It replaces section 2 and changes section 1 of `database-proposal-2026-12-29.md` ("the December proposal"). P106 stays valid.

Citations: `foundation:24` means line 24 of the migration whose name ends in `_foundation.sql`. Same for `editorial_puzzles`,
`report_block`, `base_languages`, `puzzle_answers`, `creator_stories`, `account_deletion` and `editorial_pictures`.

## 0. The idea in short

| Table | Answers | Rows |
|---|---|---|
| `app.localities` (new) | Which towns and city districts exist, where, in which county? Reference data, no content | 14,666 for Germany |
| `app.cities` (exists) | Where do stories, collecting, medals and time zone hang? | a few |
| `app.small_places` (new, D132) | Short text about one fountain or church | 1,416 ready, later maybe 70,000 |

Cities and small places each point to a locality. One function searches all of them. Nothing is merged into one big table.

## 1. Decisions

**1. Three tables with one shared reference list, instead of one table for all?** Recommendation: **yes.**
- Why: a row in `app.cities` with status `live` shows up in `public.cities`, and facts, medals and rankings hang on it (P106, section 2). 14,666 towns do not belong there.
- Later change: adding a link is cheap. Splitting a merged table after stories hang on it is expensive, because a published fact can not move to another city (`editorial_puzzles:245-249`). Until then: the phone can search cities and stories (P174 S2, not built yet).

**2. Small places as an own table (D132)?** Recommendation: **yes, without `city_id`.** Use `locality_id`, and let only the row's own status decide visibility.
- Why: the December rule hides places in a city that is not live. Weimar as `draft` would lose its places while every village around it shows them.
- Later change: cheap while the table is empty. Until then: no small places in the app.

**3. Stories outside a FACT city (P106, `kind = 'place'` in `app.cities`)?** Recommendation: **yes to P106, built after launch.** Now only add `cities.locality_id`, unique.
- Why: later `create_place` picks a locality and copies name, country and centre. The unique link stops "Garmisch" and "Garmisch-Partenkirchen" from becoming two rows for one town.
- Later change: cheap, one column. Until then: such stories wait in review, as today.

**4. One search function for all types, and the phone still answers for stories?** Recommendation: **yes.**
- Why: the app already loads every published story once (`lib/features/facts/application/fact_providers.dart:101`). It only needs the server for towns and small places. The contract has the type `story` from the start, so the switch needs no new function.
- Later change: cheap, the app changes the list of types it asks for. Until then: P174 step S2 works without a server.

**5. Matching with `pg_trgm` only, no `unaccent`?** Recommendation: **yes.**
- Why: `unaccent` turns "ü" into "u" and is not immutable, so an index on it needs a workaround. A small SQL function can build both spellings, exactly like the app does in `lib/core/localization/search_text.dart`. Store the result in a generated column, this was up to 30 times faster (section 3).
- Later change: cheap, rebuild the indexes. Until then: nothing blocked.

**6. Town pictures in the existing picture tables and bucket, as our own copy?** Recommendation: **yes.** Reuse `app.media_assets`, `app.media_texts` and `published-media`, add one link table.
- Why: credit check, withdrawal and file check exist and have tests (`editorial_pictures:214-289`). A remote address can break any day, sends the phone's IP address to a third party, and can never become `ready` (`editorial_puzzles:37`).
- Later change: expensive in time, because every picture would be registered again. Until then: the app shows the map for a town without a picture (P174, section 2.4).

**7. "Picture from a neighbouring place" as a pointer to that place?** Recommendation: **yes**, `picture_from_id`, no second picture row.
- Why: if the neighbour gets a better picture or loses one, all borrowers follow. Name and distance come from the two rows and can not go stale.
- Later change: cheap. Until then: nothing.

**8. Import only what somebody approved (owner decides what counts)?** Recommendation: **grade 2 or 3 plus a sample per batch that Janek looked at.**
- Why: today every one of the 5,146 finished pictures is marked unchecked. The grades come from a model. In three random samples of 48, 42, 44 and 39 were good. One picture showed a neighbouring place without saying so; a text search found about 15 such cases, and they are being replaced.
- Later change: cheap, withdraw single pictures. Until then: import towns without pictures.

**9. Guests may search without a counter per person?** Recommendation: **yes at launch**, with the hard limits in section 3.
- Why: names of towns are public, and a counter would have to store who searches what.
- Later change: cheap, put an Edge Function in front. Until then: nothing.

## 2. Tables (sketch, not run)

Conventions kept: tables in `app`, RLS on, no client rights, work done by `fact_runtime` (ADR-011, `foundation:142-173`).

```sql
create table app.localities (
 id uuid primary key default gen_random_uuid(),
 source_key text not null unique check(source_key ~ '^[a-z]+:[A-Za-z0-9]+$'),  -- 'ags:09162000', 'wikidata:Q…'
 kind text not null check(kind in ('municipality','borough','district')),
 name text not null check(btrim(name)<>''),
 country_code text not null check(country_code ~ '^[A-Z]{2}$'),
 region text, county text,
 parent_id uuid references app.localities on delete restrict,
 location extensions.geography(point,4326) not null,
 picture_from_id uuid references app.localities on delete restrict,
 import_batch text not null, updated_at timestamptz not null default now(),
 search_key text not null generated always as (private.search_key(name)) stored,  -- section 3, create the function first
 check((kind='municipality')=(parent_id is null)),
 check(kind<>'municipality' or region is not null),
 check(picture_from_id is distinct from id));
create index localities_parent on app.localities(parent_id) where parent_id is not null;
create index localities_picture_from on app.localities(picture_from_id) where picture_from_id is not null;
create index localities_location on app.localities using gist(location);

-- Only names that differ: 'Cologne', old names. No row means: same name in every language.
create table app.locality_names (
 locality_id uuid not null references app.localities on delete restrict,
 language_code app.language_code not null, name text not null check(btrim(name)<>''),
 is_display boolean not null default false, search_key text not null generated always as (private.search_key(name)) stored,
 primary key(locality_id,language_code,name));
create unique index locality_display_name on app.locality_names(locality_id,language_code) where is_display;

create table app.locality_media (
 locality_id uuid primary key references app.localities on delete restrict,
 media_id uuid not null references app.media_assets on delete restrict);
create index locality_media_asset on app.locality_media(media_id);

alter table app.cities add column locality_id uuid unique references app.localities on delete restrict;
```

`app.small_places` and `app.small_place_texts` as in the December proposal, section 1, but without `city_id` and with
`locality_id uuid references app.localities on delete restrict` (null in a forest or on a lake), `import_batch text not null`,
`point_confirmed boolean not null default false` and `check(status<>'published' or point_confirmed)`.

Rights, for each new table `t`:

```sql
alter table app.t enable row level security;
revoke all on app.t from public,anon,authenticated,service_role;
grant select,insert,update,delete on app.t to fact_runtime;
create policy runtime_access on app.t to fact_runtime using(true) with check(true);
-- Missing today: the runtime role can not read aliases (editorial_puzzles:396 leaves them out).
grant select on app.city_aliases to fact_runtime;
create policy runtime_access on app.city_aliases for select to fact_runtime using(true);
```

`anon` and `authenticated` get no right on the new tables. They read only through functions.

**Two traps in the existing tests.** `99_konto_loeschen_weg.test.sql` wants every new table in its list `ohne` (line 42). It also
rejects text columns whose name ends in `author` (line 85), so the "author" from D-34 must stay `attribution`, as in `media_assets`.

## 3. Search

```sql
public.search_places(p_query text, p_language text, p_lat double precision default null, p_lng double precision default null,
  p_types text[] default null, p_limit integer default 20) returns jsonb   -- invoker wrapper around private.search_places
```

```json
{"has_more": false, "items": [{"type": "locality", "id": "…", "kind": "municipality", "name": "Neustadt in Holstein",
  "addition": "Kreis Ostholstein", "city_slug": null, "lat": 54.1, "lng": 10.8, "fit": 1,
  "picture": {"small": "…", "large": "…", "author": "…", "license": "…", "license_url": "…", "source_url": "…",
              "texts": {}, "relation": "own", "shows": null, "distance_km": null}}]}
```

- **Types:** `city`, `locality`, `story`, `small_place`. A locality that belongs to a live city appears once, as `city`.
- **Addition:** district: name of its town. Municipality: county, or the region if the county is missing or equals the name. Small place: its locality. Story: its city.
- **Picture** only for `city` and `locality`. Keys as in `picture_json` (`editorial_pictures:393`), so the app keeps its credit line. `relation` is `own`, `city` or `nearby`. Paths, not addresses, as today.

**Spelling.** One function makes both forms, one builds the indexed text. `normalize` inside an immutable function is already used in `puzzle_answers:180-188`.

```sql
create extension if not exists pg_trgm with schema extensions;
-- lower case; drop apostrophes; long form ä→ae, short form ä→a; ß→ss; other accents off; the rest becomes one space
create function private.search_words(p_text text,p_long boolean) returns text language sql immutable parallel safe set search_path='' …;
-- both forms, both again without spaces, and 'st sankt' if either word occurs
create function private.search_key(p_name text) returns text language sql immutable parallel safe set search_path='' …;
create index localities_search on app.localities using gin(search_key extensions.gin_trgm_ops);
-- the same column and index for locality_names.name, city_texts.name, city_aliases.alias, small_place_texts.title,
-- later fact_texts.place and title
```

Both stay owned by `postgres` with `execute` for `fact_runtime`, like `app_languages` (`base_languages:23-35`). Without that
right on **both** functions every command that writes such a table fails with `permission denied` (tested).

**Measured on 01.01.2027** on a laptop, Postgres 17.6, 14,666 real town names plus 100,100 generated entries:

| Query | Index on the function | Stored column |
|---|---|---|
| "ber", first 2,000 hits | 620 to 650 ms | 22 ms |
| "neustadt", 361 hits | 116 ms | 6 ms |
| typing error "Regensbrug", "Nürmberg" | 35 ms, 516 ms | 8 ms, 39 ms |
| direct read as `anon` under RLS, no index used | 36 s | 69 ms |

So the function must be `security definer`: under RLS Postgres really skips the trigram index. `like any` uses the index, and
`set pg_trgm.word_similarity_threshold` works on the function. "Regensburg" and "Nürnberg" came first for the two typing errors.

**How a query runs**
1. Length 3 to 60 characters after cleaning, at most 5 words, else `22023`. One and two characters are answered on the phone. No German town or district in our list has a name that short.
2. Candidates: `search_key(name) like any(…)` with the typed words of three letters or more. This uses the trigram index.
3. Fit: 0 whole name, 1 start of name, 2 start of other words, 3 inside a word, all in plain SQL.
4. Only if nothing was found: typing errors. Candidates by `word_similarity` of at least 0.25, best 200, then an exact check with the app's rule (one error from 5 letters, two from 9, swapped neighbours count as one, first letter must match). Towns and cities only.
5. Order: fit, then city, municipality, district, story, small place, then distance to the map centre. A hit in a story title comes after all names.

**Two rules the P174 plan needs in addition**, found by running its examples over the real list:
- At least one typed word must match the **name**, not only the addition. Otherwise "München" returns 101 places instead of 12, because "Landkreis München" matches too.
- Municipalities come before districts. "Frankfurt" has 49 hits at the same fit, 47 of them districts.

"Neustadt" has 46 hits, so `has_more` matters and the app should say "type more".

**Language.** Town names match in every language, stories and small places only in `p_language`. Only seven German towns
really have an English name of their own (Cologne, Munich, Nuremberg, Hanover, Brunswick, Hamelin, Constance), they are in our data for `locality_names`. County names stay German, a wording question for the owner.

**Limits for `anon`.** `p_limit` is cut to 20. No free text search in story bodies. Call it with POST, so the typed text is not part of
a web address. The app waits 400 ms after the last letter, as in the address search. There is no rate limit per person in this repository today.

**Visibility.** Published only, city `live`. The function is `security definer`, owned by `fact_runtime`, in `private`. Reason: with
RLS on the caller, Postgres skips the trigram index (measured above).
- **Blocked people: on the server.** The story part repeats the condition of `public.facts` (`creator_stories:470`). Guests may already execute `story_blocked` (`report_block:288`).
- **Sealed stops: on the phone.** Which tour somebody is walking is known only there, and it should stay there. The result carries the story id, and the app hides the title if `sealedFactsProvider` lists it. Somebody who calls the function directly can still read it, as with `public.facts` today.

## 4. Pictures

| Needed | Where it goes |
|---|---|
| Author, licence name, licence link | `media_assets.attribution`, `license`, `license_url` |
| Link to the source page, title | `source_url`, `title` |
| What we changed ("made smaller", "cropped") | `media_texts.changes_note`, German and English (`editorial_pictures:58-66`) |
| Alternative text | `media_texts.alt_text`, both languages are mandatory |
| File | `published-media`, two JPEG versions, 1600 and 800 pixels |

- All 599 finished pictures and all 8,001 candidates pass the licence check in `register_picture` (`editorial_pictures:226`). Missing in the data: licence link, alternative text, note on changes. The first follows from the licence name, as in the app's `licenseAddressOf`. The other two need a fixed sentence per language, wording by the owner.
- **Withdrawal must learn the new table.** `withdraw_picture` only detaches from facts (`editorial_pictures:286`). It also has to delete from `locality_media`.
- `picture_from_id` may only point to a locality with an own picture. The import command checks that, so there are no chains.

**Open legal points, not answered here:** whether credit one tap away is enough in a list of results; whether cropping is fine for
every licence version; whether the town list and the OpenStreetMap check of the points need their own credit line.

## 5. Size

How measured: real names, credits and texts from our local data, byte lengths taken per row, then added up with the Postgres
rules for row headers, padding and index entries. No database was involved, so expect an error of maybe a third.

| What | Basis | Result |
|---|---|---|
| `localities` with indexes | all 14,666 rows, 332 bytes each (156 row, the rest indexes), plus about 90 for the stored search column | 6.2 MB |
| Picture rows | 599 real credits, 2.2 KB per picture with texts, indexes, receipt and audit row | 23 MB for 10,400 pictures, 32 MB for 14,666 |
| Small places | 546 and 1,059 real places, 1.6 to 1.7 KB each, two languages, with indexes | 2.3 MB for 1,416, about 115 MB for 70,000 |
| Files | averages from `p128-bilder-der-redaktion.md`: 103 KB small, 330 KB large | 4.5 GB for 10,400, 6.4 GB for 14,666 |

10,400 assumes that 29 of 100 places borrow a picture, as in the sample of 30.12.2026. Files do not fit the free plan (1 GB, about 2,300
pictures). So no mass upload before the switch to Pro, which Janek has approved (dairen-todo, D62).

## 6. Import and removal

Commands for `editor` and `admin`, with receipt and audit row like all editor commands. No import with the service key.

| Command | Rule |
|---|---|
| `import_localities(p_rows, p_batch, p_operation)` | up to 500 rows, upsert by `source_key`, towns before districts; returns added, changed, unchanged, refused |
| `import_small_places(p_rows, p_batch, p_operation)` | up to 500 rows, upsert by `wikidata_id`; refuses rows without a confirmed point |
| `set_locality_pictures(p_rows, p_operation)` | per row either `media_id` or `picture_from`; refuses pictures that are not `ready` |
| `remove_import(p_batch, p_reason, p_operation)` | deletes one batch; refuses while a city points to one of its rows |

- **Repeat is safe:** about 30 calls for all towns. Picture files go one by one through `editor-pictures`. The operation id is derived from the file name, and always the same account imports, because receipts belong to one account (`account_deletion:123`).
- **Flags to respect:** small places only with the map flag set (1,416 of 1,772), without the four event entries in the Munich set (E-1023). Pictures only with an explicit approval, which the data does not contain yet (decision 8).
- **Names, cleaned on 01.01.2027 (Claude):**
  - 1,671 additions from article titles are gone, like "Schlier (Gemeinde)". Where the addition belongs to the name it stays, like "Frankfurt (Oder)".
  - After that only two towns look the same with their county: both are called Neuenkirchen, in Vorpommern-Greifswald. They need their own addition.
  - 52 districts are listed twice in their town, like Harburg in Hamburg, which is a borough and a district. They are marked and stay out of the first import.
  - 155 districts repeat their town, like "Frankfurt-Gallus". The name stays, the app leaves out the addition.
- **Still open in our data (Claude's job):**
  - Districts have no region, it comes from the town. A borrowed picture names its place only by name, we add the key.
  - Town points have no check flag. Two districts lie more than 30 km from their town: Neuwerk (Hamburg) is right, "Waldniel" under Düsseldorf looks wrong.
- **Remove everything:** withdraw the pictures (files go, and the rows stay as `blocked`, because a frozen picture can not be deleted, `editorial_pictures:124`), clear `cities.locality_id`, run `remove_import` per batch, small places first. Then the tables can be dropped.

## 7. Order of work

New files need a timestamp after `20261223119500`. Each step is one pull request with its tests and can stand alone.

| Step | Content | Useful alone? |
|---|---|---|
| 1 | `localities`, `locality_names`, `cities.locality_id`, import and removal | no, base for the rest |
| 2 | `small_places`, texts, import, the two read functions from the December proposal | yes, pins on the map |
| 3 | `pg_trgm`, spelling functions, `search_places` for cities, towns and small places, `picture` is `null` | yes, search for every town |
| 4 | `locality_media`, `picture_from_id` command, withdrawal, `picture` filled | yes, after Pro |
| 5 | later: story part of the search; P106 with `create_place` from a locality | after launch |

Step 1 to 3 do not wait for pictures or for Pro. Step 2 and 3 can swap.

**pgTAP**
1. Rights: `anon` and `authenticated` read none of the new tables; `search_places` is added to the list of guest functions (`00_katalog.test.sql:39-49`); new tables in the account deletion list.
2. Spelling, P174 section 2.2: "München", "Muenchen", "Munchen", "Giessen", "baden baden", "St Pauli", "Sankt Pauli", "Frankfurt Oder", "Neustadt Weinstraße".
3. Typing errors: "Regensbrug" and "Nürmberg" hit; "Ulm" does not guess "Elm"; an exact hit hides guesses.
4. Two towns named "Neustadt" come back with different additions; "München" does not return towns that only match by county.
5. Two characters, 61 characters, six words: `22023`. `p_limit` 1000 returns at most 20 and `has_more`.
6. Draft city, archived fact, unconfirmed small place: absent. Place in a draft city: present. Story of a blocked person: absent for the blocker, present for a guest.
7. Locality with a live city appears once. English name with `en`.
8. Pictures: own, borrowed from the town, borrowed from nearby with name and distance; withdrawn picture gone for borrowers too; borrowing from a place without an own picture refused.
9. Import: same batch twice changes nothing; changed name updates; row 501 refused; normal account gets `42501`; removal refused while a city points to it.
10. `EXPLAIN` as `anon` with 100,000 generated places: trigram index used, answer well below the guest timeout.

## 8. Not verified

- The tables, rights and import commands were not run, only the spelling functions, the index and the two kinds of query.
- The search numbers come from a copy of the app's rules run over our list, and the similarity from a rebuild of `pg_trgm`. With 365 random single errors, the right town was among the best 200 in 99 percent.
- Speed of the whole function with fit, order, picture and several tables, and speed on the server instead of a laptop.
- The guest timeout of 3 s (December proposal) is not written in any migration. Please check it in the live project (D-02).
- Live state, database size limit, request limits per address at Supabase. Picture sizes are averages of story pictures, not of town pictures.
- Whether 14,666 is final. Older documents say 14,651, the list has grown since.
