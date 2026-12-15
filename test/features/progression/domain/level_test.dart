import 'package:fact_app/features/progression/domain/level.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('0 XP ist Level 1 bei 0 Prozent', () {
    expect(levelForXp(0), const LevelInfo(level: 1, percent: 0));
  });

  test('genau auf der Schwelle beginnt das nächste Level', () {
    expect(levelForXp(49).level, 1);
    expect(levelForXp(50), const LevelInfo(level: 2, percent: 0));
  });

  test('der Prozentwert rundet wie Math.round in der Quelle', () {
    // Level 2 reicht von 50 bis 120, also 70 XP. 85 XP sind 35/70 = 50 %.
    expect(levelForXp(85).percent, 50);
    // 10 XP in Level 1 (0 bis 50) sind 20 %.
    expect(levelForXp(10).percent, 20);
    // 1/50 = 2 %, 1/70 = 1,43 % wird 1.
    expect(levelForXp(51).percent, 1);
  });

  test('das letzte Level steht bei 100 Prozent, auch weit darüber', () {
    expect(levelForXp(2000), const LevelInfo(level: 10, percent: 100));
    expect(levelForXp(99999), const LevelInfo(level: 10, percent: 100));
  });

  test('ein Sammeln (10 XP) bewegt den Balken in Level 1 um 20 Prozent', () {
    // Die Regel `discover` schreibt 10 XP gut.
    expect(levelForXp(10).percent - levelForXp(0).percent, 20);
  });
}
