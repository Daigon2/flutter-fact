/// Wo die Karte mit dem Standortzugriff steht (P36), `docs/rebuild/p36-gps.md`.
///
/// Die Regeln selbst sind rein und stehen in `domain/location_status.dart`.
/// Hier passiert, was eine Plattform braucht: lesen, fragen, merken und beim
/// Zurückkommen in die App neu lesen.
///
/// Liest `lib/services/location/` aus der Presentation, dieselbe bewusst
/// benannte Spannung wie `locationServiceProvider` (D-14).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Standortzustand der Karte.
final locationAccessProvider =
    NotifierProvider<LocationAccessNotifier, LocationPhase>(
      LocationAccessNotifier.new,
    );

/// Die Antwort des Dienstes in der Sprache der Domäne.
LocationAccess locationAccessOf(DeviceLocationAccess access) =>
    switch (access) {
      DeviceLocationAccess.granted => LocationAccess.granted,
      DeviceLocationAccess.askable => LocationAccess.askable,
      DeviceLocationAccess.denied => LocationAccess.denied,
      DeviceLocationAccess.serviceOff => LocationAccess.serviceOff,
    };

/// Besitzer des Standortzustands.
class LocationAccessNotifier extends Notifier<LocationPhase> {
  @override
  LocationPhase build() {
    final LocationPermissionService service = ref.watch(
      locationPermissionServiceProvider,
    );
    final LocationPrimeChoice choice = ref
        .watch(locationPrimeStoreProvider)
        .read();
    // Zurück aus dem Hintergrund: neu lesen, ohne zu fragen. Wer in den
    // Einstellungen erlaubt hat, sucht sofort.
    ref.listen<bool>(appForegroundProvider, (bool? previous, bool next) {
      if (next && previous == false) {
        reportDetached(_recheck(), origin: 'discovery.location_access.recheck');
      }
    });

    final DeviceLocationAccess? known = service.knownAccess;
    if (known == null) {
      reportDetached(
        _start(service, choice),
        origin: 'discovery.location_access.start',
      );
      return LocationPhase.checking;
    }
    final LocationPhase phase = locationStartOf(
      locationAccessOf(known),
      choice,
    );
    if (phase == LocationPhase.requesting) {
      reportDetached(_request(), origin: 'discovery.location_access.request');
    }
    return phase;
  }

  Future<void> _start(
    LocationPermissionService service,
    LocationPrimeChoice choice,
  ) async {
    final DeviceLocationAccess access = await service.checkAccess();
    if (!ref.mounted || state != LocationPhase.checking) {
      return;
    }
    final LocationPhase phase = locationStartOf(
      locationAccessOf(access),
      choice,
    );
    state = phase;
    if (phase == LocationPhase.requesting) {
      await _request();
    }
  }

  Future<void> _request() async {
    final DeviceLocationAccess access = await ref
        .read(locationPermissionServiceProvider)
        .requestAccess();
    if (!ref.mounted) {
      return;
    }
    state = locationAfterRequest(locationAccessOf(access));
  }

  Future<void> _recheck() async {
    if (state == LocationPhase.checking || state == LocationPhase.requesting) {
      return;
    }
    final DeviceLocationAccess access = await ref
        .read(locationPermissionServiceProvider)
        .checkAccess();
    if (!ref.mounted ||
        state == LocationPhase.checking ||
        state == LocationPhase.requesting) {
      return;
    }
    state = locationAfterRecheck(state, locationAccessOf(access));
  }

  /// „Standort erlauben“ (`sm:5873-5876`): merken, dann das System fragen.
  Future<void> allow() async {
    if (state != LocationPhase.primeCard) {
      return;
    }
    state = LocationPhase.requesting;
    await ref.read(locationPrimeStoreProvider).write(LocationPrimeChoice.asked);
    await _request();
  }

  /// „Später“ (`sm:5883-5886`): merken, Karte zu, Pille zum Antippen.
  Future<void> later() async {
    if (state != LocationPhase.primeCard) {
      return;
    }
    state = LocationPhase.later;
    await ref.read(locationPrimeStoreProvider).write(LocationPrimeChoice.later);
  }

  /// Die Pille „Standort aus · antippen“ (`sm:5831`): die Karte wieder, die
  /// Merkung bleibt.
  void showCard() {
    if (state == LocationPhase.later) {
      state = LocationPhase.primeCard;
    }
  }

  /// Die Pille „Standort aus“: die passenden Einstellungen.
  Future<void> openSettings() {
    final DeviceLocationAccess reason = state == LocationPhase.serviceOff
        ? DeviceLocationAccess.serviceOff
        : DeviceLocationAccess.denied;
    return ref.read(locationPermissionServiceProvider).openSettings(reason);
  }
}
