import 'package:fact_app/features/discovery/application/walk_trail.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der gelaufene Weg dieser Sitzung (P44d), aus den angenommenen Ortungen.
///
/// `autoDispose`: es zeichnet nur, wer zuhört, und zugehört wird nur,
/// solange eine Spur angezogen ist (`MapWalkTrailLine`). Ohne Spur gibt es
/// also auch keinen Bewegungsverlauf im Speicher. Die Quelle sammelt die
/// Punkte immer, weil sie daraus auch Kilometer zählt (`:2866-2870`); hier
/// gibt es diesen Zähler nicht, und ein Verlauf ohne sichtbaren Zweck wäre
/// nur ein Verlauf.
final walkTrailProvider =
    NotifierProvider.autoDispose<WalkTrailNotifier, WalkTrail>(
      WalkTrailNotifier.new,
    );

/// Hält den Weg und nimmt jede neue Ortung auf.
class WalkTrailNotifier extends Notifier<WalkTrail> {
  @override
  WalkTrail build() {
    ref.listen<UserLocationState>(userLocationProvider, (
      UserLocationState? previous,
      UserLocationState next,
    ) {
      if (next.acceptedFixes != previous?.acceptedFixes) {
        _take(next.fix);
      }
    });
    final DevicePosition? fix = ref.read(userLocationProvider).fix;
    return fix == null
        ? WalkTrail.empty
        : WalkTrail.empty.add(
            _positionOf(fix),
            accuracyInMeters: fix.accuracyInMeters,
          );
  }

  void _take(DevicePosition? fix) {
    if (fix == null) {
      return;
    }
    state = state.add(_positionOf(fix), accuracyInMeters: fix.accuracyInMeters);
  }

  static MapPosition _positionOf(DevicePosition fix) =>
      MapPosition(latitude: fix.latitude, longitude: fix.longitude);
}
