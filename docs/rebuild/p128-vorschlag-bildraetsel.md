# P128: pictures of the editors and picture puzzles, a database proposal (D4, D47)

For Dairen, 23.12.2026. **A proposal. Nothing is accepted and nothing is live.** The file is
`supabase/migrations/20261223140000_editorial_pictures.sql`. Merging it to `main` applies it to production, so please merge
only after your yes. Rules and cases: `nv1-fotos-faelle.md` (wins) and `nv1-fotos.md`. Photos taken by users are a separate
proposal (`p127-vorschlag-fotos.md`).

**Two branches, one on top of the other.** This one is `vorschlag/p128-bilder` and stands alone. `vorschlag/p127-fotos` adds
the user photos on top, because both use the same three files in `supabase/functions/_shared`. The migrations themselves
do not need each other. Take only this one: merge this branch. Only the photos: see the recipe in their cover text.

Your schema has had pictures since October, but `guard_media` refuses every finished one: "trusted storage finalization
not activated". This proposal activates it. Nothing is visible until an editor imports a picture.

## What it adds

| Part | Content |
|---|---|
| Bucket `published-media` | public, JPEG only, 3 MB. Only the server can write, nobody can list it |
| New tables | `app.media_texts` (alt text, caption, year, changes, per language), `private.puzzle_regions` (the spot to tap) |
| New columns | `media_assets`: title, licence link, standpoint. `fact_media.counterpart_media_id`: the "today" picture. `puzzle_versions.credit_reveals_answer`. `puzzle_attempts.route`: spot or list |
| New evaluation type | `region`: tap a spot, or choose from a list of at least five with one attempt |
| For the app | `get_fact_media`, `get_fact_picture_puzzles`, and `facts.hint_media` as a new last column (D4), with alt text and caption in every app language |
| For editors | `register_picture`, `withdraw_picture`, `attach_fact_media`, `set_puzzle_picture` |
| Server only | `finish_picture`, `unused_picture_files` |
| Replaced, start later changes from here | `guard_media`, `puzzle_state`, `puzzle_is_correct`, `submit_puzzle_answer`, `validate_puzzle`, `get_editor_puzzle_draft`, `get_fact_puzzles`, view `public.facts` |
| Edge Function | `editor-pictures`: checks both files, strips metadata, stores, finishes |
| Tool | `tool/import_pictures.dart`: dry run by default, signs in as an editor, never uses `service_role` |

The function needs its own deployment (`supabase functions deploy editor-pictures`). It sets no new secret.

## Decisions for you

**1. D47: may a published fact get a picture later, and does `region` fit?** Recommendation: yes to both. Only the roles
`hero` and `historical` may be added or detached after publication, each with an audit entry. The alternative is a new
fact version per picture, with a full review for a photo that changes no word.

**2. D59: is a public bucket right for editorial pictures, and may `service_role` have `usage` on `private`?**

- *Public bucket* (built, recommended): served from the CDN, no database call per picture. The price: a withdrawn
  picture can stay in caches for up to 24 hours. An address holds a random id and cannot be guessed or listed.
- *`usage` on `private`*: only the server can look into a file, so it has to call `finish_picture`. Your pattern puts the
  body into `private`, where `service_role` could not even enter. Measured: before, it can execute no function and read no
  table there. After, exactly the functions granted to it. The alternative is a `security definer` function in `public`.

## Where it leaves your patterns

- `private.stored_file` and `stored_files` belong to `postgres`. `fact_runtime` would otherwise need to read every bucket.
- `fact_media` gets its own guard instead of `guard_fact_child`, so the exception covers pictures only.
- A finished picture never changes. A correction is a new picture, and withdrawing is final.
- **Paths, not addresses**, come back from the database. It does not know the project's URL. The app adds it.
- Two sizes (1600 and 480) are supplied with the import. The server cannot resize without a new library. No WebP.
- The server checks the structure of the JPEG, not its content. Whether a face or a number plate is in it, a person decides.

## What is risky

- **`submit_puzzle_answer` and `public.facts` are replaced**, both central. All older tests pass, except two that count
  columns and functions, which are updated.
- **The credit can be read through the API before solving.** The app hides it if `credit_reveals_answer` is set. It is worth at most 10
  coins, so it is not enforced.
- **Import receipts belong to one account.** A second editor importing the same folder creates the pictures again.

## Storage and traffic

Five real pilot pictures at quality 80: **329 KB** large (261 to 397), **38 KB** small.

| | 1,000 pictures | Free plan | Pro ($25) |
|---|---|---|---|
| Storage | 0.37 GB | 1 GB: about 2,700 pictures | 100 GB, then $0.0213 per GB |
| 1,000 views, large | 0.33 GB | 5 GB cached a month: about 15,000 views | 250 GB: about 760,000, then $0.03 per GB |

Munich's 17 puzzles need about 6 MB. **On the free plan, exceeding a quota stops everything, not just the pictures**: after a
notice and one grace period, Supabase answers 402 for every project of the organisation until the next billing cycle or
an upgrade. The quotas are shared with database traffic. For the first pictures that is fine, before a campaign it is not.

## What was attacked

135 database tests, 15 tests of the function and its JPEG check, and real requests against a local stack:

| Attack | Result |
|---|---|
| publish as user / guest | 403 / 401 |
| PNG or SVG named `.jpg`, rotated, 65,535 pixels wide, 3 MB + 1 byte | refused before anything is stored |
| 10,000 randomly damaged JPEGs | no crash, no endless loop |
| picture with GPS position and camera name | neither is in the stored file |
| write, overwrite, delete, list the bucket with the app key or as editor | refused or empty |
| guess the address of an unpublished picture | 400 |
| four uploads at once with the same operation | one picture, two files |
| same operation with another file | refused |
| read the region, the right answer or the puzzle's picture of a draft | not in any answer; the region comes only after solving |
| repeat an upload after the picture was withdrawn | stays blocked, files deleted |
| a broken upload | blocked after a day, files deleted with the next call |

**A finding on the way (E-535).** `finish_picture` passed every database test and failed in reality with "permission denied for
schema private", because the tests ran as `postgres`. They now switch to `service_role`.

**Speed.** Reading all of `public.facts` with 2,010 facts, 300 of them with a title picture in two languages, takes 1.0 to 1.6 s,
with and without the new column. If every one of them has a picture, it adds about 0.6 s, or 0.3 ms per picture. The first version cost
4 ms per picture (E-541). `hint_media` once had a German caption only, which English readers would have seen too (E-542). Both are fixed. `get_fact_media` took 7 ms,
`get_fact_picture_puzzles` 9 ms, importing three pictures 3 s.

## Order and undo

Applied alone, with user photos, with the rally and with the comments in both orders each, and all four together in two orders.
Every test passed except two in `00_katalog.test.sql`, which list the public functions and the columns of `facts`. That file is
the only overlap: whoever merges second adds their names.
Undo: the header of the migration names the file with the previous version of every replaced function.

## Try it in five minutes

Docker must run. If Windows blocks the ports, see "Port 54322 gesperrt" in `docs/operations/dev-setup.md`.

```
npx supabase@2.116.0 start
npx supabase@2.116.0 db reset
npx supabase@2.116.0 test db supabase/tests/database/99_redaktionsbilder.test.sql
node --test "supabase/functions/tests/*-test.ts"
flutter test test/server_contract/server_contract.dart --name "Bilder:"
```
