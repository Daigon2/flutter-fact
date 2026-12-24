import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/symbols.dart';

/// Text mit Zeichen davor (P140, Teil 2).
void main() {
  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    double width = 300,
    Widget? trailing,
  }) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Material(
          child: Center(
            child: SizedBox(
              width: width,
              child: SymbolText(
                AppSymbols.pin,
                'Am Marienplatz',
                style: const TextStyle(fontSize: 10, color: Color(0xFF123456)),
                trailing: trailing,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('das Zeichen wächst einmal mit der Schrift', (tester) async {
    await pump(tester);
    expect(tester.getRect(findSymbol(AppSymbols.pin)).height, closeTo(14, 0.1));
    await pump(tester, textScale: 2);
    expect(tester.getRect(findSymbol(AppSymbols.pin)).height, closeTo(28, 0.1));
  });

  testWidgets('ohne Farben nimmt es die Tinte der Schrift', (tester) async {
    await pump(tester);
    expect(
      tester.widget<SymbolIcon>(findSymbol(AppSymbols.pin)).colors.main,
      const Color(0xFF123456),
    );
  });

  testWidgets('vorgelesen wird nur der Text', (tester) async {
    await pump(tester);
    expect(find.bySemanticsLabel('Am Marienplatz'), findsOneWidget);
  });

  testWidgets('dahinter steht noch etwas in derselben Zeile', (tester) async {
    const Key coin = Key('coin');
    await pump(
      tester,
      trailing: const SizedBox.square(key: coin, dimension: 12),
    );
    final Rect pin = tester.getRect(findSymbol(AppSymbols.pin));
    final Rect after = tester.getRect(find.byKey(coin));
    expect(after.left, greaterThan(pin.right));
    expect(after.center.dy, closeTo(pin.center.dy, 1));
  });
}
