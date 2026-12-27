import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/news_rule.dart';
import 'package:fact_app/features/discover_home/domain/page_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  NewsItem news(NewsKind kind) => NewsItem(kind: kind, title: kind.name);

  group('die Zeile für Neues', () {
    test('nimmt den ranghöchsten Anlass, egal in welcher Reihenfolge', () {
      const List<NewsKind> ranking = <NewsKind>[
        NewsKind.rallyInvite,
        NewsKind.yesterday,
        NewsKind.newContent,
        NewsKind.thenAndNow,
        NewsKind.medal,
      ];
      for (int from = 0; from < ranking.length; from++) {
        final List<NewsItem> items = <NewsItem>[
          for (final NewsKind kind in ranking.sublist(from).reversed)
            news(kind),
        ];

        expect(pickNews(items)?.kind, ranking[from]);
      }
    });

    test('ohne Anlass ist sie nicht da', () {
      expect(pickNews(const <NewsItem>[]), isNull);
    });

    test('ein gesperrter Anlass rückt nicht nach vorn', () {
      final List<NewsItem> items = <NewsItem>[
        news(NewsKind.rallyInvite),
        news(NewsKind.medal),
      ];

      expect(
        pickNews(items, blocked: <NewsKind>{NewsKind.rallyInvite})?.kind,
        NewsKind.medal,
      );
      expect(pickNews(items, blocked: NewsKind.values.toSet()), isNull);
    });
  });

  group('die Reihen', () {
    const DiscoverItem item = DiscoverItem(id: 'a', title: 'A');
    DiscoverContent full() => DiscoverContent(
      rows: <DiscoverRowKind, List<DiscoverItem>>{
        for (final DiscoverRowKind kind in DiscoverRowKind.values.reversed)
          kind: const <DiscoverItem>[item],
      },
    );

    test('stehen in fester Reihenfolge', () {
      expect(visibleRows(full(), hasGames: true), <DiscoverRowKind>[
        DiscoverRowKind.resume,
        DiscoverRowKind.themes,
        DiscoverRowKind.districts,
        DiscoverRowKind.tours,
        DiscoverRowKind.reading,
        DiscoverRowKind.games,
        DiscoverRowKind.cities,
      ]);
    });

    test('„Rätsel und Spiele“ fehlt ohne „Spielen“', () {
      expect(
        visibleRows(full(), hasGames: false),
        isNot(contains(DiscoverRowKind.games)),
      );
    });

    test('„Weiter“ fehlt, wenn nichts angefangen ist', () {
      final DiscoverContent content = DiscoverContent(
        rows: const <DiscoverRowKind, List<DiscoverItem>>{
          DiscoverRowKind.resume: <DiscoverItem>[],
          DiscoverRowKind.themes: <DiscoverItem>[item],
        },
      );

      expect(visibleRows(content, hasGames: true), <DiscoverRowKind>[
        DiscoverRowKind.themes,
      ]);
    });
  });

  group('die Wahl nach Dauer', () {
    test('erscheint erst ab sechs Touren', () {
      expect(offersLengthChoice(5), isFalse);
      expect(offersLengthChoice(6), isTrue);
    });

    test('teilt bei einer und bei zwei Stunden', () {
      expect(TourLength.ofMinutes(60), TourLength.short);
      expect(TourLength.ofMinutes(61), TourLength.medium);
      expect(TourLength.ofMinutes(120), TourLength.medium);
      expect(TourLength.ofMinutes(121), TourLength.long);
    });
  });
}
