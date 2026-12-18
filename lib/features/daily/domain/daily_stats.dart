import 'package:fact_app/features/daily/domain/entities/daily_story.dart';

/// „Deine Woche“ und die drei Zahlen darunter, `dailyStats` in
/// `daily-story.jsx:198-212`.
final class DailyStats {
  /// Erzeugt die Statistik.
  const DailyStats({
    required this.week,
    required this.todayIndex,
    required this.played,
    required this.rate,
    required this.cities,
  });

  /// Montag bis Sonntag der laufenden Woche: an diesem Tag etwas gelesen?
  final List<bool> week;

  /// Welcher der sieben heute ist, 0 für Montag.
  final int todayIndex;

  /// Wie viele Geschichten insgesamt.
  final int played;

  /// Prozent richtig unter den getippten, `null` ohne einen Tipp.
  final int? rate;

  /// Wie viele verschiedene Städte.
  final int cities;
}

/// Rechnet die Statistik aus [records]. [today] ist der Daily-Tag des Servers.
DailyStats dailyStats(
  Iterable<DailyRecord> records, {
  required DateTime today,
}) {
  final DateTime day = DateTime.utc(today.year, today.month, today.day);
  final int todayIndex = day.weekday - DateTime.monday;
  final DateTime monday = day.subtract(Duration(days: todayIndex));
  final Set<int> days = <int>{
    for (final DailyRecord record in records)
      DateTime.utc(
        record.day.year,
        record.day.month,
        record.day.day,
      ).difference(monday).inDays,
  };
  final List<DailyRecord> guessed = <DailyRecord>[
    for (final DailyRecord record in records)
      if (record.correct != null) record,
  ];
  final int right = guessed.where((DailyRecord r) => r.correct!).length;
  return DailyStats(
    week: <bool>[for (int i = 0; i < 7; i++) days.contains(i)],
    todayIndex: todayIndex,
    played: records.length,
    rate: guessed.isEmpty ? null : (right * 100 / guessed.length).round(),
    cities: <String>{
      for (final DailyRecord record in records)
        if (record.cityId != null) record.cityId!,
    }.length,
  );
}
