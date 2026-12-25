import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Kasten um das Gemalte. `Path.getBounds` zählt bei Bögen die Griffe mit.
Rect drawnBounds(String data) {
  Rect? bounds;
  for (final ui.PathMetric metric in parseSymbolPath(data).computeMetrics()) {
    for (double at = 0; at <= metric.length; at += 0.05) {
      final Offset point = metric.getTangentForOffset(at)!.position;
      final Rect box = Rect.fromLTRB(point.dx, point.dy, point.dx, point.dy);
      bounds = bounds?.expandToInclude(box) ?? box;
    }
  }
  return bounds!;
}

/// Die eigenen Zeichen (P140): Raster, Töne und Pinsel.
void main() {
  const List<AppSymbol> all = <AppSymbol>[
    ...AppSymbols.all,
    ...BookSymbols.all,
    ...OutingSymbols.all,
    ...PlaySymbols.all,
    ...TextSymbols.all,
  ];
  test('jedes Zeichen hat einen eigenen Namen', () {
    final Set<String> names = <String>{
      for (final AppSymbol symbol in all) symbol.name,
    };
    expect(names, hasLength(all.length));
    expect(AppSymbols.all, hasLength(39));
    expect(BookSymbols.all, hasLength(46));
    expect(BookSymbols.levels, hasLength(10));
    expect(OutingSymbols.all, hasLength(13));
    expect(PlaySymbols.all, hasLength(15));
    expect(TextSymbols.all, hasLength(7));
  });

  for (final AppSymbol symbol in all) {
    test('${symbol.name} bleibt im Raster und füllt es aus', () {
      Rect? bounds;
      for (final SymbolPart part in symbol.parts) {
        // Die runden Enden ragen um die halbe Strichbreite hinaus.
        final Rect box = drawnBounds(
          part.path,
        ).inflate((part.strokeWidth ?? 0) / 2);
        expect(box.left, greaterThanOrEqualTo(0), reason: part.path);
        expect(box.top, greaterThanOrEqualTo(0), reason: part.path);
        expect(box.right, lessThanOrEqualTo(symbolGrid), reason: part.path);
        expect(box.bottom, lessThanOrEqualTo(symbolGrid), reason: part.path);
        bounds = bounds?.expandToInclude(box) ?? box;
      }
      // Alle Zeichen wirken gleich groß und sitzen mittig.
      expect(bounds!.longestSide, inInclusiveRange(16, 24));
      expect(bounds.center.dx, closeTo(12, 1.6));
      expect(bounds.center.dy, closeTo(12, 1.6));
    });
  }

  // E-1013: Die Ziffern der Steintafel lagen hell auf hellem Grund, im roten
  // Rätselkopf blieb ein leeres weißes Kästchen.
  test('einfarbig wird kein Zeichen zum vollen Kasten', () async {
    final List<String> boxes = <String>[];
    for (final AppSymbol symbol in all) {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      paintSymbol(
        Canvas(recorder),
        symbol,
        center: const Offset(24, 24),
        size: 48,
        colors: SymbolColors.ink(Colors.white),
      );
      final ui.Image image = await recorder.endRecording().toImage(48, 48);
      final Uint8List rgba = (await image.toByteData())!.buffer.asUint8List();
      Rect? bounds;
      int solid = 0;
      for (int at = 0; at < 48 * 48; at++) {
        final int alpha = rgba[at * 4 + 3];
        if (alpha > 40) {
          final Rect dot = Rect.fromLTWH(at % 48.0, at ~/ 48 * 1.0, 1, 1);
          bounds = bounds?.expandToInclude(dot) ?? dot;
        }
        if (alpha > 230) {
          solid++;
        }
      }
      if (solid / (bounds!.width * bounds.height) > 0.85) {
        boxes.add(symbol.name);
      }
    }
    expect(boxes, isEmpty);
  });

  group('der Pfadleser', () {
    test('kennt Linien, Kurven und Bögen', () {
      expect(
        parseSymbolPath('M2 3H10V8L4 9Z').getBounds(),
        const Rect.fromLTRB(2, 3, 10, 9),
      );
      // Ein ganzer Kreis aus zwei Bögen.
      final Rect circle = parseSymbolPath(
        'M2 12A10 10 0 0 1 22 12A10 10 0 0 1 2 12Z',
      ).getBounds();
      expect(circle.top, closeTo(2, 0.01));
      expect(circle.bottom, closeTo(22, 0.01));
    });

    test('S spiegelt den letzten Griff', () {
      final Path short = parseSymbolPath('M0 10C0 0 10 0 10 10S20 20 20 10');
      final Path long = parseSymbolPath(
        'M0 10C0 0 10 0 10 10C10 20 20 20 20 10',
      );
      expect(short.getBounds(), long.getBounds());
    });

    test('lehnt ab, was er nicht kennt, statt es wegzulassen', () {
      for (final String path in <String>['m1 1', 'M1', 'M1 1Q2 2 3 3', '4 4']) {
        expect(
          () => parseSymbolPath(path),
          throwsFormatException,
          reason: path,
        );
      }
    });
  });

  test('der Pinsel malt mittig und in den Farben der Töne', () async {
    const Color main = Color(0xFF112233);
    const Color light = Color(0xFFAABBCC);
    const AppSymbol probe = AppSymbol('probe', <SymbolPart>[
      SymbolPart(SymbolTone.main, 'M0 0H24V12H0Z'),
      SymbolPart(SymbolTone.light, 'M0 12H24V24H0Z'),
    ]);
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    paintSymbol(
      Canvas(recorder),
      probe,
      center: const Offset(20, 20),
      size: 10,
      colors: const SymbolColors(main: main, light: light),
    );
    final ui.Image image = await recorder.endRecording().toImage(40, 40);
    addTearDown(image.dispose);

    final ByteData bytes = (await image.toByteData())!;
    // `rawRgba`, vier Bytes je Bildpunkt.
    int count(Color color) => <int>[
      for (int i = 0; i < bytes.lengthInBytes; i += 4)
        if (bytes.getUint32(i) == ((color.toARGB32() & 0xFFFFFF) << 8 | 0xFF))
          i,
    ].length;
    // Zehn mal zehn Punkte, je zur Hälfte.
    expect(count(main), 50);
    expect(count(light), 50);
  });

  testWidgets('Zeichen und Münze sind stumm und wachsen nicht von selbst', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(3)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: <Widget>[
              SymbolIcon(
                AppSymbols.column,
                size: 20,
                colors: SymbolColors(
                  main: Color(0xFFFFFFFF),
                  light: Color(0xFFFFFFFF),
                ),
              ),
              AppCoin(size: 18),
            ],
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(SymbolIcon).first), const Size(20, 20));
    expect(tester.getSize(find.byType(AppCoin)), const Size(18, 18));
    expect(
      find.semantics.byPredicate((node) => node.label != ''),
      findsNothing,
    );
    handle.dispose();
  });

  testWidgets('bunt ist die Münze immer die eine, in Zeilen folgt das Zeichen '
      'der Zeile', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: IconTheme(
          data: IconThemeData(size: 22, color: Color(0xFF112233)),
          child: Row(
            children: <Widget>[
              TonedSymbol(AppSymbols.coin, size: 24),
              InkSymbol(OutingSymbols.phone),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(AppCoin), findsOneWidget);
    final SymbolIcon phone = tester.widget<SymbolIcon>(
      find.descendant(
        of: find.byType(InkSymbol),
        matching: find.byType(SymbolIcon),
      ),
    );
    expect(phone.size, 22);
    expect(phone.colors, SymbolColors.ink(const Color(0xFF112233)));
  });
}
