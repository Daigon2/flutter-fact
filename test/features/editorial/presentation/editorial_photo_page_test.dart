import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/give_back_sheet.dart';
import 'package:fact_app/features/editorial/presentation/widgets/photo_stage.dart';
import 'package:fact_app/features/editorial/presentation/widgets/photo_steps.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_steps.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/keyboard.dart';
import '../../../support/unbroken_words.dart';
import '../editorial_fixtures.dart';
import 'editorial_harness.dart';

/// Das Foto zu einer Geschichte prüfen (P127, F11), Tests E1 bis E6 aus
/// `docs/rebuild/nv1-fotos-faelle.md`. E5 gehört zur Fakt-Seite.
void main() {
  setUpAll(loadAppFonts);

  /// Eine Geschichte, an der außer dem Foto nichts fehlt.
  OpenStory complete({String id = 's1'}) => openStory(
    id: id,
    texts: const <StoryText>[
      StoryText(languageCode: 'de', title: 'Die Uhr', body: 'Sie ging falsch.'),
      StoryText(languageCode: 'en', title: 'The clock', body: 'It was wrong.'),
    ],
  );

  EditorialApp withPhoto() => EditorialApp.withPhotos(
    <ReviewPhoto>[reviewPhoto()],
    stories: <OpenStory>[complete()],
  );

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, String code, String text) async {
    await tester.ensureVisible(find.byKey(EditorialPhotoKeys.text(code)));
    await tester.enterText(find.byKey(EditorialPhotoKeys.text(code)), text);
    await tester.pumpAndSettle();
  }

  Future<void> describe(WidgetTester tester) async {
    await write(tester, 'de', 'Eine Uhr an einem Haus.');
    await write(tester, 'en', 'A clock on a house.');
  }

  Finder headline(String text) => find.descendant(
    of: find.byType(EditorialHeadline),
    matching: find.text(text),
  );

  bool isLocked(WidgetTester tester, Key key) =>
      tester.widget<PrimaryButton>(find.byKey(key)).onPressed == null;

  Future<void> settleDecisions(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
  }

  group('E1: Foto und Text getrennt', () {
    testWidgets('beides', (tester) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      expect(find.text('Noch nicht entschieden'), findsOneWidget);
      await tap(tester, EditorialKeys.take);
      expect(headline('Passt das Foto?'), findsOneWidget);
      expect(find.byKey(PhotoStage.pictureKey), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.take);
      expect(headline('Was ist darauf zu sehen?'), findsOneWidget);
      await describe(tester);
      await tap(tester, EditorialPhotoKeys.textsDone);
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
      expect(find.text('Kommt mit auf die Karte'), findsOneWidget);
      await tap(tester, EditorialKeys.publish);
      expect(
        find.text('„Die Uhr“ kommt gleich mit Foto auf die Karte.'),
        findsOneWidget,
      );
      expect(app.server.log, isEmpty);
      await settleDecisions(tester);
      expect(app.server.log, <String>['approve s1', 'photo approve p1']);
      expect(app.photos.reviewed.single.review.altTexts, <String, String>{
        'de': 'Eine Uhr an einem Haus.',
        'en': 'A clock on a house.',
      });
      expect(headline('Alles gelesen'), findsOneWidget);
      await tap(tester, EditorialKeys.decided);
      expect(find.text('Foto zu „Die Uhr“'), findsOneWidget);
      expect(find.text('Freigegeben'), findsOneWidget);
    });

    testWidgets('Text ja, Foto nein, mit Grund', (tester) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      await tap(tester, EditorialPhotoKeys.refuse);
      await tap(tester, EditorialPhotoKeys.reason(PhotoReason.plate));
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
      expect(find.text('Kommt nicht dazu: Kennzeichen lesbar'), findsOneWidget);
      await tap(tester, EditorialKeys.publish);
      await settleDecisions(tester);
      expect(app.server.log, <String>['approve s1', 'photo reject p1']);
      expect(app.photos.reviewed.single.review.reason, PhotoReason.plate);
    });

    testWidgets('nichts von beidem: beim Lesen ablehnen, dann zurückgeben', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialPhotoKeys.row);
      await tap(tester, EditorialPhotoKeys.refuse);
      await tap(tester, EditorialPhotoKeys.reason(PhotoReason.person));
      // Wer noch liest, liest weiter.
      expect(headline('Die Uhr'), findsOneWidget);
      await tap(tester, EditorialKeys.giveBack);
      expect(
        find.text('Das Foto lehnst du mit ab: Jemand ist zu erkennen.'),
        findsOneWidget,
      );
      await tap(tester, GiveBackSheet.reasonKey('more'));
      await tap(tester, GiveBackSheet.sendKey);
      await settleDecisions(tester);
      expect(app.server.log, <String>['return s1', 'photo reject p1']);
    });

    testWidgets('zurückgegeben ohne Urteil zum Foto: es wartet mit', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      expect(find.textContaining('Das Foto bleibt dabei'), findsOneWidget);
      await tap(tester, GiveBackSheet.reasonKey('more'));
      await tap(tester, GiveBackSheet.sendKey);
      await settleDecisions(tester);
      expect(app.server.log, <String>['return s1']);
      expect(find.byKey(EditorialPhotoKeys.all), findsNothing);
    });

    testWidgets('das Foto kann warten, die Geschichte nicht', (tester) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      await tap(tester, EditorialPhotoKeys.later);
      expect(find.text('Wird später geprüft'), findsOneWidget);
      await tap(tester, EditorialKeys.publish);
      await settleDecisions(tester);
      expect(app.server.log, <String>['approve s1']);
      // Danach wartet es für sich.
      await tap(tester, EditorialPhotoKeys.all);
      await tap(tester, EditorialPhotoKeys.photo('p1'));
      expect(headline('Passt das Foto?'), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.take);
      await describe(tester);
      expect(find.text('Foto zeigen'), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.textsDone);
      expect(find.text('Das Foto ist gleich zu sehen.'), findsOneWidget);
      await settleDecisions(tester);
      expect(app.server.log.last, 'photo approve p1');
      expect(find.byKey(EditorialPhotoKeys.all), findsNothing);
    });
  });

  testWidgets('E2: ohne Beschreibung in beiden Sprachen geht es nicht weiter', (
    tester,
  ) async {
    final EditorialApp app = withPhoto();
    await app.pump(tester);
    await tap(tester, EditorialKeys.begin);
    await tap(tester, EditorialKeys.take);
    await tap(tester, EditorialPhotoKeys.take);
    expect(isLocked(tester, EditorialPhotoKeys.textsDone), isTrue);
    await write(tester, 'de', 'Eine Uhr.');
    expect(isLocked(tester, EditorialPhotoKeys.textsDone), isTrue);
    await write(tester, 'en', 'Eine Uhr.');
    expect(find.text('Das ist derselbe Satz wie auf Deutsch.'), findsOne);
    await write(tester, 'en', 'A' * 501);
    expect(find.text('501/500'), findsOneWidget);
    expect(isLocked(tester, EditorialPhotoKeys.textsDone), isTrue);
    await write(tester, 'en', 'A clock.');
    expect(isLocked(tester, EditorialPhotoKeys.textsDone), isFalse);
    // Was dasteht, liegt auch nach einem Neustart noch da.
    expect(app.photoWorks.read('anna')['p1']?.altTexts['en'], 'A clock.');
  });

  testWidgets('E3: hakt es an der Geschichte, ist das Foto nicht freigegeben', (
    tester,
  ) async {
    final EditorialApp app = withPhoto();
    await app.pump(tester);
    await tap(tester, EditorialKeys.begin);
    await tap(tester, EditorialKeys.take);
    await tap(tester, EditorialPhotoKeys.take);
    await describe(tester);
    await tap(tester, EditorialPhotoKeys.textsDone);
    await tap(tester, EditorialKeys.publish);
    app.server.failWith = EditorialFailureKind.offline;
    await settleDecisions(tester);
    expect(app.server.log, <String>['approve s1']);
    app.server.failWith = null;
    await tapText(tester, 'Ansehen');
    await tap(tester, EditorialKeys.retry);
    expect(app.server.log, <String>[
      'approve s1',
      'approve s1',
      'photo approve p1',
    ]);
  });

  group('E4: gemeldete Fotos', () {
    ReviewPhoto hidden() => reviewPhoto(
      state: ReviewPhotoState.hidden,
      isStoryOpen: false,
      altTexts: const <String, String>{'de': 'Uhr', 'en': 'Clock'},
      reports: const <PhotoReport>[
        PhotoReport(reason: 'depicts_me', details: 'Links im Fenster'),
      ],
    );

    Future<EditorialApp> atReport(
      WidgetTester tester,
      ReviewPhoto photo,
    ) async {
      final EditorialApp app = EditorialApp.withPhotos(<ReviewPhoto>[
        photo,
      ], stories: <OpenStory>[]);
      await app.pump(tester);
      expect(find.text('1 Foto wartet'), findsOneWidget);
      expect(find.text('Gemeldet: 1'), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.all);
      await tap(tester, EditorialPhotoKeys.photo('p1'));
      return app;
    }

    testWidgets('ausgeblendet: wieder zeigen', (tester) async {
      final EditorialApp app = await atReport(tester, hidden());
      expect(headline('Dieses Foto ist gerade ausgeblendet'), findsOneWidget);
      expect(find.text('Ich bin auf dem Bild'), findsOneWidget);
      expect(find.text('Links im Fenster'), findsOneWidget);
      expect(find.text('Wieder zeigen'), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.restore);
      await settleDecisions(tester);
      expect(app.server.log, <String>['photo restore p1']);
      expect(app.photos.reviewed.single.review.reason, isNull);
    });

    testWidgets('entfernen fragt nach dem Grund und lässt sich zurücknehmen', (
      tester,
    ) async {
      final EditorialApp app = await atReport(tester, hidden());
      await tap(tester, EditorialPhotoKeys.remove);
      expect(find.textContaining('kommt nicht zurück'), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.reason(PhotoReason.person));
      await tapText(tester, 'Rückgängig');
      expect(headline('Dieses Foto ist gerade ausgeblendet'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(app.server.log, isEmpty);
      await tap(tester, EditorialPhotoKeys.remove);
      await tap(tester, EditorialPhotoKeys.reason(PhotoReason.person));
      await settleDecisions(tester);
      expect(app.server.log, <String>['photo remove p1']);
    });

    testWidgets('gemeldet, aber noch zu sehen: stehen lassen', (tester) async {
      await atReport(
        tester,
        reviewPhoto(
          state: ReviewPhotoState.published,
          isStoryOpen: false,
          wasRestored: true,
          reports: const <PhotoReport>[
            PhotoReport(reason: 'spam', details: null),
          ],
        ),
      );
      expect(headline('Dieses Foto wurde gemeldet'), findsOneWidget);
      expect(find.text('Werbung oder Spam'), findsOneWidget);
      expect(find.textContaining('schon einmal bleiben'), findsOneWidget);
      expect(find.text('Stehen lassen'), findsOneWidget);
    });

    testWidgets('das Bild lädt nicht: ungesehen nicht zeigen, entfernen geht', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp.withPhotos(<ReviewPhoto>[
        hidden(),
      ], stories: <OpenStory>[])..isBroken = true;
      await app.pump(tester);
      await tap(tester, EditorialPhotoKeys.all);
      await tap(tester, EditorialPhotoKeys.photo('p1'));
      expect(isLocked(tester, EditorialPhotoKeys.restore), isTrue);
      await tap(tester, EditorialPhotoKeys.remove);
      expect(headline('Warum muss es weg?'), findsOneWidget);
    });
  });

  testWidgets('E6: jemand war schneller, und die Seite sagt, wie es steht', (
    tester,
  ) async {
    final EditorialApp app = EditorialApp.withPhotos(<ReviewPhoto>[
      reviewPhoto(isStoryOpen: false),
    ], stories: <OpenStory>[]);
    await app.pump(tester);
    await tap(tester, EditorialPhotoKeys.all);
    await tap(tester, EditorialPhotoKeys.photo('p1'));
    expect(find.textContaining('Zu welcher Geschichte'), findsOneWidget);
    await tap(tester, EditorialPhotoKeys.refuse);
    app.photos
      ..photos = <ReviewPhoto>[]
      ..now = ReviewPhotoState.published;
    await tap(tester, EditorialPhotoKeys.reason(PhotoReason.blurry));
    await settleDecisions(tester);
    expect(find.textContaining('war jemand schneller'), findsOneWidget);
    await tapText(tester, 'Ansehen');
    expect(
      find.text(
        'Darüber war schon entschieden. Von dir ist nichts angekommen. '
        'Das Foto ist freigegeben.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(EditorialKeys.retry), findsNothing);
    expect(find.byKey(EditorialKeys.undo), findsNothing);
  });

  group('Was schiefgeht', () {
    testWidgets('Schalter aus: keine Anfrage, nichts zu sehen', (tester) async {
      final EditorialApp app = withPhoto()..hasPhotos = false;
      await app.pump(tester, opens: false);
      await tapText(tester, 'Redaktion');
      await tap(tester, EditorialKeys.begin);
      expect(find.byKey(EditorialPhotoKeys.row), findsNothing);
      await tap(tester, EditorialKeys.take);
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
      await tap(tester, EditorialKeys.publish);
      await settleDecisions(tester);
      expect(app.server.log, <String>['approve s1']);
      expect(app.photos.loads + app.photos.pictures, 0);
    });

    testWidgets('der Server kennt keine Fotos: die Geschichten gehen weiter', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      app.photos.failWith = EditorialFailureKind.notAvailableYet;
      await app.pump(tester);
      expect(find.textContaining('Fotos prüfen geht noch nicht'), findsOne);
      await tap(tester, EditorialKeys.begin);
      expect(find.textContaining('Foto'), findsNothing);
      await tap(tester, EditorialKeys.take);
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
    });

    testWidgets('die Liste lädt nicht: die Seite sagt es und hält nichts auf', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      app.photos.failWith = EditorialFailureKind.offline;
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      expect(find.textContaining('Ob ein Foto dabei ist'), findsOneWidget);
      app.photos.failWith = null;
      await tapText(tester, 'Nochmal versuchen');
      expect(find.byKey(EditorialPhotoKeys.row), findsOneWidget);
      await tap(tester, EditorialKeys.take);
      expect(headline('Passt das Foto?'), findsOneWidget);
    });

    testWidgets('das Bild lädt nicht: nehmen geht erst, wenn es da ist', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      app.photos.failPicture = EditorialFailureKind.offline;
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      expect(find.textContaining('Ungesehen'), findsOneWidget);
      expect(isLocked(tester, EditorialPhotoKeys.take), isTrue);
      app.photos.failPicture = null;
      await tapText(tester, 'Nochmal versuchen');
      expect(find.byKey(PhotoStage.pictureKey), findsOneWidget);
      expect(isLocked(tester, EditorialPhotoKeys.take), isFalse);
    });

    testWidgets('eine kaputte Datei zählt nicht als gesehen', (tester) async {
      final EditorialApp app = withPhoto()..isBroken = true;
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      expect(find.textContaining('lässt sich nicht öffnen'), findsOneWidget);
      expect(isLocked(tester, EditorialPhotoKeys.take), isTrue);
    });

    testWidgets('die Person entfernt ihr Foto, während es offen ist', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      app.photos.photos = <ReviewPhoto>[];
      app.container.invalidate(reviewPhotosProvider);
      await tester.pumpAndSettle();
      expect(headline('Das Foto ist nicht mehr da'), findsOneWidget);
      await tapText(tester, 'Weiter');
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
    });

    testWidgets('entfernt, bevor das Bild kam: die Seite merkt es von selbst', (
      tester,
    ) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      app.photos
        ..photos = <ReviewPhoto>[]
        ..failPicture = EditorialFailureKind.gone;
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
    });

    testWidgets(
      'Rückgängig bringt Geschichte, Urteil und Beschreibung zurück',
      (tester) async {
        final EditorialApp app = withPhoto();
        await app.pump(tester);
        await tap(tester, EditorialKeys.begin);
        await tap(tester, EditorialKeys.take);
        await tap(tester, EditorialPhotoKeys.take);
        await describe(tester);
        await tap(tester, EditorialPhotoKeys.textsDone);
        await tap(tester, EditorialKeys.publish);
        await tapText(tester, 'Rückgängig');
        expect(find.text('Kommt mit auf die Karte'), findsOneWidget);
        await tester.pump(const Duration(minutes: 1));
        expect(app.server.log, isEmpty);
        // Das Urteil lässt sich hier auch ändern.
        await tap(tester, EditorialPhotoKeys.row);
        await tap(tester, EditorialPhotoKeys.later);
        expect(find.text('Wird später geprüft'), findsOneWidget);
      },
    );

    testWidgets('mit Vorlesehilfe bleibt auch beim Foto mehr Zeit', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp.withPhotos(<ReviewPhoto>[
        reviewPhoto(isStoryOpen: false),
      ], stories: <OpenStory>[])..hasScreenReader = true;
      await app.pump(tester);
      await tap(tester, EditorialPhotoKeys.all);
      await tap(tester, EditorialPhotoKeys.photo('p1'));
      await tap(tester, EditorialPhotoKeys.refuse);
      await tap(tester, EditorialPhotoKeys.reason(PhotoReason.blurry));
      await tester.pump(const Duration(seconds: 20));
      expect(app.server.log, isEmpty);
      await tester.pump(const Duration(seconds: 11));
      expect(app.server.log, hasLength(1));
    });

    testWidgets('das Netz reißt nach der Geschichte ab: das Foto wartet, und '
        'es lässt sich wieder öffnen', (tester) async {
      final EditorialApp app = withPhoto();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      await tap(tester, EditorialPhotoKeys.take);
      await describe(tester);
      await tap(tester, EditorialPhotoKeys.textsDone);
      await tap(tester, EditorialKeys.publish);
      app.photos.failWith = EditorialFailureKind.offline;
      await settleDecisions(tester);
      expect(find.textContaining('Entscheidung zum Foto'), findsOneWidget);
      app.photos.failWith = null;
      await tester.pump(const Duration(seconds: 5));
      await tapText(tester, 'Ansehen');
      await tap(tester, EditorialKeys.undo);
      expect(headline('Passt das Foto?'), findsOneWidget);
      expect(find.text('Die Uhr'), findsOneWidget);
      await tap(tester, EditorialPhotoKeys.take);
      expect(find.text('A clock on a house.'), findsOneWidget);
    });
  });

  testWidgets('im Profil zählen auch die Fotos', (tester) async {
    final EditorialApp app = EditorialApp.withPhotos(<ReviewPhoto>[
      reviewPhoto(state: ReviewPhotoState.hidden, isStoryOpen: false),
      reviewPhoto(id: 'p2', submissionId: 's9'),
    ], stories: <OpenStory>[]);
    await app.pump(tester, opens: false);
    expect(find.text('1 Foto wartet'), findsOneWidget);
  });

  testWidgets('hineinzoomen: Knopf, Doppeltipp und zurück', (tester) async {
    await withPhoto().pump(tester);
    await tap(tester, EditorialKeys.begin);
    await tap(tester, EditorialPhotoKeys.row);
    double scale() => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    await tester.tap(find.byTooltip('Vergrößern'));
    await tester.pumpAndSettle();
    expect(scale(), closeTo(2, 0.01));
    await tester.tap(find.byTooltip('Vergrößern'));
    await tester.pumpAndSettle();
    expect(scale(), closeTo(4, 0.01));
    final Offset middle = tester.getCenter(find.byType(InteractiveViewer));
    await tester.tapAt(middle);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(middle);
    await tester.pumpAndSettle();
    expect(scale(), closeTo(1, 0.01));
  });

  group('Groß, klein, dunkel, englisch', () {
    for (final (
          String name,
          Size size,
          double scale,
          bool isDark,
          AppLanguage language,
        )
        in <(String, Size, double, bool, AppLanguage)>[
          ('hell', const Size(390, 844), 1, false, AppLanguage.de),
          ('dunkel, englisch', const Size(390, 844), 1, true, AppLanguage.en),
          ('320 mit Schrift 3', const Size(320, 568), 3, false, AppLanguage.de),
          (
            '320 mit Schrift 3, dunkel, englisch',
            const Size(320, 568),
            3,
            true,
            AppLanguage.en,
          ),
        ]) {
      testWidgets(name, (tester) async {
        final EditorialApp app =
            EditorialApp.withPhotos(
                <ReviewPhoto>[
                  reviewPhoto(),
                  reviewPhoto(id: 'p2', submissionId: 's7', isStoryOpen: false),
                  reviewPhoto(
                    id: 'p3',
                    submissionId: 's8',
                    state: ReviewPhotoState.hidden,
                    isStoryOpen: false,
                    wasRestored: true,
                    reports: const <PhotoReport>[
                      PhotoReport(
                        reason: 'depicts_me',
                        details: 'Links im Fenster stehe ich.',
                      ),
                    ],
                  ),
                ],
                stories: <OpenStory>[complete()],
              )
              ..isDark = isDark
              ..language = language;
        await app.pump(tester, size: size, textScale: scale);
        Future<void> check(String where) async {
          expect(tester.takeException(), isNull, reason: where);
          expectNoBrokenWords(tester);
          await expectMeetsGuidelines(tester);
        }

        await check('Übersicht');
        await tap(tester, EditorialPhotoKeys.all);
        await check('Fotos');
        await tap(tester, EditorialPhotoKeys.photo('p3'));
        await check('Gemeldet');
        await tap(tester, EditorialPhotoKeys.remove);
        await check('Grund zum Entfernen');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, EditorialFrame.backKey);
        await tap(tester, EditorialPhotoKeys.photo('p2'));
        await check('Foto ohne Geschichte');
        await tap(tester, EditorialFrame.backKey);
        await tap(tester, EditorialFrame.backKey);
        await tap(tester, EditorialKeys.begin);
        await check('Lesen');
        await tap(tester, EditorialKeys.giveBack);
        await check('Blatt mit Foto');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, EditorialKeys.take);
        await check('Foto');
        await tap(tester, EditorialPhotoKeys.take);
        await describe(tester);
        await check('Beschreibung');
        await tap(tester, EditorialPhotoKeys.textsDone);
        await check('Letzter Blick');
        await tap(tester, EditorialKeys.publish);
        await check('Nach der Entscheidung');
        await settleDecisions(tester);
        await tap(tester, EditorialKeys.decided);
        await check('Zuletzt entschieden');
      });
    }

    testWidgets('die englische Beschreibung bleibt über der Tastatur', (
      tester,
    ) async {
      await withPhoto().pump(tester, size: const Size(320, 568));
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      await tap(tester, EditorialPhotoKeys.take);
      await tester.ensureVisible(find.byKey(EditorialPhotoKeys.text('en')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(EditorialPhotoKeys.text('en')));
      await openKeyboard(tester, height: 250);
      await tester.enterText(find.byKey(EditorialPhotoKeys.text('en')), 'Hi');
      await tester.pumpAndSettle();
      expectAboveKeyboard(tester, find.byKey(EditorialPhotoKeys.text('en')));
    });
  });
}
