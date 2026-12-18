import 'package:fact_app/features/daily/domain/daily_stats.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Ablauf im Feed nach `DailyStorySheet` (`daily-story.jsx:504-560`).
void main() {
  final DateTime today = DateTime.utc(2026, 12, 17); // ein Donnerstag

  DailyQuestion question(String id, {String? city}) => DailyQuestion(
    storyId: id,
    versionId: 'v-$id',
    format: DailyFormat.trueFalse,
    teaser: 'Anreißer $id',
    question: 'Frage $id',
    cityId: city,
  );

  DailyRecord record(
    String id, {
    DateTime? day,
    bool? correct,
    DailyAction action = DailyAction.answer,
    String? city,
  }) => DailyRecord(
    storyId: id,
    versionId: 'v-$id',
    action: action,
    day: day ?? today,
    correct: correct,
    cityId: city,
  );

  DailyFeed feed({
    DailyEntry? todayEntry,
    List<String> next = const <String>[],
    List<DailyRecord>? answered,
  }) => DailyFeed(
    serverDay: today,
    today: todayEntry,
    next: <DailyQuestion>[for (final String id in next) question(id)],
    answered: answered,
  );

  group('Start', () {
    test('mit offener Geschichte von heute beginnt es dort, als Rätsel', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(question: question('h')),
          next: <String>['a'],
        ),
      );
      expect(walk.card!.question.storyId, 'h');
      expect(walk.card!.isToday, isTrue);
      expect(walk.card!.isReadCard, isFalse);
    });

    test('ist heute schon beantwortet, geht es mit dem Feed weiter', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(question: question('h'), record: record('h')),
          next: <String>['a', 'b'],
        ),
      );
      expect(walk.card!.question.storyId, 'a');
      expect(walk.card!.isToday, isFalse);
      expect(
        walk.card!.isReadCard,
        isTrue,
        reason: 'erste Feed-Karte ist zum Lesen',
      );
    });

    test('was der Gast am Gerät beantwortet hat, zählt wie beantwortet', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(question: question('h')),
          next: <String>['a'],
        ),
        localRecords: <DailyRecord>[record('h')],
      );
      expect(walk.card!.question.storyId, 'a');
    });

    test('kennt der Server eine Antwort schon, gilt seine', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(answered: <DailyRecord>[record('a', correct: true)]),
        localRecords: <DailyRecord>[record('a', correct: false)],
      );
      expect(walk.recordFor('a')!.correct, isTrue);
    });

    test(
      'ohne Plan wird die erste offene Geschichte zur Geschichte von heute',
      () {
        final DailyWalk walk = DailyWalk.start(
          feed: feed(next: <String>['a', 'b']),
        );
        expect(walk.today!.question.storyId, 'a');
        expect(walk.card!.isToday, isTrue);
        expect(walk.card!.isReadCard, isFalse);
      },
    );

    test('heute an einem früheren Tag schon gelesen: eine neue für heute', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(
            question: question('h'),
            record: record('h', day: today.subtract(const Duration(days: 2))),
          ),
          next: <String>['a', 'b'],
        ),
      );
      expect(walk.today!.question.storyId, 'a');
      expect(walk.card!.question.storyId, 'a');
    });

    test('nichts da: keine Karte', () {
      expect(DailyWalk.start(feed: feed()).card, isNull);
    });
  });

  group('Weiter', () {
    test('erst nach der Auflösung', () {
      final DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(question: question('h')),
          next: <String>['a'],
        ),
      );
      expect(walk.canAdvance, isFalse);
      expect(walk.withRecord(record('h')).canAdvance, isTrue);
    });

    test(
      'jede vierte Feed-Karte ist ein Rätsel, die anderen sind zum Lesen',
      () {
        DailyWalk walk = DailyWalk.start(
          feed: feed(
            todayEntry: DailyEntry(question: question('h')),
            next: <String>['a', 'b', 'c', 'd', 'e', 'f', 'g', 'i'],
          ),
        );
        final List<bool> reads = <bool>[];
        walk = walk.withRecord(record('h'));
        for (int i = 0; i < 8; i++) {
          walk = walk.advance();
          reads.add(walk.card!.isReadCard);
          walk = walk.withRecord(record(walk.card!.question.storyId));
        }
        expect(reads, <bool>[true, true, false, true, true, true, false, true]);
      },
    );

    test('nie eine Geschichte zweimal, und am Ende keine Karte', () {
      DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(question: question('h')),
          next: <String>['h', 'a'],
        ),
      );
      walk = walk.withRecord(record('h')).advance();
      expect(walk.card!.question.storyId, 'a');
      walk = walk.withRecord(record('a')).advance();
      expect(walk.card, isNull);
    });

    test('auf einer Lese-Karte geht es ohne Eintrag nicht weiter', () {
      DailyWalk walk = DailyWalk.start(
        feed: feed(
          todayEntry: DailyEntry(question: question('h')),
          next: <String>['a', 'b'],
        ),
      ).withRecord(record('h')).advance();
      expect(walk.card!.isReadCard, isTrue);
      expect(walk.canAdvance, isFalse, reason: 'die Auflösung fehlt noch');
      walk = walk.withRecord(record('a', action: DailyAction.read));
      expect(walk.canAdvance, isTrue);
    });

    test('der erste Eintrag einer Geschichte bleibt', () {
      final DailyWalk walk =
          DailyWalk.start(
                feed: feed(todayEntry: DailyEntry(question: question('h'))),
              )
              .withRecord(record('h', correct: false))
              .withRecord(record('h', correct: true));
      expect(walk.recordFor('h')!.correct, isFalse);
    });
  });

  group('Statistik', () {
    test('Woche ab Montag, gelesen, Quote ohne Übersprungenes, Städte', () {
      final DailyStats stats = dailyStats(<DailyRecord>[
        record('a', correct: true, city: 'm'),
        record(
          'b',
          correct: false,
          city: 'm',
          day: today.subtract(const Duration(days: 3)),
        ),
        record(
          'c',
          action: DailyAction.skip,
          city: 'g',
          day: today.subtract(const Duration(days: 1)),
        ),
        record(
          'd',
          correct: true,
          day: today.subtract(const Duration(days: 7)),
        ),
      ], today: today);
      expect(stats.week, <bool>[true, false, true, true, false, false, false]);
      expect(stats.todayIndex, 3);
      expect(stats.played, 4);
      expect(stats.rate, 67);
      expect(stats.cities, 2);
    });

    test('ohne Tipp keine Quote', () {
      expect(dailyStats(const <DailyRecord>[], today: today).rate, isNull);
    });
  });
}
