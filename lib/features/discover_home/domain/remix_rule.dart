/// Wann „Entdecken“ neu gemischt wird: nach einer Pause, an einem neuen Tag
/// oder von Hand. Die Uhr wird hineingereicht.
library;

/// Die Pause, nach der neu gemischt wird.
const Duration defaultRemixPause = Duration(minutes: 30);

/// Die Mischungsnummer und wann die Seite zuletzt zu sehen war.
final class DiscoverMix {
  /// Erzeugt den Stand.
  const DiscoverMix({required this.number, required this.seenAt});

  /// Die Nummer der Mischung.
  final int number;

  /// Ortszeit des letzten Blicks auf die Seite.
  final DateTime seenAt;

  @override
  bool operator ==(Object other) =>
      other is DiscoverMix && other.number == number && other.seenAt == seenAt;

  @override
  int get hashCode => Object.hash(number, seenAt);

  @override
  String toString() => 'DiscoverMix($number, $seenAt)';
}

/// Der Stand nach einem Besuch [now]. Ohne [previous] beginnt die Zählung.
DiscoverMix mixOnVisit(
  DiscoverMix? previous, {
  required DateTime now,
  Duration pause = defaultRemixPause,
}) {
  if (previous == null) {
    return DiscoverMix(number: 0, seenAt: now);
  }
  final bool isDue =
      now.difference(previous.seenAt) >= pause ||
      !_isSameDay(previous.seenAt, now);
  return DiscoverMix(
    number: isDue ? previous.number + 1 : previous.number,
    seenAt: now,
  );
}

/// Von Hand: immer die nächste Mischung.
DiscoverMix reshuffledMix(DiscoverMix? previous, {required DateTime now}) =>
    DiscoverMix(number: (previous?.number ?? 0) + 1, seenAt: now);

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
