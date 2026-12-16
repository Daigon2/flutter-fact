/// Was die Akte von `discovery` und `progression` braucht, übersetzt in ihre
/// eigenen Typen (P38).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`: die
/// Akte gehört `facts`, die Sammelregel und die Buchung gehören `discovery`,
/// der Lohn der Ökonomie. Nur `lib/app/` darf alle drei sehen. Verdrahtet
/// wird in `FactRoute` (`app_routes.dart`); hier stehen die beiden Teile,
/// die einen eigenen Test verdienen.
library;

import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/progression/domain/level.dart';

/// Der Lohn, den der Sammelknopf der Akte verspricht.
///
/// Dieselben zwei Zahlen wie Münzflug und Level-Blase, beide per Test an die
/// zuletzt konfigurierte Regel `discover` gebunden. „Ehrliche Münzanzeige“
/// heißt: was der Knopf sagt, bucht `collect_fact` beim ersten Sammeln.
const FactCollectReward factDetailCollectReward = FactCollectReward(
  coins: MapPage.collectCoinAmount,
  xp: xpPerStory,
);

/// Die Entscheidung der Karte als Lage der Akte.
///
/// Dieselbe Regel, damit Karte und Akte sich nie widersprechen: wer auf der
/// Karte „Einsammeln“ sieht, sieht es auch hier.
FactCollectGate factCollectGateOf(FactTapDecision decision) {
  if (decision.collects) {
    return FactCollectGate.collectable;
  }
  if (decision.gpsTooInaccurate) {
    return FactCollectGate.gpsTooInaccurate;
  }
  if (decision.tooFast) {
    return FactCollectGate.tooFast;
  }
  return decision.distanceInMeters == null
      ? FactCollectGate.noLocation
      : FactCollectGate.tooFar;
}
