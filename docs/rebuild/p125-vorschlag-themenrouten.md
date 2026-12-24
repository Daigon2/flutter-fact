# P125: start points and themed routes for the walking tour, a database proposal (D40, D41)

For Dairen, 24.12.2026. **A proposal. Nothing is accepted and nothing is live.** The file is
`supabase/migrations/20261223170000_tour_content.sql`. Merging it to `main` applies it to production, so please merge only
after your yes. After that both tables are empty and nobody sees a difference: the tour is behind the switch `walking-tour`, and
without server content the app keeps its built-in list of 40 start points. No existing table, view or function changes. Rules and
cases: `nv1-rundgang.md`, section 5, and RG10 and RG11 in `nv1-rundgang-faelle.md`.

## What it is

A **start point** is a known place where a walk is worthwhile, with a name in German and English. A **themed route** is a fixed list of 3 to
20 published facts of one city in walking order, with name and description, beginning at a start point. Both are content written by
editors, for any city.

**The walk of a person stays on their phone.** There is no table for it. A stored walk would be a movement profile, and nothing we want
needs it. So there is nothing to do when an account is deleted, and nothing about blocking either.

| Part | Content |
|---|---|
| Tables | `app.tour_starts`, `tour_start_texts`, `tour_routes`, `tour_route_texts`, `tour_route_stops` |
| For the app, guests too | views `public.tour_starts`, `public.tour_routes`, built like `public.cities` |
| For editors | `save_editor_tour_start`, `save_editor_tour_route`, `publish_…`, `archive_…` for both, `get_editor_tour_content` |

What the views promise: only published rows of cities that are live. A withdrawn fact is missing from the route. With fewer than three left the
route is gone. Facts of blocked people disappear in the app, because it shows only stops it knows from `public.facts`.

## Decisions for you

**1. D40: accept these tables, and no server state for a tour?** Recommendation: yes. The row "Tours" in
`docs/architecture/offline-and-sync.md`, which plans a progress queue on the server, should then say "on the phone only".

**2. D41: deploy the field `stops` in `walking-route`?** `{"from": …, "stops": […]}` gets the path of a whole tour in one request,
with 1 to 21 points. Today it takes one request per leg, up to twelve for a tour. The free plan of the provider allows 2,000 a day, so about
170 tours against 2,000. The old question goes out exactly as before, and the app does not use the new one. Recommendation: accept the
code, use it only when real numbers show that the quota gets tight. Before that, the owner must decide on a sentence in the
privacy text (J161), because the provider would then see the whole plan and not only one leg.

**3. D66: where does "highlight" live?** The new design of the tour setup (P133) wants a theme "Highlights": the best known places of a city. It is
not in this proposal, because the design is not finished. Recommendation: a flag at the fact, set by an editor command of its own, in a
small migration later. A themed route is the wrong place for it, because the planner picks a few highlights and not all in fixed order.

## Where it leaves the plan and your patterns

- **The slug is unique over all cities, not per city, and never changes.** A tour saved on a phone remembers only the slug of
  its start, and the built-in ones already look like `muc-marienplatz`.
- **An emoji per start point**, optional. The built-in list has one each, the plan forgot it.
  The owner is deciding right now whether drawn symbols replace the emojis in the app (P140, J187). If so, I take the column out before
  you merge.
- **Published content can be edited.** Saving makes it a draft again until somebody publishes it. Published facts are immutable because people
  collected them. Nobody collects a route. While a start is a draft, its routes are hidden too.
- **A start with a published route cannot be archived** (`23514`). Otherwise the route would vanish without anybody noticing.
- **`get_editor_tour_content`** is new. Its field `visible` tells editors whether the app still gets a route.
- **Publishing also needs a location for every fact**, because nobody can walk to one without.
- **`too_far` (422) instead of the planned 400** when one leg is longer than 10 km. The same reason already has this answer today.

**Good to know for the exchange of the old facts:** a fact in a route cannot be deleted (`on delete restrict`), only archived. Delete or change
the routes first. Today there are none.

## The app side in this branch

The port `TourContentRepository` has two adapters: the built-in list and Supabase. One shared contract test runs against both and
against a real local database. The rules in the application layer are done: server start points replace the built-in ones of their city, any
failure falls back to them, stops already collected are left out, and a route becomes a proposal one can edit and walk. **No
screen shows themed routes yet.** That belongs to the redesign P133. Until then nobody asks for the view `tour_routes`.

## Cost and traffic

No new service and no cost. Start points are one request per city and app start, under 2 KB. Routes add about 0.5 KB each, once a screen
shows them. The database stays below 1 MB with 100 cities.

## What was attacked

163 database tests and 118 tests of the Edge Functions. All 70 deliberate defects in the migration were caught. **The path service was never
asked**, there was no key.

| Two connections at the same moment | Result |
|---|---|
| publish a route, archive its start | the first one wins, the other gets `23514`, in both orders |
| publish the same route twice | one publication, one audit entry, `40001` for the other |
| two editors save the same route | the first version stays, `40001` for the other |
| create the same slug twice | one row, `23505` for the other |
| the same operation id twice | one row, the same answer for both |

## What is risky

- **Whether the path service takes 22 points in one request.** Its staff names 50 as the limit in the
  [forum](https://ask.openrouteservice.org/t/what-is-the-maximum-number-of-coordinates-allowed-for-directions/1907). The official page does
  not say it. The 2,000 a day are on its [page about plans](https://openrouteservice.org/plans/).
- **Order of the stops is the editors' job.** Nothing checks whether a route is walkable or how long it is.
- **If editors archive all start points of a city, the built-in ones come back.** An empty answer cannot be told from "not written yet".

## Order, undo and a five-minute try-out

The migration needs no other proposal. Whoever merges second adds the two views to the list in `00_katalog.test.sql`. With P129f there
is also a one-line conflict in `test/server_contract/server_contract.dart`: keep both lines. Undo: drop the
two views, the functions and the five tables of the file. The app then falls back to its built-in list by itself.

```
npx supabase@2.116.0 start
npx supabase@2.116.0 db reset
npx supabase@2.116.0 test db supabase/tests/database/99_themenrouten.test.sql
flutter test test/server_contract/server_contract.dart
```
