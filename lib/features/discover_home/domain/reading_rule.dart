/// „Zum Reinlesen“: welche Geschichten und in welcher Reihenfolge.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// Höchstens so viele.
const int maxReadingEntries = 10;

/// Die Auswahl aus [stories] für die Mischung [mix]: ohne Zufall, mit jeder
/// Mischung eine andere. [withheld] fällt heraus, ohne die übrigen zu
/// verschieben, damit beim Zurückkommen nichts springt.
List<DiscoverItem> pickReading(
  Iterable<DiscoverItem> stories, {
  required int mix,
  Set<int> withheld = const <int>{},
}) {
  final List<({int fact, int rank, DiscoverItem item})> open =
      <({int fact, int rank, DiscoverItem item})>[
        for (final DiscoverItem item in stories)
          if (item.target case StoryTarget(
            :final int factId,
          ) when !withheld.contains(factId))
            (fact: factId, rank: _rank(factId, mix), item: item),
      ]..sort((a, b) {
        final int byRank = a.rank.compareTo(b.rank);
        return byRank != 0 ? byRank : a.fact.compareTo(b.fact);
      });
  return <DiscoverItem>[
    for (final entry in open.take(maxReadingEntries)) entry.item,
  ];
}

/// Fester Streuwert. `Object.hash` wechselt von Start zu Start.
int _rank(int factId, int mix) {
  const int mask = 0xFFFFFFFF;
  int x = (factId * 0x9E3779B1 + mix * 0x85EBCA6B) & mask;
  x ^= x >> 16;
  x = (x * 0x7FEB352D) & mask;
  return x ^ (x >> 15);
}
