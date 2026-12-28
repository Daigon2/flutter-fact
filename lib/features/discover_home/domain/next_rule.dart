/// „Weiter“ am Ende jeder Detailseite (E20): zwei oder drei Einträge
/// verschiedener Art.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// Höchstens so viele.
const int maxNextEntries = 3;

/// Aus [candidates] je Art den ersten, nie die Seite [self] und nichts ohne
/// Ziel. Spiele nur mit [hasGames]. Gibt die Quelle weniger Arten her, bleiben
/// es entsprechend weniger.
List<DiscoverItem> pickNext(
  Iterable<DiscoverItem> candidates, {
  required DiscoverTarget self,
  required bool hasGames,
}) {
  final Set<Type> taken = <Type>{};
  return <DiscoverItem>[
    for (final DiscoverItem item in candidates)
      if (item.target case final DiscoverTarget target
          when target != self &&
              (hasGames || target is! PlayTarget) &&
              taken.add(target.runtimeType))
        item,
  ].take(maxNextEntries).toList();
}
