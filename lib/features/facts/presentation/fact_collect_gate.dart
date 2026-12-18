/// Was die Akte über das Sammeln wissen muss, ohne die Regel selbst zu
/// kennen (P38).
///
/// ## Warum ein eigener Typ und nicht `FactTapDecision`
///
/// Die Regel steht in `discovery/presentation/fact_collect_decision.dart`
/// (`decideFactTap`), und Regel 8 der `dependency-rules.md` verbietet
/// `facts` genau dieses Verzeichnis. Eine Kopie der Regel hier wäre die
/// zweite Wahrheit über Radius, Genauigkeit und Tempo, und E-67 war genau der
/// Fall, in dem drei Stellen dieselbe Grenze verschieden zogen. Deshalb
/// rechnet der Kompositions-Adapter (`app/routing/fact_detail_composition.dart`)
/// mit der Regel der Karte und reicht hier nur das Ergebnis herein.
library;

import 'package:fact_app/core/localization/app_language.dart';

/// Die Lage des Nutzers zum Fakt, so wie die Karte sie beim Tipp sähe.
enum FactCollectGate {
  /// Im Radius, GPS genau genug, Schritttempo: sammeln geht.
  collectable,

  /// Im Radius, aber die Ortung ist zu ungenau (E2).
  gpsTooInaccurate,

  /// Im Radius, aber schneller als Schritttempo (P36, `map.tooFast`).
  tooFast,

  /// Mit Ortung, aber außerhalb des Radius.
  tooFar,

  /// Ohne Ortung, oder der Fakt hat keine Koordinate.
  noLocation;

  /// Ob der Nutzer vor Ort ist, `inRange` in `screen-fact.jsx:257`.
  ///
  /// **Gesperrt heißt nicht fern.** Wer im Radius steht und nur zu schnell
  /// oder mit zu ungenauem GPS unterwegs ist, steht vor dem Haus und darf
  /// lesen; gesperrt ist allein das Buchen. Dieselbe Einteilung wie die
  /// Karte, die in beiden Fällen „nah“ zeigt (`_bottomCard`,
  /// `decision.collects || decision.isLocked`).
  bool get onSite =>
      this == collectable || this == gpsTooInaccurate || this == tooFast;
}

/// Was der Sammelknopf verspricht: Münzen und XP der Regel `discover`.
///
/// Hereingereicht und nicht hier festgelegt, aus demselben Grund wie
/// `FactCollectBurst.coinAmount`: die Zahl gehört der Ökonomie, und ein Test
/// bindet sie im Adapter an die Migration
/// (`test/app/routing/fact_detail_composition_test.dart`).
final class FactCollectReward {
  /// Erzeugt den Lohn.
  const FactCollectReward({required this.coins, required this.xp});

  /// Münzen beim ersten Sammeln.
  final int coins;

  /// XP beim ersten Sammeln.
  final int xp;
}

/// Wie die Akte eine Entfernung schreibt, `sfFmtDist` in
/// `screen-fact.jsx:122-127`.
///
/// Unter 1000 m ganze Meter, darüber Kilometer mit einer Nachkommastelle,
/// **deutsch mit Komma**. Das unterscheidet sie von `formatDist` der Karte
/// (`formatFactTeaserDistance`, immer mit Punkt): zwei Schreibweisen der
/// Quelle, nicht eine verdoppelte.
String formatFactDetailDistance(double meters, AppLanguage language) {
  if (meters < 1000) {
    return '${meters.round()} m';
  }
  final String km = (meters / 1000).toStringAsFixed(1);
  return '${language == AppLanguage.de ? km.replaceAll('.', ',') : km} km';
}
