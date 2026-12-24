import 'dart:async';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/my_story_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/features/creator/presentation/widgets/story_photo_remove.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/unbroken_words.dart';
import 'creator_harness.dart';

/// „Foto entfernen“ in „Meine Geschichten“ und auf der eigenen Geschichte
/// (E-816).
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  late ui.Image picture;
  setUpAll(() async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint());
    picture = await recorder.endRecording().toImage(4, 3);
  });
  setUp(() => phone = CreatorHarness()..withPhotos(picture));

  final Finder inList = find.byKey(MyStoriesSection.removePhotoKey('s9'));
  final Finder onPage = find.byKey(MyStoryPage.removePhotoKey);
  final Finder yes = find.byKey(removeStoryPhotoConfirmKey);

  void put(
    SubmissionPhotoState state, {
    SubmissionState story = SubmissionState.approved,
    bool isReplaced = false,
    StoryTakedown? takenDown,
  }) {
    phone.server
      ..list = <MySubmission>[
        MySubmission(
          id: 's9',
          state: story,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'Das Klavier im Hof',
          isReadable: true,
          takenDown: takenDown,
        ),
      ]
      ..stories['s9'] = MyStory(
        id: 's9',
        state: story,
        title: 'Das Klavier im Hof',
        body: 'Hier stand ein Klavier. ' * 8,
        languageCode: 'de',
        takenDown: takenDown,
      );
    phone.photos.states = <String, SubmissionPhoto>{
      's9': (id: 'p9', state: state, reason: null, isReplaced: isReplaced),
    };
  }

  // Auf dem Grund des Reisebuchs. Oben Platz für das DEBUG-Band, das sonst
  // hinter der Anzahl läge.
  Widget list() => Builder(
    builder: (BuildContext context) => ColoredBox(
      color: context.factColors.bg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 80),
        child: MyStoriesSection(
          onOpen: (_) => phone.events.add('open'),
          onRevise: (_) {},
          onContinue: (_) {},
        ),
      ),
    ),
  );
  Widget page() => MyStoryPage(
    submissionId: 's9',
    preview: (MyStory story, String? author) => FactStoryPreview(
      author: author,
      title: story.title,
      body: story.body,
      source: story.source,
      categoryId: story.categoryId,
    ),
    onClose: () {},
    onRevise: () {},
    onContinue: () {},
    onOpen: (_) {},
  );

  Future<void> open(
    WidgetTester tester,
    Widget child, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    await phone.pump(
      tester,
      child: child,
      isRouted: true,
      language: language,
      theme: theme,
      size: size,
      textScale: textScale,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final SubmissionPhotoState state in SubmissionPhotoState.values) {
    final bool isOffered = switch (state) {
      SubmissionPhotoState.uploaded ||
      SubmissionPhotoState.approved ||
      SubmissionPhotoState.published ||
      SubmissionPhotoState.hidden ||
      SubmissionPhotoState.unknown => true,
      SubmissionPhotoState.reserved ||
      SubmissionPhotoState.rejected ||
      SubmissionPhotoState.removed => false,
    };
    testWidgets('${state.name}: ${isOffered ? 'lässt sich' : 'nichts zu'} '
        'entfernen, in der Liste und auf der Seite', (tester) async {
      put(state);
      await open(tester, list());
      expect(find.byType(StoryPhotoLine), findsOneWidget);
      expect(inList, isOffered ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox());
      await open(tester, page());
      expect(onPage, isOffered ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('während der Prüfung: die Frage sagt, was geschieht, danach ist '
      'nur das Foto weg', (tester) async {
    put(SubmissionPhotoState.uploaded, story: SubmissionState.submitted);
    await open(tester, list());
    await tap(tester, inList);
    expect(find.text('Foto entfernen?'), findsOneWidget);
    expect(find.textContaining('Zurückholen lässt es sich'), findsOneWidget);
    // Noch sieht es niemand sonst.
    expect(find.textContaining('gerade offen hat'), findsNothing);
    expect(phone.photos.calls, isEmpty);
    await tap(tester, yes);
    expect(phone.photos.calls, <String>['withdraw p9']);
    expect(find.byType(StoryPhotoLine), findsNothing);
    expect(inList, findsNothing);
    expect(find.text('Das Klavier im Hof'), findsOneWidget);
    expect(
      find.text('Dein Foto ist weg. Die Geschichte bleibt.'),
      findsOneWidget,
    );
    // Der Tipp galt dem Knopf, nicht der Zeile.
    expect(phone.events, isEmpty);
  });

  testWidgets('erschienen: auf der Seite, und die Frage nennt offene '
      'Handys', (tester) async {
    put(SubmissionPhotoState.published);
    await open(tester, page());
    await tap(tester, onPage);
    expect(find.textContaining('gerade offen hat'), findsOneWidget);
    await tap(tester, yes);
    expect(onPage, findsNothing);
    expect(find.text('Das Klavier im Hof'), findsOneWidget);
  });

  testWidgets('zeigt die Redaktion ein anderes Bild, sieht es niemand', (
    tester,
  ) async {
    put(SubmissionPhotoState.published, isReplaced: true);
    await open(tester, list());
    await tap(tester, inList);
    expect(find.textContaining('gerade offen hat'), findsNothing);
  });

  testWidgets('Geschichte heruntergenommen: das Foto geht trotzdem', (
    tester,
  ) async {
    put(
      SubmissionPhotoState.approved,
      takenDown: (at: DateTime.utc(2026, 12, 23), reason: null),
    );
    await open(tester, list());
    await tap(tester, inList);
    await tap(tester, yes);
    expect(phone.photos.states, isEmpty);
  });

  testWidgets('abgebrochen, daneben getippt oder zurück: nichts '
      'geschieht', (tester) async {
    put(SubmissionPhotoState.published);
    await open(tester, list());
    for (final Future<void> Function() no in <Future<void> Function()>[
      () => tap(tester, find.text('Abbrechen')),
      () => tester.tapAt(const Offset(5, 5)),
      () => phone.systemBack(tester),
    ]) {
      await tap(tester, inList);
      expect(yes, findsOneWidget);
      await no();
      await tester.pumpAndSettle();
      expect(yes, findsNothing);
    }
    expect(phone.photos.calls, isEmpty);
    expect(inList, findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('unterwegs ist der Knopf gesperrt und sagt es', (tester) async {
    put(SubmissionPhotoState.published);
    final Completer<void> hold = Completer<void>();
    phone.photos.holdWithdraw = hold.future;
    await open(tester, list());
    await tap(tester, inList);
    await tap(tester, yes);
    expect(find.text('Foto wird entfernt …'), findsOneWidget);
    await tester.tap(inList);
    await tester.pumpAndSettle();
    expect(yes, findsNothing);
    hold.complete();
    await tester.pumpAndSettle();
    expect(inList, findsNothing);
  });

  testWidgets('kein Netz: der Satz steht da, das Foto auch', (tester) async {
    put(SubmissionPhotoState.published);
    await open(tester, list());
    phone.server.isOffline = true;
    await tap(tester, inList);
    await tap(tester, yes);
    expect(find.textContaining('Dein Foto ist wohl noch da'), findsOneWidget);
    expect(find.text('Dein Foto ist zu sehen.'), findsOneWidget);
    expect(find.text('Foto entfernen'), findsOneWidget);
  });

  testWidgets('abgemeldet, während die Frage offen ist', (tester) async {
    put(SubmissionPhotoState.published);
    await open(tester, page());
    await tap(tester, onPage);
    await phone.signIn(tester, null);
    await tap(tester, yes);
    expect(find.textContaining('nicht mehr mit diesem Konto'), findsOneWidget);
    expect(phone.photos.calls, isEmpty);
  });

  testWidgets('Entwurf und Schalter aus: kein Knopf', (tester) async {
    put(SubmissionPhotoState.uploaded, story: SubmissionState.draft);
    await open(tester, list());
    expect(inList, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await open(tester, page());
    expect(onPage, findsNothing);

    phone = CreatorHarness();
    put(SubmissionPhotoState.published);
    await tester.pumpWidget(const SizedBox());
    await open(tester, list());
    expect(inList, findsNothing);
    expect(phone.photos.loads, 0);
  });

  testWidgets('das Bild aus der Vorschau liegt nur so lange im Bildspeicher, '
      'wie es zu sehen ist', (tester) async {
    final Uint8List bytes = Uint8List.fromList(<int>[1, 2, 3]);
    phone.files.files['anna/f.jpg'] = bytes;
    await open(tester, const CreatorPhotoPicture('f.jpg'));
    bool isKept() =>
        PaintingBinding.instance.imageCache.containsKey(MemoryImage(bytes));
    expect(isKept(), isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(isKept(), isFalse);
  });

  testWidgets('mit der Tastatur, und nach „Abbrechen“ steht man wieder '
      'dort', (tester) async {
    put(SubmissionPhotoState.published);
    await open(tester, list());
    bool isOn(Finder button) => Focus.of(
      tester.element(
        find.descendant(of: button, matching: find.byType(Text)).first,
      ),
    ).hasPrimaryFocus;
    Future<void> goTo(Finder button) async {
      for (int i = 0; i < 12 && !isOn(button); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(isOn(button), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }

    await goTo(inList);
    await goTo(find.widgetWithText(TextButton, 'Abbrechen'));
    expect(yes, findsNothing);
    expect(isOn(inList), isTrue);
    await goTo(inList);
    await goTo(yes);
    expect(phone.photos.calls, <String>['withdraw p9']);
  });

  for (final (String name, Size size, double scale, bool isDark)
      in <(String, Size, double, bool)>[
        ('klein, Schrift 3,0', const Size(320, 568), 3, false),
        ('klein, Schrift 3,0, dunkel', const Size(320, 568), 3, true),
        ('Tablet', const Size(820, 1180), 1, false),
        ('normal, dunkel', const Size(390, 844), 1, true),
      ]) {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('$name (${language.code}): Liste, Frage und Antwort sind '
          'lesbar und zu treffen', (tester) async {
        put(SubmissionPhotoState.published);
        for (final (Widget child, Finder button) in <(Widget, Finder)>[
          (page(), onPage),
          (list(), inList),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await open(
            tester,
            child,
            language: language,
            theme: isDark ? FactTheme.dark() : FactTheme.light(),
            size: size,
            textScale: scale,
          );
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
          expectNoBrokenWords(tester);
          await tester.tap(button);
          await tester.pumpAndSettle();
          await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
          expectNoBrokenWords(tester);
          expect(find.textContaining('creator.'), findsNothing);
          if (child is MyStoryPage) {
            await tap(
              tester,
              find
                  .descendant(
                    of: find.byType(AlertDialog),
                    matching: find.byType(TextButton),
                  )
                  .first,
            );
          }
        }
        await tap(tester, yes);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
        expectNoBrokenWords(tester);
      });
    }
  }
}
