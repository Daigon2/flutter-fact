import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_sheet.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_then_and_now.dart';
import '../../../support/picture_puzzle_app.dart';
import '../../../support/picture_puzzle_server.dart';
import '../../../support/unbroken_words.dart';

/// Rätsel, bei denen man die richtige Stelle im Bild antippt (F5, R4 bis R8 in
/// `docs/rebuild/nv1-fotos-faelle.md`). R1 bis R3 stehen in
/// `picture_point_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  late PicturePuzzleServer server;
  late ValueNotifier<bool> open;
  setUp(() => open = ValueNotifier<bool>(true));

  PicturePuzzleServer serving({
    String question = 'Welches Dach gab es 1890 noch nicht?',
    String languageCode = 'de',
    bool solvableWithoutPicture = true,
  }) => server = PicturePuzzleServer(<ServedPuzzle>[
    ServedPuzzle(
      Puzzle(
        id: 'p1',
        versionId: 'v1',
        languageCode: languageCode,
        question: question,
        type: 'hotspot',
        asksForSpot: true,
        choices: <PuzzleChoice>[
          for (final (int i, String name) in <String>[
            'ganz links',
            'zweites von links',
            'zweites von rechts',
            'ganz rechts',
            'keins davon',
          ].indexed)
            PuzzleChoice(id: 's$i', label: name),
        ],
        image: puzzleImage(solvableWithoutPicture: solvableWithoutPicture),
      ),
      solution: 's1',
      explanation: 'Das zweite Haus wurde 1905 aufgestockt.',
      // Rechts oben, gut zu unterscheiden von der Mitte.
      region: const <List<ImagePoint>>[
        <ImagePoint>[
          ImagePoint(700, 200),
          ImagePoint(900, 200),
          ImagePoint(900, 400),
          ImagePoint(700, 400),
        ],
      ],
      margin: 20,
    ),
  ]);

  final Finder submit = find.byKey(PuzzleView.submitKey);
  final Finder ring = find.byKey(PuzzlePicture.ringKey);
  final Finder solution = find.byKey(PuzzlePicture.solutionKey);
  final Finder toList = find.byKey(PuzzleView.listKey);
  final Finder toPicture = find.byKey(PuzzleView.pictureKey);
  final Finder option = find.byKey(PuzzleAnswerInput.optionKey('s1'));

  Future<PictureServer> pump(
    WidgetTester tester, {
    String? account = 'anna',
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    Set<String> failing = const <String>{},
  }) => pumpPicturePuzzle(
    tester,
    server: server,
    account: account,
    language: language,
    theme: theme,
    size: size,
    textScale: textScale,
    failing: failing,
    body: ValueListenableBuilder<bool>(
      valueListenable: open,
      builder: (_, bool isOpen, _) => !isOpen
          ? const Text('zu')
          : PuzzleView(
              factId: 7,
              puzzleId: 'p1',
              number: 1,
              onClose: () {},
              onSignIn: () {},
              outcome: (_, {required bool solved}) =>
                  Text(solved ? 'Ausgang: gelöst' : 'Ausgang: gesperrt'),
            ),
    ),
  );

  Future<void> reopen(WidgetTester tester) async {
    open.value = false;
    await tester.pump();
    expect(find.text('zu'), findsOneWidget);
    open.value = true;
    await settlePictures(tester);
  }

  Future<void> press(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
  }

  /// Der Bildschirmpunkt der Stelle [x], [y], solange nicht gezoomt ist.
  Offset spot(WidgetTester tester, int x, int y) {
    final Rect picture = tester.getRect(find.byKey(PuzzlePicture.imageKey));
    return picture.topLeft +
        Offset(picture.width * x / 1000, picture.height * y / 1000);
  }

  Future<void> pick(WidgetTester tester, int x, int y) async {
    await tester.ensureVisible(find.byKey(PuzzlePicture.areaKey));
    await tester.pump();
    await tester.tapAt(spot(tester, x, y));
    await tester.pump();
  }

  void useScreenReader(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  double zoom(WidgetTester tester) => tester
      .widget<InteractiveViewer>(find.byType(InteractiveViewer))
      .transformationController!
      .value
      .getMaxScaleOnAxis();

  Offset shift(WidgetTester tester) {
    final v = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getTranslation();
    return Offset(v.x, v.y);
  }

  double scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(PuzzleSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  testWithPictures('antippen, versetzen, bestätigen', (tester) async {
    serving();
    await pump(tester);
    expect(find.text('Finde die Stelle'), findsOneWidget);
    expect(find.textContaining('Tippe auf die Stelle'), findsOneWidget);
    expect(find.text('Hier ist es'), findsOneWidget);
    expect(find.byKey(PuzzleAnswerInput.fieldKey), findsNothing);

    // Ohne Stelle ruht der Knopf.
    await press(tester, submit);
    expect(server.received, isEmpty);

    await pick(tester, 200, 300);
    await pick(tester, 800, 300);
    expect(ring, findsOneWidget);
    expect(
      (tester.getCenter(ring) - spot(tester, 800, 300)).distance,
      lessThan(1),
    );
    expect(server.received, isEmpty);
    await press(tester, submit);
    expect(server.received.single.answer, '800;300');
    expect(find.textContaining('Richtig!'), findsOneWidget);
  });

  testWithPictures('neben dem Bild passiert nichts', (tester) async {
    serving();
    await pump(tester);
    final Rect area = tester.getRect(find.byKey(PuzzlePicture.areaKey));
    final Rect picture = tester.getRect(find.byKey(PuzzlePicture.imageKey));
    expect(picture.top - area.top, greaterThan(10));
    await tester.tapAt(area.topCenter + const Offset(0, 5));
    await tester.pump();
    expect(ring, findsNothing);
  });

  group('R4: tippen oder schieben', () {
    Future<void> move(WidgetTester tester, Offset by, {int steps = 6}) async {
      final TestGesture finger = await tester.startGesture(
        spot(tester, 500, 500),
      );
      for (int i = 0; i < steps; i++) {
        await finger.moveBy(by / steps.toDouble());
      }
      await finger.up();
      await tester.pumpAndSettle();
    }

    testWithPictures('17 setzt den Ring, 18 nicht, mehr schiebt', (
      tester,
    ) async {
      serving();
      await pump(tester);
      await press(tester, find.byTooltip('Vergrößern'));
      await tester.pumpAndSettle();
      expect(zoom(tester), closeTo(2, 0.01));
      final Offset before = shift(tester);

      await move(tester, const Offset(18, 0));
      expect(ring, findsNothing);
      await move(tester, const Offset(17, 0));
      expect(ring, findsOneWidget);
      expect(shift(tester), before);

      final Offset place = tester.getCenter(ring);
      final double page = scrolled(tester);
      await move(tester, const Offset(0, -60));
      expect(shift(tester).dy, lessThan(before.dy));
      expect(scrolled(tester), page);
      // Der Ring bleibt an seiner Stelle im Bild.
      expect(
        (tester.getCenter(ring) - place).dy,
        closeTo(shift(tester).dy - before.dy, 0.5),
      );
    });

    testWithPictures('ohne Zoom scrollt der Finger die Seite', (tester) async {
      serving();
      await pump(tester, size: const Size(390, 600));
      await move(tester, const Offset(0, -120));
      expect(scrolled(tester), greaterThan(50));
      expect(ring, findsNothing);
    });

    testWithPictures('zwei Finger setzen nichts', (tester) async {
      serving();
      await pump(tester);
      final Offset middle = spot(tester, 500, 500);
      final TestGesture one = await tester.startGesture(middle, pointer: 1);
      final TestGesture two = await tester.startGesture(
        middle + const Offset(40, 0),
        pointer: 2,
      );
      await two.up();
      await one.up();
      await tester.pumpAndSettle();
      expect(ring, findsNothing);
    });

    testWithPictures('gezoomt trifft der Finger dieselbe Stelle, der Ring '
        'bleibt gleich groß', (tester) async {
      serving();
      await pump(tester);
      await pick(tester, 800, 300);
      final Size size = tester.getSize(ring);
      await press(tester, find.byTooltip('Vergrößern'));
      await tester.pumpAndSettle();
      expect(tester.getSize(ring), size);

      // Die Mitte bleibt beim Zoomen, wo sie ist.
      final Rect area = tester.getRect(find.byKey(PuzzlePicture.areaKey));
      await tester.tapAt(area.center);
      await tester.pump();
      await press(tester, submit);
      expect(server.received.single.answer, '500;500');
    });
  });

  testWithPictures('I4: nicht bestätigt, geschlossen, geöffnet: nichts da', (
    tester,
  ) async {
    serving();
    await pump(tester);
    await pick(tester, 800, 300);
    await reopen(tester);
    expect(ring, findsNothing);
    expect(server.countedAttempts, 0);
    await press(tester, submit);
    expect(server.received, isEmpty);
  });

  testWithPictures('I3: gesendet, abgerissen, geschlossen: „Hier ist es“ '
      'schickt dieselbe Antwort', (tester) async {
    serving();
    await pump(tester);
    await pick(tester, 200, 300);
    server.losesNextReply = true;
    await press(tester, submit);
    expect(find.textContaining('auf „Hier ist es“'), findsOneWidget);
    expect(ring, findsOneWidget);

    await reopen(tester);
    expect(ring, findsOneWidget);
    await press(tester, submit);
    expect(server.received, hasLength(2));
    expect(server.received.first, server.received.last);
    expect(server.countedAttempts, 1);
    // Eine falsche Stelle bleibt nicht stehen.
    expect(ring, findsNothing);
  });

  testWithPictures('nach einem Abriss gilt der alte Satz nicht für eine neue '
      'Stelle', (tester) async {
    serving();
    await pump(tester);
    await pick(tester, 200, 300);
    server.offline = true;
    await press(tester, submit);
    expect(find.textContaining('Keine Antwort vom Server'), findsOneWidget);
    await pick(tester, 800, 300);
    expect(find.textContaining('Keine Antwort vom Server'), findsNothing);
  });

  group('der Weg über die Liste', () {
    testWithPictures('R5: falsch heißt gesperrt, Tippen ist weg', (
      tester,
    ) async {
      serving();
      await pump(tester);
      await press(tester, toList);
      expect(find.textContaining('nur einen Versuch'), findsOneWidget);
      expect(find.textContaining('Tippe auf die Stelle'), findsNothing);
      // In der Liste setzt ein Finger auf dem Bild keinen Ring.
      await pick(tester, 800, 300);
      expect(ring, findsNothing);

      await press(tester, find.byKey(PuzzleAnswerInput.optionKey('s3')));
      await press(tester, submit);
      expect(server.received.single.answer, 's3');
      expect(find.text('Ausgang: gesperrt'), findsOneWidget);
      expect(toPicture, findsNothing);
      await reopen(tester);
      expect(submit, findsNothing);
      expect(toPicture, findsNothing);
    });

    testWithPictures('richtig aus der Liste zeigt auch die Stelle', (
      tester,
    ) async {
      serving();
      await pump(tester);
      await press(tester, toList);
      await press(tester, option);
      await press(tester, submit);
      expect(solution, findsOneWidget);
    });

    testWithPictures('wer wechselt, nimmt keine Wahl mit', (tester) async {
      serving();
      await pump(tester);
      await pick(tester, 800, 300);
      await press(tester, toList);
      expect(ring, findsNothing);
      await press(tester, submit);
      await press(tester, option);
      await press(tester, toPicture);
      await press(tester, submit);
      expect(server.received, isEmpty);
    });

    testWithPictures('R6: nach einem falschen Tipp gibt es nur noch das Bild', (
      tester,
    ) async {
      serving();
      await pump(tester);
      await pick(tester, 200, 300);
      await press(tester, submit);
      expect(find.textContaining('noch einen Versuch'), findsOneWidget);
      expect(toList, findsNothing);
      expect(
        find.textContaining('Die Liste gibt es erst nach 24 Stunden'),
        findsOneWidget,
      );
      expect(ring, findsNothing);

      await pick(tester, 100, 900);
      await press(tester, submit);
      expect(server.countedAttempts, 2);
      expect(find.text('Ausgang: gesperrt'), findsOneWidget);
    });

    testWithPictures('nach 24 Stunden ist die Liste wieder da', (tester) async {
      serving();
      await pump(tester);
      await pick(tester, 200, 300);
      await press(tester, submit);
      server.now = server.now.add(const Duration(hours: 24, seconds: 1));
      await reopen(tester);
      expect(toList, findsOneWidget);
    });
  });

  testWithPictures('R7: gelöst zeigt Stelle und Erklärung, nicht nur Farbe', (
    tester,
  ) async {
    serving();
    await pump(tester);
    expect(solution, findsNothing);
    await pick(tester, 690, 300);
    await press(tester, submit);
    expect(find.textContaining('+10 Coins'), findsOneWidget);
    expect(solution, findsOneWidget);
    expect(find.byKey(PuzzlePicture.checkKey), findsOneWidget);
    expect(find.text('Die gesuchte Stelle ist umrandet.'), findsOneWidget);
    expect(
      find.text('Das zweite Haus wurde 1905 aufgestockt.'),
      findsOneWidget,
    );
    // Danach ist nichts mehr zu wählen.
    await pick(tester, 200, 300);
    expect(ring, findsNothing);

    // Beim nächsten Start weiß der Server nur noch, dass es gelöst ist.
    await pump(tester);
    expect(find.textContaining('schon gelöst'), findsOneWidget);
    expect(solution, findsNothing);
    expect(find.text('Die gesuchte Stelle ist umrandet.'), findsNothing);
  });

  testWithPictures('R8: auf einem anderen Gerät schon getippt', (tester) async {
    serving().answerElsewhere('v1', '10;10');
    await pump(tester);
    await press(tester, toList);
    await press(tester, option);
    await press(tester, submit);
    expect(server.countedAttempts, 1);
    expect(find.textContaining('schon auf das Bild getippt'), findsOneWidget);
    expect(find.text('Hier ist es'), findsOneWidget);
    expect(toList, findsNothing);
    expect(option, findsNothing);

    await pick(tester, 800, 300);
    await press(tester, submit);
    expect(find.textContaining('Richtig!'), findsOneWidget);
  });

  testWithPictures('R8: auf einem anderen Gerät schon die Liste verbraucht', (
    tester,
  ) async {
    serving();
    await pump(tester);
    server.answerElsewhere('v1', 's0');
    await pick(tester, 800, 300);
    await press(tester, submit);
    expect(server.countedAttempts, 1);
    expect(find.text('Ausgang: gesperrt'), findsOneWidget);
  });

  testWithPictures('ohne Bild lässt sich nichts antippen, auch nicht blind', (
    tester,
  ) async {
    serving();
    final PictureServer pictures = await pump(
      tester,
      failing: <String>{'damals'},
    );
    await tester.tap(find.byKey(PuzzlePicture.areaKey), warnIfMissed: false);
    await tester.pump();
    expect(ring, findsNothing);
    pictures.failing.clear();
    await press(tester, find.text('Nochmal'));
    await settlePictures(tester);
    await pick(tester, 800, 300);
    await press(tester, submit);
    expect(find.textContaining('Richtig!'), findsOneWidget);
  });

  group('mit Bildschirmleser', () {
    testWithPictures('kommt gleich die Liste, und sie ist lösbar', (
      tester,
    ) async {
      useScreenReader(tester);
      serving();
      await pump(tester);
      expect(option, findsOneWidget);
      expect(find.text('Antworten'), findsOneWidget);
      expect(find.textContaining('Tippe auf die Stelle'), findsNothing);
      expect(toPicture, findsOneWidget);
      await press(tester, option);
      await press(tester, submit);
      expect(find.textContaining('Richtig!'), findsOneWidget);
    });

    testWithPictures('hört man, wenn es ohne das Bild nicht geht', (
      tester,
    ) async {
      useScreenReader(tester);
      final SemanticsHandle semantics = tester.ensureSemantics();
      serving(solvableWithoutPicture: false);
      await pump(tester);
      expect(
        find.bySemanticsLabel(RegExp('nur lösen, wenn man das Bild sieht')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  testWithPictures('ein Gast kann schauen, aber nicht antippen', (
    tester,
  ) async {
    serving();
    await pump(tester, account: null);
    await pick(tester, 800, 300);
    expect(ring, findsNothing);
    expect(toList, findsNothing);
    expect(find.byKey(PuzzleView.signInKey), findsOneWidget);
  });

  testWithPictures('320 breit, Schrift 3.0: beide Wege', (tester) async {
    serving(question: 'Welches Dach gab es damals noch nicht? ' * 8);
    await pump(tester, size: const Size(320, 568), textScale: 3);
    // Zeilenweise durchgescrollt. Was die Kopfzeile gerade anschneidet, sähe
    // für die Prüfung wie eine zu kleine Tippfläche aus.
    Future<void> check() async {
      for (final Finder target in <Finder>[submit, toList, toPicture]) {
        if (target.evaluate().isNotEmpty) {
          await tester.ensureVisible(target);
          await tester.pump();
          expect(tester.getSize(target).height, greaterThanOrEqualTo(48));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
      }
    }

    expect(tester.takeException(), isNull);
    // Das ganze Bild passt unter die Kopfzeile, sonst sucht man in einem
    // Ausschnitt.
    expect(
      568 - tester.getRect(find.byKey(PuzzleSheet.headerKey)).bottom,
      greaterThan(tester.getSize(find.byKey(PuzzlePicture.areaKey)).height),
    );
    expectNoBrokenWords(tester);
    await check();
    await press(tester, toList);
    expectNoBrokenWords(tester);
    await check();
    await press(tester, toPicture);
    await pick(tester, 200, 300);
    await press(tester, submit);
    expectNoBrokenWords(tester);
    await check();
    await pick(tester, 800, 300);
    await press(tester, submit);
    expect(find.textContaining('Richtig!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expectNoBrokenWords(tester);
  });

  testWithPictures('hell und dunkel sind lesbar', (tester) async {
    for (final ThemeData theme in <ThemeData>[
      FactTheme.light(),
      FactTheme.dark(),
    ]) {
      serving();
      await pump(tester, theme: theme);
      await pick(tester, 200, 300);
      await expectMeetsGuidelines(tester);
      await press(tester, submit);
      await expectMeetsGuidelines(tester);
      await pick(tester, 800, 300);
      await press(tester, submit);
      await expectMeetsGuidelines(tester);
    }
  });

  testWithPictures('auf Englisch', (tester) async {
    serving(languageCode: 'en', question: 'Which roof is newer?');
    await pump(tester, language: AppLanguage.en);
    expect(find.text('Find the spot'), findsOneWidget);
    expect(find.textContaining('Tap the spot'), findsOneWidget);
    expect(find.text('It’s here'), findsOneWidget);
    await press(tester, toList);
    expect(find.textContaining('one try with the list'), findsOneWidget);
    await press(tester, toPicture);
    await pick(tester, 200, 300);
    await press(tester, submit);
    expect(find.textContaining('You’ve already tapped'), findsOneWidget);
    await pick(tester, 800, 300);
    await press(tester, submit);
    expect(find.text('The spot is outlined.'), findsOneWidget);
  });
}
