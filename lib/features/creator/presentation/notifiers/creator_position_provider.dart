/// Der Standort für eine eigene Geschichte, nur aus echtem GPS (P66).
///
/// Quelle: `screen-creator.jsx:94-125`. Wie dort zehn Sekunden Geduld und kein
/// Rückfall auf eine Stadt. Anders als dort zählt nicht der erste Messwert,
/// sondern der erste genaue ([locationAccuracyLimitInMeters]); kommt keiner,
/// der beste der zehn Sekunden. Die erste Ortung nach dem Einschalten liegt oft
/// Hunderte Meter daneben.
/// Anders als dort keine Adresse von Nominatim: die Quelle schickt
/// jeden Standort an einen fremden Dienst (`screen-creator.jsx:104-117`), hier
/// steht der Name der Stadt aus dem eigenen Katalog oder „Dein Standort“.
///
/// Wie `huntUserPositionProvider` liest das Feature den Dienst aus
/// `lib/services/location/` direkt (D-14), weil der Ortungsstrom der Karte
/// `discovery` gehört (Regel 8).
library;

import 'dart:async';

import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie lange auf eine Ortung gewartet wird, `timeout: 10000` der Quelle.
const Duration creatorFixTimeout = Duration(seconds: 10);

/// Ein Messwert für den Creator.
final class CreatorFix {
  /// Erzeugt den Messwert.
  const CreatorFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyInMeters,
  });

  /// Breite.
  final double latitude;

  /// Länge.
  final double longitude;

  /// Genauigkeit in Metern.
  final double accuracyInMeters;
}

/// Der Standort: `AsyncLoading` beim Messen, `AsyncError` ohne Zugriff oder
/// nach zehn Sekunden ohne Wert.
final creatorPositionProvider =
    AsyncNotifierProvider.autoDispose<CreatorPosition, CreatorFix>(
      CreatorPosition.new,
      // Kein stilles Wiederholen: „Mein Standort“ fragt noch einmal, und bis
      // dahin bleibt das GPS aus.
      retry: (_, _) => null,
    );

/// Besitzer von [creatorPositionProvider].
class CreatorPosition extends AsyncNotifier<CreatorFix> {
  StreamSubscription<DevicePosition>? _updates;
  Timer? _patience;

  @override
  Future<CreatorFix> build() {
    ref.onDispose(_stop);
    return _locate();
  }

  /// Schaltet die Ortung ab. Auch wer weitergeht, bevor sie antwortet, lässt
  /// sie nicht laufen (P107).
  void _stop() {
    unawaited(_updates?.cancel());
    _patience?.cancel();
  }

  /// Misst noch einmal. Läuft schon eine Messung, geschieht nichts.
  Future<void> measure() async {
    if (state.isLoading) {
      return;
    }
    state = const AsyncLoading<CreatorFix>();
    final AsyncValue<CreatorFix> next = await AsyncValue.guard(_locate);
    if (ref.mounted) {
      state = next;
    }
  }

  Future<CreatorFix> _locate() async {
    final LocationPermissionService permission = ref.read(
      locationPermissionServiceProvider,
    );
    DeviceLocationAccess access = await permission.checkAccess();
    if (access == DeviceLocationAccess.askable) {
      access = await permission.requestAccess();
    }
    // Ungefähr zählt wie bisher: gemessen wird, und die Seite sagt, was kam.
    if (access != DeviceLocationAccess.granted &&
        access != DeviceLocationAccess.approximate) {
      throw StateError('location_${access.name}');
    }
    if (!ref.mounted) {
      throw StateError('location_left');
    }
    final DevicePosition position = await _best();
    return CreatorFix(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyInMeters: position.accuracyInMeters,
    );
  }

  Future<DevicePosition> _best() {
    _stop();
    final Completer<DevicePosition> done = Completer<DevicePosition>();
    DevicePosition? best;
    void end(Object error, [StackTrace? stack]) {
      _stop();
      if (done.isCompleted) {
        return;
      }
      if (best case final DevicePosition position) {
        done.complete(position);
      } else {
        done.completeError(error, stack);
      }
    }

    _patience = Timer(
      creatorFixTimeout,
      () => end(TimeoutException('location')),
    );
    _updates = ref.read(locationServiceProvider).positionUpdates().listen((
      DevicePosition position,
    ) {
      final double? before = best?.accuracyInMeters;
      if (before == null || position.accuracyInMeters < before) {
        best = position;
      }
      if (isAccurateEnough(position)) {
        end(StateError('location_done'));
      }
    }, onError: end);
    return done.future;
  }
}
