import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';
import '../../support/keyboard.dart';
import '../../support/step_flow.dart';
import '../../support/unbroken_words.dart';

/// Das Blatt für „Frage für Frage“ (P133, `docs/rebuild/p133-einrichten.md`
/// Abschnitt 2), geprüft an einem Testablauf.
void main() {
  setUpAll(loadAppFonts);

  int closed = 0;
  setUp(() => closed = 0);

  Future<void> pump(
    WidgetTester tester, {
    FlowPage first = FlowPage.wish,
    int stepCount = 3,
    Size size = const Size(390, 844),
    double textScale = 1,
    double mapTop = 104,
    bool reduceMotion = false,
    bool inScaffold = false,
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Widget? above,
    ValueChanged<double>? onHeight,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    if (reduceMotion) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final Widget flow = Stack(
      fit: StackFit.expand,
      children: <Widget>[
        StepFlow(
          first: first,
          stepCount: stepCount,
          mapTop: mapTop,
          above: above,
          onHeight: onHeight,
          onClose: () => closed++,
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: inScaffold
              // Wie in der Shell: die Tastatur kürzt den Rumpf, und die Leiste
              // unten zählt zum Rand.
              ? Scaffold(
                  extendBody: true,
                  bottomNavigationBar: const SizedBox(height: 34),
                  body: flow,
                )
              : Material(child: flow),
        ),
      ),
    );
    await tester.pump();
  }

  StepFlowState flow(WidgetTester tester) =>
      tester.state(find.byType(StepFlow));

  /// Die Fläche des Blatts.
  Rect sheet(WidgetTester tester) =>
      tester.getRect(find.byKey(StepSheet.surfaceKey));

  /// Die Zurück-Geste oder -Taste.
  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  group('Kopf', () {
    testWidgets('sagt, welche Frage dran ist', (WidgetTester tester) async {
      await pump(tester, first: FlowPage.start);
      expect(find.bySemanticsLabel('Frage 2 von 3'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Wo geht’s los?')),
        isSemantics(isHeader: true),
      );
    });

    testWidgets('E-876: eine einzelne Frage wird nicht gezählt', (
      WidgetTester tester,
    ) async {
      await pump(tester, stepCount: 1);
      expect(find.bySemanticsLabel(RegExp('^Frage ')), findsNothing);
    });

    testWidgets('auch auf Englisch', (WidgetTester tester) async {
      await pump(tester, language: AppLanguage.en);
      expect(find.bySemanticsLabel('Question 1 of 3'), findsOneWidget);
      expect(find.bySemanticsLabel('Close'), findsOneWidget);
    });

    testWidgets('Zurück fehlt, wo es keins gibt, sonst geht es zurück', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      expect(find.bySemanticsLabel('Zurück'), findsNothing);

      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Zurück'));
      await tester.pumpAndSettle();
      expect(flow(tester).page, FlowPage.wish);
      expect(closed, 0);
    });

    testWidgets('das Kreuz schließt, auch mitten im Wechsel', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Weiter'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.bySemanticsLabel('Schließen'));
      expect(closed, 1);
      await tester.pumpAndSettle();
    });

    testWidgets('die Übersicht ist keine Frage mehr', (
      WidgetTester tester,
    ) async {
      await pump(tester, first: FlowPage.overview);
      expect(find.bySemanticsLabel(RegExp('Frage')), findsNothing);
    });
  });

  group('Zurück-Geste', () {
    testWidgets('geht eine Frage zurück, bei der ersten schließt sie', (
      WidgetTester tester,
    ) async {
      await pump(tester, first: FlowPage.start);
      await goBack(tester);
      expect(flow(tester).page, FlowPage.wish);
      expect(closed, 0);

      await goBack(tester);
      expect(closed, 1);
    });
  });

  group('Listenfrage', () {
    testWidgets('ein Tipp wählt und geht weiter', (WidgetTester tester) async {
      await pump(tester, first: FlowPage.start);
      await tester.tap(find.text('Marienplatz'));
      await tester.pumpAndSettle();
      expect(flow(tester).page, FlowPage.time);
    });

    testWidgets('zweimal in 100 ms getippt: nur eine Frage weiter (F7)', (
      WidgetTester tester,
    ) async {
      // Von der Liste auf die nächste Liste: der zweite Tipp trifft eine Zeile.
      await pump(tester, first: FlowPage.start);
      final Offset at = tester.getCenter(find.text('Hier, wo ich bin'));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(flow(tester).page, FlowPage.search);
    });

    testWidgets('auch ohne Bewegung und ohne ein Bild dazwischen', (
      WidgetTester tester,
    ) async {
      await pump(tester, first: FlowPage.start, reduceMotion: true);
      final Offset at = tester.getCenter(find.text('Hier, wo ich bin'));
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(flow(tester).page, FlowPage.search);
    });

    testWidgets('danach geht es sofort weiter', (WidgetTester tester) async {
      await pump(tester, first: FlowPage.start);
      await tester.tap(find.text('Hier, wo ich bin'));
      await tester.pump(StepSheet.duration);
      await tester.pump(StepSheet.duration);
      await tester.tap(find.text('Startpunkt 0'));
      await tester.pumpAndSettle();
      expect(flow(tester).page, FlowPage.time);
    });

    testWidgets('eine gesperrte Zeile sagt es dem Vorleser und tut nichts', (
      WidgetTester tester,
    ) async {
      await pump(tester, first: FlowPage.start);
      expect(
        tester.getSemantics(find.text('Woanders')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      await tester.tap(find.text('Woanders'));
      await tester.pumpAndSettle();
      expect(flow(tester).page, FlowPage.start);
    });
  });

  testWidgets('der rote Knopf nimmt einen Doppeltipp nicht mit', (
    WidgetTester tester,
  ) async {
    // „Weiter“ und „Losgehen“ liegen an derselben Stelle.
    await pump(tester, first: FlowPage.time);
    final Offset at = tester.getCenter(find.byType(PrimaryButton));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(flow(tester).page, FlowPage.overview);
    expect(flow(tester).pressed, 1);
  });

  group('Wechsel', () {
    testWidgets('das Blatt wächst in 300 ms, Kopf und Knopf bleiben am Rand', (
      WidgetTester tester,
    ) async {
      await pump(tester, first: FlowPage.time);
      final Rect before = sheet(tester);
      await tester.tap(find.text('Weiter'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final Rect midway = sheet(tester);
      expect(
        tester.getTopLeft(find.bySemanticsLabel('Schließen')).dy - midway.top,
        lessThan(24),
      );
      expect(
        midway.bottom - tester.getBottomLeft(find.text('Losgehen')).dy,
        lessThan(60),
      );
      await tester.pump(const Duration(milliseconds: 151));
      final Rect after = sheet(tester);
      await tester.pumpAndSettle();
      expect(sheet(tester), after, reason: 'nach 300 ms ist Ruhe');
      expect(after.height, isNot(closeTo(before.height, 20)));
      expect(
        midway.height,
        inExclusiveRange(
          before.height < after.height ? before.height : after.height,
          before.height < after.height ? after.height : before.height,
        ),
      );
    });

    testWidgets('vorwärts kommt der Inhalt von rechts, zurück von links', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      final double rest = tester
          .getTopLeft(find.text('Worauf hast du Lust?'))
          .dx;

      await tester.tap(find.text('Weiter'));
      await tester.pump();
      expect(tester.getTopLeft(find.text('Wo geht’s los?')).dx, rest + 44);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Wo geht’s los?')).dx, rest);

      await tester.tap(find.bySemanticsLabel('Zurück'));
      await tester.pump();
      expect(
        tester.getTopLeft(find.text('Worauf hast du Lust?')).dx,
        rest - 44,
      );
      await tester.pumpAndSettle();
    });

    testWidgets('mit weniger Bewegung springt alles (F5)', (
      WidgetTester tester,
    ) async {
      await pump(tester, reduceMotion: true);
      final double rest = tester
          .getTopLeft(find.text('Worauf hast du Lust?'))
          .dx;
      for (final String tap in <String>['Weiter', 'Marienplatz', 'Weiter']) {
        await tester.tap(find.text(tap));
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse, reason: tap);
        final Rect now = sheet(tester);
        await tester.pump(StepSheet.duration);
        expect(sheet(tester), now, reason: tap);
      }
      expect(tester.getTopLeft(find.text('Dein Rundgang')).dx, rest);
      await tester.pumpAndSettle();
    });

    testWidgets('jede Frage beginnt oben', (WidgetTester tester) async {
      await pump(tester, size: const Size(320, 568), textScale: 2);
      await tester.drag(find.text('Highlights'), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Weiter'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Wo geht’s los?')).dy,
        greaterThan(sheet(tester).top),
      );
    });
  });

  group('Ziehen', () {
    for (final (double by, int closes) in <(double, int)>[(91, 1), (89, 0)]) {
      testWidgets('$by px nach unten', (WidgetTester tester) async {
        await pump(tester);
        final Rect before = sheet(tester);
        final TestGesture finger = await tester.startGesture(
          tester.getCenter(find.text('Worauf hast du Lust?')),
        );
        await finger.moveBy(const Offset(0, 40));
        await finger.moveBy(Offset(0, by - 40));
        await tester.pump();
        expect(sheet(tester).top, before.top + by);
        await finger.up();
        await tester.pumpAndSettle();
        expect(closed, closes);
        expect(sheet(tester), before, reason: 'federt zurück');
      });
    }

    testWidgets('auf einer Zeile begonnen zählt jeder Pixel, und sie wählt '
        'nichts', (WidgetTester tester) async {
      await pump(tester, first: FlowPage.start);
      final Rect before = sheet(tester);
      final TestGesture finger = await tester.startGesture(
        tester.getCenter(find.text('Marienplatz')),
      );
      await finger.moveBy(const Offset(0, 40));
      await finger.moveBy(const Offset(0, 51));
      await tester.pump();
      expect(sheet(tester).top, before.top + 91);
      await finger.up();
      await tester.pumpAndSettle();
      expect(closed, 1);
      expect(flow(tester).page, FlowPage.start);
    });

    testWidgets('nach oben lässt es sich nicht ziehen', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      final Rect before = sheet(tester);
      final TestGesture finger = await tester.startGesture(
        tester.getCenter(find.text('Worauf hast du Lust?')),
      );
      await finger.moveBy(const Offset(0, -60));
      await tester.pump();
      expect(sheet(tester), before);
      // Der Weg nach oben zählt nicht gegen den Weg nach unten.
      await finger.moveBy(const Offset(0, 95));
      await finger.up();
      await tester.pumpAndSettle();
      expect(closed, 1);
    });

    testWidgets('eine lange Liste rollt, statt das Blatt zu schließen', (
      WidgetTester tester,
    ) async {
      await pump(tester, size: const Size(320, 568), textScale: 2);
      await tester.drag(find.text('Geschichte'), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.drag(find.text('Architektur'), const Offset(0, 150));
      await tester.pumpAndSettle();
      expect(closed, 0);
    });
  });

  group('Platz (F2)', () {
    for (final (Size size, double free) in <(Size, double)>[
      (const Size(320, 568), 110),
      (const Size(375, 640), 110),
      (const Size(390, 700), 170),
      (const Size(390, 844), 170),
    ]) {
      testWidgets('${size.width} x ${size.height}', (
        WidgetTester tester,
      ) async {
        for (final FlowPage page in FlowPage.values) {
          await pump(tester, first: page, size: size);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: page.name);
          expectNoBrokenWords(tester);
          expect(
            sheet(tester).top - 104,
            greaterThanOrEqualTo(free),
            reason: page.name,
          );
          _expectButtonOnScreen(tester, size);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  });

  group('Schrift 3,0 auf 320 dp (F3)', () {
    testWidgets('unter der Frage ist noch eine Antwort zu sehen', (
      WidgetTester tester,
    ) async {
      await pump(tester, size: const Size(320, 568), textScale: 3);
      await tester.pumpAndSettle();
      final double end = tester.getTopLeft(find.byType(PrimaryButton)).dy;
      expect(tester.getTopLeft(find.text('Geschichte')).dy, lessThan(end - 40));
    });

    for (final Size size in <Size>[
      const Size(320, 568),
      // Geteilter Bildschirm.
      const Size(320, 300),
    ]) {
      testWidgets('${size.height} hoch', (WidgetTester tester) async {
        for (final FlowPage page in FlowPage.values) {
          await pump(tester, first: page, size: size, textScale: 3);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: page.name);
          expectNoBrokenWords(tester);
          _expectButtonOnScreen(tester, size);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  });

  testWidgets('ein Fuß, der nicht passt, rollt', (WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(320, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    bool isPressed = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Material(
            child: StepSheet(
              page: 0,
              step: 1,
              stepCount: 1,
              title: 'Titel',
              onClose: () {},
              action: Column(
                children: <Widget>[
                  const SizedBox(height: 300),
                  PrimaryButton(
                    label: 'Unten',
                    onPressed: () => isPressed = true,
                  ),
                ],
              ),
              children: const <Widget>[Text('Inhalt')],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Unten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unten'));
    expect(isPressed, isTrue);
  });

  group('Was die Karte dahinter wissen muss', () {
    testWidgets('jedes Blatt meldet einmal die Höhe, die es bekommt', (
      WidgetTester tester,
    ) async {
      final List<double> heights = <double>[];
      await pump(tester, onHeight: heights.add);
      await tester.pumpAndSettle();
      expect(heights.single, closeTo(sheet(tester).height, 0.5));

      flow(tester).go(FlowPage.time);
      await tester.pump();
      // Schon jetzt, nicht erst nach der Fahrt dorthin.
      expect(heights, hasLength(2));
      await tester.pumpAndSettle();
      expect(heights, hasLength(2));
      expect(heights.last, closeTo(sheet(tester).height, 0.5));
    });

    testWidgets('was auf der Oberkante sitzt, fährt mit', (
      WidgetTester tester,
    ) async {
      const Key above = Key('oben');
      await pump(tester, above: const SizedBox(key: above, height: 20));
      flow(tester).go(FlowPage.time);
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          tester.getRect(find.byKey(above)).bottom,
          closeTo(sheet(tester).top, 0.01),
        );
      }
    });
  });

  group('Tastatur', () {
    for (final bool inScaffold in <bool>[false, true]) {
      testWidgets(
        'das Eingabefeld bleibt zu sehen, ${inScaffold ? 'in' : 'ohne'} Shell',
        (WidgetTester tester) async {
          const Size size = Size(375, 640);
          await pump(
            tester,
            first: FlowPage.search,
            size: size,
            inScaffold: inScaffold,
          );
          await tester.ensureVisible(find.byType(TextField));
          await tester.showKeyboard(find.byType(TextField));
          await openKeyboard(tester);
          expect(tester.takeException(), isNull);
          expectAboveKeyboard(tester, find.byType(TextField));
          expect(sheet(tester).top, greaterThanOrEqualTo(0));
          expect(
            sheet(tester).top,
            lessThan(40),
            reason: 'über der Tastatur nimmt das Blatt, was da ist',
          );
        },
      );
    }
  });

  for (final ThemeData theme in <ThemeData>[
    FactTheme.light(),
    FactTheme.dark(),
  ]) {
    testWidgets('Tippflächen, Namen und Kontrast, ${theme.brightness.name}', (
      WidgetTester tester,
    ) async {
      for (final FlowPage page in FlowPage.values) {
        await pump(tester, first: page, theme: theme);
        await tester.pumpAndSettle();
        await expectMeetsGuidelines(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}

void _expectButtonOnScreen(WidgetTester tester, Size size) {
  final Finder button = find.byType(PrimaryButton);
  if (button.evaluate().isEmpty) {
    return;
  }
  final Rect at = tester.getRect(button);
  expect(at.bottom, lessThanOrEqualTo(size.height));
  expect(RendererBinding.instance.renderViews.single.size.height, size.height);
  expect(
    tester.getRect(find.byKey(StepSheet.surfaceKey)).contains(at.center),
    isTrue,
  );
}
