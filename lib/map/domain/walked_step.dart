/// Die eine Regel für gelaufene Strecke (E-430, E-379).
///
/// GPS steht nie still. Wer jede kleine Bewegung zählt, sammelt im Sitzen
/// Strecke: mit der alten Grenze von 5 m waren es nachgestellt in zehn Minuten
/// zwischen 130 m (freier Himmel) und 1.470 m (enge Gasse), mit unabhängigen
/// Fehlern über 4 km. Es gilt deshalb erst, was deutlich über der
/// Messungenauigkeit liegt.
///
/// **Gezählt und gezeichnet sind zweierlei.** Eine Zahl im Abschluss muss im
/// Stehen null bleiben, dafür darf sie auf engen Wegen etwas fehlen
/// ([walkedCountingFactor]). Eine Linie auf der Karte darf im Stehen etwas
/// zittern, soll aber keine Hausecke verlieren ([walkedDrawingFactor]). Beim
/// Gang um 40-m-Blöcke bei 15 m Genauigkeit fehlten mit dem Vierfachen 19 bis
/// 29 Prozent des Wegs, mit dem Dreifachen 10 bis 18. Das Doppelte ließe nur 2
/// bis 10 Prozent weg, wüchse im Stehen aber wieder um Hunderte Meter.
///
/// Zahlen und Herleitung: `docs/rebuild/nv1-rundgang.md`, Abschnitt 4b.
library;

import 'dart:math' as math;

import 'package:fact_app/map/domain/map_position.dart';

/// Gröbste Ortung, die zählt.
const double walkedMaxAccuracyInMeters = 30;

/// Kürzer ist kein Schritt, auch bei bester Ortung.
const double walkedMinStepInMeters = 25;

/// Weiter springt nur die Ortung, kein Mensch.
const double walkedJumpInMeters = 200;

/// Für gezählte Meter: so viele Ungenauigkeiten weit muss ein Schritt sein.
const double walkedCountingFactor = 4;

/// Für die gezeichnete Spur.
const double walkedDrawingFactor = 3;

/// Was eine Ortung über den gelaufenen Weg sagt.
enum WalkedStep {
  /// Zu ungenau oder zu nah am Anker. Der Anker bleibt.
  ignored,

  /// Die erste brauchbare Ortung. Sie wird zum Anker.
  anchored,

  /// Gelaufen: die Strecke seit dem Anker gilt, hier liegt der neue.
  walked,

  /// Gefahren: neuer Anker, die Strecke zählt nicht als gelaufen.
  rode,

  /// Ein Sprung der Ortung: neuer Anker, die Strecke gilt nicht.
  jumped,
}

/// Ob eine Ortung mit [accuracyInMeters] für Wege taugt. `NaN` nicht.
bool isUsableForWalking(double accuracyInMeters) =>
    accuracyInMeters <= walkedMaxAccuracyInMeters;

/// Bewertet die Ortung [at] gegen den letzten gültigen Punkt [anchor].
///
/// [isWalking] sagt, ob das gemeldete Tempo zu Fuß möglich ist; ohne
/// gemeldetes Tempo gilt `true`, wie beim Sammeln. [factor] ist
/// [walkedCountingFactor] oder [walkedDrawingFactor].
WalkedStep walkedStep({
  required MapPosition? anchor,
  required MapPosition at,
  required double accuracyInMeters,
  required double factor,
  bool isWalking = true,
}) {
  if (!isUsableForWalking(accuracyInMeters)) {
    return WalkedStep.ignored;
  }
  if (anchor == null) {
    return WalkedStep.anchored;
  }
  final double distance = anchor.distanceInMetersTo(at);
  if (distance < math.max(walkedMinStepInMeters, factor * accuracyInMeters)) {
    return WalkedStep.ignored;
  }
  if (distance > walkedJumpInMeters) {
    return WalkedStep.jumped;
  }
  return isWalking ? WalkedStep.walked : WalkedStep.rode;
}
