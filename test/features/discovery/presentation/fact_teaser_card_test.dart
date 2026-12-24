import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';

/// Die Karte zum angetippten Ballon als reines Widget, ohne Provider.
///
/// Im Aussehen von `NextFactBadge`
/// (`screen-map.jsx:2000-2054`, `tone='orange'`). Was aus einem Tipp
/// überhaupt eine Karte macht und was ihre Handlung auslöst, prüft
/// `fact_collect_overlay_test.dart`. Hier stehen Aufbau, Texte und die
/// beiden Tippflächen.
void main() {
  /// Was die Rückrufe der Karte gemeldet haben.
  final List<String> calls = <String>[];

  setUpAll(loadAppFonts);
  setUp(calls.clear);

  test('E-617: weiße Schrift ist auf jeder Stelle des Verlaufs lesbar', () {
    const LinearGradient gradient = FactTeaserPalette.gradient;
    for (int i = 0; i + 1 < gradient.colors.length; i++) {
      for (int step = 0; step <= 10; step++) {
        final Color ground = Color.lerp(
          gradient.colors[i],
          gradient.colors[i + 1],
          step / 10,
        )!;
        expect(
          contrastBetween(const Color(0xFFFFFFFF), ground),
          greaterThanOrEqualTo(readableTextContrast),
          reason: '$ground',
        );
      }
    }
  });

  Future<void> pumpCard(
    WidgetTester tester, {
    String line = 'Was hier passiert ist, erfährst du erst vor Ort.',
    String cta = '320 m · Weg zeigen',
    int coins = 50,
    String categoryName = 'Historisch',
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Positioned(
              left: FactTeaserCard.horizontalInset,
              right: FactTeaserCard.horizontalInset,
              bottom: 20,
              child: FactTeaserCard(
                style: factCategoryStylesByKey['hist']!,
                categoryName: categoryName,
                coins: coins,
                coinsLabel: 'Coins',
                line: line,
                cta: cta,
                collapseLabel: 'Karte einklappen',
                onOpen: () => calls.add('open'),
                onCollapse: () => calls.add('collapse'),
              ),
            ),
          ],
        ),
      ),
    );
    // Über die Einblendung hinweg, sonst steht die Karte auf Deckkraft 0 und
    // ein Tipp ginge daneben.
    await tester.pump(FactTeaserCard.fadeIn);
  }

  group('Was auf der Karte steht, `NextFactBadge`', () {
    testWidgets('Kopfzeile: Zeichen und Kategorie in Großbuchstaben, rechts '
        'die Münzen', (tester) async {
      await pumpCard(tester);

      // Das Zeichen kommt aus der Kategorietabelle und steht hier nicht als
      // abgeschriebene Zeichenkette: sonst prüfte der Test die Tabelle gegen
      // sich selbst. `textTransform: 'uppercase'` am Element (`:2018`).
      expect(find.text('HISTORISCH'), findsOneWidget);
      expect(
        findSymbol(factCategoryStylesByKey['hist']!.symbol),
        findsNWidgets(2),
      );
      // `{points} 🪙` (`:2023`), die Zahl kommt herein, die Münze ist gemalt.
      expect(find.text('50'), findsOneWidget);
      expect(find.byType(AppCoin), findsOneWidget);
      // Gesprochen wird das Wort, das die Münze nur zeigt.
      expect(find.bySemanticsLabel(RegExp('50 Coins')), findsOneWidget);
    });

    testWidgets('die Münzzahl ist die übergebene und keine feste', (
      tester,
    ) async {
      await pumpCard(tester, coins: 12);

      expect(find.text('12'), findsOneWidget);
      expect(find.text('50'), findsNothing);
    });

    testWidgets('kein „ד mehr, stattdessen der Pfeil zum Einklappen', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpCard(tester);

      expect(find.text('×'), findsNothing);
      expect(find.bySemanticsLabel('Karte einklappen'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('Ballonkopf 40 × 40 mit dem Zeichen der Kategorie', (
      tester,
    ) async {
      await pumpCard(tester);

      // Das Zeichen steht zweimal: in der Kopfzeile als Teil des Labels und
      // allein im Ballonkopf.
      final Finder head = find.byKey(FactTeaserCard.balloonHeadKey);
      expect(tester.getSize(head), const Size(40, 40));
      expect(
        find.descendant(
          of: head,
          matching: findSymbol(factCategoryStylesByKey['hist']!.symbol),
        ),
        findsOneWidget,
      );
    });

    testWidgets('die Handlung steht in Großbuchstaben in der Pille', (
      tester,
    ) async {
      await pumpCard(tester);

      // Der Text groß wie in der Quelle, die Einheit nicht: „M“ sind keine
      // Meter (E-337).
      expect(find.text('320 m · WEG ZEIGEN'), findsOneWidget);
      expect(factTeaserUpperCase('1.2 km · Show way'), '1.2 km · SHOW WAY');
      expect(factTeaserUpperCase('für 2 Münzen'), 'FÜR 2 MÜNZEN');
    });

    testWidgets('die Zeile hat höchstens zwei Zeilen und endet mit …', (
      tester,
    ) async {
      // `WebkitLineClamp: 2` (`:2045`). Begrenzt, sonst wächst die Karte in
      // die Höhe und schiebt sich über die Tab-Leiste.
      await pumpCard(
        tester,
        line:
            'Ein sehr langer Anreißer, der auf keinen Fall in eine Zeile '
            'passt und deshalb nach zwei Zeilen abgeschnitten werden muss, '
            'weil sonst die Karte wächst',
      );

      final Text line = tester.widget<Text>(find.textContaining('sehr lang'));
      expect(line.maxLines, 2);
      expect(line.overflow, TextOverflow.ellipsis);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bei großer Schrift steht der ganze Satz da (E-349)', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320 * 3, 800 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpCard(
        tester,
        line: 'Hier stand einmal ein Tor, durch das niemand gehen durfte.',
      );
      expect(
        tester
            .renderObject<RenderParagraph>(find.textContaining('Hier stand'))
            .didExceedMaxLines,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    });

    for (final String category in <String>[
      'Historisch',
      'Persönlichkeit',
      'Kunst & Kultur',
    ]) {
      testWidgets('die Kategorie „$category“ wird nicht gekürzt (E-373)', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(320, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpCard(tester, categoryName: category);

        final Finder label = find.textContaining(category.toUpperCase());
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
        // Kleiner, aber nicht unter 11 Pixel.
        final Rect drawn = tester.getRect(label);
        final double shrink = drawn.height / tester.getSize(label).height;
        expect(22 * shrink, greaterThanOrEqualTo(11));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('bei Schrift 2.0 auf 320 Pixeln läuft nichts über', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320 * 3, 640 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpCard(
        tester,
        cta: '1.2 km · Weg zeigen',
        line:
            'Was hier passiert ist, erfährst du erst vor Ort, und zwar '
            'ausführlich.',
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('Die Handlung bei großer Schrift (P120)', () {
    Future<RenderParagraph> pumpPill(
      WidgetTester tester, {
      required String cta,
      required double width,
      required double scale,
    }) async {
      tester.view
        ..physicalSize = Size(width, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpCard(tester, cta: cta);
      return tester.renderObject(find.text(factTeaserUpperCase(cta)));
    }

    for (final AppLanguage language in AppLanguage.values) {
      final AppStrings strings = AppStrings.of(language);
      final String show = strings.text('tour.cta.showWay');
      for (final String cta in <String>[
        '263 m · $show',
        '12.4 km · $show',
        strings.text('map.cta.hideWay'),
        strings.text('map.cta.backToMe'),
        strings.text('map.nfb.collect'),
        strings.text('map.nfb.openFact'),
      ]) {
        for (final double width in <double>[320, 390]) {
          for (final double scale in <double>[2, 2.3]) {
            testWidgets('„$cta“ steht ganz da, $width breit, Schrift $scale', (
              tester,
            ) async {
              final RenderParagraph text = await pumpPill(
                tester,
                cta: cta,
                width: width,
                scale: scale,
              );
              expect(text.didExceedMaxLines, isFalse);
              expect(
                text.getMinIntrinsicWidth(double.infinity),
                lessThanOrEqualTo(text.size.width),
              );
              expect(text.textScaler.scale(11), moreOrLessEquals(11 * scale));
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }

    testWidgets('bei normaler Schrift bleibt sie einzeilig', (tester) async {
      final RenderParagraph text = await pumpPill(
        tester,
        cta: '12.4 km · Weg zeigen',
        width: 320,
        scale: 1,
      );
      expect(text.size.height, lessThan(20));
    });
  });

  group('Die Tippflächen', () {
    testWidgets('ein Tipp irgendwo auf die Karte ist die Handlung', (
      tester,
    ) async {
      // `onClick={onOpen}` am äußeren `div` (`:2010`): **die ganze Karte**
      // ist die Tippfläche, auch die Zeile und die Kopfzeile.
      await pumpCard(tester);

      await tester.tap(find.textContaining('erfährst du'));
      await tester.pump();
      await tester.tap(find.textContaining('HISTORISCH'));
      await tester.pump();
      await tester.tap(find.text('320 m · WEG ZEIGEN'));
      await tester.pump();

      expect(calls, <String>['open', 'open', 'open']);
    });

    testWidgets('der Pfeil klappt ein und löst die Handlung nicht aus', (
      tester,
    ) async {
      // `e.stopPropagation()` am Knopf (`:2028`).
      await pumpCard(tester);

      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump();

      expect(calls, <String>['collapse']);
    });

    testWidgets('die Fläche des Pfeils ist 44 × 44 und reicht über den '
        'Pfeil hinaus', (tester) async {
      // `width:44, height:44` mit negativem Rand (`:2030`): die Tippfläche
      // ragt unsichtbar über den Rand der Kopfzeile.
      await pumpCard(tester);

      final Finder target = find.byKey(FactTeaserCard.collapseTargetKey);
      expect(tester.getSize(target), const Size(44, 44));
      final Rect box = tester.getRect(target);
      await tester.tapAt(Offset(box.left + 3, box.bottom - 3));
      await tester.pump();

      expect(calls, <String>['collapse']);
    });

    testWidgets('es gibt genau zwei Gesten-Empfänger: Karte und Pfeil', (
      tester,
    ) async {
      // **Die Vor-Ort-Regel lebt weiter.** Die Karte öffnet nie das
      // Fakt-Blatt; ihre Handlung zeigt den Weg oder sammelt. Ein dritter
      // Empfänger wäre der naheliegende Einstieg in die Akte, und den darf
      // es hier nicht geben.
      await pumpCard(tester);

      expect(
        find.descendant(
          of: find.byType(FactTeaserCard),
          matching: find.byType(GestureDetector),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('ohne Einklappen kein Pfeil und nur die Karte als Empfänger', (
      tester,
    ) async {
      // P27c: `onCollapse={near ? null : …}` (`:6000`), und `NextFactBadge`
      // zeichnet den Pfeil nur mit `onCollapse` (`:2028`). Im Sammelradius
      // lässt sich die Karte nicht wegklappen.
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: FactTeaserCard(
              style: factCategoryStylesByKey['hist']!,
              categoryName: 'Historisch',
              coins: 50,
              coinsLabel: 'Coins',
              line: 'Du bist da',
              cta: 'Einsammeln',
              collapseLabel: 'Karte einklappen',
              onOpen: () => calls.add('open'),
            ),
          ),
        ),
      );
      await tester.pump(FactTeaserCard.fadeIn);

      expect(find.byKey(FactTeaserCard.collapseTargetKey), findsNothing);
      expect(find.bySemanticsLabel('Karte einklappen'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FactTeaserCard),
          matching: find.byType(GestureDetector),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('Die größte Höhe (E-547)', () {
    const String line =
        'Warum hängt am Rathaus ein Drache, der alle krank machte?';

    Future<void> pumpCapped(
      WidgetTester tester, {
      required double scale,
      double maxHeight = 204,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Center(
              child: SizedBox(
                width: 300,
                child: FactTeaserCard(
                  style: factCategoryStylesByKey['hist']!,
                  categoryName: 'Historisch',
                  coins: 50,
                  coinsLabel: 'Coins',
                  line: line,
                  cta: 'Zurück zu mir',
                  wayLength: '1,2 km Luftlinie',
                  collapseLabel: 'Karte einklappen',
                  maxHeight: maxHeight,
                  onOpen: () => calls.add('open'),
                  onCollapse: () => calls.add('collapse'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(FactTeaserCard.fadeIn);
    }

    testWidgets('bei Schrift 3 bleibt sie darunter, die Handlung steht da, '
        'der Text lässt sich schieben und vorlesen', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpCapped(tester, scale: 3);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(FactTeaserCard)).height, 204);
      final Finder action = find.text('ZURÜCK ZU MIR');
      final Rect card = tester.getRect(find.byType(FactTeaserCard));
      expect(tester.getRect(action).bottom, lessThan(card.bottom));
      expect(tester.getRect(action).top, greaterThan(card.top));

      expect(find.bySemanticsLabel(RegExp('Rathaus')), findsOneWidget);
      expect(find.bySemanticsLabel('Karte einklappen'), findsOneWidget);
      final SemanticsNode button = tester.getSemantics(action);
      expect(button.label, contains('ZURÜCK ZU MIR'));
      expect(button.flagsCollection.isButton, isTrue);
      expect(button.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

      await tester.tap(action);
      expect(calls, <String>['open']);
      handle.dispose();
    });

    testWidgets('bei gewohnter Schrift ändert sie nichts', (tester) async {
      await pumpCapped(tester, scale: 1);
      expect(find.byType(Scrollable), findsNothing);
      final double capped = tester.getSize(find.byType(FactTeaserCard)).height;
      await pumpCapped(tester, scale: 1, maxHeight: double.infinity);
      expect(tester.getSize(find.byType(FactTeaserCard)).height, capped);
    });
  });

  group('Die Einblendung', () {
    Widget cardWith(
      FactTeaserEntrance entrance, {
      bool reducedMotion = false,
    }) => MaterialApp(
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reducedMotion),
          child: Center(
            child: FactTeaserCard(
              style: factCategoryStylesByKey['hist']!,
              categoryName: 'Historisch',
              coins: 50,
              coinsLabel: 'Coins',
              line: 'Zeile',
              cta: 'Weg zeigen',
              collapseLabel: 'Karte einklappen',
              entrance: entrance,
              onOpen: () {},
              onCollapse: () {},
            ),
          ),
        ),
      ),
    );

    testWidgets('nach dem Aufklappen: `nfbCardIn`, 14 Pixel und 0,96', (
      tester,
    ) async {
      // `from { transform: translateY(14px) scale(0.96); opacity: 0 }`,
      // `0.28s`, `index.html:83` und `screen-map.jsx:5991`.
      await tester.pumpWidget(cardWith(FactTeaserEntrance.expand));

      final Finder transform = find.byKey(FactTeaserCard.entranceKey);
      final Matrix4 start = tester.widget<Transform>(transform).transform;
      expect(start.getTranslation().y, greaterThan(13));
      expect(start.entry(0, 0), closeTo(0.96, 0.001));

      await tester.pump(FactTeaserCard.expandIn);
      final Matrix4 end = tester.widget<Transform>(transform).transform;
      expect(end.getTranslation().y, closeTo(0, 0.001));
      expect(end.entry(0, 0), closeTo(1, 0.001));
      expect(FactTeaserCard.expandIn, const Duration(milliseconds: 280));
    });

    testWidgets('mit reduzierter Bewegung steht sie sofort', (tester) async {
      // `@media (prefers-reduced-motion: reduce) { .nfb-anim { animation:
      // none } }`, `index.html:84`.
      await tester.pumpWidget(
        cardWith(FactTeaserEntrance.expand, reducedMotion: true),
      );

      expect(find.byKey(FactTeaserCard.entranceKey), findsNothing);
      expect(
        find.ancestor(of: find.text('Zeile'), matching: find.byType(Opacity)),
        findsNothing,
      );
    });
  });

  for (final double width in const <double>[320, 390]) {
    for (final double scale in const <double>[1, 2.3]) {
      testWidgets('E-617: bei $width und $scale liegt kein Text auf dem '
          'Lichtfleck, und alle Schrift ist reinweiß', (
        WidgetTester tester,
      ) async {
        tester.view
          ..physicalSize = Size(width, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await pumpCard(tester);

        final Finder glow = find.byKey(FactTeaserCard.glowKey);
        final Finder words = find.byType(RichText);
        expect(words, findsAtLeastNWidgets(3));
        for (final Element element in words.evaluate()) {
          final RichText text = element.widget as RichText;
          if (!RegExp(
            r'\p{L}|\d',
            unicode: true,
          ).hasMatch(text.text.toPlainText())) {
            continue;
          }
          expect(text.text.style!.color, const Color(0xFFFFFFFF));
          if (glow.evaluate().isEmpty) continue;
          final RenderBox box = element.renderObject! as RenderBox;
          expect(
            (box.localToGlobal(Offset.zero) & box.size).overlaps(
              // Nach 70 % des Halbmessers ist er durchsichtig.
              tester.getRect(glow).deflate(16),
            ),
            isFalse,
            reason: text.text.toPlainText(),
          );
        }
      });
    }
  }
}
