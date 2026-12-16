/// In welcher Stadt ist die App gerade?
///
/// Die Quelle beantwortet das an zwei Stellen verschieden, und beide Antworten
/// werden gebraucht:
///
/// * [currentCityProvider]: die Stadt, die die **Karte** zeigt. Wer sie nach
///   Rom schiebt, liest „Rom“ (`screen-map.jsx:4786-4805`).
/// * [positionCityProvider]: die Stadt, in der man **steht**. „Wer die Karte
///   nach Rom schiebt, ist nicht in Rom angekommen“ (`app.jsx:777-789`).
///
/// `null` heißt beide Male „in keiner Stadt“: außerhalb von 30 km, die Liste
/// ist leer, lädt noch oder war nicht zu bekommen. **Es gibt keinen Rückfall
/// auf eine bestimmte Stadt.** Wer eine Stadt anzeigt, braucht einen Text für
/// diesen Fall.
library;

import 'dart:async';

import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/city_at.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo der Nutzer steht, `null` ohne brauchbare Ortung.
///
/// Eingesetzt in `lib/app/bootstrap.dart`: der gefilterte Standort gehört
/// `discovery/presentation`, und Regel 8 lässt kein Feature dort hinein. Ein
/// eigener Ortungsstrom hier wäre ein zweiter GPS-Verbraucher mit einer zweiten
/// Fassung derselben Genauigkeitsregel.
final Provider<CityPoint?> cityPositionProvider = Provider<CityPoint?>(
  (ref) => null,
);

/// Die Mitte der Karte, `null` bis zur ersten Kamera.
final NotifierProvider<CityMapCenterNotifier, CityPoint?>
cityMapCenterProvider = NotifierProvider<CityMapCenterNotifier, CityPoint?>(
  CityMapCenterNotifier.new,
);

/// Hält die letzte Kartenmitte aus dem Kamerastrom.
class CityMapCenterNotifier extends Notifier<CityPoint?> {
  @override
  CityPoint? build() {
    final StreamSubscription<MapCameraView> subscription = ref
        .watch(mapHostProvider)
        .cameraChanges
        .listen(_apply);
    ref.onDispose(subscription.cancel);
    return null;
  }

  /// Der Strom liefert bis zu 60 Kameras je Sekunde. Eine Drehung auf der
  /// Stelle ändert die Mitte nicht und meldet deshalb nichts; ein Schwenk
  /// rechnet die Stadt neu, und gebaut wird erst, wenn sie wechselt.
  void _apply(MapCameraView view) {
    if (!ref.mounted) {
      return;
    }
    state = CityPoint(
      latitude: view.center.latitude,
      longitude: view.center.longitude,
    );
  }
}

/// Die aktuelle Stadt: an der Kartenmitte, vor der ersten Kamera an der
/// Ortung (`screen-map.jsx:4803-4805`).
///
/// Eine Kartenmitte außerhalb jeder Stadt fällt **nicht** auf die Ortung
/// zurück: sonst stünde „München“ über einer Karte von Island.
final Provider<City?> currentCityProvider = Provider<City?>(
  (ref) => _cityAt(
    ref,
    ref.watch(cityMapCenterProvider) ?? ref.watch(cityPositionProvider),
  ),
);

/// Die Stadt, in der der Nutzer steht, unabhängig von der Karte.
final Provider<City?> positionCityProvider = Provider<City?>(
  (ref) => _cityAt(ref, ref.watch(cityPositionProvider)),
);

City? _cityAt(Ref ref, CityPoint? point) {
  // Vor der Abfrage auf `null` gelesen, damit die Liste schon lädt, bevor
  // Karte oder Ortung da sind.
  final List<City> cities = ref.watch(citiesProvider).value ?? const <City>[];
  return point == null ? null : cityAt(point, cities);
}
