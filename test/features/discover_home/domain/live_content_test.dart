import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/live_content.dart';
import 'package:flutter_test/flutter_test.dart';

DiscoverItem _story(int id) =>
    DiscoverItem(id: 'story-$id', title: 'Echt $id', target: StoryTarget(id));

DiscoverItem _city(String slug) =>
    DiscoverItem(id: slug, title: slug, target: CityTarget(slug));

const DiscoverItem _dailyEntry = DiscoverItem(
  id: 'daily',
  title: 'Beispielfrage',
  target: DailyTarget(),
);

const DiscoverItem _themeEntry = DiscoverItem(
  id: 'beer',
  title: 'Bier',
  target: ThemeTarget('beer'),
);

final DiscoverContent _sample = DiscoverContent(
  stage: <StageCard>[
    const StageCard(
      id: 'story',
      kind: StageKind.dailyStory,
      title: 'Beispielgeschichte',
      pictureId: 'muenchen_4',
      target: DailyTarget(),
    ),
    const StageCard(
      id: 'quiz',
      kind: StageKind.guessQuestion,
      title: 'Beispielfrage',
      target: DailyTarget(),
    ),
    const StageCard(
      id: 'city',
      kind: StageKind.otherCity,
      title: 'Regensburg',
      target: CityTarget('regensburg'),
    ),
  ],
  rows: <DiscoverRowKind, List<DiscoverItem>>{
    DiscoverRowKind.themes: const <DiscoverItem>[_themeEntry],
    DiscoverRowKind.reading: const <DiscoverItem>[
      DiscoverItem(id: 'read-gates', title: 'Beispiel'),
    ],
    DiscoverRowKind.cities: <DiscoverItem>[_city('salzburg')],
  },
);

List<String> _row(DiscoverContent content, DiscoverRowKind kind) => <String>[
  for (final DiscoverItem item in content.itemsOf(kind)) item.id,
];

StageCard? _card(DiscoverContent content, String id) =>
    content.stage.where((StageCard card) => card.id == id).firstOrNull;

void main() {
  test('ohne Echtes bleibt alles Beispiel', () {
    final DiscoverContent content = withLiveContent(
      _sample,
      const DiscoverLive(),
      mix: 0,
    );

    expect(content.stage, _sample.stage);
    expect(_row(content, DiscoverRowKind.reading), <String>['read-gates']);
    expect(_row(content, DiscoverRowKind.cities), <String>['salzburg']);
  });

  group('Städte', () {
    test('aus dem Katalog, ohne die gewählte', () {
      final DiscoverContent content = withLiveContent(
        _sample,
        DiscoverLive(
          citySlug: 'muenchen',
          cities: <DiscoverItem>[_city('muenchen'), _city('wien')],
        ),
        mix: 0,
      );

      expect(_row(content, DiscoverRowKind.cities), <String>['wien']);
      expect(_card(content, 'city')!.title, 'wien');
      expect(_card(content, 'city')!.target, const CityTarget('wien'));
      expect(_row(content, DiscoverRowKind.themes), <String>['beer']);
    });

    test('die Bühnenkarte wechselt mit der Mischung', () {
      final DiscoverLive live = DiscoverLive(
        cities: <DiscoverItem>[_city('wien'), _city('rom')],
      );

      expect(
        _card(withLiveContent(_sample, live, mix: 0), 'city')!.title,
        'wien',
      );
      expect(
        _card(withLiveContent(_sample, live, mix: 1), 'city')!.title,
        'rom',
      );
    });

    test('gibt es nur die gewählte, fehlen Reihe und Karte', () {
      final DiscoverContent content = withLiveContent(
        _sample,
        DiscoverLive(
          citySlug: 'muenchen',
          cities: <DiscoverItem>[_city('muenchen')],
        ),
        mix: 0,
      );

      expect(_row(content, DiscoverRowKind.cities), isEmpty);
      expect(_card(content, 'city'), isNull);
    });
  });

  group('Zum Reinlesen', () {
    test('ist ganz echt, ohne Zurückgehaltene', () {
      final DiscoverContent content = withLiveContent(
        _sample,
        DiscoverLive(
          stories: <DiscoverItem>[_story(1), _story(2)],
          withheld: <int>{2},
        ),
        mix: 0,
      );

      expect(_row(content, DiscoverRowKind.reading), <String>['story-1']);
    });

    test('alle zurückgehalten: leer statt Beispiel', () {
      final DiscoverContent content = withLiveContent(
        _sample,
        DiscoverLive(stories: <DiscoverItem>[_story(1)], withheld: <int>{1}),
        mix: 0,
      );

      expect(_row(content, DiscoverRowKind.reading), isEmpty);
    });
  });

  group('Geschichte des Tages', () {
    const DiscoverLive live = DiscoverLive(
      daily: (title: 'Der Teaser', pictureId: null),
    );

    test('die Karte trägt ihren Titel, die Beispielfrage fällt weg', () {
      final DiscoverContent content = withLiveContent(_sample, live, mix: 0);

      expect(_card(content, 'story')!.title, 'Der Teaser');
      expect(_card(content, 'story')!.pictureId, isNull);
      expect(_card(content, 'story')!.target, const DailyTarget());
      expect(_card(content, 'quiz'), isNull);
    });

    test('„Weiter“ trägt ihren Titel', () {
      final List<DiscoverItem> next = withLiveNext(
        const <DiscoverItem>[_themeEntry, _dailyEntry],
        live,
        mix: 0,
      );

      expect(next.map((DiscoverItem i) => i.title), <String>[
        'Bier',
        'Der Teaser',
      ]);
    });

    test('nicht geladen: „Weiter“ nimmt eine echte Geschichte', () {
      final List<DiscoverItem> next = withLiveNext(
        const <DiscoverItem>[_themeEntry, _dailyEntry],
        DiscoverLive(stories: <DiscoverItem>[_story(7)]),
        mix: 0,
      );

      expect(next.map((DiscoverItem i) => i.id), <String>['beer', 'story-7']);
    });

    test('alle zurückgehalten: kein Beispiel in „Weiter“', () {
      final List<DiscoverItem> next = withLiveNext(
        const <DiscoverItem>[_themeEntry, _dailyEntry],
        DiscoverLive(stories: <DiscoverItem>[_story(7)], withheld: <int>{7}),
        mix: 0,
      );

      expect(next.map((DiscoverItem i) => i.id), <String>['beer']);
    });

    test('ließ sie sich nicht laden, steht kein Beispiel da', () {
      const DiscoverLive live = DiscoverLive(isDailyMissing: true);
      final DiscoverContent content = withLiveContent(_sample, live, mix: 0);

      expect(_card(content, 'story'), isNull);
      expect(_card(content, 'quiz'), isNull);
      expect(_card(content, 'city'), isNotNull);
      expect(
        withLiveNext(
          const <DiscoverItem>[_dailyEntry, _themeEntry],
          live,
          mix: 0,
        ),
        <DiscoverItem>[_themeEntry],
      );
    });

    test('ohne alles bleibt „Weiter“ wie es ist', () {
      expect(
        withLiveNext(
          const <DiscoverItem>[_dailyEntry],
          const DiscoverLive(),
          mix: 0,
        ).single.title,
        'Beispielfrage',
      );
    });
  });
}
