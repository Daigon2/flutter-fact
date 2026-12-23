# P127: a photo with your own story, a database proposal (D46)

For Dairen, 23.12.2026. **A proposal. Nothing is accepted and nothing is live.** The file is
`supabase/migrations/20261223150000_story_photos.sql`. Merging it to `main` applies it to production, so please merge only
after your yes. The app cannot take or upload a photo yet: that waits for the owner's yes to new packages (J149). Rules and
cases: `nv1-fotos-faelle.md` (wins) and `nv1-fotos.md`. No existing table or function changes.

**Two branches, one on top of the other.** This one, `vorschlag/p127-fotos`, builds on `vorschlag/p128-bilder` (editorial
pictures), because both use the same three files in `supabase/functions/_shared`. The migrations do not need each other.
Both wanted: merge this branch. Only the editorial pictures: merge the other one. Only the photos: see the end.

## How it works

1. **Reserve.** A person asks for a place for one photo at an own draft. It lasts 24 hours. At most 10 a day.
2. **Upload** exactly one JPEG up to 2 MB to exactly that place, in the private bucket `submission-photos`. Nobody can
   read, replace or delete it there, not even its owner.
3. **Check.** The Edge Function `submission-photo` compares it with the announced checksum, takes out position and camera,
   writes a clean copy to the private bucket `story-photos` and deletes the original.
4. **Decide.** Editors approve (with alt texts in every app language), reject, restore or remove, each with a receipt and an audit entry.
5. **Show.** Every request for the file asks the database: photo approved, story published, author not blocked?

| Part | Content |
|---|---|
| Tables | `app.submission_photos`, `app.submission_photo_reports` |
| For the app | `reserve_submission_photo`, `get_my_submission_photos`, `remove_submission_photo`, `carry_submission_photo`, `get_story_photo`, `report_submission_photo`, `photo_to_check` (used by the function) |
| For editors | `list_submission_photos`, `review_submission_photo` |
| Server only | `finish_photo_check`, `due_photo_files` |
| On `storage.objects` | two policies, the first in this project: one to upload, one to read |
| Not called by anything yet | `private.erase_photo_person(user)` |

## Decisions for you

**1. D46 and D60: own table and a private bucket that asks each time?** Recommendation: yes to both.

- *Own table instead of `media_assets`*: a finished picture there never changes and hangs on a published fact. A user's
  photo must be able to go at any time: withdrawn, reported, account deleted.
- *Private instead of public bucket*: in a public one, a reported photo would stay readable for everybody who knows the address, and in
  caches for hours. Here it is gone with the next request. A phone that already loaded it may keep it for up to an hour. The price is one
  database call per photo, and no CDN.
- *No signed addresses*, because they would outlive a block. The policies read `storage.operation` and let only the plain
  download and the plain upload through. If Supabase renames these operations, photos disappear. They do not leak.

**2. D61: who runs the cleanup?** Every checked photo triggers it. Without photos nothing runs, so deadlines would slip.
Recommendation: Supabase Cron, once an hour, calling the function with `{"action":"sweep"}` and the publishable key. It needs no
secret, because it only deletes what is due. Due means: reservation expired, story withdrawn, 30 days after
a rejection, 30 days at a draft nobody touched, photo removed.

**3. D62: account deletion (P105) and the plan.** `erase_photo_person(user)` removes the photos and empties every reference
to the person. The files go with the next cleanup. The story stays, which follows the recommendation in the owner's open question J150.
Call it before the delete in `auth.users`. Recommendation: accept the step, and move to Pro before the switch `creator-photo` goes on (see costs).

## Where it leaves your patterns

- **Own reports table.** `content_reports` allows one open report per person and fact. Somebody who reported the story could
  not say "I am in this picture". This reason and "this is my photo" hide the photo at once. After a restore they do not
  hide it a second time. Both tables share the limit of 10 reports a day.
- `photo_file_size` and `photo_files` belong to `postgres`, so `fact_runtime` gets no right on the storage.
- `service_role` gets `usage` on `private`, as in the other proposal (D59 there). It can execute two functions in it.
- **The plan's checker with three attempts is gone.** The check happens right after the upload and the person sees the reason. An
  unchecked photo never reaches the editors.
- **One size, not two.** The server cannot resize without a new library.
- Path without the account id: the address of a public photo would otherwise name its owner.

## Contract for the app (F6 to F8)

Order: save draft, reserve, upload, confirm, submit. Fixed operation ids per attempt make every step repeatable.

| Step | Call | Refusals |
|---|---|---|
| reserve | `reserve_submission_photo(p_submission_id, p_byte_size, p_sha256, p_rights_version, p_operation)` gives `media_id`, `path`, `expires_at` | 42501 not yours, 55000 submitted, 54000 limit, 22023 size |
| upload | `POST /storage/v1/object/submission-photos/<path>`, `image/jpeg`, no upsert | "already exists" means done: confirm |
| confirm | function `submission-photo`, `{"action":"confirm","media_id":…}` gives `state` | `wrong_file`: upload again. `not_a_jpeg`, `rotated_picture`, `wrong_dimensions`: other photo. `conflict`: reserve again |
| state | `get_my_submission_photos()`: `reserved`, `uploaded`, `approved`, `published`, `hidden`, `rejected`, `removed`, with `reject_reason`, `replaced_by_editors` | |
| show | `get_story_photo(p_fact_id)`, file at `/storage/v1/object/authenticated/<path>` with `apikey` and, if signed in, the token | null: no photo |

The app must send an upright JPEG, longest side at most 1600, shortest at least 600. Reasons for a rejection: `person`, `plate`,
`wrong_place`, `not_own`, `blurry`, `unsuitable`. New report reasons: `depicts_me`, `my_photo`.

## Storage and traffic

A photo of that size has about **330 KB** (five real pilot pictures at quality 80: 261 to 397).

| | 1,000 photos | Free plan | Pro ($25) |
|---|---|---|---|
| Storage | 0.33 GB | 1 GB: about 3,000 photos, shared with editorial pictures | 100 GB, then $0.0213 per GB |
| 1,000 views | 0.33 GB, not cached | 5 GB a month, shared with the database: at most 15,000 views | 250 GB: about 750,000, then $0.09 per GB |

**On the free plan, exceeding a quota stops the whole app**: after a notice and one grace period, Supabase answers 402 for every
project of the organisation until the next billing cycle or an upgrade.

## What was attacked

126 database tests, 16 tests of the function and its JPEG check, and real requests against a local stack:

| Attack | Result |
|---|---|
| upload to another person's place, without a reservation, into a folder, as guest, directly to `story-photos` | refused |
| signed upload address, resumable upload | refused |
| upload twice, upsert, PUT, after the check too | refused |
| read, list, move or delete in the inbox as owner | refused or empty |
| PNG or script named `.jpg`, rotated, another file than announced | refused, file deleted |
| photo with GPS position and camera name | neither is in the stored file |
| read an unsubmitted photo with the right address, as guest, user, editor | refused; the editor can after submitting |
| sign, sign many, list, public address, resize, copy, as guest, owner, editor | refused or empty |
| block the author, then read the known address | refused. Without the account it still opens, like the story itself |
| report "I am in this picture" | gone for everybody at once, except owner and editors |
| four confirmations at once | all "uploaded", one file |
| two decisions at once | one counts, the other gets 40001 |
| 14 reservations at once | 10 accepted, one valid |
| erase the person, then clean up | no reference left, file unreadable at once, deleted with the cleanup |

Checking a photo of 246 KB took 0.24 s (median, 1.2 s for the first call), with cleanup. Loading it took 31 ms, against 18 ms from
the public bucket, so asking the database costs about 13 ms. `get_story_photo` took 11 ms. All on a laptop under load.

## What is risky

- **A defect in the storage service (E-536).** After refusing an upload of about 250 KB it keeps the connection open but no longer
  answers on it. The next request over that connection waits for the time limit, locally 60 seconds, even one of another person. Measured without
  our code in between, with storage 1.70.3. The app avoids it by never uploading without a reservation. Whether the hosted gateway
  behaves the same is not known.
- **`deleteUser` fails today for every account (E-537)**, with or without photos: `app.profiles` and other tables refuse. After the photo
  step nothing in this proposal refuses any more, but the whole chain can only be tested when P105 exists.
- **Editors are the only protection against faces and number plates.** No picture is analysed.

## Order, undo and a five-minute try-out

Applied alone, with editorial pictures, with the rally and with the comments in both orders each, and all four together in two
orders. Every test passed except the list of public functions in `00_katalog.test.sql`: whoever merges second adds `get_story_photo`. Undo: see the header of the migration.

**Only the photos, without the editorial pictures.** Tell us and we cut that branch. Or, on a new branch from `main`:

```
git checkout vorschlag/p127-fotos -- supabase/migrations/20261223150000_story_photos.sql \
  supabase/tests/database/99_geschichtenfotos.test.sql supabase/functions/_shared supabase/functions/submission-photo \
  supabase/functions/tests/submission-photo-test.ts supabase/functions/tests/jpeg_files.ts \
  supabase/functions/tests/jpeg-test.ts docs/rebuild/p127-vorschlag-fotos.md
```

Then add `get_story_photo` to the list in `00_katalog.test.sql` and the entry `[functions.submission-photo]` with
`verify_jwt = false` to `supabase/config.toml`.

```
npx supabase@2.116.0 start
npx supabase@2.116.0 db reset
npx supabase@2.116.0 test db supabase/tests/database/99_geschichtenfotos.test.sql
node --test "supabase/functions/tests/*-test.ts"
```
