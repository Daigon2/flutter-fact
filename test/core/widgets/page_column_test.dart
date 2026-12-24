import 'package:fact_app/core/widgets/page_column.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Spalte in der Mitte breiter Fenster (P143).
void main() {
  const Key page = Key('page');

  Future<void> pump(WidgetTester tester, Size size, Widget child) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: PageColumn(child: child)));
  }

  for (final double width in <double>[320, 360, 390, 430, 507, 640]) {
    testWidgets('$width breit bleibt die Seite, wie sie war', (tester) async {
      late Size seen;
      await pump(
        tester,
        Size(width, 800),
        Builder(
          key: page,
          builder: (BuildContext context) {
            seen = MediaQuery.sizeOf(context);
            return const ColoredBox(color: Colors.red);
          },
        ),
      );
      expect(tester.getRect(find.byKey(page)), Offset.zero & Size(width, 800));
      expect(seen, Size(width, 800));
    });
  }

  testWidgets('breiter steht sie in der Mitte und hält sich für schmal', (
    tester,
  ) async {
    late Size seen;
    await pump(
      tester,
      const Size(1280, 800),
      Builder(
        key: page,
        builder: (BuildContext context) {
          seen = MediaQuery.sizeOf(context);
          return const SizedBox.expand();
        },
      ),
    );
    expect(
      tester.getRect(find.byKey(page)),
      const Rect.fromLTWH(320, 0, 640, 800),
    );
    expect(seen, const Size(640, 800));
  });

  group('der Schutzrand einer Kamera am Bildschirmrand (E-873)', () {
    Future<EdgeInsets> insideWith(WidgetTester tester, Size size) async {
      tester.view.padding = const FakeViewPadding(left: 53, top: 24);
      tester.view.viewPadding = const FakeViewPadding(left: 53, top: 24);
      addTearDown(tester.view.reset);
      late EdgeInsets inside;
      await pump(
        tester,
        size,
        Builder(
          builder: (BuildContext context) {
            inside = MediaQuery.paddingOf(context);
            expect(MediaQuery.viewPaddingOf(context), inside);
            return const SizedBox.expand();
          },
        ),
      );
      return inside;
    }

    testWidgets('rückt eine Spalte weit weg davon nicht zur Seite', (
      tester,
    ) async {
      expect(
        await insideWith(tester, const Size(1280, 800)),
        const EdgeInsets.only(top: 24),
      );
    });

    testWidgets('bleibt, wo die Seite bis an den Rand reicht', (tester) async {
      expect(
        await insideWith(tester, const Size(600, 400)),
        const EdgeInsets.only(left: 53, top: 24),
      );
    });

    testWidgets('zählt nur, soweit er in die Spalte ragt', (tester) async {
      expect(
        await insideWith(tester, const Size(720, 400)),
        const EdgeInsets.only(left: 13, top: 24),
      );
    });
  });

  testWidgets('Drehen behält den Zustand', (tester) async {
    await pump(
      tester,
      const Size(600, 960),
      const Material(child: TextField()),
    );
    await tester.enterText(find.byType(TextField), 'halb fertig');
    tester.view.physicalSize = const Size(960, 600);
    await tester.pumpAndSettle();
    expect(find.text('halb fertig'), findsOneWidget);
  });

  group('am Rand neben der Spalte', () {
    late ScrollController scroll;
    late int taps;

    Future<void> pumpList(WidgetTester tester, {int rows = 60}) async {
      scroll = ScrollController();
      addTearDown(scroll.dispose);
      taps = 0;
      await pump(
        tester,
        const Size(1280, 800),
        Material(
          // Ein Rand außen um die Liste: auch dann rollt sie.
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ListView(
              controller: scroll,
              children: <Widget>[
                for (int i = 0; i < rows; i++)
                  GestureDetector(
                    onTap: () => taps++,
                    behavior: HitTestBehavior.opaque,
                    child: SizedBox(height: 60, child: Text('Zeile $i')),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    for (final double x in <double>[40, 1240]) {
      testWidgets('rollt der Finger bei $x die Seite', (tester) async {
        await pumpList(tester);
        await tester.dragFrom(Offset(x, 500), const Offset(0, -300));
        await tester.pump();
        expect(scroll.offset, greaterThan(200));
      });

      testWidgets('rollt das Mausrad bei $x die Seite', (tester) async {
        await pumpList(tester);
        final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(mouse.hover(Offset(x, 400)));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
        await tester.pump();
        expect(scroll.offset, 120);
      });

      testWidgets('tut ein Tipp bei $x nichts', (tester) async {
        await pumpList(tester);
        await tester.tapAt(Offset(x, 400));
        expect(taps, 0);
      });
    }

    testWidgets('in der Spalte bleibt ein Tipp ein Tipp', (tester) async {
      await pumpList(tester);
      await tester.tapAt(const Offset(640, 400));
      expect(taps, 1);
    });
  });
}
