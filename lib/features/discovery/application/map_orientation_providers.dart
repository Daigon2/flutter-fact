import 'package:fact_app/features/discovery/domain/map_orientation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Speicher der Ausrichtung; `bootstrap` setzt den echten ein.
final mapOrientationStoreProvider = Provider<MapOrientationStore>(
  (ref) => InMemoryMapOrientationStore(),
);

/// Die gewählte Ausrichtung der Karte (P26c).
final mapOrientationProvider =
    NotifierProvider<MapOrientationNotifier, MapOrientation>(
      MapOrientationNotifier.new,
    );

/// Liest und wechselt die Ausrichtung.
class MapOrientationNotifier extends Notifier<MapOrientation> {
  @override
  MapOrientation build() => ref.watch(mapOrientationStoreProvider).read();

  /// Schaltet um und speichert die Wahl, wie der Kompass-Knopf der PWA
  /// (`screen-map.jsx:4738-4749`).
  Future<void> toggle() async {
    state = state.toggled;
    await ref.read(mapOrientationStoreProvider).write(state);
  }
}
