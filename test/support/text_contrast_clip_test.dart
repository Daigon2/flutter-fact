import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_fonts.dart';
import 'text_contrast.dart';

/// Text, den ein Scrollbereich weggeschnitten hat, ist nicht zu sehen und
/// wird nicht gemessen; sichtbarer Text weiter (P66).
///
/// Anlass: im Profil lag der Wahlchip „Hell“ nach dem Creator-Hinweis unter
/// dem unteren Rand des Scrollbereichs, also hinter der Tab-Leiste und
/// unsichtbar. Die Prüfung las trotzdem die Pixel der Leiste dort als Grund
/// und meldete Weiß auf `#D6CCBE`.
void main() {
  setUpAll(loadAppFonts);

  Future<Evaluation> measure(
    WidgetTester tester, {
    required double top,
    Color text = Colors.white,
  }) async {
    tester.view
      ..physicalSize = const Size(300, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: <Widget>[
            SizedBox(
              height: 200,
              child: SingleChildScrollView(
                child: Container(
                  color: Colors.white,
                  height: 600,
                  alignment: Alignment.topLeft,
                  padding: EdgeInsets.only(top: top),
                  child: Text(
                    'Hell',
                    style: TextStyle(color: text, fontSize: 14),
                  ),
                ),
              ),
            ),
            // Was unter dem Scrollbereich liegt, wie die Tab-Leiste, mit
            // einem weißen Fleck dort, wo der weggeschnittene Text stünde.
            const Expanded(
              child: ColoredBox(
                color: Color(0xFFD6CCBE),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: EdgeInsets.only(left: 5, top: 35),
                    child: SizedBox(
                      width: 10,
                      height: 7,
                      child: ColoredBox(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return specifiedTextContrastGuideline.evaluate(tester);
  }

  testWidgets('sichtbarer Text wird gemessen', (tester) async {
    expect(
      (await measure(tester, top: 40, text: const Color(0xFFDDDDDD))).passed,
      isFalse,
    );
  });

  testWidgets('weggeschnittener Text unter dem Scrollbereich nicht', (
    tester,
  ) async {
    expect((await measure(tester, top: 230)).passed, isTrue);
  });
}
