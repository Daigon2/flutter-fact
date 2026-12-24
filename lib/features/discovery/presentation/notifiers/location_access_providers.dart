/// Wo die Karte mit dem Standortzugriff steht (P36), `docs/rebuild/p36-gps.md`.
///
/// Die Regeln selbst sind rein und stehen in `domain/location_status.dart`.
/// Hier passiert, was eine Plattform braucht: lesen, fragen, merken und neu
/// lesen, sobald sich etwas geändert haben kann: beim Zurückkommen in die App und
/// wenn jemand die Ortung des Geräts schaltet (P121, E-677).
///
/// Liest `lib/services/location/` aus der Presentation, dieselbe bewusst
/// benannte Spannung wie `locationServiceProvider` (D-14).
library;

import 'dart:async';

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
      DeviceLocationAccess.approximate => LocationAccess.approximate,
      DeviceLocationAccess.askable => LocationAccess.askable,
      DeviceLocationAccess.denied => LocationAccess.denied,
      DeviceLocationAccess.serviceOff => LocationAccess.serviceOff,
    };

/// Besitzer des Standortzustands.
class LocationAccessNotifier extends Notifier<LocationPhase> {
  /// So lange wartet die App, nachdem die Ortung des Geräts geschaltet wurde.
  /// Android meldet das Schalten, bevor alle Teile des Systems davon wissen,
  /// und wer im selben Augenblick nachliest, bekommt den alten Stand.
  static const Duration serviceSettles = Duration(seconds: 1);

  /// So schnell liest und beantwortet niemand eine Frage. Kommt die Antwort
  /// eher, hat das System nicht gefragt.
  static const Duration quickestAnswer = Duration(milliseconds: 400);

  Timer? _settling;

  /// Ob das System in dieser Sitzung schon ein Nein bekam. Dann fragt es nur
  /// noch, wenn jemand darum bittet.
  bool _wasRefused = false;

  /// Ob die Frage nach dem genauen Standort gerade offen ist.
  bool _isAskingForPrecise = false;

  /// Ob jemand die Frage gelesen hat und beim ungefähren Standort blieb.
  bool _keptApproximate = false;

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

    // Bleibt für immer angemeldet: der Provider lebt so lange wie die App, und
    // `geolocator_apple` verträgt kein Abmelden, während eine Meldung unterwegs
    // ist (`LocationServiceStreamHandler.m`, `_eventSink`).
    final StreamSubscription<void> switches = service.serviceChanges().listen(
      (_) => recheckSoon(),
      // Ohne Meldung bleibt der Weg über das Zurückkommen in die App.
      onError: (Object _) {},
    );
    ref.onDispose(() {
      unawaited(switches.cancel());
      _settling?.cancel();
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
    _wasRefused = access == DeviceLocationAccess.askable;
    state = locationAfterRequest(locationAccessOf(access));
  }

  /// Liest den Zugriff in [serviceSettles] neu. Mehrere Meldungen in dieser
  /// Zeit sind eine.
  void recheckSoon() {
    _settling?.cancel();
    _settling = Timer(
      serviceSettles,
      () => reportDetached(
        _recheck(),
        origin: 'discovery.location_access.service',
      ),
    );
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
    final LocationPhase next = locationAfterRecheck(
      state,
      locationAccessOf(access),
      _wasRefused
          ? LocationPrimeChoice.later
          : ref.read(locationPrimeStoreProvider).read(),
    );
    state = next;
    if (next == LocationPhase.requesting) {
      await _request();
    }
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

  /// Tut, was den Standort von hier aus einschaltet: fragen, nach dem genauen
  /// fragen oder die passenden Einstellungen öffnen. Für jeden Knopf, mit dem
  /// jemand selbst darum bittet; die Erklärkarte wäre dann eine zweite Frage.
  Future<void> turnOn() async {
    switch (state) {
      case LocationPhase.primeCard || LocationPhase.later:
        showCard();
        await allow();
      case LocationPhase.approximate:
        await _askForPrecise();
      case LocationPhase.denied || LocationPhase.serviceOff:
        await openSettings();
      case LocationPhase.checking ||
          LocationPhase.requesting ||
          LocationPhase.active:
    }
  }

  /// Fragt nach dem genauen Standort, solange das System das tut, sonst öffnet
  /// es die Einstellungen der App (E-676).
  ///
  /// Ob das System wirklich gefragt hat, sagt es nicht. Eine Antwort, die
  /// schneller kommt als [quickestAnswer], hat niemand gegeben.
  Future<void> _askForPrecise() async {
    if (_isAskingForPrecise) {
      return;
    }
    if (_keptApproximate) {
      return openSettings();
    }
    _isAskingForPrecise = true;
    bool wasRead = false;
    final Timer reading = Timer(quickestAnswer, () => wasRead = true);
    final DeviceLocationAccess access;
    try {
      access = await ref
          .read(locationPermissionServiceProvider)
          .requestAccess();
    } finally {
      reading.cancel();
      _isAskingForPrecise = false;
    }
    if (!ref.mounted) {
      return;
    }
    state = locationAfterRequest(locationAccessOf(access));
    if (access != DeviceLocationAccess.approximate) {
      return;
    }
    _keptApproximate = wasRead;
    if (!wasRead) {
      await openSettings();
    }
  }

  /// Die Einstellungen, die zum Grund passen.
  Future<void> openSettings() {
    final DeviceLocationAccess reason = switch (state) {
      LocationPhase.serviceOff => DeviceLocationAccess.serviceOff,
      LocationPhase.approximate => DeviceLocationAccess.approximate,
      _ => DeviceLocationAccess.denied,
    };
    return ref.read(locationPermissionServiceProvider).openSettings(reason);
  }
}
