/// **Beispielinhalt**, kein echter Bestand. Die Tabellen für „Entdecken“ gibt
/// es noch nicht; `bootstrap.dart` setzt dies nur mit dem Schalter `discover`
/// ein. Nur Titel und Zahlen, keine Aussagen über Orte.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';

/// Der Beispielinhalt. Die Stadt wird nicht beachtet.
final class SampleDiscoverRepository implements DiscoverRepository {
  /// Erzeugt ihn.
  const SampleDiscoverRepository();

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async {
    final AppStrings strings = AppStrings.of(
      AppLanguage.values.firstWhere(
        (AppLanguage language) => language.code == languageCode,
        orElse: () => AppLanguage.fallback,
      ),
    );
    String t(String key) => strings.text(key);
    final String history = t('discover.sample.history');
    final String beer = t('discover.sample.beer');

    DiscoverItem item(
      String id,
      String title, {
      int? minutes,
      int? storyCount,
    }) => DiscoverItem(
      id: id,
      title: title,
      minutes: minutes,
      storyCount: storyCount,
    );

    return DiscoverContent(
      stage: <StageCard>[
        StageCard(
          id: 'story',
          kind: StageKind.dailyStory,
          title: history,
          pictureId: 'muenchen_1',
        ),
        StageCard(
          id: 'quiz',
          kind: StageKind.guessQuestion,
          title: t('discover.sample.quiz'),
          pictureId: 'muenchen_3',
        ),
        StageCard(
          id: 'tour',
          kind: StageKind.tour,
          title: t('discover.sample.tour.oldTown'),
          pictureId: 'muenchen_2',
          minutes: 60,
        ),
        StageCard(
          id: 'theme',
          kind: StageKind.theme,
          title: beer,
          pictureId: 'muenchen_5',
          storyCount: 8,
        ),
        const StageCard(
          id: 'city',
          kind: StageKind.otherCity,
          // Ortsnamen sind Daten und in beiden Sprachen gleich.
          title: 'Regensburg',
          pictureId: 'regensburg_1',
        ),
      ],
      // Die Rallye-Einladung zählt nur mit „Spielen“.
      news: <NewsItem>[
        NewsItem(kind: NewsKind.rallyInvite, title: t('discover.sample.rally')),
        NewsItem(
          kind: NewsKind.newContent,
          title: t('discover.sample.tour.evening'),
        ),
      ],
      rows: <DiscoverRowKind, List<DiscoverItem>>{
        DiscoverRowKind.resume: <DiscoverItem>[
          item('resume-beer', beer, storyCount: 8),
        ],
        DiscoverRowKind.themes: <DiscoverItem>[
          item('beer', beer, storyCount: 8),
          item('history', history, storyCount: 6),
          item('water', t('discover.sample.water'), storyCount: 5),
        ],
        DiscoverRowKind.districts: <DiscoverItem>[
          item('haidhausen', 'Haidhausen', storyCount: 7),
          item('schwabing', 'Schwabing', storyCount: 9),
          item('giesing', 'Giesing', storyCount: 4),
        ],
        DiscoverRowKind.tours: <DiscoverItem>[
          item('old-town', t('discover.sample.tour.oldTown'), minutes: 60),
          item('river', t('discover.sample.tour.river'), minutes: 90),
          item('evening', t('discover.sample.tour.evening'), minutes: 45),
          item('gates', t('discover.sample.tour.gates'), minutes: 75),
          item('gardens', t('discover.sample.tour.gardens'), minutes: 150),
          item('long', t('discover.sample.tour.long'), minutes: 180),
        ],
        DiscoverRowKind.reading: <DiscoverItem>[
          item('read-gates', t('discover.sample.read.gates')),
          item('read-bridges', t('discover.sample.read.bridges')),
          item('read-markets', t('discover.sample.read.markets')),
        ],
        DiscoverRowKind.games: <DiscoverItem>[
          item('hunt', t('discover.sample.game.hunt')),
          item('pictures', t('discover.sample.game.pictures')),
        ],
        DiscoverRowKind.cities: <DiscoverItem>[
          item('regensburg', 'Regensburg'),
          item('salzburg', 'Salzburg'),
          item('weimar', 'Weimar'),
        ],
      },
    );
  }
}
