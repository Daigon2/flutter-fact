import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie lange die Karte nach dem Ende des Sky-Falls ruhig stehen soll, bevor
/// sie als „steht“ gilt.
///
/// `useTourMapSettled` der PWA wartet, bis die Figur 600 ms ruhig steht
/// (`screen-tour.jsx:137`). Der Neubau misst keine Ruhe, er rechnet: der
/// Sky-Fall dauert [skyFallDuration], danach diese Spanne.
const Duration mapSettleCalm = Duration(milliseconds: 600);

/// Spätestens so lange nach dem Leben der Karte gilt sie als „steht“, auch
/// ohne Sky-Fall, `if (now - t0 > 8000)` (`screen-tour.jsx:115`).
///
/// Der Fall dahinter: keine Ortung, also kein Sky-Fall. Ohne diese Grenze
/// bekäme ein Neuling ohne GPS-Freigabe die Einführung nie.
const Duration mapSettleFallback = Duration(seconds: 8);

/// Ob die Karte nach dem Sky-Fall zur Ruhe gekommen ist (P33).
///
/// Das Tutorial wartet darauf: vorher stehen Figur und Ballons noch nicht an
/// ihrem Platz, und ein Spot im Kameraflug zeigt ins Leere. Das war der
/// Fehler, den `7ec853f` in der PWA behebt.
///
/// Gesetzt wird der Wert von `MapPage`, gelesen vom Tutorial in
/// `lib/app/onboarding/`. Ein Provider und kein Rückruf, weil das Tutorial
/// über der Shell liegt und den Kartenbildschirm nicht kennt.
///
/// **Er wird nie zurückgesetzt.** Er beantwortet „ist die Karte in dieser
/// Sitzung einmal angekommen“, und das Tutorial fragt genau einmal.
final mapSettledProvider = NotifierProvider<MapSettledNotifier, bool>(
  MapSettledNotifier.new,
);

/// Besitzer von [mapSettledProvider].
class MapSettledNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Die Karte steht. Idempotent.
  void markSettled() {
    if (!state) {
      state = true;
    }
  }
}
