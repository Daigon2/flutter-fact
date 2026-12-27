import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime noon = DateTime(2026, 12, 27, 12);
  DiscoverMix seen(DateTime at, [int number = 3]) =>
      DiscoverMix(number: number, seenAt: at);

  test('beim allerersten Besuch beginnt die Zählung bei 0', () {
    expect(mixOnVisit(null, now: noon), seen(noon, 0));
  });

  test('kurz schließen und wieder öffnen ändert nichts', () {
    final DateTime later = noon.add(const Duration(minutes: 29, seconds: 59));

    expect(mixOnVisit(seen(noon), now: later), seen(later));
  });

  test('nach 30 Minuten Pause wird neu gemischt', () {
    final DateTime later = noon.add(const Duration(minutes: 30));

    expect(mixOnVisit(seen(noon), now: later), seen(later, 4));
  });

  test('die Dauer der Pause ist ein Parameter', () {
    final DateTime later = noon.add(const Duration(minutes: 5));

    expect(
      mixOnVisit(
        seen(noon),
        now: later,
        pause: const Duration(minutes: 5),
      ).number,
      4,
    );
  });

  test('an einem neuen Tag wird neu gemischt, auch nach wenigen Minuten', () {
    final DateTime evening = DateTime(2026, 12, 27, 23, 58);
    final DateTime night = DateTime(2026, 12, 28, 0, 2);

    expect(mixOnVisit(seen(evening), now: night).number, 4);
  });

  test('eine zurückgestellte Uhr mischt am selben Tag nicht', () {
    final DateTime earlier = noon.subtract(const Duration(hours: 2));

    expect(mixOnVisit(seen(noon), now: earlier).number, 3);
  });

  test('von Hand wird immer neu gemischt', () {
    expect(reshuffledMix(seen(noon), now: noon), seen(noon, 4));
    expect(reshuffledMix(null, now: noon), seen(noon, 1));
  });
}
