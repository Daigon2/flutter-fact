import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/features/discovery/presentation/map_atmosphere.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Himmel und Vignette über der Karte (P65, `screen-map.jsx:5001-5017`).
void main() {
  group('Die Ellipse der Vignette', () {
    test('hell: 70 % mal 55 % um 50 % / 52 %', () {
      final Rect oval = mapVignetteOval(
        const Size(400, 800),
        FactMapColors.light,
      );
      expect(oval.center.dx, closeTo(200, 1e-9));
      expect(oval.center.dy, closeTo(416, 1e-9));
      expect(oval.width / 2, closeTo(280, 1e-9));
      expect(oval.height / 2, closeTo(440, 1e-9));
    });

    test('dunkel: 65 % mal 50 %', () {
      final Rect oval = mapVignetteOval(
        const Size(400, 800),
        FactMapColors.dark,
      );
      expect(oval.center.dx, closeTo(200, 1e-9));
      expect(oval.center.dy, closeTo(416, 1e-9));
      expect(oval.width / 2, closeTo(260, 1e-9));
      expect(oval.height / 2, closeTo(400, 1e-9));
    });
  });

  group('Bildtest', () {
    /// Malt den Zeichner auf eine leere Fläche und liest die Pixel ohne
    /// vormultipliziertes Alpha.
    Future<ByteData> render(FactMapColors colors, Size size) async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      MapAtmospherePainter(colors).paint(Canvas(recorder), size);
      final ui.Image image = await recorder.endRecording().toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      final ByteData bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      image.dispose();
      return bytes;
    }

    Color pixel(ByteData bytes, Size size, int x, int y) {
      final int i = (y * size.width.toInt() + x) * 4;
      return Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    void expectNear(Color actual, Color expected, {int tolerance = 2}) {
      for (final (double a, double e) in <(double, double)>[
        (actual.a, expected.a),
        (actual.r, expected.r),
        (actual.g, expected.g),
        (actual.b, expected.b),
      ]) {
        expect(
          (a - e).abs() * 255,
          lessThanOrEqualTo(tolerance),
          reason: 'gemessen $actual, erwartet $expected',
        );
      }
    }

    for (final (String name, FactMapColors colors) in <(String, FactMapColors)>[
      ('hell', FactMapColors.light),
      ('dunkel', FactMapColors.dark),
    ]) {
      test(
        '$name: Mitte frei, Ecke unten in der Randfarbe, oben Himmel',
        () async {
          const Size size = Size(100, 200);
          final ByteData bytes = await render(colors, size);

          // Knapp unter dem Ende des Himmels (58 %) und nahe der Mitte der
          // Ellipse: fast durchsichtig, hier sieht man die Karte.
          expect(pixel(bytes, size, 50, 118).a, lessThan(0.1));
          // Untere Ecke: außerhalb der Ellipse, der Himmel ist längst
          // durchsichtig, also genau die Randfarbe.
          expectNear(pixel(bytes, size, 0, 199), colors.vignetteEdge);
          // Oberste Zeile: der Himmel deckt fast voll, sein Blau überwiegt.
          final Color top = pixel(bytes, size, 50, 0);
          expect(top.a, greaterThan(colors.sky.first.a - 0.01));
          expect(top.b, greaterThan(top.r));
          // Unterhalb von 58 % trägt der Himmel nichts mehr: in der Mittel-
          // senkrechten bei 60 % bleibt allein die schwache Vignette.
          expect(
            pixel(bytes, size, 50, 120).a,
            lessThan(colors.vignetteEdge.a),
          );
        },
      );
    }
  });

  group('Über der Karte', () {
    Future<void> pump(
      WidgetTester tester,
      ThemeData theme,
      VoidCallback onTap,
    ) => tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap),
            const MapAtmosphere(),
          ],
        ),
      ),
    );

    MapAtmospherePainter painterOf(WidgetTester tester) => tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(MapAtmosphere),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((CustomPaint paint) => paint.painter)
        .whereType<MapAtmospherePainter>()
        .single;

    testWidgets('helles Theme, helle Fassung', (tester) async {
      await pump(tester, FactTheme.light(), () {});
      expect(painterOf(tester).colors, same(FactMapColors.light));
    });

    testWidgets('dunkles Theme, dunkle Fassung', (tester) async {
      await pump(tester, FactTheme.dark(), () {});
      expect(painterOf(tester).colors, same(FactMapColors.dark));
    });

    testWidgets('schluckt keinen Tipp, der der Karte gehört', (tester) async {
      // `pointerEvents:'none'` in der Quelle.
      var taps = 0;
      await pump(tester, FactTheme.light(), () => taps++);
      await tester.tapAt(const Offset(20, 20));
      expect(taps, 1);
    });
  });
}
