import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_fonts.dart';
import 'text_contrast.dart';

/// Text auf einem Verlauf wird gegen jede Farbe des Verlaufs gemessen, die
/// unter der Schrift liegt, nicht nur gegen die häufigste Farbe um den
/// Textkasten (P68, E-191).
///
/// Anlass: der Intro-Knopf der Stadtübersicht lief von `#E8380D` nach
/// `#F07A2A`. Weiß hatte am orangen Ende 2,8 : 1, die Prüfung nahm aber die
/// häufigste Farbe um den Text als Grund und ließ den Knopf durch.
void main() {
  setUpAll(loadAppFonts);

  const Color dark = Color(0xFFB82707); // Weiß darauf 6,3 : 1
  const Color light = Color(0xFFF07A2A); // Weiß darauf 2,8 : 1
  const Color passing = Color(0xFFC4410F); // Weiß darauf über 4,5 : 1

  Future<Evaluation> measure(
    WidgetTester tester, {
    required Color end,
    bool wide = false,
    bool covered = false,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Der größte Teil der Fläche ist dunkel, nur das letzte Stück läuft ins
    // helle Ende. Die häufigste Farbe um den Text ist damit das Dunkle.
    final gradient = LinearGradient(
      colors: <Color>[dark, dark, end],
      stops: const <double>[0, 0.8, 1],
    );
    const text = Text(
      'Stadt-Intro ansehen',
      textAlign: TextAlign.left,
      // Ohne `Material` erbt Text eine fette Fehlerschrift; normale Schrift
      // braucht 4,5 : 1.
      style: TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
    );
    final Widget onGradient = wide
        // Der Absatz ist so breit wie die Fläche, die Schrift steht links,
        // das helle Ende liegt rechts neben der Schrift.
        ? Container(
            width: 380,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(gradient: gradient),
            child: const SizedBox(width: double.infinity, child: text),
          )
        : Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(gradient: gradient),
            child: text,
          );
    await tester.pumpWidget(
      MaterialApp(
        home: ColoredBox(
          color: Colors.white,
          child: Align(
            alignment: Alignment.topLeft,
            child: covered
                // Der Verlauf liegt dahinter, die Schrift steht auf einer
                // deckenden dunklen Karte darüber.
                ? Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(gradient: gradient),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(8),
                        color: dark,
                        child: text,
                      ),
                    ],
                  )
                : onGradient,
          ),
        ),
      ),
    );
    return specifiedTextContrastGuideline.evaluate(tester);
  }

  testWidgets('helles Ende unter der Schrift fällt durch', (tester) async {
    final Evaluation result = await measure(tester, end: light);
    expect(result.passed, isFalse);
    expect(result.reason, contains('Verlauf'));
  });

  testWidgets('Verlauf, der überall reicht, besteht', (tester) async {
    expect((await measure(tester, end: passing)).passed, isTrue);
  });

  testWidgets('helles Ende neben der Schrift zählt nicht', (tester) async {
    expect((await measure(tester, end: light, wide: true)).passed, isTrue);
  });

  testWidgets('verdeckter Verlauf zählt nicht', (tester) async {
    expect((await measure(tester, end: light, covered: true)).passed, isTrue);
  });
}
