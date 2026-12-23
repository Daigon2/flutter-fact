---
id: ADR-007
status: accepted
owner: architecture
scope:
  - decision
load_when:
  - relevant_decision
---

# ADR-007: Active Hunt State, Cross-Feature Read Access and Durability

Status: **Accepted**  
Date: 2026-08-31

Answers open question D-16. Delegated to the implementing agent by the architect
on 2026-08-31, with one constraint set by the product owner: **a hunt must
survive an app restart.**

## Context

E-43 decided that the solo hunt runs on the **map**. The map screen belongs to
`discovery`; the state of a running hunt belongs to `challenges`: which station
is current, how far away it is, how many hints were bought.

This is the fifth cross-feature edge. The four existing ones are
`discovery → facts`, `facts → discovery`, `puzzles → facts` and, since step 34,
`challenges → facts`. Rule 10 of the dependency rules requires a public domain
or application contract for such an edge, and the architecture check does not
see rule 10; the script says so itself. It stays a review matter.

The behavioural source keeps `activeHunt` one level above the features, in the
app state (`app.jsx:90`), and writes it to local storage on every change
(`:198`). Three screens read it. Faithful to the source would therefore be an
app-level owner, which contradicts the feature order that gives `challenges` the
session state.

**A measurement that changes the shape of the answer:** this project has **no
device persistence at all**. All four existing stores are in-memory only
(`InMemoryFirstLaunchStore`, `InMemoryTutorialStore`, `InMemoryAudioModeStore`,
`InMemoryLanguagePreferenceStore`), and `pubspec.yaml` declares no persistence
package. The durability constraint therefore does not create a hunt-specific
problem, it forces the first persistence decision, and four existing stores plus
the cached last GPS position (`map_camera_intents.dart`) are waiting for the same
one.

## Decision

**Ownership.** `Challenges` owns the active hunt, including its session state.
Not the app composition, and not `discovery`.

**Read access.** `discovery` reads the hunt through a public, read-only contract
of `challenges`:

- `challenges/domain` defines the read model and the store contract;
- `challenges/application` exposes it as a provider;
- `discovery/presentation` watches that provider.

`discovery` never calls a `challenges` notifier, never imports its widgets, and
never writes hunt state. Advancing a hunt is a command on the owning feature.

**No adapter in the app composition.** An adapter would introduce a third place
that knows the shape of the hunt for a state that already has one owner.
`dependency-rules.md:180-187` says placement follows the consumer, not taste, and
the consumer needs a read model, not an indirection.

**Durability.** The hunt is persisted locally and restored on start. The store
contract lives in `challenges/domain` with an in-memory default, following the
pattern of the four existing stores; the persistent implementation lives in
`challenges/data`.

**The mechanism is a separate, approval-bound step.** Recommended:
`shared_preferences`. It is **already in `pubspec.lock` as a transitive
dependency** of `supabase_flutter`, so promoting it to a direct dependency adds
no new code to the build. A new package is approval-bound under `CLAUDE.md`, so
this ADR records the recommendation and does not perform it.

**This does not decide OD-002.** `open-decisions.md` lists OD-002, "Local
database technology", for offline collection and sync. A key-value preferences
store and an offline database are different problems: one holds a handful of
small session values that may be discarded on a schema change, the other holds
canonical user content that must migrate. Choosing the first must not be read as
having chosen the second, and the hunt store must not grow into a substitute for
it. If a hunt ever needs queries, migrations or conflict resolution, it belongs
to OD-002 and not here.

## Alternatives considered

- **Hunt state in the app composition**, faithful to the source. Rejected: it
  contradicts the feature order and gives a business state to a layer that owns
  no business.
- **A shared application layer outside both features.** The cleanest on paper and
  the most expensive: it moves state out of the only feature that has a reason to
  own it, for one consumer.
- **`discovery` reading `challenges` state directly through its notifier.**
  Forbidden by `domain-map.md` §5.
- **Keeping the hunt in memory only.** Ruled out by the product constraint. Worth
  recording why it matters: a hunt spans a walk through a city, and the app is
  backgrounded and killed by the operating system during exactly that walk.

## Consequences

- Fifth cross-feature edge, with a contract, and reviewable.
- The first persistent store in the project, and the pattern the other four will
  follow.
- Persisted hunt progress is user data on the device. `security.md` §6 still
  forbids precise coordinates in logs; the stored payload stays on the device and
  is not a new sink for personal data.
- A restored hunt can reference a station whose fact no longer exists. Restoring
  must therefore validate against current data instead of trusting the stored
  payload.

## Rules

- `discovery` imports only `challenges/domain` and `challenges/application`.
- Writes to hunt state happen through `challenges`, never from the map screen.
- The store contract is in `challenges/domain`, the persistent implementation in
  `challenges/data`, and the in-memory default stays the test default.
- Restoring validates; an unparsable or stale payload is discarded, not repaired.

## Amendments

### 2026-08-31: the read model carries neither the distance nor a hint count

Two sentences in **Context** above name fields that the implementation
deliberately does not have. Neither is a rule, so nothing here was violated, but
a document that describes a shape the code does not have is worse than a gap.
Both readings are corrected here rather than in the prose above, so that the
change stays visible.

**"how far away it is" is not a field, and must not become one.** Distance is
not a property of a hunt. It is a function of the hunt and the current GPS
fix, and it changes on every location update while the stored hunt does not.
A persisted distance would be wrong one step after it was written. The consumer
computes it from the station coordinates the read model does carry, with
`MapPosition.distanceInMetersTo`, the same way `hunt_start_options.dart`
already does.

**"how many hints were bought" is the wrong quantity, and the source proves
it.** The behavioural source persists coins, not a count: `app.jsx:931` adds up
`hintCostSpent`, and `app.jsx:908-909` subtracts exactly that amount from the
stop reward (`netPoints = max(0, pointsAwarded - hintCost)`). With
`HINT_COSTS = [0, 20, 30]` (`screen-map.jsx:1031`) the mapping from a count to
a cost is **not invertible**: the sums 20 and 30 both mean one hint. A count is
therefore a lossy derivative of the number the reward calculation needs.

The read model is therefore to carry the **spent cost in coins**. A count is
recoverable from it only by accident today, and would stop being recoverable the
moment a fourth cost value is added; see E-51 in `REBUILD_STATUS.md`.

### 2026-08-31, later the same day: superseded by the owner's answer

The paragraph above chose the **spent cost**. The owner then decided that the
*unlocked hints themselves* must survive a restart ("ja na klar sollen die
gespeichert bleiben, wenn etwas abstuerzt hat man trotzdem seine Raetsel"),
which fixes the source defect recorded as E-50 rather than reproducing it.

That makes the cost the wrong payload too, for the same kind of reason the count
was wrong: **the indices of the unlocked hints carry strictly more information at
the same size.** The cost follows from them by summing `HINT_COSTS[i]`; the
indices do not follow from the cost. The read model therefore carries the
**indices of the unlocked hints**, and both the count and the spent cost become
derived values with no storage of their own.

This is the third shape this one field has had in a day. The sequence is kept
visible on purpose: a count (implemented), a cost (decided, never implemented),
the indices (decided). Only the last one is to be built.

**Implemented on 2026-08-31**, together with the difficulty from D-18 and in
the same `payloadVersion` step, which is now 2. The field is
`unlockedHintIndices`, a sorted, deduplicated, unmodifiable `List<int>`; the
count and the spent cost are derived and have no storage.

Two decisions were made while building it, and both are the kind that look like
a rule violation until the reason is stated:

- **`tryFrom` normalizes the list instead of rejecting a non-canonical one.**
  Sorting and removing duplicates looks like the "repair" this ADR forbids, and
  it is not: the unlocked hints are a **set**, so order and multiplicity carry no
  meaning, and normalizing chooses a canonical representation of the same value
  rather than fixing a broken one. Without it, `[0, 1]` and `[1, 0]` would be two
  different hunts, and a caller building the list from a `Set` iteration order
  would fail at random.
- **An unknown difficulty code discards the whole payload.** Not "restore with no
  difficulty". The precedent is `_durationOfMinutes` in the same file, which
  discards on an unknown duration, and the argument is the same: a hunt whose
  difficulty silently differs from the one the player saw is worse than a
  restart. A missing or explicitly null difficulty stays valid, because a puzzle
  need not have one.

**What this does not decide.** *Which* hints are unlocked is separate state, and
the read model does not carry it yet. The source cannot serve as a template
here, because it loses that state on every restart while keeping the debt for it
(E-50). Restoring the unlocked hints belongs to the same step as restoring the
route and the chosen puzzle, and `payloadVersion` exists for exactly that
extension. The **contract** does not change when it happens.

### 2026-08-31: no longer open, and the answer changed the gate rather than the hunt

This section read *"still open, and blocking full restoration"*: the difficulty
of a hunt had no way across the domain boundary, because `FactPuzzleDifficulty`
belonged to `facts` and gate 6 locked it out of `challenges/domain`. Three
candidate ways were put to the architect, all of them workarounds.

**None was chosen.** ADR-008 introduces a shared kernel instead, and
`PuzzleDifficulty` lives there. `challenges/domain` imports it under rule 23,
`FactPuzzleDifficulty` no longer exists, and the two verbatim copies in
`puzzles/domain` are deleted along with the translation functions that carried
them.

The sentence this ADR wrote at the time still holds and is worth keeping: the
question touched *the gate, not the hunt*. That turned out to be the reason the
answer was a change to the gate.

### 2026-08-31: the mechanism is decided, approved and built

The approval-bound step above happened on the same day. `shared_preferences` was
approved by name and is now a direct dependency. The measurement in **Decision**
held: `flutter pub get` reported `from transitive dependency to direct
dependency` and `Changed 1 dependency`, so no new code entered the build.

Three details the ADR did not anticipate, all of them structure rather than
mechanism:

- **The store contract sits one layer lower than the package.** Five stores want
  the same thing, so `KeyValueStore` in `lib/core/preferences/` is the seam and
  `lib/services/preferences/` the only place that knows the vendor package. The
  pattern is the one `core/diagnostics` and `services/diagnostics` already use.
  `challenges/data` still holds the persistent hunt store, as this ADR requires;
  it depends on the core contract instead of the package.
- **The package got a home directory, enforced as rule 22.**
  `tool/check_architecture.dart` had carried `shared_preferences` as an
  explicitly deliberate gap, with two conditions: not in `pubspec.yaml`, and no
  decision naming a home. Both fell away here.
- **`bootstrap()` now awaits before the first frame**, which the ADR called for,
  and `productionProviderScope` takes the loaded store as a **required**
  parameter. A default would have rebuilt the silent failure the whole file
  exists to prevent: an app that starts, looks healthy and remembers nothing.

One branch stays unproven and is named rather than hidden: the path where
`setBool` answers `false` instead of throwing. Reaching it needs a custom
`SharedPreferencesStorePlatform` from `shared_preferences_platform_interface`,
which is another approval-bound package for one branch.

### 2026-08-31: the group hunt trigger is answered, and this ADR stays as it is

The review trigger below, *"the group hunt (Phase 6) needs shared state across
devices, which is server state and not a local store"*, was raised with the
architect and answered on the same day: **Supabase Realtime, and it sits beside
this ADR rather than breaking it.** The reasoning and the conditions are in
ADR-009.

Nothing in this document changes. That is the substantive part of the answer, not
a formality: this ADR decides where a *local* hunt's state lives and who may
write it, and a group hunt's state is server state, which this ADR already said.
Two decisions, two questions, no contradiction.

One condition from ADR-009 reaches back into the shape used here. The group hunt
contract must not name its transport, in the same way `ActiveHuntStore` does not
name `shared_preferences`. The pattern this ADR established is the pattern
ADR-009 reuses.

### 2026-12-18: payload version 3, the hunt resumes (P21b)

The step the 2026-08-31 amendment announced has been built: route, chosen
puzzle and unlocked hints are restored together, in one `payloadVersion`
step, which is now **3**. The owner's rule for it is E-65: "als hätte man nie
aufgehört".

**What version 3 carries.** Next to the read-model fields that version 2 had
(station ordinal and count, title, coordinates, difficulty, duration), the
payload now holds:

- `stations`: one entry per station, in hunt order, with the **fact id**, the
  **puzzle id**, the **outcome** (`pending`, `solved`, `missed`, `skipped`),
  the **coins** the station earned and the indices of its **unlocked route
  hints**;
- `startedAtUs` and `finishedAtUs`: start and end as UTC microseconds, the end
  set exactly when no station is pending.

The top-level `hintIndices` of version 2 is gone. The read model still offers
`unlockedHintIndices`, now derived from the current station; hints are stored
per station so that every station keeps its own.

**The plan is not in the payload, only references to it.** The Context of the
2026-08-31 decision kept `HuntPlan` out of the payload, and that still holds:
`HuntRunNotifier` rebuilds the plan from `allFactsProvider` on start. If a
fact, its coordinates or the puzzle no longer exists, the hunt is discarded
and the store cleared. This is the "validate against current data" the
Consequences section asked for, done one layer above the domain because only
`challenges/application` sees the fact catalogue. If the catalogue cannot be
loaded at all, nothing is discarded; the next start tries again.

**Validation added to `ActiveHunt.tryFrom`:** the number of stations equals
`stationCount`, no fact appears twice, the end exists exactly when nothing is
pending and is not before the start. Version 1 and 2 payloads are discarded,
not migrated, as the Rules require. The persistent store now also removes a
payload it discards, so a stale entry is not reported again on every start.

**The contract did not change.** `ActiveHuntStore` still reads, writes and
clears one `ActiveHunt`. Two things changed around it, neither in the
interface:

- **Account scope.** The store is keyed per account
  (`fact_active_challenge.<account>`, the guest under the source key), through
  `activeHuntStoreForAccountProvider` and `huntAccountProvider`, the pattern
  P09b established for the collection. Without it, a second account on the
  same device would have resumed the first one's hunt after a restart (E-158).
- **Sign-out** calls `HuntRunNotifier.forgetAccount` instead of `end`: by the
  time the wipe runs the session has already switched, and `end` would have
  cleared the guest's own hunt.

The source shows "Scavenger hunt resumed" with the station number after a
restore (`app.jsx:409-422`, `:1720-1742`); the rebuild shows the same text
over every tab, on `FactColors.redFill` for contrast, as P57 decided for white
text on brand red.

## Review triggers

- A second feature needs write access to a running hunt.
- The group hunt (Phase 6) needs shared state across devices, which is server
  state and not a local store.
- The persistence mechanism is decided differently from the recommendation above.
- A hunt must survive a device change, which makes it server state.
