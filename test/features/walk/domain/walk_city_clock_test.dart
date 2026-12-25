import 'package:fact_app/features/walk/domain/walk_city_clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';

/// Mitternacht und Abend in der Stadt, samt Zeitumstellung (P147).
void main() {
  test('im Winter ist Mitternacht in München um 23 Uhr UTC', () {
    expect(
      munich.midnightAfter(DateTime.utc(2026, 12, 25, 10)),
      DateTime.utc(2026, 12, 25, 23),
    );
  });

  test('im Sommer ist sie um 22 Uhr UTC', () {
    expect(
      munich.midnightAfter(DateTime.utc(2026, 7, 1, 10)),
      DateTime.utc(2026, 7, 1, 22),
    );
  });

  test('genau um Mitternacht zählt schon der nächste Tag', () {
    expect(
      munich.midnightAfter(DateTime.utc(2026, 12, 25, 23)),
      DateTime.utc(2026, 12, 26, 23),
    );
    expect(
      munich.midnightAfter(DateTime.utc(2026, 12, 25, 22, 59, 59)),
      DateTime.utc(2026, 12, 25, 23),
    );
  });

  test('der Tag der Umstellung im März hat 23 Stunden', () {
    // 2027 wird am 28. März umgestellt.
    final DateTime start = munich.midnightAfter(DateTime.utc(2027, 3, 27, 12));
    final DateTime end = munich.midnightAfter(start);
    expect(start, DateTime.utc(2027, 3, 27, 23));
    expect(end.difference(start), const Duration(hours: 23));
  });

  test('der Tag der Umstellung im Oktober hat 25 Stunden', () {
    // 2027 wird am 31. Oktober umgestellt.
    final DateTime start = munich.midnightAfter(DateTime.utc(2027, 10, 30, 12));
    final DateTime end = munich.midnightAfter(start);
    expect(start, DateTime.utc(2027, 10, 30, 22));
    expect(end.difference(start), const Duration(hours: 25));
  });

  test('der Abend liegt am selben Ortstag, auch am Tag der Umstellung', () {
    expect(
      munich.hourOfDay(DateTime.utc(2026, 12, 25, 10), 20),
      DateTime.utc(2026, 12, 25, 19),
    );
    expect(
      munich.hourOfDay(DateTime.utc(2027, 3, 28, 0, 30), 20),
      DateTime.utc(2027, 3, 28, 18),
    );
    expect(
      munich.hourOfDay(DateTime.utc(2027, 10, 31, 0, 30), 20),
      DateTime.utc(2027, 10, 31, 19),
    );
  });

  test('zum Jahreswechsel stimmt der Tag', () {
    expect(
      munich.midnightAfter(DateTime.utc(2026, 12, 31, 23, 30)),
      DateTime.utc(2027, 1, 1, 23),
    );
  });

  test('andere Städte haben ihre eigene Uhr', () {
    const WalkCityClock lisbon = WalkCityClock(
      standardOffset: Duration.zero,
      hasSummerTime: true,
    );
    const WalkCityClock reykjavik = WalkCityClock(
      standardOffset: Duration.zero,
      hasSummerTime: false,
    );
    final DateTime july = DateTime.utc(2026, 7, 1, 10);
    expect(lisbon.midnightAfter(july), DateTime.utc(2026, 7, 1, 23));
    expect(reykjavik.midnightAfter(july), DateTime.utc(2026, 7, 2));
  });

  test('eine Zeit in der Zone des Handys zählt als derselbe Augenblick', () {
    final DateTime utc = DateTime.utc(2026, 12, 25, 22, 30);
    expect(munich.midnightAfter(utc.toLocal()), munich.midnightAfter(utc));
  });
}
