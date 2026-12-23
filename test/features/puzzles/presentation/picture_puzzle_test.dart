import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_sheet.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/fact_puzzle_section.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_then_and_now.dart';
import '../../../support/picture_puzzle_server.dart';
import '../../../support/unbroken_words.dart';

/// Rätsel mit einem Bild über der Frage (F4, I1 bis I9 in
/// `docs/rebuild/nv1-fotos-faelle.md`).
void main() {
  setUpAll(loadAppFonts);

  late PicturePuzzleServer server;
  late PictureServer pictures;
  late String? account;
  setUp(() => account = 'anna');

  Puzzle puzzle({
    String versionId = 'v1',
    String question = 'Was hat sich seit 1890 verändert?',
    String type = 'zeitreise',
    List<PuzzleChoice> choices = const <PuzzleChoice>[
      PuzzleChoice(id: 'c1', label: 'Das Dach'),
      PuzzleChoice(id: 'c2', label: 'Der Brunnen'),
    ],
    PuzzleImage? image,
    String languageCode = 'de',
  }) => Puzzle(
    id: 'p1',
    versionId: versionId,
    languageCode: languageCode,
    question: question,
    type: type,
    choices: choices,
    image: image ?? puzzleImage(),
  );

  PicturePuzzleServer serving(Puzzle puzzle, {String solution = 'c2'}) =>
      server = PicturePuzzleServer(<ServedPuzzle>[
        ServedPuzzle(
          puzzle,
          solution: solution,
          explanation: 'Der Brunnen kam 1912 dazu.',
        ),
      ]);

  final Finder submit = find.byKey(PuzzleView.submitKey);
  final Finder message = find.byKey(PuzzleView.messageKey);

  Future<void> pump(
    WidgetTester tester, {
    Widget? body,
    bool switchedOn = true,
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    Set<String> failing = const <String>{},
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    pictures = await PictureServer.start(tester);
    pictures.failing.addAll(failing);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body:
                body ??
                PuzzleView(
                  factId: 7,
                  puzzleId: 'p1',
                  number: 1,
                  onClose: () {},
                  onSignIn: () {},
                  outcome: (_, {required bool solved}) =>
                      Text(solved ? 'Ausgang: gelöst' : 'Ausgang: gesperrt'),
                ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        // Ein neuer Aufruf ist ein neuer Start der App.
        key: UniqueKey(),
        overrides: [
          puzzleRepositoryProvider.overrideWithValue(server),
          if (switchedOn)
            picturePuzzleRepositoryProvider.overrideWithValue(server),
          progressRepositoryProvider.overrideWithValue(const _Progress()),
          progressionAccountProvider.overrideWith((ref) => account),
          puzzleClockProvider.overrideWithValue(() => server.now),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            // Wie `lib/app/app.dart`: der Stand des Servers nach dem Start.
            ref.listen(puzzleProgressSyncProvider, (_, _) {});
            return child!;
          },
          child: MaterialApp.router(
            theme: theme ?? FactTheme.light(),
            routerConfig: router,
          ),
        ),
      ),
    );
    await settlePictures(tester);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
  }

  Future<void> choose(WidgetTester tester, String id) async {
    await tap(tester, find.byKey(PuzzleAnswerInput.optionKey(id)));
    await tap(tester, submit);
  }

  group('I1: das Bild steht über der Frage', () {
    for (final (String kind, List<PuzzleChoice>? choices) in const [
      ('Auswahl', null),
      ('Wort', <PuzzleChoice>[]),
    ]) {
      testWithPictures(kind, (tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        serving(choices == null ? puzzle() : puzzle(choices: choices));
        await pump(tester);

        final Rect picture = tester.getRect(find.byKey(PuzzlePicture.imageKey));
        expect(
          picture.bottom,
          lessThan(tester.getTopLeft(find.byKey(PuzzleSheet.questionKey)).dy),
        );
        expect(
          find.bySemanticsLabel('Vier Häuser mit spitzen Dächern'),
          findsOneWidget,
        );
        expect(find.text('Erika Beispiel · CC BY-SA 4.0'), findsOneWidget);
        expect(
          find.byKey(PuzzleAnswerInput.fieldKey),
          choices == null ? findsNothing : findsOneWidget,
        );
        expect(
          find.byKey(PuzzleAnswerInput.optionKey('c1')),
          choices == null ? findsOneWidget : findsNothing,
        );
        semantics.dispose();
      });
    }

    testWithPictures('man kann es vergrößern, auch ohne zwei Finger', (
      tester,
    ) async {
      serving(puzzle());
      await pump(tester);
      await tester.tap(find.byTooltip('Vergrößern'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<InteractiveViewer>(find.byType(InteractiveViewer))
            .transformationController!
            .value
            .getMaxScaleOnAxis(),
        closeTo(2, 0.01),
      );
      expect(server.countedAttempts, 0);
    });
  });

  group('I2: ohne Bild keine Antwort', () {
    testWithPictures('es lädt nicht: „Nochmal“ holt es, kein Versuch weg', (
      tester,
    ) async {
      serving(puzzle());
      await pump(tester, failing: <String>{'damals'});
      expect(find.textContaining('Das Bild lädt gerade nicht'), findsOneWidget);
      await choose(tester, 'c2');
      expect(server.received, isEmpty);

      pictures.failing.clear();
      await tap(tester, find.text('Nochmal'));
      await settlePictures(tester);
      expect(find.byKey(PuzzlePicture.imageKey), findsOneWidget);
      // Die Auswahl steht noch da.
      await tap(tester, submit);
      expect(find.textContaining('Richtig!'), findsOneWidget);
      expect(server.countedAttempts, 1);
    });

    testWithPictures('mit Bildschirmleser zählt die Beschreibung', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      serving(puzzle());
      await pump(tester, failing: <String>{'damals'});
      await choose(tester, 'c2');
      expect(find.textContaining('Richtig!'), findsOneWidget);
    });
  });

  testWithPictures('wer das Bild nicht sieht, erfährt, ob es ohne geht', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    const String honest =
        'Dieses Rätsel lässt sich nur lösen, wenn man das Bild sieht.';
    serving(puzzle());
    await pump(tester);
    expect(find.bySemanticsLabel(RegExp(honest)), findsNothing);

    serving(puzzle(image: puzzleImage(solvableWithoutPicture: false)));
    await pump(tester);
    expect(find.bySemanticsLabel(RegExp(honest)), findsOneWidget);
    semantics.dispose();
  });

  testWithPictures('I3: nach einem Abriss zählt die Wiederholung nicht neu', (
    tester,
  ) async {
    serving(puzzle(choices: const <PuzzleChoice>[]), solution: 'Brunnen');
    await pump(tester);
    await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), 'Dach');
    server.losesNextReply = true;
    await tap(tester, submit);
    expect(find.textContaining('Keine Antwort vom Server'), findsOneWidget);
    expect(find.textContaining('„Antworten“'), findsOneWidget);

    await tap(tester, submit);
    expect(server.received, hasLength(2));
    expect(server.received.first, server.received.last);
    expect(server.countedAttempts, 1);
    expect(find.textContaining('noch einen Versuch'), findsOneWidget);
  });

  testWithPictures('I3: doppelt getippt ist ein Versuch', (tester) async {
    serving(puzzle());
    await pump(tester);
    await tap(tester, find.byKey(PuzzleAnswerInput.optionKey('c2')));
    await tester.ensureVisible(submit);
    await tester.pump();
    await tester.tap(submit);
    await tester.tap(submit, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 20));
    expect(server.received, hasLength(1));
  });

  testWithPictures('I5: eine neue Fassung lädt neu, ohne Versuch', (
    tester,
  ) async {
    serving(puzzle());
    await pump(tester);
    server.pictures.single.puzzle = puzzle(
      versionId: 'v2',
      question: 'Was steht heute auf dem Platz?',
    );
    await choose(tester, 'c2');
    await settlePictures(tester);
    expect(find.text('Was steht heute auf dem Platz?'), findsOneWidget);
    expect(find.textContaining('gerade überarbeitet'), findsOneWidget);
    expect(find.byKey(PuzzlePicture.imageKey), findsOneWidget);
    expect(server.countedAttempts, 0);
  });

  group('I7: der Nachweis und die Lösung', () {
    Future<void> openCredit(WidgetTester tester) async {
      await tap(tester, find.text('Erika Beispiel · CC BY-SA 4.0'));
      await tester.pumpAndSettle();
    }

    testWithPictures('vorher warnt er, nachher steht alles da', (tester) async {
      serving(puzzle());
      await pump(tester);
      await openCredit(tester);
      expect(find.text('Die Quelle kann die Lösung verraten.'), findsOneWidget);
      expect(find.textContaining('Alten Turm'), findsNothing);
      await tester.tap(find.text('Schließen').last);
      await tester.pumpAndSettle();

      await choose(tester, 'c2');
      expect(find.text('Der Brunnen kam 1912 dazu.'), findsOneWidget);
      expect(find.byKey(PuzzlePicture.imageKey), findsOneWidget);
      await openCredit(tester);
      expect(find.textContaining('Alten Turm'), findsOneWidget);
    });

    testWithPictures('verrät er nichts, steht er gleich ganz da', (
      tester,
    ) async {
      serving(puzzle(image: puzzleImage(creditRevealsAnswer: false)));
      await pump(tester);
      await openCredit(tester);
      expect(find.textContaining('Alten Turm'), findsOneWidget);
    });

    testWithPictures('gesperrt bleibt er verdeckt', (tester) async {
      serving(puzzle());
      await pump(tester);
      await choose(tester, 'c1');
      expect(find.text('Ausgang: gesperrt'), findsOneWidget);
      await openCredit(tester);
      expect(find.textContaining('Alten Turm'), findsNothing);
    });

    testWithPictures('beim nächsten Start: schon gelöst, voller Nachweis', (
      tester,
    ) async {
      serving(puzzle());
      await pump(tester);
      await choose(tester, 'c2');
      await pump(tester);
      expect(message, findsOneWidget);
      expect(find.textContaining('schon gelöst'), findsOneWidget);
      await openCredit(tester);
      expect(find.textContaining('Alten Turm'), findsOneWidget);
    });
  });

  group('I8: der Abschnitt in der Akte', () {
    final Widget section = SingleChildScrollView(
      child: FactPuzzleSection(factId: 7, onOpen: (_, {required number}) {}),
    );
    const Puzzle plain = Puzzle(
      id: 'p0',
      versionId: 'v0',
      languageCode: 'de',
      question: 'Welche Hausnummer?',
    );
    final Finder plainRow = find.byKey(FactPuzzleSection.rowKey('p0'));
    final Finder pictureRow = find.byKey(FactPuzzleSection.rowKey('p1'));

    testWithPictures('mit Schalter stehen beide Arten da', (tester) async {
      serving(puzzle()).plain = const <Puzzle>[plain];
      await pump(tester, body: section);
      expect(plainRow, findsOneWidget);
      expect(pictureRow, findsOneWidget);
    });

    testWithPictures('ohne Schalter nur das ohne Bild, und niemand fragt', (
      tester,
    ) async {
      serving(puzzle()).plain = const <Puzzle>[plain];
      await pump(tester, body: section, switchedOn: false);
      expect(plainRow, findsOneWidget);
      expect(pictureRow, findsNothing);
      expect(server.pictureLoads, isEmpty);
    });

    testWithPictures('scheitern nur die Bildrätsel, bleiben die anderen', (
      tester,
    ) async {
      serving(puzzle())
        ..plain = const <Puzzle>[plain]
        ..pictureListFails = true;
      await pump(tester, body: section);
      expect(plainRow, findsOneWidget);
      expect(find.byKey(FactPuzzleSection.retryKey), findsNothing);
    });

    testWithPictures('„Nochmal“ holt nach einem Funkloch beide', (
      tester,
    ) async {
      serving(puzzle())
        ..plain = const <Puzzle>[plain]
        ..offline = true;
      await pump(tester, body: section);
      expect(plainRow, findsNothing);
      server.offline = false;
      await tap(tester, find.byKey(FactPuzzleSection.retryKey));
      await tester.pump();
      expect(plainRow, findsOneWidget);
      expect(pictureRow, findsOneWidget);
    });
  });

  testWithPictures('direkt geöffnet und nicht geladen: Satz und „Nochmal“', (
    tester,
  ) async {
    serving(puzzle()).pictureListFails = true;
    await pump(tester);
    expect(find.textContaining('nicht laden'), findsOneWidget);
    server.pictureListFails = false;
    await tap(tester, find.byKey(PuzzleView.retryKey));
    await settlePictures(tester);
    expect(find.byKey(PuzzlePicture.imageKey), findsOneWidget);
  });

  testWithPictures('ein Gast sieht das Bild und den Weg zum Konto', (
    tester,
  ) async {
    account = null;
    serving(puzzle());
    await pump(tester);
    expect(find.byKey(PuzzlePicture.imageKey), findsOneWidget);
    expect(find.byKey(PuzzleView.signInKey), findsOneWidget);
    expect(submit, findsNothing);
  });

  testWithPictures('I9: 320 breit, Schrift 3.0, lange Frage', (tester) async {
    for (final double scale in <double>[1, 3]) {
      serving(puzzle(question: 'Was hat sich hier verändert? ' * 12));
      await pump(tester, size: const Size(320, 568), textScale: scale);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(PuzzlePicture.areaKey)).height,
        greaterThanOrEqualTo(568 * 0.4),
      );
      expectNoBrokenWords(tester);
      await expectMeetsGuidelines(tester);
      await choose(tester, 'c2');
      expect(find.textContaining('Richtig!'), findsOneWidget);
    }
  });

  testWithPictures('hell und dunkel sind lesbar', (tester) async {
    for (final ThemeData theme in <ThemeData>[
      FactTheme.light(),
      FactTheme.dark(),
    ]) {
      serving(puzzle());
      await pump(tester, theme: theme);
      await expectMeetsGuidelines(tester);
      await pump(tester, theme: theme, failing: <String>{'damals'});
      await expectMeetsGuidelines(tester);
    }
  });

  testWithPictures('auf Englisch steht nichts Deutsches', (tester) async {
    serving(
      puzzle(
        languageCode: 'en',
        image: puzzleImage(solvableWithoutPicture: false),
      ),
    );
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pump(tester, language: AppLanguage.en, failing: <String>{'damals'});
    expect(find.textContaining('The picture won’t load'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('only if you can see the picture')),
      findsOneWidget,
    );
    semantics.dispose();
  });
}

class _Progress implements ProgressRepository {
  const _Progress();

  @override
  Future<ProgressSnapshot> read(String userId) async =>
      const ProgressSnapshot(coinBalance: 0, xp: 0, score: 0);
}
