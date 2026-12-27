/// Die Zeile für Neues unter der Bühne: höchstens ein Eintrag.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// Der ranghöchste Anlass aus [items], `null` ohne. Die Rangfolge ist die
/// Reihenfolge von [NewsKind]. Arten in [blocked] zählen nicht.
NewsItem? pickNews(
  Iterable<NewsItem> items, {
  Set<NewsKind> blocked = const <NewsKind>{},
}) {
  NewsItem? best;
  for (final NewsItem item in items) {
    if (!blocked.contains(item.kind) &&
        (best == null || item.kind.index < best.kind.index)) {
      best = item;
    }
  }
  return best;
}
