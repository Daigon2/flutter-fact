import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_clock.dart';

void main() {
  final DateTime read = DateTime.utc(2027, 1, 16, 14);
  final DateTime end = read.add(const Duration(minutes: 20));
  late TestClock elapsed;
  late RoundClock clock;

  setUp(() {
    elapsed = TestClock();
    clock = RoundClock(read, elapsed: elapsed.call);
  });

  test('T1: die Restzeit folgt der Stoppuhr, nicht der Uhr des Handys', () {
    // Eine verstellte Uhr hat keinen Weg hinein: Es gibt nur die Serverzeit
    // beim Lesen und die seither vergangene Dauer.
    expect(clock.remaining(end), const Duration(minutes: 20));
    elapsed.advance(const Duration(minutes: 5));
    expect(clock.remaining(end), const Duration(minutes: 15));
    expect(clock.now, read.add(const Duration(minutes: 5)));
  });

  test('T2: nach dem Ende bleibt die Restzeit null', () {
    elapsed.advance(const Duration(minutes: 20) - const Duration(seconds: 1));
    expect(clock.inOvertime(end), isFalse);
    elapsed.advance(const Duration(seconds: 1));
    expect(clock.remaining(end), Duration.zero);
    expect(clock.inOvertime(end), isTrue);
    elapsed.advance(const Duration(seconds: 30));
    expect(clock.remaining(end), Duration.zero);
    expect(clock.inOvertime(end), isTrue);
  });

  test('ohne Angabe läuft eine echte Stoppuhr', () {
    final RoundClock real = RoundClock(read);
    expect(real.now.isBefore(read), isFalse);
    expect(real.remaining(end), greaterThan(const Duration(minutes: 19)));
  });
}
