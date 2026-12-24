import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_fonts.dart';
import 'text_layout.dart';

/// Der Prüfer selbst (E-770): Er muss rot werden, wo Flutter still kürzt.
void main() {
  setUpAll(loadAppFonts);

  const String label = 'Nicht angesehen';

  Future<List<String>> cutOff(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(child: SizedBox(width: 120, child: child)),
        ),
      ),
    );
    return labelsCutOff();
  }

  testWidgets('ein Chip blendet den Rest aus', (tester) async {
    expect(await cutOff(tester, const Chip(label: Text(label))), <String>[
      label,
    ]);
  });

  testWidgets('ein Chip, der umbricht, ist in Ordnung', (tester) async {
    expect(
      await cutOff(
        tester,
        const Chip(label: Text(label, softWrap: true, maxLines: 3)),
      ),
      isEmpty,
    );
  });

  testWidgets('ein Feld kürzt mit „…“', (tester) async {
    expect(
      await cutOff(
        tester,
        const TextField(decoration: InputDecoration(labelText: label)),
      ),
      <String>[label],
    );
  });
}
