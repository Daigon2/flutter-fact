/// Echter Inhalt neben dem Beispielinhalt (P171).
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/reading_rule.dart';

/// Die Geschichte des Tages, so wie der Feed sie vorn zeigt.
typedef DiscoverDaily = ({String title, String? pictureId});

/// Welche Quelle sich nicht laden ließ, ohne dass etwas von früher da ist.
enum DiscoverMissing { cities, stories }

/// Was es schon echt gibt, ungefiltert. Ohne alles bleibt es beim Beispiel.
final class DiscoverLive {
  /// Erzeugt den Stand.
  const DiscoverLive({
    this.citySlug,
    this.cities = const <DiscoverItem>[],
    this.hasAnyStories = false,
    this.stories = const <DiscoverItem>[],
    this.withheld = const <int>{},
    this.daily,
    this.isDailyMissing = false,
    this.missing,
    this.isRetrying = false,
  });

  /// Die gewählte Stadt, `null` ohne.
  final String? citySlug;

  /// Die Städte mit Geschichten, die gewählte eingeschlossen.
  final List<DiscoverItem> cities;

  /// Ob es in irgendeiner Stadt schon echte Geschichten gibt.
  final bool hasAnyStories;

  /// Alle Geschichten der gewählten Stadt, je mit [StoryTarget].
  final List<DiscoverItem> stories;

  /// Gesammelte und gerade geschlossene Geschichten: sie erscheinen nicht.
  final Set<int> withheld;

  /// Die Geschichte von heute, `null`, solange sie nicht geladen ist.
  final DiscoverDaily? daily;

  /// Ob das Laden der Geschichte des Tages scheiterte.
  final bool isDailyMissing;

  /// Was fehlt, weil das Laden scheiterte, `null`, wenn nichts.
  final DiscoverMissing? missing;

  /// Ob gerade neu geladen wird.
  final bool isRetrying;
}

// Hier und nur hier steht, was echt und was Beispiel ist. Eine Reihe ist ganz
// das eine oder ganz das andere. Fällt das Beispiel weg, fällt es hier weg.

/// [sample] mit dem, was [live] echt hat: Städte, „Zum Reinlesen“ und die
/// Geschichte des Tages. Alles andere bleibt Beispiel (D133).
DiscoverContent withLiveContent(
  DiscoverContent sample,
  DiscoverLive live, {
  required int mix,
}) {
  // Gibt es nirgends Geschichten, bleibt das Beispiel als Vorschau. Gibt es
  // irgendwo welche, zeigt eine Stadt ohne eigene keine aus dem Beispiel.
  // Scheiterte das Laden, stehen weder Städte noch Geschichten da, auch keine
  // erfundenen.
  final bool isMissing = live.missing != null;
  final bool hasCities = isMissing || live.cities.isNotEmpty;
  final bool hasStories =
      isMissing || live.hasAnyStories || live.stories.isNotEmpty;
  final DiscoverDaily? daily = live.daily;
  final List<DiscoverItem> otherCities = <DiscoverItem>[
    for (final DiscoverItem city in live.cities)
      if (!isMissing && city.id != live.citySlug) city,
  ];

  StageCard? stageCard(StageCard card) => switch (card.kind) {
    StageKind.dailyStory when daily != null => StageCard(
      id: card.id,
      kind: card.kind,
      title: daily.title,
      pictureId: daily.pictureId,
      target: const DailyTarget(),
    ),
    // Die Beispielfrage führte auf dieselbe echte Geschichte.
    StageKind.guessQuestion when daily != null => null,
    StageKind.dailyStory ||
    StageKind.guessQuestion when live.isDailyMissing => null,
    StageKind.otherCity when hasCities =>
      otherCities.isEmpty
          ? null
          : _cityCard(card, otherCities[mix % otherCities.length]),
    _ => card,
  };

  return DiscoverContent(
    stage: <StageCard>[
      for (final StageCard card in sample.stage) ?stageCard(card),
    ],
    news: sample.news,
    rows: <DiscoverRowKind, List<DiscoverItem>>{
      for (final DiscoverRowKind kind in DiscoverRowKind.values)
        kind: switch (kind) {
          DiscoverRowKind.reading when hasStories => pickReading(
            isMissing ? const <DiscoverItem>[] : live.stories,
            mix: mix,
            withheld: live.withheld,
          ),
          DiscoverRowKind.cities when hasCities => otherCities,
          _ => sample.itemsOf(kind),
        },
    },
  );
}

StageCard _cityCard(StageCard card, DiscoverItem city) => StageCard(
  id: card.id,
  kind: card.kind,
  title: city.title,
  pictureId: city.pictureId,
  target: city.target,
);

/// Die Kandidaten für „Weiter“. Der Beispieleintrag zur Geschichte des Tages
/// bekommt den echten Titel. Ist der nicht geladen und gibt es echte
/// Geschichten, steht eine davon an seiner Stelle, nie die offene [self].
List<DiscoverItem> withLiveNext(
  List<DiscoverItem> sample,
  DiscoverLive live, {
  required int mix,
  DiscoverTarget? self,
}) {
  final DiscoverDaily? daily = live.daily;
  final DiscoverItem? story = pickReading(
    live.stories,
    mix: mix,
    withheld: <int>{
      ...live.withheld,
      if (self case StoryTarget(:final int factId)) factId,
    },
  ).firstOrNull;

  DiscoverItem? entry(DiscoverItem item) {
    if (item.target is! DailyTarget) {
      return item;
    }
    if (daily != null) {
      return DiscoverItem(id: item.id, title: daily.title, target: item.target);
    }
    return live.isDailyMissing || live.hasAnyStories || live.stories.isNotEmpty
        ? story
        : item;
  }

  return <DiscoverItem>[for (final DiscoverItem item in sample) ?entry(item)];
}
