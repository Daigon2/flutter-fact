---
id: ARCH-DEPS
status: accepted
owner: architecture
scope:
  - flutter
  - backend
load_when:
  - implementation
  - review
  - refactoring
---

# Dependency Rules

## Allowed layer dependencies

| Source | May depend on |
|---|---|
| Presentation | Application, Domain, narrowly scoped Core |
| Application | Domain, narrowly scoped Core |
| Domain | Dart SDK, approved pure-Dart primitives, and the shared kernel |
| Shared kernel (`lib/kernel/`) | Dart SDK and itself. Nothing else, and no entities |

**Every row above may also import the shared kernel**, not only Domain. That is
not a loophole, it is the only workable reading: `Fact.easiestPuzzleDifficulty`
returns a kernel type, so a layer that may call a domain API must be able to name
the types that API returns. The kernel sits below every layer, like `dart:core`,
and the restriction that matters runs the other way: what the kernel itself may
import. Stated here because listing it in the Domain row alone read as an
exclusive permission, and an independent review measured that Application,
Presentation and Data already import it.
| Data | Domain, Core technical primitives, vendor SDKs |
| App composition | All public feature entry points and services |
| Services | Vendor SDKs, Core contracts; domain only through explicit adapters |
| Core | No feature domain |
| Map host (`lib/map/`) | Its own layers under the rules above; only `map/domain` is public |

A feature's `presentation` and `data` directories are private to that feature.
Only app composition under `lib/app/` may read them, which is the row above.
This holds for every caller, not only for another feature: `lib/services/` and
`lib/map/` are bound by it as well.

The shared kernel under `lib/kernel/` is the one place a feature domain may
reach outside itself. It exists because the strictness above was paid for three
times and the third time could have diverged silently: an enumeration with
meaning, copied, fails no test when the original grows. ADR-008 holds the four
admission rules, the current contents and what is deliberately kept out,
including the three coordinate types from D-9, which measurement showed should
stay separate. Rule 23 has one enforceable half, and it is the one that matters over time: the
kernel may import almost nothing, because everything in it is seen by everything
else. The other half, that any layer may import the kernel, is a permission and
therefore has no violation to detect. An earlier version of this paragraph and of
ADR-008 claimed "both directions are machine-enforced", which an independent
review measured as untrue and which is corrected here rather than above, so the
correction stays visible.

The map host under `lib/map/` is app and UI infrastructure, not a business
domain. It owns the map surface and the camera; features hand it intentions
instead of steering it, and they see only `map/domain`. Decided on 2026-08-28,
enforced as rule 18. `domain-map.md` §7 stands unchanged: `map` is not an
independent business domain.

## Hard rules

1. Domain must not import Flutter.
2. Domain must not import Riverpod.
3. Domain must not import Supabase.
4. Domain must not import vendor SDKs: routing, storage, analytics, and
   equally the map, location and WebView packages. The script has enforced the
   wider reading since rules 19 to 21 were added; this line now says so. In a
   domain the rule 4 message is the correct one, and the home-directory rules
   19 to 21 stay silent there: they point at a directory a domain must never
   reference.
5. Presentation must not call Supabase directly.
6. Presentation must not call local database APIs directly.
7. Widgets must not instantiate repositories or vendor clients.
8. Nobody outside a feature may import that feature's `presentation` directory. App composition under `lib/app/` is the only exception.
9. Nobody outside a feature may import that feature's `data` directory. App composition under `lib/app/` is the only exception.
10. Cross-feature access must use a public domain/application contract or an app-level composition adapter.
11. Core must not contain Fact, Tour, Challenge, Collection, Profile or Progression concepts.
12. Notifiers must not navigate directly.
13. Repository interfaces must not return DTOs, JSON maps or `AsyncValue`.
14. Data sources must not return presentation models.
15. Business rules must not depend on localization strings.
16. Backend security must not rely solely on client checks.
17. Presentation must not import a `data` directory, not even its own feature's. Access runs through application or a domain contract.
18. A feature must not import `map/presentation` or `map/data`. The map host exposes only `map/domain`.
19. `webview_flutter` may only be imported below `lib/map/presentation/avatar/`.
20. `maplibre_gl` may only be imported below `lib/map/`.
21. `geolocator` and its platform packages may only be imported below `lib/services/location/`.
22. `shared_preferences` and its platform packages may only be imported below `lib/services/preferences/`.
23. Every layer may import `package:fact_app/kernel/`, the shared kernel, and
    the kernel itself may import only `dart:`, itself, and vetted pure-Dart
    packages. **Only the second half is a restriction**, and only it is
    enforced; the first half is a permission and has nothing to check. See
    ADR-008.
24. `flutter_rotation_sensor` and `native_device_orientation` may only be
    imported below `lib/services/orientation/`.
25. `flutter_tts` may only be imported below `lib/services/speech/`.
26. `audioplayers` may only be imported below `lib/services/audio/`.
27. Nothing below `lib/` outside `lib/app/` may import `lib/app/`. App
    composition sees everything and nobody sees it. Theme tokens and strings
    live in `lib/core/`; navigation into another route reaches a feature as a
    callback from the route in `lib/app/routing/`. The only exception is
    `lib/main.dart`, the entry point (allow-list in the checker). Tests are
    not covered. See `docs/rebuild/p18-importe.md`.
28. `url_launcher` may only be imported below `lib/services/links/` (P72).
    One entry covers the whole family, all platform packages carry the main
    package name as a prefix. Pages open an address through `LinkOpener`.
29. `share_plus` may only be imported below `lib/services/share/` (P94).
    One entry covers the family (`share_plus_platform_interface`). Pages
    share through `LinkSharer`; the shared addresses come from
    `lib/services/share/share_links.dart`.
30. `sentry_flutter` and `sentry` may only be imported below
    `lib/services/crash_reporting/` (P88). One entry covers both. Nothing else
    reports to Sentry: a call past the service would bypass the filter that
    removes personal data.
31. `image_picker`, `image` and `path_provider` may only be imported below
    `lib/services/photos/` (P127). A picked photo still carries where it was
    taken; only the service guarantees that nothing but freshly written pixels
    leaves the phone. Features take photos through `PhotoSource`, crop them
    through `PhotoPreparer` and store them through `PhotoFiles`.

Rules 19 to 22 and rules 24 to 26 give a vendor SDK one home directory. They are not a ban, they
are an assignment: the map SDK belongs to the map host, the geolocation SDK
belongs to the location service, and the WebView belongs to the avatar. Rule 4
already keeps the map and geolocation SDKs out of every `domain` directory, but
only there, so before these rules a `presentation` or `app` file could reach the
vendor package directly. Measured on 2026-08-28 for `maplibre_gl` and on
2026-08-29 for `geolocator`, both with throwaway probes that passed the gate
with exit code 0.

Rule 21 follows `domain-map.md` §3, which lists the geolocation provider among
the supporting technical capabilities and not among the business domains, in the
same list as map rendering. The rule enforces that placement, it does not decide
it. Rule 20 was enforced in `tool/check_architecture.dart` from 2026-08-28 and
is written down here only now.

Rule 24 was added on 2026-08-31 with the compass sensor, and it is the third
application of the same shape. The device store, the geolocation provider and now
the orientation sensor are all supporting technical capabilities, so each gets one
home under `services/` and appears nowhere else. It bans the family by prefix for
the reason rule 21 gives: `native_device_orientation` is the transitive
dependency of `flutter_rotation_sensor`, and reaching for the transitive package
is the obvious way around the adapter.

Rule 25 was added on 2026-09-02 with step 25, and it is the fourth
application of the same shape. One entry is enough for it, unlike rule 24:
`flutter_tts 4.2.5` depends only on `flutter` and `flutter_web_plugins` from
the SDK and brings no third-party transitive package, so there is no way around
the adapter under a different package name. Checked in the package's own
`pubspec.yaml`, not assumed.

The rule is worth more here than the shape alone suggests. The adapter it
protects hides four measured quirks of the package, and the first of them is a
number: "normal" speech rate is `0.5` in `flutter_tts` and `1.0` in the
reference PWA. A caller that reaches past the adapter and sets the rate itself
gets the fastest setting while believing it set the normal one. See the library
comment of `flutter_tts_speech_service.dart`.

Rule 26 was added on 2026-09-03 with step 26, and it is the fifth
application of the same shape. One entry covers the whole family: all six
platform packages (`audioplayers_android`, `_darwin`, `_linux`, `_web`,
`_windows`, `_platform_interface`) carry the main package name as a prefix,
checked in `pubspec.lock`. Unlike rule 25 it also gets its own entry in the
domain bans, because `audioplayers` does not start with `flutter_` and would
otherwise only hit the generic allow-list message inside a `domain` directory.

Rule 22 was added on 2026-08-31, together with the package itself.
`tool/check_architecture.dart` had until then carried `shared_preferences` as a
**deliberate** gap, with two stated conditions: the package was not in
`pubspec.yaml`, and no accepted decision named a home directory for it. Both
conditions fell away in the same change, so the rule enforces a placement
instead of making one. The device store is a supporting technical capability
like the geolocation provider, `lib/features/README.md` assigns vendor adapters
without a surface to `services/`, and the rest of the app sees the
`KeyValueStore` contract in `lib/core/preferences/` and never the package.
Like rules 19 to 21 it names the package family by prefix: the likeliest way
around the adapter is `shared_preferences_platform_interface`, because
`SharedPreferencesStorePlatform` lives there.

All three check the import, not the content. A service that hands the user's
position to somewhere it does not belong passes them, and where the position may
flow is a question for E-07 and stays a review matter.

Rule 17 was written down on 2026-08-28 (E-31). It is not new: it has shaped
every feature with a repository since step 9, and `tool/check_architecture.dart`
has enforced it all along. Until then it could only be derived from the allow
list in the table above, where `Data` does not appear in the Presentation row.
The strictest rule of the project existed in a script and in no document, which
is the wrong way round.

## Import policy

Preferred:

```text
presentation -> application -> domain
data -----------------------> domain
app -> feature public entry points
```

Forbidden:

```text
domain -> data
domain -> presentation
data -> presentation
presentation -> data, including its own feature's data
feature A -> feature B presentation
feature A -> feature B data
anything outside lib/app -> a feature's presentation or data
anything in lib/ outside lib/app (except lib/main.dart) -> lib/app
core -> any feature
feature -> map/presentation
feature -> map/data
anything outside lib/map/presentation/avatar -> webview_flutter
anything outside lib/map -> maplibre_gl
anything outside lib/services/location -> geolocator (and geolocator_*)
anything outside lib/services/photos -> image_picker, image, path_provider
```

`tool/check_architecture.dart` enforces all of these. The layer of a file is
recognized by a path segment named exactly `domain`, `application`,
`presentation` or `data`, anywhere below `lib/`, not only below `lib/features/`.
`lib/map/domain/` therefore carries the same import ban as
`lib/features/tours/domain/`.

## Providers that construct dependencies

A Riverpod provider that constructs a `data` or `application` implementation
lives next to that implementation, and **only app composition reads it**. It is
not an access path for higher layers, and it cannot become one: rule 17 keeps
`presentation` out of `data`, so such a provider is unreachable from the UI by
construction.

Higher layers read a provider that is typed on the **domain contract**. It is
placed with the contract or in `presentation`, carries a safe default, and the
implementation arrives as an override from `app/bootstrap.dart`.

Both readings of this sentence exist in the code, which is why it is spelled out
here (E-32):

- `features/identity/presentation/notifiers/auth_providers.dart` declares
  `authRepositoryProvider` on `AuthRepository` with an inert default;
  `app/bootstrap.dart` overrides it with the Supabase implementation. This is
  the pattern to copy.
- `core/diagnostics/diagnostics_providers.dart` sits next to its contract in
  `core` and is read from `presentation` and from `data`. Also correct: the
  provider is typed on the contract, not on an implementation.
- `features/facts/data/repositories/supabase_fact_repository.dart` declares a
  provider next to the implementation. It never broke a rule, but until
  2026-08-29 it was called `factRepositoryProvider` and its comment claimed that
  widgets and notifiers read "this provider", which they cannot. **Resolved in
  the step that connects `facts` to the map, as E-32 said it would be:** the
  provider is now called `supabaseFactRepositoryProvider`, only `lib/app/` reads
  it, and the contract-typed provider moved to `features/facts/application/`
  (next bullet). The same wrong sentence stood a second time next to
  `factRemoteDataSourceProvider` and was corrected there as well.
- `map/application/map_host_providers.dart` declares `mapHostProvider` on the
  `MapHost` contract and `mapHostRegistryProvider` on the implementation, both
  returning the same object. This is the **third** case in which neither
  placement from the sentence above works, and the reason is constructive
  rather than stylistic: the contract lives in `map/domain/`, where rule 2
  forbids Riverpod, and `map/presentation/` is unreachable for features under
  rule 18. `map/application/` is the only remaining place, which is why that
  folder exists at all.

  Note what carries the boundary here: the **type** of the provider, not its
  location. `MapHost` has no `attach`, so a feature holding `mapHostProvider`
  cannot register a host even if it tries. Whenever a provider must be readable
  by two layers with different rights, split it by type before splitting it by
  convention.

- `features/facts/application/fact_providers.dart` declares
  `factRepositoryProvider` on the `FactRepository` contract with an inert
  default; `app/bootstrap.dart` overrides it with the Supabase implementation.
  This is the **fourth** case, and it is the same constructive squeeze as the
  third: the contract lives in `features/facts/domain/`, where rule 2 forbids
  Riverpod, and `features/facts/presentation/` is unreachable for the consumer
  `features/discovery` under rule 8. `application/` is the only remaining place,
  and rule 10 names exactly that as a legal way across a feature boundary.

  Note the difference to the first bullet: `authRepositoryProvider` may sit in
  `identity/presentation/` because its only consumer is that same feature. As
  soon as a **second** feature consumes a contract, the provider has to move to
  `application/`. Placement follows the consumer, not taste.

## Exceptions

An exception requires:

- a written reason;
- a narrow API;
- an owner;
- a removal or review condition;
- an ADR if the exception changes a general rule.
