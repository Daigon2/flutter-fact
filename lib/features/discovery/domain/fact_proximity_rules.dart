/// Die Nähe-Regeln der Karte (P17): wann ein Fakt „in der Nähe“ ist, welcher
/// der nächste ist und was ein Tipp auf ihn auslöst.
///
/// ## Warum hier und warum mit Metern
///
/// Bis P17 standen diese Regeln in `presentation/fact_proximity.dart` und
/// `presentation/fact_collect_decision.dart`, verflochten mit Kategoriestil,
/// Provider und Koordinaten. Eine Hintergrund-Ortung hat kein Widget und
/// keinen Provider-Baum; sie soll dieselben Regeln fragen können wie die
/// Karte, sonst entsteht eine zweite Wahrheit über dieselben 150 Meter.
///
/// Gerechnet wird mit **Entfernungen** und nicht mit Koordinaten. Die
/// Haversine-Rechnung gehört `map/domain` (`MapPosition.distanceInMetersTo`),
/// und eine Feature-Domäne darf dorthin nicht zeigen (Gate 6). Der Aufrufer
/// rechnet die Entfernung einmal je Fakt und Ortung, diese Datei entscheidet.
/// Das hat einen zweiten Vorteil: ein Rand wie genau 150,0 m ist über zwei
/// Koordinaten nicht ansteuerbar, mit einer Zahl schon.
///
/// ## Was ein Hintergrunddienst ruft
///
/// [factsInProximity] und [nearestFact] für „wer ist nah, wer ist der
/// nächste“, [FactCollectLimits.isAccurateEnough] für die Ortung selbst, und
/// `FactArrivals.scan` aus `fact_arrival.dart` für das Ankommen. Siehe
/// `docs/rebuild/p17-naehe.md`.
library;

import 'package:fact_app/features/discovery/domain/fact_arrival.dart';

/// Ab wie vielen Metern ein Fakt zu leben beginnt: der Ballon wird betont,
/// der Hinweiston kann kommen.
///
/// `screen-map.jsx:2207`: `const COIN_RADIUS = 150;`. **Einschließlich der
/// Kante nicht:** die Quelle prüft `dist < COIN_RADIUS` (`:2249`), genau
/// 150 Meter sind also außerhalb (E-67).
const double factProximityRadiusInMeters = 150;

/// Ob ein Fakt bei [distanceInMeters] in der Nähe ist. Ausschließend, siehe
/// [factProximityRadiusInMeters].
bool factIsNearAt(double distanceInMeters) =>
    distanceInMeters < factProximityRadiusInMeters;

/// Wie stark ein naher Ballon betont ist, 0 am Rand und 1 auf dem Fakt.
///
/// `screen-map.jsx:2254`: `const t = 1 - dist / COIN_RADIUS;`. Diese eine
/// Zahl trägt Größe, Zeichengröße, Bodenschatten und Drehtempo.
double factEmphasisAt(double distanceInMeters) =>
    1 - distanceInMeters / factProximityRadiusInMeters;

/// Die Grenzen, die der Server beim Sammeln zieht, als Wertobjekt.
///
/// **Die Zahlen gehören `collection`** (`CollectAttempt.collectRadiusMeters`
/// und `maxAccuracyMeters`, gespiegelt aus `collect_fact`). Diese Domäne darf
/// `collection` nicht importieren, und eine Kopie der Zahlen wäre eine
/// weitere Wahrheit. Deshalb kommen sie als Wert herein; die eine Instanz
/// mit den echten Zahlen steht in `application/fact_collect_limits.dart`.
final class FactCollectLimits {
  /// Erzeugt die Grenzen.
  const FactCollectLimits({
    required this.radiusInMeters,
    required this.maxAccuracyInMeters,
  });

  /// Sammelradius in Metern.
  final double radiusInMeters;

  /// Schlechteste GPS-Genauigkeit in Metern, die noch sammelt.
  final double maxAccuracyInMeters;

  /// Ob bei [distanceInMeters] gesammelt werden kann. **`<` und nicht
  /// `<=`**, E-67: genau auf dem Radius wird nicht gesammelt.
  bool collectsAt(double distanceInMeters) => distanceInMeters < radiusInMeters;

  /// Wie viele Meter bis zur Sammelzone fehlen, `0` innerhalb und genau am
  /// Rand (E2: die Vorschau nennt diese Zahl).
  double metersToCollectAt(double distanceInMeters) {
    final double rest = distanceInMeters - radiusInMeters;
    return rest > 0 ? rest : 0;
  }

  /// Ob eine Ortung mit [accuracyInMeters] genau genug zum Sammeln ist.
  ///
  /// **Negativ heißt ungültig und nicht „sehr genau“** (E-154). iOS meldet
  /// eine ungültige Ortung mit negativer Genauigkeit, und
  /// `CollectAttempt.precheck` lehnt sie ab. Ohne diese Prüfung zeigte der
  /// Tipp einen Münzflug, auf den die Ablehnung folgt.
  bool isAccurateEnough(double? accuracyInMeters) =>
      accuracyInMeters != null &&
      accuracyInMeters.isFinite &&
      accuracyInMeters >= 0 &&
      accuracyInMeters <= maxAccuracyInMeters;
}

/// Was ein Tipp auf einen Fakt auslöst.
enum FactTapAction {
  /// Der Nutzer steht nah genug: sammeln, mit Münzflug und Fakt-Blatt.
  collect,

  /// Zu weit weg oder ohne Ortung: nur die Mini-Vorschau, **nie** das Blatt.
  teaser,
}

/// Das Ergebnis der Tipp-Regel: was passiert, und wie weit es war.
final class FactTapDecision {
  /// Erzeugt eine Entscheidung.
  const FactTapDecision({
    required this.action,
    required this.distanceInMeters,
    required this.limits,
    this.gpsTooInaccurate = false,
    this.tooFast = false,
  });

  /// Sammeln oder Vorschau.
  final FactTapAction action;

  /// Die Entfernung zum Fakt in Metern, oder `null` **ohne Ortung**.
  ///
  /// `null` ist nicht dasselbe wie „sehr weit“: die Vorschau zeigt dafür eine
  /// eigene Zeile („Standort unbekannt“) und keine Zahl, genau wie
  /// `screen-map.jsx:3856-3858`.
  final double? distanceInMeters;

  /// Die Grenzen, mit denen entschieden wurde. Stehen hier, damit
  /// [metersToCollect] denselben Radius nimmt wie die Entscheidung.
  final FactCollectLimits limits;

  /// Nah genug, aber die Ortung ist zu ungenau. Die Vorschau sagt das, statt
  /// einen Münzflug zu zeigen, auf den der Server keine Gutschrift folgen
  /// ließe.
  final bool gpsTooInaccurate;

  /// Nah genug und genau genug, aber schneller als Schritttempo (P36,
  /// `screen-map.jsx:4882-4886`, `map.tooFast`).
  final bool tooFast;

  /// Nah genug, aber gesperrt: die Karte zeigt „Einsammeln“ mit Grund.
  bool get isLocked => gpsTooInaccurate || tooFast;

  /// Wie viele Meter bis zur Sammelzone fehlen, `0` innerhalb, `null` ohne
  /// Ortung.
  double? get metersToCollect {
    final double? distance = distanceInMeters;
    if (distance == null) {
      return null;
    }
    return limits.metersToCollectAt(distance);
  }

  /// Kurzform für den Verbraucher, der nur die Verzweigung braucht.
  bool get collects => action == FactTapAction.collect;

  @override
  String toString() =>
      // Ohne die Entfernung: zusammen mit der öffentlich bekannten
      // Fakt-Koordinate legt sie den Aufenthaltsort des Nutzers fest, und das
      // verbietet `docs/engineering/security.md` §6.
      'FactTapDecision(${action.name}, '
      '${distanceInMeters == null ? 'ohne Ortung' : 'mit Ortung'})';
}

/// Die Tipp-Regel, `screen-map.jsx:2129-2145`, mit Genauigkeit (E2) und
/// Tempo (P36).
///
/// [distanceInMeters] ist `null`, solange keine Ortung vorliegt, und **dann
/// wird nie gesammelt**: sonst wäre die App vom Sofa aus lesbar (Kopf von
/// `presentation/fact_collect_decision.dart`). Außerhalb der Sammelzone
/// spielen Genauigkeit und Tempo keine Rolle; innerhalb geht die Genauigkeit
/// vor dem Tempo.
FactTapDecision decideFactTapAt({
  required double? distanceInMeters,
  required double? accuracyInMeters,
  required FactCollectLimits limits,
  double? speedInMetersPerSecond,
}) {
  final double? distance = distanceInMeters;
  if (distance == null) {
    return FactTapDecision(
      action: FactTapAction.teaser,
      distanceInMeters: null,
      limits: limits,
    );
  }
  if (!limits.collectsAt(distance)) {
    return FactTapDecision(
      action: FactTapAction.teaser,
      distanceInMeters: distance,
      limits: limits,
    );
  }
  if (!limits.isAccurateEnough(accuracyInMeters)) {
    return FactTapDecision(
      action: FactTapAction.teaser,
      distanceInMeters: distance,
      limits: limits,
      gpsTooInaccurate: true,
    );
  }
  if (!isWalkingSpeed(speedInMetersPerSecond)) {
    return FactTapDecision(
      action: FactTapAction.teaser,
      distanceInMeters: distance,
      limits: limits,
      tooFast: true,
    );
  }
  return FactTapDecision(
    action: FactTapAction.collect,
    distanceInMeters: distance,
    limits: limits,
  );
}

/// Die Fakten aus [facts], die in der Nähe sind, **aufsteigend nach
/// Entfernung** und bei Gleichstand in der Reihenfolge der Eingabe.
///
/// Generisch, damit Karte und Hintergrunddienst ihre eigenen Typen
/// hineingeben können; [distanceOf] wird je Fakt genau einmal gefragt.
///
/// **Die Stabilität ist zugesagt und nicht Zufall.** `List.sort` sichert sie
/// nicht zu und ist ab 33 Einträgen tatsächlich instabil. Dann könnte bei
/// zwei gleich weiten Fakten der hüpfende Ballon ein anderer sein als der,
/// den [nearestFact] für die Pille „Nächster Fakt“ wählt.
List<T> factsInProximity<T>(
  Iterable<T> facts, {
  required double Function(T fact) distanceOf,
}) {
  final List<(int, double, T)> near = <(int, double, T)>[];
  int index = 0;
  for (final T fact in facts) {
    final double distance = distanceOf(fact);
    if (factIsNearAt(distance)) {
      near.add((index, distance, fact));
    }
    index++;
  }
  near.sort(((int, double, T) a, (int, double, T) b) {
    final int byDistance = a.$2.compareTo(b.$2);
    return byDistance != 0 ? byDistance : a.$1.compareTo(b.$1);
  });
  return <T>[for (final (int, double, T) entry in near) entry.$3];
}

/// Der nächste Fakt aus [facts], **ohne Höchstabstand**, oder `null` bei
/// leerer Eingabe. Bei gleicher Entfernung gewinnt der frühere, wie in der
/// Quelle (stabile Sortierung und `find`, `screen-map.jsx:2469-2485`).
///
/// Was „offen“ heißt, filtert der Aufrufer vorher.
T? nearestFact<T>(
  Iterable<T> facts, {
  required double Function(T fact) distanceOf,
}) {
  T? nearest;
  double nearestDistance = double.infinity;
  for (final T fact in facts) {
    final double distance = distanceOf(fact);
    if (distance < nearestDistance) {
      nearest = fact;
      nearestDistance = distance;
    }
  }
  return nearest;
}
