import 'package:fact_app/map/presentation/map_finger_watch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> seen;

  setUp(() => seen = <String>[]);

  Future<void> pumpWatch(WidgetTester tester, {Widget? above}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MapFingerWatch(
                onDown: () => seen.add('auf'),
                onDrag: () => seen.add('zieht'),
                onUp: () => seen.add('weg'),
                // Steht für die native Karte, die jede Geste an sich zieht.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (_) {},
                  onTap: () {},
                ),
              ),
              ?above,
            ],
          ),
        ),
      );

  testWidgets('ein Tipp zieht nicht, auch wenn er etwas wackelt', (
    WidgetTester tester,
  ) async {
    await pumpWatch(tester);
    final TestGesture finger = await tester.startGesture(const Offset(50, 50));
    await finger.moveBy(const Offset(6, 6));
    await finger.up();

    expect(seen, <String>['auf', 'weg']);
  });

  testWidgets('Ziehen wird einmal je Finger gemeldet, auch wenn die Karte die '
      'Geste nimmt', (WidgetTester tester) async {
    await pumpWatch(tester);
    final TestGesture finger = await tester.startGesture(const Offset(50, 50));
    await finger.moveBy(const Offset(0, 30));
    await finger.moveBy(const Offset(0, 30));
    await finger.up();

    expect(seen, <String>['auf', 'zieht', 'weg']);
  });

  testWidgets('bricht das System die Berührung ab, ist der Finger weg', (
    WidgetTester tester,
  ) async {
    await pumpWatch(tester);
    final TestGesture finger = await tester.startGesture(const Offset(50, 50));
    await finger.cancel();

    expect(seen, <String>['auf', 'weg']);
  });

  testWidgets('was über der Karte liegt, zählt nicht als Karte', (
    WidgetTester tester,
  ) async {
    await pumpWatch(
      tester,
      above: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {}),
    );
    await tester.dragFrom(const Offset(50, 50), const Offset(0, 80));

    expect(seen, isEmpty);
  });
}
