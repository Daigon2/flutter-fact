import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/symbols.dart';

void main() {
  const TextStyle style = TextStyle(fontSize: 10, color: Color(0xFF123456));

  Future<void> pump(WidgetTester tester, Widget child, {double scale = 1}) =>
      tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: child),
          ),
        ),
      );

  testWidgets('vorgelesen wird nur der Text', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pump(
      tester,
      const SymbolText('Kiosk', symbol: AppSymbols.shop, style: style),
    );
    expect(findSymbolText('Kiosk'), findsOneWidget);
    expect(find.semantics.byLabel('Kiosk'), findsOne);
    handle.dispose();
  });

  testWidgets('das Zeichen steht in der Schriftfarbe und wächst mit', (
    tester,
  ) async {
    const Widget text = SymbolText(
      'Kiosk',
      symbol: AppSymbols.shop,
      style: style,
    );
    await pump(tester, text);
    final Finder symbol = findSymbol(AppSymbols.shop);
    expect(tester.widget<SymbolIcon>(symbol).colors.main, style.color);
    final double normal = tester.getRect(symbol).width;
    await pump(tester, text, scale: 2);
    expect(tester.getRect(symbol).width, closeTo(normal * 2, 0.01));
  });

  testWidgets('mit Münze', (tester) async {
    await pump(tester, const SymbolText.coin('50', style: style));
    expect(find.byType(AppCoin), findsOneWidget);
    expect(findSymbolText('50'), findsOneWidget);
  });

  test('auf dunklem Grund wird nur Braun heller', () {
    Color main(bool isDark) =>
        symbolTones(AppSymbols.headphones, isDark: isDark).main;
    expect(main(true), isNot(main(false)));
    expect(
      symbolTones(AppSymbols.book, isDark: true).main,
      symbolTones(AppSymbols.book, isDark: false).main,
    );
    expect(
      symbolTones(BookSymbols.level1, isDark: true).main,
      const Color(0xFFF5C518),
    );
  });
}
