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

  test('ein Nein im System führt zu „Standort aus“', () async {
    permissions.access = DeviceLocationAccess.askable;
    permissions.answer = DeviceLocationAccess.askable;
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
