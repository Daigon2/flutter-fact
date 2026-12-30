import 'dart:io';

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_path_sheet.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/presentation/avatar/user_marker_overlay.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_location.dart';

/// Der erzeugte Routenbaum und der Vertrag zwischen ihm und [ShellTab].
///
/// `AppShell` bildet `StatefulNavigationShell.currentIndex` direkt auf
/// `ShellTab.values` ab. Diese Zuordnung ist nur richtig, solange die Zweige in
/// derselben Reihenfolge stehen. Ein `assert` in `AppShell` fängt eine falsche
/// Anzahl, aber keine vertauschte Reihenfolge; dafür sind die Tests hier da.
void main() {
  /// Zehn Münchner Geschichten, genug für einen Stadt-Aufnäher (P31).
  final List<Fact> tenInMunich = <Fact>[
    for (int id = 1; id <= 10; id++)
      Fact(
        id: FactId(id),
        content: FactText(title: 'Titel $id'),
        city: const FactCity('München'),
      ),
  ];

  StatefulShellRoute shellRoute() =>
      $appRoutes.whereType<StatefulShellRoute>().single;

  String branchPath(StatefulShellBranch branch) =>
      (branch.routes.single as GoRoute).path;

  test('der Routenbaum besteht aus einer Shell, zwanzig Seiten daneben und '
      'zwei Umleitungen', () {
    expect($appRoutes, hasLength(23));
    expect($appRoutes.whereType<StatefulShellRoute>(), hasLength(1));
  });

  test('Splash, Anmeldung und Rätsel liegen außerhalb der Shell', () {
    // Innerhalb der Shell hätten sie die Tab-Leiste über sich, und ein
    // Tabwechsel wäre vom Startbildschirm aus möglich. Die PWA kennt in diesem
    // Zustand keine Leiste.
    final topLevelPaths = $appRoutes
        .whereType<GoRoute>()
        .map((route) => route.path)
        .toList();

    const List<String> outside = <String>[
      // P173: die alten Adressen von „Entdecken“, sie leiten nur um.
      '/discover',
      '/discover/:kind/:id',
      '/splash',
      '/puzzle/:factId/:puzzleId',
      // F2: das alte Bild eines Orts, die Reiter lägen sonst darauf.
      '/then-and-now/:factId',
      '/hunt/:stopIndex',
      '/hunt-story/:factId',
      // P126: die Rallye mit Freunden, hinter ihrem Schalter.
      '/rally/new',
      '/rally/join',
      '/rally/plans',
      '/rally/plans/:id',
      '/rally/plan',
      '/rally/meet/:id',
      '/rally/round',
      // P22: das Vollbild der Geschichte des Tages, ohne Tab-Leiste wie das
      // Blatt der PWA.
      '/daily',
      // P66: der Creator, ein Vollbild über dem Profil.
      '/creator',
      // P141: die Seite der Redaktion, ebenso.
      '/editorial',
      // P125: der Startpunkt eines Rundgangs auf einer eigenen Karte.
      // P107: eine eigene Geschichte lesen, ebenso.
      '/my-story/:submissionId',
      // P44b: der Kiosk, ebenso.
      '/kiosk',
      '/login',
      '/new-password',
      '/signup',
    ];
    expect(topLevelPaths, outside);

    final branchPaths = shellRoute().branches.expand(
      (branch) => branch.routes.whereType<GoRoute>().map((r) => r.path),
    );
    for (final path in outside) {
      expect(branchPaths, isNot(contains(path)), reason: path);
    }
  });

  test('es gibt einen Zweig je Tab, in der Reihenfolge von ShellTab', () {
    expect(shellRoute().branches, hasLength(ShellTab.values.length));
    expect(shellRoute().branches.map(branchPath).toList(), <String>[
      '/map',
      '/collection',
      '/challenges',
      '/profile',
    ]);
  });

  test('jeder Zweig hat einen eigenen Navigator', () {
    final keys = shellRoute().branches
        .map((branch) => branch.navigatorKey)
        .toSet();

    expect(keys, hasLength(ShellTab.values.length));
  });

  test('die typisierten Routen liefern die Pfade der Zweige', () {
    expect(const MapRoute().location, '/map');
    expect(const CollectionRoute().location, '/collection');
    expect(const ChallengesRoute().location, '/challenges');
    expect(const ProfileRoute().location, '/profile');
    // P83: im Zweig des Profils, die Tab-Leiste bleibt sichtbar.
    expect(const ImprintRoute().location, '/profile/imprint');
    // P98: ebenso.
    expect(const BlockedPeopleRoute().location, '/profile/blocked');
    // P129: ebenso, hinter dem Schalter `comments`.
    expect(const MyCommentsRoute().location, '/profile/comments');
    expect(const CommentReviewRoute().location, '/profile/review');
    expect(const SplashRoute().location, '/splash');
    expect(const KioskRoute().location, '/kiosk');
    expect(const LoginRoute().location, '/login');
    expect(const SignupRoute().location, '/signup');
    expect(const NewPasswordRoute().location, '/new-password');
    expect(
      const FactPuzzleRoute(factId: 7, puzzleId: 'a-b', number: 2).location,
      '/puzzle/7/a-b?number=2',
    );
    expect(const HuntPuzzleRoute(stopIndex: 3).location, '/hunt/3');
    // P173: die Seiten hinter „Entdecken“, über der Karte.
    expect(const DiscoverStoryRoute(factId: 7).location, '/map/story/7');
    expect(const DiscoverTourRoute(id: 'a').location, '/map/tour/a');
    expect(const DiscoverTopicRoute(id: 'a').location, '/map/topic/a');
    expect(const DiscoverDistrictRoute(id: 'a').location, '/map/district/a');
  });

  testWidgets('die Karten-Route baut den Bildschirm samt Kartenfläche', (
    tester,
  ) async {
    // **Diese eine Zeile trägt die Karte.** Ohne diesen Test ließ ein
    // `SizedBox.shrink()` statt `mapSurface:` die ganze Suite grün: „die App
    // zeigt gar keine Karte" war nirgends zugesichert.
    //
    // Gebaut wird hier wirklich `MapRoute.build`, eingehängt als Bauer einer
    // eigenen Route. Ein `GoRouterState` von Hand ist nicht herstellbar, seine
    // Konfiguration ist ein privates Pflichtargument
    // (`go_router-18.0.0/lib/src/state.dart:19-33`); über einen echten Router
    // liefert go_router ihn selbst.
    rootBundle.clear();
    final container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        // **Ohne diesen Override endet der Test in „A Timer is still
        // pending".** Der Kartenbildschirm lädt seit Schritt 15 die Fakten,
        // der Standard `unavailableFactRepository` wirft, und Riverpod 3
        // wiederholt einen gescheiterten Provider von sich aus bis zu zehnmal
        // mit wachsender Pause (`provider_container.dart:982-996`). Der erste
        // dieser Timer überlebt den Widget-Baum. Hier geht es um die Route und
        // nicht um die Fakten, also liefert der Override eine leere
        // Überlagerung.
        factOverlayProvider.overrideWith(
          (ref) async => const MapOverlay(id: factOverlayId, points: []),
        ),
        // P31: die Figur liest über die Aufnäher das Regal und damit alle
        // Fakten. Derselbe Grund wie eine Zeile darüber: ohne Override wirft
        // das Repository, und Riverpods Wiederholung überlebt den Test.
        // Zehn gesammelte Münchner Geschichten ergeben einen Aufnäher.
        allFactsProvider.overrideWith((ref) async => tenInMunich),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(
            tenInMunich.map((Fact fact) => fact.id).toList(),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: const MapRoute().location,
      routes: <RouteBase>[
        GoRoute(path: '/map', builder: const MapRoute().build),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MapPage), findsOneWidget);
    final MapSurface surface = tester.widget<MapSurface>(
      find.byType(MapSurface),
    );
    // Und sie startet an der Rückfallposition der Quelle, nicht an einer, die
    // sich der Karten-Host selbst ausdenkt: Mehrstädtigkeit hängt daran.
    expect(surface.initialCamera, MapPage.placeholderCamera);

    // P30: der Adapter reicht Blickrichtung, Jubel und Tipp an die Figur
    // weiter. Ohne diese Zeilen wäre jede davon `null`, und die Figur hätte
    // weder Kegel noch Jubel, ohne dass ein Test es merkte.
    final UserMarkerOverlay marker = tester.widget<UserMarkerOverlay>(
      find.byType(UserMarkerOverlay),
    );
    expect(marker.headingDegrees, isNotNull);
    expect(marker.cheers, isNotNull);
    expect(marker.onTap, isNotNull);
    expect(marker.tapLabel, 'Deine Figur jubeln lassen');
    // P31: und die Stadt-Aufnäher aus dem Regal, München in seinem Blau.
    expect(marker.patchColors, const <int>[0x1E5FAD]);

    // P35: „Alle Level ansehen“ in der Level-Blase öffnet „Dein Weg“. Nur
    // dieser Adapter kennt beide Seiten; ohne ihn fehlte der Knopf still.
    expect(
      tester.widget<MapPage>(find.byType(MapPage)).onShowLevelPath,
      isNotNull,
    );
    await tester.tap(find.byType(MapLevelBadge));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alle Level ansehen ›'));
    await tester.pumpAndSettle();
    expect(find.byType(LevelPathSheet), findsOneWidget);
    expect(find.byType(MapInfoBubble), findsNothing);
  });

  testWidgets(
    'die Karten-Route versorgt die Jagd-Pille mit der Nutzerposition',
    (tester) async {
      // Schritt 37: derselbe Kompositions-Grund wie bei `mapSurface`, nur für
      // Regel 8 (`challenges/presentation` ist für `discovery` unerreichbar)
      // statt Regel 18.
      rootBundle.clear();
      final location = StreamingFakeLocationService();
      addTearDown(location.close);
      final container = ProviderContainer(
        overrides: [
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          factOverlayProvider.overrideWith(
            (ref) async => const MapOverlay(id: factOverlayId, points: []),
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          locationServiceProvider.overrideWithValue(location),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: const MapRoute().location,
        routes: <RouteBase>[
          GoRoute(path: '/map', builder: const MapRoute().build),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: FactTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      HuntPill pillNow() => tester.widget<HuntPill>(find.byType(HuntPill));

      expect(
        pillNow().userPosition,
        isNull,
        reason: 'ohne Ortung gibt es keine Nutzerposition',
      );

      location.emit(
        DevicePosition(
          latitude: 48.2,
          longitude: 11.7,
          accuracyInMeters: 8,
          measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
        ),
      );
      // Zweimal gepumpt, wie bei jeder Ortung in diesem Projekt: der erste
      // Umlauf stellt die Stromausgabe zu, der zweite baut die Oberfläche neu.
      await tester.pump();
      await tester.pump();

      expect(
        pillNow().userPosition,
        const MapPosition(latitude: 48.2, longitude: 11.7),
      );
    },
  );

  test('der Router startet auf der Karte, wie app.jsx:68-70', () {
    // Der Startort bleibt die Karte, auch wenn der Erstlauf offen ist: darüber
    // entscheidet die Weiche beim Auswerten der Route, nicht diese Zeile.
    // Siehe `route_guards.dart` und `app_router.dart`.
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final router = container.read(appRouterProvider);

    // `routerDelegate.currentConfiguration` ist erst gefüllt, wenn der Router
    // an einem Widget hängt. Der Startort steht vorher schon im
    // `routeInformationProvider`.
    expect(
      router.routeInformationProvider.value.uri.path,
      const MapRoute().location,
    );
  });

  group('Die Fakt-Akte', () {
    test('liegt als Unterroute unter /map und nicht neben der Shell', () {
      // Unter `/map`, damit `context.pop()` auf der Karte landet und die
      // Tab-Leiste stehen bleibt (`screen-fact.jsx:686`).
      final GoRoute map = shellRoute().branches.first.routes.single as GoRoute;

      expect(map.path, '/map');
      expect(
        <String>[
          for (final RouteBase page in map.routes) (page as GoRoute).path,
        ],
        <String>[
          'fact/:factId',
          // P173: was aus dem Blatt „Entdecken“ aufgeht.
          'story/:factId',
          'tour/:id',
          'topic/:id',
          'district/:id',
        ],
      );

      final Iterable<String> topLevelPaths = $appRoutes
          .whereType<GoRoute>()
          .map((GoRoute route) => route.path);
      expect(topLevelPaths, isNot(contains('/map/fact/:factId')));
    });

    test('die typisierte Route baut den Pfad mit der Kennung', () {
      expect(const FactRoute(factId: 42).location, '/map/fact/42');
    });

    test('genau ein Bildschirm im Bestand navigiert dorthin, und es ist der '
        'Sammelweg', () {
      // **Produktregel, `screen-map.jsx:2137-2142`:** die Akte darf niemals
      // ohne räumliche Nähe erreichbar sein. Der Weg von der Karte ist der
      // Sammelweg: `_onOpenFact` navigiert 1400 Millisekunden nach einem Tipp
      // hierher, der `decideFactTap` passiert hat, also nur mit Ortung und nur
      // innerhalb des Sammelradius. Der Aufruf selbst steht als
      // `MapPage.onOpenFact` in `MapRoute`, weil kein Feature `lib/app/`
      // importiert (Regel 27).
      //
      // Der Test nagelt drei Dinge fest: außerhalb von `app_routes.dart` ruft
      // niemand `FactRoute(`; in `app_routes.dart` stehen genau die sechs
      // bekannten Aufrufe, der Sammelweg über `onOpenFact`, das Gemerkte aus
      // dem Reisebuch (`_openSaved`, J40), „Meine Kommentare“ (P129d), der
      // Rückweg aus F2, die Runde mit Freunden (P126) und „Entdecken“ (P168); und
      // `onOpenFact` wird weiter aus dem Sammelweg der Karte (`_onOpenFact`) gerufen. Gezählt wird je Ort
      // und nicht insgesamt: eine Prüfung auf „höchstens zwei" bliebe grün,
      // wenn einer woanders läge und der Sammelweg seinen verloren hätte.
      //
      // **Ein weiterer Einstieg lässt den Test fallen**, und dann ist die
      // Frage, ob er die Nähebedingung mitgebracht hat.
      final Iterable<File> dartFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((File file) => file.path.endsWith('.dart'));
      final List<String> callers = <String>[];
      final List<String> routeCalls = <String>[];
      for (final File file in dartFiles) {
        final String source = file.readAsStringSync();
        if (file.path.endsWith('app_routes.g.dart')) {
          continue;
        }
        if (file.path.endsWith('app_routes.dart')) {
          routeCalls.addAll(
            source
                .split('\n')
                .map((String line) => line.trim())
                .where((String line) => line.contains('FactRoute(factId')),
          );
          continue;
        }
        if (source.contains('FactRoute(')) {
          // `uri.path` statt `path`: unter Windows trennt `path` mit
          // Backslashes, und der Vergleich unten soll auf beiden Systemen
          // dieselbe Zeichenkette treffen.
          callers.add(file.uri.path);
        }
      }

      expect(callers, isEmpty);
      expect(routeCalls, <String>[
        // Der Ballon einer offenen Station öffnet ihr Rätsel (E-520).
        'FactRoute(factId: factId).go(context);',
        'FactRoute(factId: fact.id.value).go(context);',
        // P129d: der Titel unter „Meine Kommentare“. Auch hier liest man aus
        // der Ferne nur den ersten Absatz, solange sie nicht gesammelt ist.
        'onOpenStory: (int factId) => FactRoute(factId: factId).go(context),',
        // F2: „Damals & Heute“ führt zurück auf den Fakt, zu dem es gehört.
        // Wer die Adresse ohne Besuch öffnet, landet dort auch und liest aus
        // der Ferne nur den ersten Absatz (`_canReadAll`), wie unter der
        // Adresse des Fakts selbst.
        'void showFact() => FactRoute(factId: factId).go(context);',
        // P126: „Mehr lesen“ nach einer Station der Runde. Wer sie von weitem
        // gelöst und nicht gesammelt hat, liest nur den ersten Absatz.
        'onOpenFact: (int factId) => FactRoute(factId: factId).go(context),',
      ]);
      expect(
        File(
          'lib/features/discovery/presentation/pages/map_page.dart',
        ).readAsStringSync(),
        contains('widget.onOpenFact?.call(id);'),
      );
    });
  });
}
