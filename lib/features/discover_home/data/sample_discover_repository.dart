/// **Beispielinhalt**, kein echter Bestand. Die Tabellen für „Entdecken“ gibt
/// es noch nicht; `bootstrap.dart` setzt dies nur mit dem Schalter `discover`
/// ein. Nur Titel, Ortsnamen, Fragen und erfundene Zahlen, keine Aussagen über
/// Orte.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';

typedef _Tour = ({
  String key,
  String? picture,
  int minutes,
  int meters,
  List<String> stops,
  String theme,
  String district,
});

typedef _Topic = ({
  String title,
  String question,
  String? picture,
  List<String> stories,
  List<String> tours,
  DiscoverTarget elsewhere,
});

// Ortsnamen sind Daten und in beiden Sprachen gleich.
const Map<String, _Tour> _tours = <String, _Tour>{
  'old-town': (
    key: 'oldTown',
    picture: 'muenchen_1',
    minutes: 60,
    meters: 2400,
    stops: <String>[
      'Marienplatz',
      'Alter Peter',
      'Viktualienmarkt',
      'Alter Hof',
      'Odeonsplatz',
    ],
    theme: 'history',
    district: 'schwabing',
  ),
  'river': (
    key: 'river',
    picture: 'muenchen_2',
    minutes: 90,
    meters: 4100,
    stops: <String>['Deutsches Museum', 'Wiener Platz', 'Friedensengel'],
    theme: 'water',
    district: 'haidhausen',
  ),
  'evening': (
    key: 'evening',
    picture: 'muenchen_3',
    minutes: 45,
    meters: 1800,
    stops: <String>['Odeonsplatz', 'Hofgarten', 'Hofbräuhaus'],
    theme: 'beer',
    district: 'haidhausen',
  ),
  'gates': (
    key: 'gates',
    picture: null,
    minutes: 75,
    meters: 3200,
    stops: <String>['Isartor', 'Sendlinger Tor', 'Karlstor'],
    theme: 'history',
    district: 'giesing',
  ),
  'gardens': (
    key: 'gardens',
    picture: 'muenchen_5',
    minutes: 150,
    meters: 6500,
    stops: <String>['Hofgarten', 'Englischer Garten', 'Münchner Freiheit'],
    theme: 'water',
    district: 'schwabing',
  ),
  'long': (
    key: 'long',
    picture: 'muenchen_4',
    minutes: 180,
    meters: 8200,
    stops: <String>['Marienplatz', 'Königsplatz', 'Olympiapark'],
    theme: 'history',
    district: 'schwabing',
  ),
};

const Map<String, _Topic> _themes = <String, _Topic>{
  'beer': (
    title: 'discover.sample.beer',
    question: 'discover.sample.question.beer',
    picture: null,
    stories: <String>[
      'Hofbräuhaus',
      'Augustiner-Keller',
      'Nockherberg',
      'Viktualienmarkt',
    ],
    tours: <String>['evening'],
    elsewhere: DistrictTarget('haidhausen'),
  ),
  'history': (
    title: 'discover.sample.history',
    question: 'discover.sample.question.history',
    picture: 'muenchen_1',
    stories: <String>['Marienplatz', 'Alter Hof', 'Isartor'],
    tours: <String>['old-town', 'gates'],
    elsewhere: DistrictTarget('schwabing'),
  ),
  'water': (
    title: 'discover.sample.water',
    question: 'discover.sample.question.water',
    picture: 'muenchen_5',
    stories: <String>['Eisbach', 'Auer Mühlbach', 'Fischbrunnen'],
    tours: <String>['river'],
    elsewhere: DistrictTarget('giesing'),
  ),
};

const Map<String, _Topic> _districts = <String, _Topic>{
  'haidhausen': (
    title: 'Haidhausen',
    question: 'discover.sample.question.haidhausen',
    picture: 'muenchen_2',
    stories: <String>['Wiener Platz', 'Gasteig', 'Johannisplatz'],
    tours: <String>['river'],
    elsewhere: ThemeTarget('beer'),
  ),
  'schwabing': (
    title: 'Schwabing',
    question: 'discover.sample.question.schwabing',
    picture: 'muenchen_5',
    stories: <String>['Münchner Freiheit', 'Kurfürstenplatz', 'Elisabethmarkt'],
    tours: <String>['gardens'],
    elsewhere: ThemeTarget('history'),
  ),
  'giesing': (
    title: 'Giesing',
    question: 'discover.sample.question.giesing',
    picture: null,
    stories: <String>['Tegernseer Landstraße', 'Giesinger Berg'],
    // Ohne Tour: so ist auch der leere Abschnitt zu sehen.
    tours: <String>[],
    elsewhere: ThemeTarget('water'),
  ),
};

/// Der Beispielinhalt. Die Stadt wird nicht beachtet.
final class SampleDiscoverRepository implements DiscoverRepository {
  /// Erzeugt ihn.
  const SampleDiscoverRepository();

  static AppStrings _strings(String languageCode) => AppStrings.of(
    AppLanguage.values.firstWhere(
      (AppLanguage language) => language.code == languageCode,
      orElse: () => AppLanguage.fallback,
    ),
  );

  static DiscoverItem _tourItem(AppStrings strings, String id) {
    final _Tour tour = _tours[id]!;
    return DiscoverItem(
      id: id,
      title: strings.text('discover.sample.tour.${tour.key}'),
      minutes: tour.minutes,
      pictureId: tour.picture,
      target: TourTarget(id),
    );
  }

  static DiscoverItem _themeItem(
    AppStrings strings,
    String id, {
    String? itemId,
  }) => DiscoverItem(
    id: itemId ?? id,
    title: strings.text(_themes[id]!.title),
    storyCount: _themes[id]!.stories.length,
    pictureId: _themes[id]!.picture,
    target: ThemeTarget(id),
  );

  static DiscoverItem _districtItem(String id) => DiscoverItem(
    id: id,
    title: _districts[id]!.title,
    storyCount: _districts[id]!.stories.length,
    pictureId: _districts[id]!.picture,
    target: DistrictTarget(id),
  );

  static DiscoverItem _dailyItem(AppStrings strings) => DiscoverItem(
    id: 'daily',
    title: strings.text('discover.sample.quiz'),
    target: const DailyTarget(),
  );

  /// Ein Eintrag für „Weiter“.
  static DiscoverItem _entry(AppStrings strings, DiscoverTarget target) =>
      switch (target) {
        TourTarget(:final String id) => _tourItem(strings, id),
        ThemeTarget(:final String id) => _themeItem(strings, id),
        DistrictTarget(:final String id) => _districtItem(id),
        _ => _dailyItem(strings),
      };

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async {
    final AppStrings strings = _strings(languageCode);
    String t(String key) => strings.text(key);

    return DiscoverContent(
      stage: <StageCard>[
        StageCard(
          id: 'story',
          kind: StageKind.dailyStory,
          title: t('discover.sample.history'),
          pictureId: 'muenchen_4',
          target: const DailyTarget(),
        ),
        StageCard(
          id: 'quiz',
          kind: StageKind.guessQuestion,
          title: t('discover.sample.quiz'),
          pictureId: 'muenchen_3',
          target: const DailyTarget(),
        ),
        StageCard(
          id: 'tour',
          kind: StageKind.tour,
          title: t('discover.sample.tour.oldTown'),
          pictureId: _tours['old-town']!.picture,
          minutes: _tours['old-town']!.minutes,
          target: const TourTarget('old-town'),
        ),
        StageCard(
          id: 'theme',
          kind: StageKind.theme,
          title: t('discover.sample.water'),
          pictureId: _themes['water']!.picture,
          storyCount: _themes['water']!.stories.length,
          target: const ThemeTarget('water'),
        ),
        const StageCard(
          id: 'city',
          kind: StageKind.otherCity,
          title: 'Regensburg',
          pictureId: 'regensburg_1',
          target: CityTarget('regensburg'),
        ),
      ],
      // Die Rallye-Einladung zählt nur mit „Spielen“.
      news: <NewsItem>[
        NewsItem(
          kind: NewsKind.rallyInvite,
          title: t('discover.sample.rally'),
          target: const PlayTarget(),
        ),
        NewsItem(
          kind: NewsKind.newContent,
          title: t('discover.sample.tour.evening'),
          target: const TourTarget('evening'),
        ),
      ],
      rows: <DiscoverRowKind, List<DiscoverItem>>{
        DiscoverRowKind.resume: <DiscoverItem>[
          _themeItem(strings, 'beer', itemId: 'resume-beer'),
        ],
        DiscoverRowKind.themes: <DiscoverItem>[
          for (final String id in _themes.keys) _themeItem(strings, id),
        ],
        DiscoverRowKind.districts: <DiscoverItem>[
          for (final String id in _districts.keys) _districtItem(id),
        ],
        DiscoverRowKind.tours: <DiscoverItem>[
          for (final String id in _tours.keys) _tourItem(strings, id),
        ],
        // Ohne echte Geschichte dahinter, also ohne Ziel.
        DiscoverRowKind.reading: <DiscoverItem>[
          for (final String id in <String>['gates', 'bridges', 'markets'])
            DiscoverItem(id: 'read-$id', title: t('discover.sample.read.$id')),
        ],
        DiscoverRowKind.games: <DiscoverItem>[
          for (final String id in <String>['hunt', 'pictures'])
            DiscoverItem(
              id: id,
              title: t('discover.sample.game.$id'),
              target: const PlayTarget(),
            ),
        ],
        DiscoverRowKind.cities: <DiscoverItem>[
          for (final String name in <String>[
            'Regensburg',
            'Salzburg',
            'Weimar',
          ])
            DiscoverItem(
              id: name.toLowerCase(),
              title: name,
              pictureId: '${name.toLowerCase()}_1',
              target: CityTarget(name.toLowerCase()),
            ),
        ],
      },
    );
  }

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async {
    final AppStrings strings = _strings(languageCode);
    return <DiscoverItem>[
      _themeItem(strings, 'history'),
      _tourItem(strings, 'old-town'),
      _dailyItem(strings),
    ];
  }

  @override
  Future<TourDetail?> loadTour(
    String id, {
    required String languageCode,
  }) async {
    final _Tour? tour = _tours[id];
    if (tour == null) {
      return null;
    }
    final AppStrings strings = _strings(languageCode);
    return TourDetail(
      id: id,
      title: strings.text('discover.sample.tour.${tour.key}'),
      question: strings.text('discover.sample.question.${tour.key}'),
      pictureId: tour.picture,
      minutes: tour.minutes,
      lengthMeters: tour.meters,
      start: tour.stops.first,
      end: tour.stops.last,
      stops: tour.stops,
      next: <DiscoverItem>[
        _themeItem(strings, tour.theme),
        _districtItem(tour.district),
        _dailyItem(strings),
      ],
    );
  }

  @override
  Future<TopicDetail?> loadTopic(
    String id, {
    required String languageCode,
  }) async => _topic(_themes, id, _strings(languageCode), isDistrict: false);

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) async => _topic(_districts, id, _strings(languageCode), isDistrict: true);

  static TopicDetail? _topic(
    Map<String, _Topic> topics,
    String id,
    AppStrings strings, {
    required bool isDistrict,
  }) {
    final _Topic? topic = topics[id];
    if (topic == null) {
      return null;
    }
    return TopicDetail(
      id: id,
      title: isDistrict ? topic.title : strings.text(topic.title),
      question: strings.text(topic.question),
      pictureId: topic.picture,
      // Ohne echte Geschichte dahinter, also ohne Ziel.
      stories: <DiscoverItem>[
        for (final String story in topic.stories)
          DiscoverItem(id: story, title: story),
      ],
      tours: <DiscoverItem>[
        for (final String tour in topic.tours) _tourItem(strings, tour),
      ],
      next: <DiscoverItem>[
        _entry(strings, topic.elsewhere),
        // Eine Tour, die nicht schon oben steht.
        _tourItem(
          strings,
          _tours.keys.firstWhere((String t) => !topic.tours.contains(t)),
        ),
        _dailyItem(strings),
      ],
    );
  }
}
