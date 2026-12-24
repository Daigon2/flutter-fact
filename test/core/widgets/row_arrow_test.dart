import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/row_arrow.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';

/// Der Pfeil am Ende einer Zeile (E-916).
void main() {
  setUpAll(loadAppFonts);

  /// Oberste und unterste Zeile mit Farbe, gemessen im Bild.
  Future<double> inkCenter(WidgetTester tester, Key key) async =>
      (await tester.runAsync(() async {
        final RenderRepaintBoundary box = tester.renderObject(find.byKey(key));
        final ui.Image image = await box.toImage(pixelRatio: 4);
        final ByteData bytes = (await image.toByteData())!;
        int first = image.height;
        int last = 0;
        for (int y = 0; y < image.height; y++) {
          for (int x = 0; x < image.width; x++) {
            if (bytes.getUint8((y * image.width + x) * 4 + 3) > 100) {
              first = first < y ? first : y;
              last = y;
            }
          }
        }
        image.dispose();
        return (first + last + 1) / 2 / 4;
      }))!;

  for (final (String font, TextStyle style) in <(String, TextStyle)>[
    ('Nunito', FactTypography.displayTitle),
    ('DM Sans', FactTypography.bodyText),
  ]) {
    for (final double scale in <double>[1, 3]) {
      testWidgets('steht in $font bei Schrift $scale auf der Mitte', (
        tester,
      ) async {
        const Key key = Key('row');
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Center(
                child: RepaintBoundary(
                  key: key,
                  child: SizedBox(
                    width: 200,
                    height: 100,
                    child: Row(
                      children: <Widget>[
                        const Spacer(),
                        RowArrow(
                          style: style.copyWith(
                            // Ohne Material unterstreicht Flutter gelb.
                            decoration: TextDecoration.none,
                            fontSize: 20,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(await inkCenter(tester, key), closeTo(50, 0.4 * scale));
      });
    }
  }

  testWidgets('hält Abstand, und Vorleser hören ihn nicht', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: <Widget>[
            Expanded(child: Text('Titel')),
            RowArrow(style: TextStyle(fontSize: 20)),
          ],
        ),
      ),
    );
    expect(
      tester.getRect(find.text('›')).left -
          tester.getRect(find.byType(Expanded)).right,
      10,
    );
    expect(find.bySemanticsLabel(RegExp('›')), findsNothing);
  });
}
