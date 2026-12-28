import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/next_rule.dart';
import 'package:flutter_test/flutter_test.dart';

/// „Weiter“ am Ende einer Detailseite (P168).
void main() {
  DiscoverItem item(String id, DiscoverTarget? target) =>
      DiscoverItem(id: id, title: id, target: target);

  List<String> ids(List<DiscoverItem> items) => <String>[
    for (final DiscoverItem item in items) item.id,
  ];

  const DiscoverTarget self = TourTarget('a');

  test('nimmt je Art nur den ersten, höchstens drei', () {
    final List<DiscoverItem> next = pickNext(
      <DiscoverItem>[
        item('t1', const ThemeTarget('x')),
        item('t2', const ThemeTarget('y')),
        item('d', const DistrictTarget('x')),
        item('daily', const DailyTarget()),
        item('city', const CityTarget('wien')),
      ],
      self: self,
      hasGames: true,
    );

    expect(ids(next), <String>['t1', 'd', 'daily']);
  });

  test('nie die Seite selbst, eine andere gleicher Art schon', () {
    final List<DiscoverItem> next = pickNext(
      <DiscoverItem>[
        item('self', const TourTarget('a')),
        item('other', const TourTarget('b')),
      ],
      self: self,
      hasGames: true,
    );

    expect(ids(next), <String>['other']);
  });

  test('ohne Ziel zählt nicht, ohne „Spielen“ auch kein Spiel', () {
    final List<DiscoverItem> candidates = <DiscoverItem>[
      item('none', null),
      item('play', const PlayTarget()),
      item('book', const BookTarget()),
    ];

    expect(ids(pickNext(candidates, self: self, hasGames: false)), <String>[
      'book',
    ]);
    expect(ids(pickNext(candidates, self: self, hasGames: true)), <String>[
      'play',
      'book',
    ]);
  });

  test('Ziele sind gleich, wenn Art und Kennung gleich sind', () {
    expect(TourTarget('a'), self);
    expect(const ThemeTarget('a'), isNot(const DistrictTarget('a')));
    expect(StoryTarget(7), const StoryTarget(7));
    expect(CityTarget('wien'), isNot(const CityTarget('graz')));
  });
}
