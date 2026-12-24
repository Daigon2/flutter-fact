import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_location.dart';

/// Der Standortzustand der Karte (P36), `docs/rebuild/p36-gps.md`.
void main() {
  late FakeLocationPermissionService permissions;
  late InMemoryLocationPrimeStore store;

  setUp(() {
    permissions = FakeLocationPermissionService();
    store = InMemoryLocationPrimeStore();
  });

  ProviderContainer newContainer() {
    final container = ProviderContainer(
      overrides: [
        locationPermissionServiceProvider.overrideWithValue(permissions),
        locationPrimeStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('der Standard gilt als freigegeben, ohne zu fragen', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(locationAccessProvider), LocationPhase.active);
  });

  test('erst lesen, dann der Zustand; gefragt wird nicht', () async {
    permissions.access = DeviceLocationAccess.askable;
    final container = newContainer();

    expect(container.read(locationAccessProvider), LocationPhase.checking);
    await pumpEventQueue();

    expect(container.read(locationAccessProvider), LocationPhase.primeCard);
    expect(permissions.requests, 0);
  });

  test('„Standort erlauben“ merkt die Wahl und fragt das System', () async {
    permissions.access = DeviceLocationAccess.askable;
    permissions.answer = DeviceLocationAccess.granted;
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();

    await container.read(locationAccessProvider.notifier).allow();

    expect(store.read(), LocationPrimeChoice.asked);
    expect(permissions.requests, 1);
    expect(container.read(locationAccessProvider), LocationPhase.active);
  });

  test('nach dem ersten Nein führt der Weg zurück zur Frage (E-678)', () async {
    permissions.access = DeviceLocationAccess.askable;
    permissions.answer = DeviceLocationAccess.askable;
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();

    await container.read(locationAccessProvider.notifier).allow();

    expect(container.read(locationAccessProvider), LocationPhase.later);

    // Beim zweiten Nein fragt Android nicht mehr.
    permissions.answer = DeviceLocationAccess.denied;
    container.read(locationAccessProvider.notifier).showCard();
    await container.read(locationAccessProvider.notifier).allow();

    expect(permissions.requests, 2);
    expect(container.read(locationAccessProvider), LocationPhase.denied);
  });

  test('ein endgültiges Nein führt zu „Standort aus“', () async {
    permissions.access = DeviceLocationAccess.askable;
    permissions.answer = DeviceLocationAccess.denied;
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();

    await container.read(locationAccessProvider.notifier).allow();

    expect(container.read(locationAccessProvider), LocationPhase.denied);
  });

  test('„Später“ merkt die Wahl; die Pille holt die Karte zurück', () async {
    permissions.access = DeviceLocationAccess.askable;
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();
    final LocationAccessNotifier notifier = container.read(
      locationAccessProvider.notifier,
    );

    await notifier.later();
    expect(store.read(), LocationPrimeChoice.later);
    expect(container.read(locationAccessProvider), LocationPhase.later);

    notifier.showCard();
    expect(container.read(locationAccessProvider), LocationPhase.primeCard);
    expect(
      store.read(),
      LocationPrimeChoice.later,
      reason: 'der Tipp auf die Pille ändert die Merkung nicht (`sm:5831`)',
    );
    expect(permissions.requests, 0);
  });

  test('Erklärung schon gesehen: beim Start gleich das System', () async {
    permissions.access = DeviceLocationAccess.askable;
    permissions.answer = DeviceLocationAccess.granted;
    store = InMemoryLocationPrimeStore(LocationPrimeChoice.asked);
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();

    expect(permissions.requests, 1);
    expect(container.read(locationAccessProvider), LocationPhase.active);
  });

  test('zurück aus den Einstellungen: neu gelesen, nicht gefragt', () async {
    permissions.access = DeviceLocationAccess.denied;
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();
    expect(container.read(locationAccessProvider), LocationPhase.denied);

    final AppForegroundNotifier foreground = container.read(
      appForegroundProvider.notifier,
    );
    foreground.apply(AppLifecycleState.paused);
    permissions.access = DeviceLocationAccess.granted;
    foreground.apply(AppLifecycleState.resumed);
    await pumpEventQueue();

    expect(container.read(locationAccessProvider), LocationPhase.active);
    expect(permissions.requests, 0);
  });

  group(
    'Die Ortung des Geräts wird geschaltet, die App bleibt vorn (E-677)',
    () {
      testWidgets('aus und wieder an, ohne die App zu verlassen', (
        tester,
      ) async {
        final container = newContainer();
        container.read(locationAccessProvider);
        await tester.pump();
        expect(container.read(locationAccessProvider), LocationPhase.active);

        permissions.switchService(DeviceLocationAccess.serviceOff);
        await tester.pump(LocationAccessNotifier.serviceSettles);
        await tester.pump();
        expect(
          container.read(locationAccessProvider),
          LocationPhase.serviceOff,
        );

        permissions.switchService(DeviceLocationAccess.granted);
        await tester.pump(LocationAccessNotifier.serviceSettles);
        await tester.pump();
        expect(container.read(locationAccessProvider), LocationPhase.active);
        expect(permissions.requests, 0);
      });

      testWidgets('vor der ersten Frage eingeschaltet: die Frage kommt', (
        tester,
      ) async {
        permissions.access = DeviceLocationAccess.serviceOff;
        final container = newContainer();
        container.read(locationAccessProvider);
        await tester.pump();

        permissions.switchService(DeviceLocationAccess.askable);
        await tester.pump(LocationAccessNotifier.serviceSettles);
        await tester.pump();
        expect(container.read(locationAccessProvider), LocationPhase.primeCard);
        expect(permissions.requests, 0);
      });

      testWidgets('„Standort erlauben“ bei ausgeschalteter Ortung: nach dem '
          'Einschalten fragt das System', (tester) async {
        permissions
          ..access = DeviceLocationAccess.serviceOff
          ..answer = DeviceLocationAccess.granted;
        store = InMemoryLocationPrimeStore(LocationPrimeChoice.asked);
        final container = newContainer();
        container.read(locationAccessProvider);
        await tester.pump();

        permissions.switchService(DeviceLocationAccess.askable);
        await tester.pump(LocationAccessNotifier.serviceSettles);
        await tester.pump();
        expect(permissions.requests, 1);
        expect(container.read(locationAccessProvider), LocationPhase.active);
      });

      testWidgets('wer eben Nein gesagt hat, wird nach dem Umschalten nicht '
          'gleich wieder gefragt', (tester) async {
        permissions
          ..access = DeviceLocationAccess.askable
          ..answer = DeviceLocationAccess.askable;
        final container = newContainer();
        container.read(locationAccessProvider);
        await tester.pump();
        await container.read(locationAccessProvider.notifier).allow();
        expect(permissions.requests, 1);

        permissions.switchService(DeviceLocationAccess.serviceOff);
        await tester.pump(LocationAccessNotifier.serviceSettles);
        await tester.pump();
        permissions.switchService(DeviceLocationAccess.askable);
        await tester.pump(LocationAccessNotifier.serviceSettles);
        await tester.pump();

        expect(container.read(locationAccessProvider), LocationPhase.later);
        expect(permissions.requests, 1);
      });
    },
  );

  group('Nur der ungefähre Standort (E-676)', () {
    /// Wartet länger, als ein Mensch zum Lesen der Frage braucht.
    const Duration reads = Duration(seconds: 2);

    Future<ProviderContainer> startApproximate(WidgetTester tester) async {
      permissions.access = DeviceLocationAccess.approximate;
      final container = newContainer();
      container.read(locationAccessProvider);
      await tester.pump();
      expect(container.read(locationAccessProvider), LocationPhase.approximate);
      return container;
    }

    testWidgets('„Ungefähr“ in der ersten Frage ist kein Erfolg', (
      tester,
    ) async {
      permissions
        ..access = DeviceLocationAccess.askable
        ..answer = DeviceLocationAccess.approximate;
      final container = newContainer();
      container.read(locationAccessProvider);
      await tester.pump();

      await container.read(locationAccessProvider.notifier).allow();
      expect(container.read(locationAccessProvider), LocationPhase.approximate);
    });

    testWidgets('das System fragt nach dem genauen, und der gilt sofort', (
      tester,
    ) async {
      final container = await startApproximate(tester);
      permissions
        ..answer = DeviceLocationAccess.granted
        ..thinksFor = reads;

      container.read(locationAccessProvider.notifier).turnOn().ignore();
      await tester.pump();
      // Ein zweiter Tipp, während die Frage steht, fragt nicht doppelt.
      container.read(locationAccessProvider.notifier).turnOn().ignore();
      await tester.pump(reads);

      expect(container.read(locationAccessProvider), LocationPhase.active);
      expect(permissions.requests, 1);
      expect(permissions.openedFor, isEmpty);
    });

    testWidgets('wer bei „Ungefähr“ bleibt, wird nicht in die Einstellungen '
        'geworfen; erst der nächste Tipp führt dorthin', (tester) async {
      final container = await startApproximate(tester);
      permissions
        ..answer = DeviceLocationAccess.approximate
        ..thinksFor = reads;
      final LocationAccessNotifier notifier = container.read(
        locationAccessProvider.notifier,
      );

      notifier.turnOn().ignore();
      await tester.pump(reads);
      expect(permissions.openedFor, isEmpty);
      expect(container.read(locationAccessProvider), LocationPhase.approximate);

      notifier.turnOn().ignore();
      await tester.pump();
      expect(permissions.requests, 1);
      expect(permissions.openedFor, <DeviceLocationAccess>[
        DeviceLocationAccess.approximate,
      ]);
    });

    testWidgets('fragt das System nicht (iPhone, oder Android nach zweimal '
        'Nein), öffnet schon der erste Tipp die Einstellungen', (tester) async {
      final container = await startApproximate(tester);
      permissions.answer = DeviceLocationAccess.approximate;

      container.read(locationAccessProvider.notifier).turnOn().ignore();
      await tester.pump();
      expect(permissions.openedFor, <DeviceLocationAccess>[
        DeviceLocationAccess.approximate,
      ]);
    });

    testWidgets('in den Einstellungen genau erlaubt: beim Zurückkommen läuft '
        'die Suche', (tester) async {
      final container = await startApproximate(tester);
      final AppForegroundNotifier foreground = container.read(
        appForegroundProvider.notifier,
      )..apply(AppLifecycleState.paused);
      permissions.access = DeviceLocationAccess.granted;
      foreground.apply(AppLifecycleState.resumed);
      await tester.pump();

      expect(container.read(locationAccessProvider), LocationPhase.active);
      expect(permissions.requests, 0);
    });
  });

  test('einschalten geht aus jedem Zustand auf seinem Weg', () async {
    for (final (
          DeviceLocationAccess access,
          LocationPrimeChoice choice,
          int requests,
          List<DeviceLocationAccess> opened,
        )
        in <
          (
            DeviceLocationAccess,
            LocationPrimeChoice,
            int,
            List<DeviceLocationAccess>,
          )
        >[
          (
            DeviceLocationAccess.askable,
            LocationPrimeChoice.none,
            1,
            <DeviceLocationAccess>[],
          ),
          (
            DeviceLocationAccess.askable,
            LocationPrimeChoice.later,
            1,
            <DeviceLocationAccess>[],
          ),
          (
            DeviceLocationAccess.denied,
            LocationPrimeChoice.asked,
            0,
            <DeviceLocationAccess>[DeviceLocationAccess.denied],
          ),
          (
            DeviceLocationAccess.serviceOff,
            LocationPrimeChoice.asked,
            0,
            <DeviceLocationAccess>[DeviceLocationAccess.serviceOff],
          ),
          (
            DeviceLocationAccess.granted,
            LocationPrimeChoice.asked,
            0,
            <DeviceLocationAccess>[],
          ),
        ]) {
      permissions = FakeLocationPermissionService()..access = access;
      store = InMemoryLocationPrimeStore(choice);
      final container = newContainer();
      container.read(locationAccessProvider);
      await pumpEventQueue();

      await container.read(locationAccessProvider.notifier).turnOn();

      expect(permissions.requests, requests, reason: '$access $choice');
      expect(permissions.openedFor, opened, reason: '$access $choice');
    }
  });

  test('die Einstellungen passen zum Grund', () async {
    permissions.access = DeviceLocationAccess.serviceOff;
    final container = newContainer();
    container.read(locationAccessProvider);
    await pumpEventQueue();

    await container.read(locationAccessProvider.notifier).openSettings();

    expect(permissions.openedFor, <DeviceLocationAccess>[
      DeviceLocationAccess.serviceOff,
    ]);
  });
}
