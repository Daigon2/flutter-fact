/// Der Standort für eine eigene Geschichte, nur aus echtem GPS (P66).
///
/// Quelle: `screen-creator.jsx:94-125`. Wie dort ein einziger Messwert, zehn
/// Sekunden Geduld und bei Fehler „Erneut versuchen“, kein Rückfall auf eine
/// Stadt. Anders als dort keine Adresse von Nominatim: die Quelle schickt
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

/// Der Standort: `AsyncLoading` beim Suchen, `AsyncError` ohne Zugriff,
/// ohne Ortung oder nach zehn Sekunden ohne Wert.
final creatorPositionProvider =
    AsyncNotifierProvider.autoDispose<CreatorPosition, CreatorFix>(
      CreatorPosition.new,
    );

/// Besitzer von [creatorPositionProvider].
class CreatorPosition extends AsyncNotifier<CreatorFix> {
  @override
  Future<CreatorFix> build() => _locate();

  /// „Erneut versuchen“.
  Future<void> retry() async {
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
    if (access != DeviceLocationAccess.granted) {
      throw StateError('location_${access.name}');
    }
    final DevicePosition position = await ref
        .read(locationServiceProvider)
        .positionUpdates()
        .first
        .timeout(creatorFixTimeout);
    return CreatorFix(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyInMeters: position.accuracyInMeters,
    );
  }
}
