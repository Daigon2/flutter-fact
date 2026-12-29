/// Was die Seite „Entdecken“ zeigt (E20): Karten der Bühne, Anlässe für die
/// Zeile darunter und die Einträge der Reihen.
///
/// Abzugrenzen von `features/discovery`, das gehört zur Karte.
library;

import 'package:fact_app/features/discover_home/domain/discover_target.dart';

export 'package:fact_app/features/discover_home/domain/discover_target.dart';

/// Die Arten von Karten auf der Bühne. Die Reihenfolge ist die, in der die
/// vordere Art mit jeder Mischung weiterrückt.
enum StageKind { dailyStory, guessQuestion, tour, theme, otherCity }

/// Die Reihen unter der Bühne, in der Reihenfolge der Seite.
enum DiscoverRowKind {
  resume,
  themes,
  districts,
  tours,
  reading,
  games,
  cities,
}

/// Die Anlässe der Zeile für Neues, in ihrer Rangfolge.
enum NewsKind { rallyInvite, yesterday, newContent, thenAndNow, medal }

/// Eine Karte der Bühne.
final class StageCard {
  /// Erzeugt die Karte.
  const StageCard({
    required this.id,
    required this.kind,
    required this.title,
    this.pictureId,
    this.minutes,
    this.storyCount,
    this.target,
  });

  /// Die Kennung innerhalb der Seite.
  final String id;

  /// Die Art.
  final StageKind kind;

  /// Wohin ein Tipp führt, `null` ohne.
  final DiscoverTarget? target;

  /// Der Titel in der Sprache der App.
  final String title;

  /// Die Kennung eines mitgelieferten Stadtbilds, `null` ohne.
  final String? pictureId;

  /// Dauer einer Tour.
  final int? minutes;

  /// Anzahl der Geschichten eines Themas.
  final int? storyCount;

  @override
  bool operator ==(Object other) =>
      other is StageCard &&
      other.id == id &&
      other.kind == kind &&
      other.title == title &&
      other.pictureId == pictureId &&
      other.minutes == minutes &&
      other.storyCount == storyCount &&
      other.target == target;

  @override
  int get hashCode =>
      Object.hash(id, kind, title, pictureId, minutes, storyCount, target);

  @override
  String toString() => 'StageCard($id)';
}

/// Ein Anlass für die Zeile für Neues.
final class NewsItem {
  /// Erzeugt den Anlass.
  const NewsItem({required this.kind, required this.title, this.target});

  /// Wohin ein Tipp führt, `null` ohne.
  final DiscoverTarget? target;

  /// Die Art.
  final NewsKind kind;

  /// Worum es geht, in der Sprache der App.
  final String title;
}

/// Ein Eintrag einer Reihe.
final class DiscoverItem {
  /// Erzeugt den Eintrag.
  const DiscoverItem({
    required this.id,
    required this.title,
    this.pictureId,
    this.pictureUrl,
    this.minutes,
    this.storyCount,
    this.target,
  });

  /// Die Kennung innerhalb der Seite.
  final String id;

  /// Die Kennung eines mitgelieferten Stadtbilds, `null` ohne.
  final String? pictureId;

  /// Die Adresse des eigenen Bilds einer Geschichte, `null` ohne.
  final String? pictureUrl;

  /// Wohin ein Tipp führt, `null` ohne.
  final DiscoverTarget? target;

  /// Der Titel in der Sprache der App.
  final String title;

  /// Dauer einer Tour.
  final int? minutes;

  /// Anzahl der Geschichten.
  final int? storyCount;
}

/// Der ganze Inhalt der Seite, ungeordnet. Was davon erscheint, sagen die
/// Regeln daneben.
final class DiscoverContent {
  /// Erzeugt den Inhalt.
  DiscoverContent({
    Iterable<StageCard> stage = const <StageCard>[],
    Iterable<NewsItem> news = const <NewsItem>[],
    Map<DiscoverRowKind, List<DiscoverItem>> rows =
        const <DiscoverRowKind, List<DiscoverItem>>{},
  }) : stage = List<StageCard>.unmodifiable(stage),
       news = List<NewsItem>.unmodifiable(news),
       _rows = <DiscoverRowKind, List<DiscoverItem>>{
         for (final MapEntry<DiscoverRowKind, List<DiscoverItem>> row
             in rows.entries)
           row.key: List<DiscoverItem>.unmodifiable(row.value),
       };

  /// Kandidaten für die Bühne.
  final List<StageCard> stage;

  /// Anlässe.
  final List<NewsItem> news;

  final Map<DiscoverRowKind, List<DiscoverItem>> _rows;

  /// Die Einträge der Reihe [kind], leer ohne.
  List<DiscoverItem> itemsOf(DiscoverRowKind kind) =>
      _rows[kind] ?? const <DiscoverItem>[];

  /// Ob es gar nichts zu zeigen gibt.
  bool get isEmpty =>
      stage.isEmpty &&
      news.isEmpty &&
      _rows.values.every((List<DiscoverItem> items) => items.isEmpty);
}
