import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/location_status_layer.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_location.dart';
import '../../../support/unbroken_words.dart';

/// Pille und Erklärkarte über der Karte (P36).
void main() {
  setUpAll(loadAppFonts);

  late FakeLocationPermissionService permissions;
  late InMemoryLocationPrimeStore store;
  late ProviderContainer container;
  late AppStrings strings;

  setUp(() {
    permissions = FakeLocationPermissionService();
    store = InMemoryLocationPrimeStore();
  });

  Future<void> pumpLayer(
    WidgetTester tester, {
    DeviceLocationAccess access = DeviceLocationAccess.askable,
    bool held = false,
    Brightness brightness = Brightness.light,
    AppLanguage language = AppLanguage.de,
  }) async {
    permissions.access = access;
    container = ProviderContainer(
      overrides: [
        locationPermissionServiceProvider.overrideWithValue(permissions),
        locationPrimeStoreProvider.overrideWithValue(store),
        locationPrimeHeldProvider.overrideWithValue(held),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        allFactsProvider.overrideWith((ref) async => const <Fact>[]),
      ],
    );
    addTearDown(container.dispose);
    strings = container.read(appStringsProvider);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: Stack(
              children: <Widget>[LocationStatusLayer(), LocationPrimeLayer()],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: brightness == Brightness.dark
              ? FactTheme.dark()
              : FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nie gefragt: Erklärkarte, keine Pille', (tester) async {
    await pumpLayer(tester);

    expect(find.text(strings.text('map.locPrime.title')), findsOneWidget);
    // J173: kurz auf der Karte, und nicht der Satz der PWA (E-85).
    expect(find.text(strings.text('map.locPrime.short')), findsOneWidget);
    expect(find.textContaining('openrouteservice'), findsNothing);
    expect(find.textContaining('bleibt auf deinem Gerät'), findsNothing);
    expect(find.byType(GpsStatusPill), findsNothing);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('was mit dem Standort passiert, steht vor der Entscheidung '
        'hinter dem Link (${language.code}, J173)', (tester) async {
      await pumpLayer(tester, language: language);

      await tester.tap(find.text(strings.text('map.locPrime.detailsLink')));
      await tester.pumpAndSettle();

      // Jeder Absatz des langen Textes ist da, nichts fragt schon das System.
      final List<String> paragraphs = strings
          .text('map.locPrime.details')
          .split('\n\n');
      expect(paragraphs, hasLength(4));
      for (final String paragraph in paragraphs) {
        expect(find.text(paragraph), findsOneWidget);
      }
      expect(permissions.requests, 0);

      await tester.tap(find.text(strings.text('common.close')));
      await tester.pumpAndSettle();
      expect(find.text(paragraphs.first), findsNothing);
      // Die Karte steht noch da, und die Frage ist offen.
      expect(find.byKey(LocationPrimeCard.allowKey), findsOneWidget);
      expect(container.read(locationAccessProvider), LocationPhase.primeCard);
    });

    testWidgets('dreifache Schrift auf 320 Pixeln (${language.code}): Karte '
        'und Blatt bleiben bedienbar', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1
        // Unten samt der schwebenden Tab-Leiste.
        ..padding = const FakeViewPadding(top: 24, bottom: 100);
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpLayer(tester, language: language);

      expect(tester.takeException(), isNull);
      final Rect card = tester.getRect(find.byType(LocationPrimeCard));
      expect(card.top, greaterThanOrEqualTo(24));
      for (final Key key in <Key>[
        LocationPrimeCard.allowKey,
        LocationPrimeCard.laterKey,
      ]) {
        final Rect button = tester.getRect(find.byKey(key));
        expect(button.bottom, lessThanOrEqualTo(card.bottom));
        expect(button.top, greaterThanOrEqualTo(card.top));
      }
      expectNoBrokenWords(tester, within: find.byType(LocationPrimeCard));
      // Ein Zeichen der App und kein Emoji (E11).
      expect(
        find.descendant(
          of: find.byType(LocationPrimeCard),
          matching: find.byIcon(Icons.place),
        ),
        findsOneWidget,
      );
      expect(find.text('📍'), findsNothing);
      // Der Text beginnt über den Knöpfen: man sieht, dass es weitergeht.
      expect(
        tester.getRect(find.text(strings.text('map.locPrime.short'))).top + 24,
        lessThan(tester.getRect(find.byKey(LocationPrimeCard.allowKey)).top),
      );

      final Finder link = find.text(strings.text('map.locPrime.detailsLink'));
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
      final Finder close = find.text(strings.text('common.close'));
      await tester.ensureVisible(close);
      await tester.pumpAndSettle();
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(LocationPrimeCard), findsOneWidget);
    });
  }

  for (final Brightness brightness in Brightness.values) {
    testWidgets('Barrierefreiheit von Karte und Blatt, ${brightness.name}', (
      tester,
    ) async {
      await pumpLayer(tester, brightness: brightness);
      await expectMeetsGuidelines(tester);

      final Finder link = find.text(strings.text('map.locPrime.detailsLink'));
      expect(
        tester.getSemantics(link),
        isSemantics(isButton: true, hasTapAction: true),
      );
      await tester.tap(link);
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester);
    });
  }

  testWidgets('die Karte wartet auf das Tutorial', (tester) async {
    await pumpLayer(tester, held: true);

    expect(find.byType(LocationPrimeCard), findsNothing);
    expect(
      find.byType(GpsStatusPill),
      findsNothing,
      reason: 'neben einer zurückgehaltenen Karte auch keine Pille (`sm:5826`)',
    );
  });

  testWidgets('„Standort erlauben“ fragt erst jetzt das System', (
    tester,
  ) async {
    permissions.answer = DeviceLocationAccess.granted;
    await pumpLayer(tester);
    expect(permissions.requests, 0);

    await tester.tap(find.byKey(LocationPrimeCard.allowKey));
    await tester.pumpAndSettle();

    expect(permissions.requests, 1);
    expect(find.byType(LocationPrimeCard), findsNothing);
    expect(find.text(strings.text('map.gps.searching')), findsOneWidget);
  });

  testWidgets('„Später“: Pille zum Antippen, sie holt die Karte zurück', (
    tester,
  ) async {
    await pumpLayer(tester);

    await tester.tap(find.byKey(LocationPrimeCard.laterKey));
    await tester.pumpAndSettle();

    expect(find.byType(LocationPrimeCard), findsNothing);
    expect(find.text(strings.text('map.gps.offTap')), findsOneWidget);

    await tester.tap(find.text(strings.text('map.gps.offTap')));
    await tester.pumpAndSettle();

    expect(find.byType(LocationPrimeCard), findsOneWidget);
    expect(permissions.requests, 0);
  });

  testWidgets('abgelehnt: roter Rand, Tipp öffnet die App-Einstellungen', (
    tester,
  ) async {
    await pumpLayer(tester, access: DeviceLocationAccess.denied);

    final Finder pill = find.byType(GpsStatusPill);
    expect(tester.widget<GpsStatusPill>(pill).alert, isTrue);
    expect(find.text(strings.text('map.gps.denied')), findsOneWidget);

    await tester.tap(pill);
    await tester.pump();
    expect(permissions.openedFor, <DeviceLocationAccess>[
      DeviceLocationAccess.denied,
    ]);
  });

  testWidgets('Ortung aus: eigener Satz, Tipp in die Ortungseinstellungen', (
    tester,
  ) async {
    await pumpLayer(tester, access: DeviceLocationAccess.serviceOff);

    // E-677: „erlauben“ wäre falsch, erlaubt war es ja.
    expect(find.text(strings.text('map.gps.denied')), findsNothing);
    expect(find.text(strings.text('map.gps.serviceOff')), findsOneWidget);
    await tester.tap(find.byType(GpsStatusPill));
    await tester.pump();
    expect(permissions.openedFor, <DeviceLocationAccess>[
      DeviceLocationAccess.serviceOff,
    ]);
  });

  testWidgets('nur ungefähr erlaubt: ein Satz, und der Tipp fragt nach dem '
      'genauen Standort (E-676)', (tester) async {
    permissions.answer = DeviceLocationAccess.granted;
    await pumpLayer(tester, access: DeviceLocationAccess.approximate);

    expect(find.text(strings.text('map.gps.searching')), findsNothing);
    expect(find.text(strings.text('map.gps.approximate')), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(GpsStatusPill)),
      isSemantics(isButton: true, hasTapAction: true),
    );

    await tester.tap(find.byType(GpsStatusPill));
    await tester.pumpAndSettle();
    expect(permissions.requests, 1);
    expect(find.text(strings.text('map.gps.approximate')), findsNothing);
  });

  for (final AppLanguage language in AppLanguage.values) {
    for (final DeviceLocationAccess access in <DeviceLocationAccess>[
      DeviceLocationAccess.approximate,
      DeviceLocationAccess.serviceOff,
    ]) {
      testWidgets('dreifache Schrift auf 320 Pixeln: der Satz zu '
          '${access.name} passt (${language.code})', (tester) async {
        tester.view
          ..physicalSize = const Size(320, 640)
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(top: 24, bottom: 100);
        tester.platformDispatcher.textScaleFactorTestValue = 3;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpLayer(tester, access: access, language: language);

        expect(tester.takeException(), isNull);
        expect(find.byType(GpsStatusPill), findsOneWidget);
        expectNoBrokenWords(tester, within: find.byType(GpsStatusPill));
      });
    }
  }

  testWidgets('mit Position verschwindet die Pille', (tester) async {
    final StreamingFakeLocationService positions =
        StreamingFakeLocationService();
    addTearDown(positions.close);
    permissions.access = DeviceLocationAccess.granted;
    container = ProviderContainer(
      overrides: [
        locationPermissionServiceProvider.overrideWithValue(permissions),
        locationServiceProvider.overrideWithValue(positions),
        allFactsProvider.overrideWith((ref) async => const <Fact>[]),
      ],
    );
    addTearDown(container.dispose);
    strings = container.read(appStringsProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: LocationStatusLayer())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(strings.text('map.gps.searching')), findsOneWidget);

    positions.emit(
      DevicePosition(
        latitude: 48.1351,
        longitude: 11.582,
        accuracyInMeters: 8,
        measuredAtUtc: DateTime.utc(2026, 12, 16, 12),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GpsStatusPill), findsNothing);

    // E-677: unterwegs ausgeschaltet. Die Figur steht noch da, der Hinweis
    // kommt trotzdem, und er geht von selbst.
    permissions.switchService(DeviceLocationAccess.serviceOff);
    await tester.pump(LocationAccessNotifier.serviceSettles);
    await tester.pump();
    expect(find.text(strings.text('map.gps.serviceOff')), findsOneWidget);

    permissions.switchService(DeviceLocationAccess.granted);
    await tester.pump(LocationAccessNotifier.serviceSettles);
    await tester.pump();
    expect(find.byType(GpsStatusPill), findsNothing);
    expect(positions.hasListener, isTrue);
  });

  testWidgets('die Pille rückt mit der Statusleiste nach unten (E-113)', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 150);
    addTearDown(tester.view.reset);
    await pumpLayer(tester, access: DeviceLocationAccess.denied);

    // Das Chrome der Karte liegt in einer `SafeArea`, der Kompass endet also
    // bei 50 + 148 + 44. Ohne denselben Abstand läge die Pille darauf.
    final double safeTop = 150 / tester.view.devicePixelRatio;
    expect(
      tester.getTopLeft(find.byType(GpsStatusPill)).dy,
      safeTop + GpsStatusPill.top,
    );
  });

  testWidgets('die Suche-Pille nimmt keinen Tipp an', (tester) async {
    await pumpLayer(tester, access: DeviceLocationAccess.granted);

    final GpsStatusPill pill = tester.widget<GpsStatusPill>(
      find.byType(GpsStatusPill),
    );
    expect(pill.onTap, isNull);
    expect(pill.alert, isFalse);
  });

  testWidgets('dunkel: Nachtfarben', (tester) async {
    await pumpLayer(tester, brightness: Brightness.dark);

    final LocationPrimeCard card = tester.widget<LocationPrimeCard>(
      find.byType(LocationPrimeCard),
    );
    expect(card.palette, LocationStatusPalette.of(dark: true));
    expect(card.palette, isNot(LocationStatusPalette.of(dark: false)));
  });
}
