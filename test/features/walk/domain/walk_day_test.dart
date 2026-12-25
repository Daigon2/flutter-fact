import 'dart:convert';

import 'package:fact_app/features/walk/domain/walk_day.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';

/// Die Liste des Tages (P147). Der Testtag beginnt um 11 Uhr in München, Abend
/// ist um 19 Uhr UTC, Mitternacht um 23 Uhr UTC.
void main() {
  final WalkDay morning = WalkDay.startingAt(walkStartedAt, munich);
  final DateTime evening = DateTime.utc(2026, 12, 25, 19);
  final DateTime midnight = DateTime.utc(2026, 12, 25, 23);
  const Duration moment = Duration(seconds: 1);

  WalkDay noticed(List<int> ids, {bool vibrated = true}) =>
      morning.withNoticed(ids, at: sec(60), vibrated: vibrated);

  group('Einträge', () {
    test('merken sich Zeit und ob es vibriert hat, in der Reihenfolge', () {
      final WalkDay day = noticed(<int>[
        3,
        1,
      ]).withNoticed(<int>[2], at: sec(90), vibrated: false);
      expect(
        <(int, DateTime, bool)>[
          for (final WalkDayEntry entry in day.entries)
            (entry.storyId, entry.noticedAt, entry.hasVibrated),
        ],
        <(int, DateTime, bool)>[
          (3, sec(60), true),
          (1, sec(60), true),
          (2, sec(90), false),
        ],
      );
      expect(day.contains(2), isTrue);
      expect(day.contains(4), isFalse);
    });

    test('lesen und einsammeln sind zwei Dinge', () {
      final WalkDay day = noticed(<int>[1, 2]).withRead(1).withCollected(2);
      expect(day.entries.first.isRead, isTrue);
      expect(day.entries.first.isCollected, isFalse);
      expect(day.entries.last.isRead, isFalse);
      expect(day.entries.last.isCollected, isTrue);
    });

    test('was nicht in der Liste steht, kommt so auch nicht hinein', () {
      expect(noticed(<int>[1]).withRead(9).withCollected(9).entries.length, 1);
    });

    test('dieselbe Geschichte steht nur einmal darin', () {
      final WalkDay day = noticed(<int>[
        1,
      ]).withRead(1).withNoticed(<int>[1, 2], at: sec(90), vibrated: true);
      expect(day.entries.length, 2);
      expect(day.entries.first.isRead, isTrue);
    });
  });

  test('der Tag endet genau um Mitternacht der Stadt', () {
    expect(morning.endsAt, midnight);
    expect(morning.isOverAt(midnight.subtract(moment)), isFalse);
    expect(morning.isOverAt(midnight), isTrue);
  });

  test('er gilt auch kurz vor seinem Anfang, lange davor nicht', () {
    // Eine Stunde zurückgestellt kostet nichts. Mehr heißt: Die Uhr ging vor.
    final DateTime start = DateTime.utc(2026, 12, 24, 23);
    const Duration limit = Duration(hours: 2);
    expect(morning.startsAt, start);
    expect(morning.isOverAt(start), isFalse);
    expect(morning.isOverAt(start.subtract(limit)), isFalse);
    expect(morning.isOverAt(start.subtract(limit + moment)), isTrue);
  });

  group('Die Erinnerung am Abend', () {
    test('kommt ab 20 Uhr und bis Mitternacht', () {
      final WalkDay day = noticed(<int>[1]);
      expect(day.isReminderDueAt(evening.subtract(moment)), isFalse);
      expect(day.isReminderDueAt(evening), isTrue);
      expect(day.isReminderDueAt(midnight.subtract(moment)), isTrue);
      expect(day.isReminderDueAt(midnight), isFalse);
    });

    test('nur solange etwas einzusammeln ist (J356)', () {
      expect(morning.isReminderDueAt(evening), isFalse);
      expect(noticed(<int>[1]).withRead(1).isReminderDueAt(evening), isTrue);
      final WalkDay day = noticed(<int>[1, 2]).withCollected(1);
      expect(day.isReminderDueAt(evening), isTrue);
      expect(day.withCollected(2).isReminderDueAt(evening), isFalse);
    });

    test('auch für das, was still gesammelt wurde', () {
      expect(
        noticed(<int>[1], vibrated: false).isReminderDueAt(evening),
        isTrue,
      );
    });

    test('nur einmal', () {
      expect(
        noticed(<int>[1]).afterReminder().isReminderDueAt(evening),
        isFalse,
      );
    });

    test('nie bei „Ruhe für heute“', () {
      final WalkDay quiet = noticed(<int>[1]).withQuiet(true);
      expect(quiet.isReminderDueAt(evening), isFalse);
      expect(quiet.withQuiet(false).isReminderDueAt(evening), isTrue);
    });
  });

  group('Speichern', () {
    test('kommt so zurück, wie es war', () {
      final WalkDay day = noticed(<int>[1, 2])
          .withNoticed(<int>[3], at: sec(90), vibrated: false)
          .withRead(1)
          .withCollected(2)
          .withQuiet(true)
          .afterReminder();
      final Object? stored = jsonDecode(jsonEncode(day.toPayload()));
      expect(WalkDay.tryFromPayload(stored)?.toPayload(), day.toPayload());
    });

    test('Kaputtes ergibt nichts', () {
      final Map<String, Object?> good = noticed(<int>[1]).toPayload();
      for (final String key in good.keys) {
        expect(
          WalkDay.tryFromPayload(<String, Object?>{...good, key: 'kaputt'}),
          isNull,
          reason: key,
        );
        expect(
          WalkDay.tryFromPayload(<String, Object?>{...good}..remove(key)),
          isNull,
          reason: key,
        );
      }
      expect(WalkDay.tryFromPayload(null), isNull);
      expect(
        WalkDay.tryFromPayload(<String, Object?>{
          ...good,
          'entries': <Object?>[7],
        }),
        isNull,
      );
    });
  });
}
