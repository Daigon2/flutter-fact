import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_target.dart';
import 'package:flutter_test/flutter_test.dart';

import '../walk_fixtures.dart';

/// Das Ziel: immer die nächste offene Geschichte, ohne zu springen (P147).
void main() {
  int? target(double east, List<WalkStory> open, {int? shown}) =>
      nextTarget(here: spot(east), open: open, shownId: shown)?.id;

  final List<WalkStory> two = <WalkStory>[story(1, 0), story(2, 200)];

  test('ohne Ziel ist es die nächste, egal wie weit weg', () {
    expect(target(90, two), 1);
    expect(target(110, two), 2);
    expect(target(-9000, two), 1);
  });

  test('ohne offene Geschichte gibt es keins', () {
    expect(target(0, <WalkStory>[]), isNull);
  });

  test('bei gleicher Entfernung gewinnt die erste', () {
    expect(target(100, two), 1);
  });

  test('das Ziel bleibt, bis eine andere 25 Meter näher ist', () {
    // Bei 112 sind es 112 und 88 Meter, bei 112,6 fehlen 25,2.
    expect(target(112, two, shown: 1), 1);
    expect(target(112.6, two, shown: 1), 2);
    expect(target(112.6, two, shown: 2), 2);
  });

  test('ist das Ziel nicht mehr offen, kommt sofort die nächste', () {
    expect(target(10, <WalkStory>[story(2, 200)], shown: 1), 2);
  });

  test('ein großes Gebäude ist so nah wie seine Fassade', () {
    expect(target(100, <WalkStory>[story(1, 0), story(2, 230, extent: 60)]), 2);
  });

  test('wer mit wackelndem GPS zwischen zweien steht, behält sein Ziel', () {
    int? shown;
    final Set<int?> seen = <int?>{};
    for (final WalkFix fix in resting(
      from: 0,
      to: 1800,
      east: 100,
      wobble: 12,
    )) {
      shown = nextTarget(here: fix.position, open: two, shownId: shown)?.id;
      seen.add(shown);
    }
    expect(seen.length, 1);
  });
}
