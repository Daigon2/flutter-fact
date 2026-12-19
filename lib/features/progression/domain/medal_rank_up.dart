/// Der Hinweis beim Aufstieg (P62), `app.jsx:274-294` mit `medal.toast`.
///
/// Die PWA merkt sich je Gerät alle erreichten Stufen als `collector:1` und
/// zeigt beim nächsten Lauf die neuen. Zwei Fehler der Quelle sind hier
/// behoben (E-162): kommen mehrere Medaillen auf einmal, zeigt sie nur die
/// letzte und schluckt die anderen; und sie prüft nur, wenn sich die Sammlung
/// ändert, ein gelöstes Rätsel meldet sich also erst beim nächsten Sammeln.
library;

import 'package:fact_app/features/progression/domain/entities/medal_board.dart';

/// Ob der Aufstieg eine Medaille oder einen Stadtkenner betrifft.
enum MedalRankUpKind {
  /// Eine der Medaillen.
  medal,

  /// Der Stadtkenner einer Stadt.
  city,
}

/// Eine neu erreichte Stufe.
final class MedalRankUp {
  /// Erzeugt den Aufstieg.
  const MedalRankUp({
    required this.kind,
    required this.key,
    required this.tier,
  });

  /// Medaille oder Stadt.
  final MedalRankUpKind kind;

  /// Schlüssel der Medaille oder Kennung der Stadt.
  final String key;

  /// Die erreichte Stufe.
  final MedalTier tier;

  @override
  bool operator ==(Object other) =>
      other is MedalRankUp &&
      other.kind == kind &&
      other.key == key &&
      other.tier == tier;

  @override
  int get hashCode => Object.hash(kind, key, tier);

  @override
  String toString() => 'MedalRankUp(${kind.name}:$key:${tier.name})';
}

/// Ergebnis einer Prüfung: was gemeldet wird und was danach gemerkt ist.
final class MedalRankUpCheck {
  /// Erzeugt das Ergebnis.
  const MedalRankUpCheck({required this.rankUps, required this.marks});

  /// Die Aufstiege, Medaillen in Anzeigereihenfolge, dann Städte.
  final List<MedalRankUp> rankUps;

  /// Die höchste gemeldete Stufe je `medal:<key>` und `city:<slug>`.
  final Map<String, int> marks;
}

/// Vergleicht [board] mit den gemerkten Stufen [seen].
///
/// Ohne Merkzettel (`null`) wird der Stand still übernommen, wie
/// `medals_initialized` in der Quelle: wer die App mit drei Medaillen
/// installiert, bekommt keine drei Meldungen. Je Medaille meldet sich nur die
/// höchste neue Stufe. Gemerkt bleibt die höchste je gesehene Stufe, auch wenn
/// der Server eine Stufe zurücknimmt; beim Wiederkommen meldet sie sich nicht
/// noch einmal.
MedalRankUpCheck checkMedalRankUps({
  required Map<String, int>? seen,
  required MedalBoard board,
}) {
  final List<(MedalRankUpKind, String, MedalTier?)> entries =
      <(MedalRankUpKind, String, MedalTier?)>[
        for (final MedalProgress m in board.medals)
          (MedalRankUpKind.medal, m.key, m.tier),
        for (final CityMedalProgress c in board.cities)
          (MedalRankUpKind.city, c.slug, c.tier),
      ];
  final Map<String, int> marks = <String, int>{...?seen};
  final List<MedalRankUp> rankUps = <MedalRankUp>[];
  for (final (MedalRankUpKind kind, String key, MedalTier? tier) in entries) {
    if (tier == null) {
      continue;
    }
    final String id = '${kind.name}:$key';
    final int before = marks[id] ?? -1;
    if (tier.index <= before) {
      continue;
    }
    marks[id] = tier.index;
    if (seen != null) {
      rankUps.add(MedalRankUp(kind: kind, key: key, tier: tier));
    }
  }
  return MedalRankUpCheck(
    rankUps: List<MedalRankUp>.unmodifiable(rankUps),
    marks: Map<String, int>.unmodifiable(marks),
  );
}
