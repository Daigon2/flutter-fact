import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/location_status_layer.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_location.dart';

/// Pille und Erklärkarte über der Karte (P36).
void main() {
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
  }) async {
    permissions.access = access;
    container = ProviderContainer(
      overrides: [
        locationPermissionServiceProvider.overrideWithValue(permissions),
        locationPrimeStoreProvider.overrideWithValue(store),
        locationPrimeHeldProvider.overrideWithValue(held),
        allFactsProvider.overrideWith((ref) async => const <Fact>[]),
      ],
    );
    addTearDown(container.dispose);
    strings = container.read(appStringsProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: LocationStatusLayer()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nie gefragt: Erklärkarte, keine Pille', (tester) async {
    await pumpLayer(tester);

    expect(find.text(strings.text('map.locPrime.title')), findsOneWidget);
    // J13: der Satz, der stimmt, und nicht der aus der PWA (E-85).
    expect(find.text(strings.text('map.locPrime.bodyTrue')), findsOneWidget);
    expect(find.textContaining('bleibt auf deinem Gerät'), findsNothing);
    expect(find.byType(GpsStatusPill), findsNothing);
  });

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

  testWidgets('Ortung aus: derselbe Text, Tipp in die Ortungseinstellungen', (
    tester,
  ) async {
    await pumpLayer(tester, access: DeviceLocationAccess.serviceOff);

    expect(find.text(strings.text('map.gps.denied')), findsOneWidget);
    await tester.tap(find.byType(GpsStatusPill));
    await tester.pump();
    expect(permissions.openedFor, <DeviceLocationAccess>[
      DeviceLocationAccess.serviceOff,
    ]);
  });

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
