import 'package:fact_app/features/daily/domain/daily_resume.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:flutter_test/flutter_test.dart';

/// „Mehr aus einer Stadt“ und Fortsetzen (P64), `daily-story.jsx:509-524`,
/// `:597-613`.
void main() {
  final DateTime today = DateTime.utc(2026, 12, 17);

  DailyQuestion question(
    String id, {
    String? city,
    DailyFormat format = DailyFormat.trueFalse,
  }) => DailyQuestion(
    storyId: id,
    versionId: 'v-$id',
    format: format,
    teaser: 'Anreißer $id',
    question: 'Frage $id',
    cityId: city,
  );

  DailyRecord record(String id, {DailyAction action = DailyAction.read}) =>
      DailyRecord(storyId: id, versionId: 'v-$id', action: action, day: today);

  DailyFeed feed({
    bool todayOpen = false,
    List<DailyQuestion> next = const <DailyQuestion>[],
  }) => DailyFeed(
    serverDay: today,
    today: DailyEntry(
      question: question('h', city: 'rom'),
      record: todayOpen ? null : record('h', action: DailyAction.answer),
    ),
    next: next,
  );

  final List<DailyQuestion> mixed = <DailyQuestion>[
    question('a', city: 'rom'),
    question('b', city: 'paris'),
    question('c', city: 'paris'),
    question('q', format: DailyFormat.city),
    question('d', city: 'paris'),
    question('e', city: 'rom'),
  ];

  group('Mehr aus einer Stadt', () {
    test('zählt offene Geschichten je Stadt, die meisten zuerst, ohne die '
        'offene Karte und ohne „Welche Stadt?“', () {
      final DailyWalk walk = DailyWalk.start(feed: feed(next: mixed));
      expect(walk.card!.question.storyId, 'a');
      expect(walk.cityChoices, <DailyCityChoice>[
        (cityId: 'paris', count: 3),
        (cityId: 'rom', count: 1),
      ]);
    });

    test('eine Stadt wählen: die nächste Karte kommt aus ihr, danach weiter '
        'in ihr, ist sie leer, wieder quer', () {
      DailyWalk walk = DailyWalk.start(feed: feed(next: mixed));
      walk = walk.withRecord(record('a')).pickCity('rom');
      expect(walk.cityFilter, 'rom');
      expect(walk.card!.question.storyId, 'e');
      expect(walk.card!.inCity, isTrue);

      walk = walk.withRecord(record('e')).advance();
      expect(walk.cityFilter, isNull, reason: 'Rom ist leer');
      expect(walk.card!.question.storyId, 'b');
      expect(walk.card!.inCity, isFalse);
    });

    test('der Rätsel-Takt läuft in der Stadt weiter', () {
      DailyWalk walk = DailyWalk.start(feed: feed(next: mixed));
      // Feed-Karten 1 und 2 sind Lese-Karten, die dritte danach ein Rätsel.
      walk = walk.withRecord(record('a')).pickCity('paris');
      expect(walk.card!.isReadCard, isTrue);
      walk = walk.withRecord(record('b')).advance();
      expect(walk.card!.question.storyId, 'c');
      expect(walk.card!.isReadCard, isFalse, reason: 'vierte Karte');
    });

    test('„Alle Städte“ hebt die Wahl auf und lässt die Karte stehen', () {
      DailyWalk walk = DailyWalk.start(feed: feed(next: mixed));
      walk = walk.withRecord(record('a')).pickCity('paris').clearCity();
      expect(walk.cityFilter, isNull);
      expect(walk.card!.question.storyId, 'b');
    });

    test(
      'eine Stadt ohne offene Geschichte merkt die Wahl, die Karte bleibt',
      () {
        DailyWalk walk = DailyWalk.start(feed: feed(next: mixed));
        walk = walk.withRecord(record('a')).pickCity('wien');
        expect(walk.card!.question.storyId, 'a');
        expect(walk.cityFilter, 'wien');
      },
    );
  });

  group('Fortsetzen', () {
    final DateTime closed = DateTime.utc(2026, 12, 17, 9);

    DailyResume resume({
      String story = 'c',
      int feedCount = 2,
      String? city = 'paris',
      DateTime? serverDay,
      DateTime? at,
      String? account,
      String language = 'de',
    }) => DailyResume(
      account: account,
      languageCode: language,
      card: DailyCard(
        question: question(story, city: 'paris'),
        isToday: false,
        isReadCard: true,
        inCity: true,
      ),
      serverDay: serverDay ?? today,
      feedCount: feedCount,
      cityFilter: city,
      at: at ?? closed,
      record: record(story),
      reveal: const DailyReveal(title: 'T', body: 'B', source: 'S'),
    );

    DailyResumeKind kind(
      DailyResume? r, {
      required DateTime now,
      DateTime? serverDay,
      String? openToday,
      String? account,
      String language = 'de',
    }) => dailyResumeKind(
      resume: r,
      account: account,
      languageCode: language,
      serverDay: serverDay ?? today,
      now: now,
      openTodayStoryId: openToday,
    );

    test('unter zehn Minuten dieselbe Karte, ab zehn Minuten nur der Tag', () {
      expect(
        kind(
          resume(),
          now: closed.add(const Duration(minutes: 9, seconds: 59)),
        ),
        DailyResumeKind.sameCard,
      );
      expect(
        kind(resume(), now: closed.add(const Duration(minutes: 10))),
        DailyResumeKind.sameDay,
      );
      expect(kind(null, now: closed), DailyResumeKind.none);
    });

    test('anderer Server-Tag, anderes Konto oder andere Sprache: neu', () {
      final DateTime soon = closed.add(const Duration(minutes: 1));
      expect(
        kind(
          resume(),
          now: soon,
          serverDay: today.add(const Duration(days: 1)),
        ),
        DailyResumeKind.none,
      );
      expect(kind(resume(), now: soon, account: 'konto'), DailyResumeKind.none);
      expect(kind(resume(), now: soon, language: 'en'), DailyResumeKind.none);
    });

    test('ist heute offen, geht es nur weiter, wenn heute die Karte war', () {
      final DateTime soon = closed.add(const Duration(minutes: 1));
      expect(kind(resume(), now: soon, openToday: 'h'), DailyResumeKind.none);
      expect(
        kind(
          resume(story: 'h'),
          now: soon,
          openToday: 'h',
        ),
        DailyResumeKind.sameCard,
      );
      expect(
        kind(
          resume(),
          now: closed.add(const Duration(hours: 1)),
          openToday: 'h',
        ),
        DailyResumeKind.none,
      );
    });

    test('Zeitumstellung im Frühjahr: 01:58 MEZ zu, 03:05 MESZ auf sind '
        'sieben Minuten, nicht 67', () {
      // 29.03.2026: 02:00 MEZ wird 03:00 MESZ. In UTC 00:58 und 01:05.
      final DateTime before = DateTime.utc(2026, 3, 29, 0, 58);
      final DateTime after = DateTime.utc(2026, 3, 29, 1, 5);
      final DateTime day = DateTime.utc(2026, 3, 28);
      expect(
        kind(
          resume(at: before, serverDay: day),
          now: after,
          serverDay: day,
        ),
        DailyResumeKind.sameCard,
      );
    });

    test('Zeitumstellung im Herbst: 02:55 MESZ zu, 02:04 MEZ auf sind neun '
        'Minuten, nicht minus 51', () {
      // 25.10.2026: 03:00 MESZ wird 02:00 MEZ. In UTC 00:55 und 01:04.
      final DateTime before = DateTime.utc(2026, 10, 25, 0, 55);
      final DateTime after = DateTime.utc(2026, 10, 25, 1, 4);
      final DateTime day = DateTime.utc(2026, 10, 24);
      expect(
        kind(
          resume(at: before, serverDay: day),
          now: after,
          serverDay: day,
        ),
        DailyResumeKind.sameCard,
      );
    });

    test('über 4 Uhr hinweg zählt der neue Server-Tag, auch nach fünf '
        'Minuten', () {
      // 03:58 MESZ zu, 04:03 MESZ auf. Den Tag sagt der Server.
      final DateTime before = DateTime.utc(2026, 7, 1, 1, 58);
      final DateTime after = DateTime.utc(2026, 7, 1, 2, 3);
      expect(
        kind(
          resume(at: before, serverDay: DateTime.utc(2026, 6, 30)),
          now: after,
          serverDay: DateTime.utc(2026, 7, 1),
        ),
        DailyResumeKind.none,
      );
    });

    test('dieselbe Karte mit Eintrag, Stadt und Takt', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(next: mixed.where((q) => q.storyId != 'c').toList()),
        resume: resume(),
        resumeKind: DailyResumeKind.sameCard,
      );
      expect(walk.card!.question.storyId, 'c');
      expect(walk.card!.inCity, isTrue);
      expect(walk.recordFor('c'), isNotNull);
      expect(walk.cityFilter, 'paris');
      expect(walk.feedCount, 2);
      expect(walk.canAdvance, isTrue);
      expect(walk.advance().card!.question.storyId, 'b');
    });

    test('am selben Tag eine neue Karte aus der gewählten Stadt, der Takt '
        'zählt weiter', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(next: mixed),
        resume: resume(feedCount: 2),
        resumeKind: DailyResumeKind.sameDay,
      );
      expect(walk.card!.question.storyId, 'b');
      expect(walk.card!.inCity, isTrue);
      expect(walk.feedCount, 3);
      expect(walk.card!.isReadCard, isFalse, reason: 'vierte Karte');
    });

    test('ohne Fortsetzen bleibt alles wie bisher', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(next: mixed),
        resume: resume(),
        resumeKind: DailyResumeKind.none,
      );
      expect(walk.card!.question.storyId, 'a');
      expect(walk.cityFilter, isNull);
      expect(walk.feedCount, 1);
    });
  });
}
