import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/editorial/presentation/widgets/give_back_sheet.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_steps.dart';
import 'package:fact_app/features/editorial/presentation/widgets/story_texts_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/keyboard.dart';
import '../../../support/text_layout.dart';
import '../../../support/unbroken_words.dart';
import '../editorial_fixtures.dart';
import 'editorial_harness.dart';

void main() {
  setUpAll(loadAppFonts);

  const String sheet =
      '[1]\nThe clock that ran backwards\n\n[2]\nA clock hung in the salon.\n\n'
      '[3]\nFrom my neighbour';

  List<OpenStory> two() => <OpenStory>[
    openStory(),
    openStory(
      id: 's2',
      title: 'Der Kiosk',
      submittedAt: DateTime.utc(2026, 12, 23),
    ),
  ];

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

  Finder headline(String text) => find.descendant(
    of: find.byType(EditorialHeadline),
    matching: find.text(text),
  );

  /// Von der Übersicht bis zum letzten Blick.
  Future<void> toLastLook(WidgetTester tester, EditorialApp app) async {
    await tap(tester, EditorialKeys.begin);
    await tap(tester, EditorialKeys.take);
    app.clipboard = sheet;
    await tap(tester, EditorialKeys.paste);
    await tap(tester, EditorialKeys.fits);
  }

  group('Eintrag im Profil', () {
    testWidgets('mit Rolle: wie viele und seit wann', (tester) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester, opens: false);
      expect(find.text('Redaktion'), findsOneWidget);
      expect(
        find.text('2 Geschichten warten. Die älteste seit 3 Tagen'),
        findsOneWidget,
      );
      await tapText(tester, 'Redaktion');
      expect(headline('2 Geschichten warten'), findsOneWidget);
    });

    testWidgets('ohne Rolle und als Gast nichts', (tester) async {
      final EditorialApp app = EditorialApp();
      app.server.hasRole = false;
      await app.pump(tester, opens: false);
      expect(find.text('Redaktion'), findsNothing);
      app.server.hasRole = true;
      app.signIn(null);
      await tester.pumpAndSettle();
      expect(find.text('Redaktion'), findsNothing);
      expect(app.server.waitingCalls, 1);
    });
  });

  testWidgets(
    'Wischen vom Rand geht einen Halt zurück und verliert nichts',
    (tester) async {
      final EditorialApp app = EditorialApp();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      app.clipboard = sheet;
      await tap(tester, EditorialKeys.paste);
      await tester.enterText(
        find.byKey(StoryTextsForm.fieldKey('title')),
        'The backwards clock',
      );
      await tester.pumpAndSettle();
      Future<void> swipe() async {
        await tester.flingFrom(
          const Offset(5, 500),
          const Offset(250, 0),
          1000,
        );
        await tester.pumpAndSettle();
      }

      await swipe();
      expect(headline('Klingt das richtig?'), findsNothing);
      expect(
        app.works.read('anna')['s1']?.translatedTitle,
        'The backwards clock',
      );
      // Bis zur Übersicht, erst von dort verlässt man die Seite.
      for (int i = 0; i < 6 && find.text('PROFIL').evaluate().isEmpty; i++) {
        await swipe();
      }
      expect(find.text('PROFIL'), findsOneWidget);
      expect(
        app.works.read('anna')['s1']?.translatedTitle,
        'The backwards clock',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  group('Der ganze Weg', () {
    testWidgets('lesen, nehmen, übersetzen, freigeben, abwarten', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      expect(headline('Die Uhr, die rückwärts ging'), findsOneWidget);
      expect(find.text('Noch 2 zu lesen'), findsOneWidget);
      expect(find.text('Erzählt von mira_k'), findsOneWidget);
      await tap(tester, EditorialKeys.take);

      expect(headline('Jetzt noch auf Englisch'), findsOneWidget);
      await tap(tester, EditorialKeys.copy);
      expect(find.text('Kopiert'), findsOneWidget);
      expect(app.clipboard, startsWith('[1]\nDie Uhr, die rückwärts ging\n'));
      app.clipboard = sheet;
      await tap(tester, EditorialKeys.paste);

      expect(headline('Klingt das richtig?'), findsOneWidget);
      await tester.enterText(
        find.byKey(StoryTextsForm.fieldKey('title')),
        'The backwards clock',
      );
      await tester.pump();
      await tap(tester, EditorialKeys.fits);

      expect(headline('So steht sie auf der Karte'), findsOneWidget);
      await tap(tester, EditorialKeys.language('en'));
      expect(find.text('The backwards clock'), findsOneWidget);
      await tap(tester, EditorialKeys.place);
      await tap(tester, EditorialKeys.quality(3));
      await tap(tester, EditorialKeys.publish);

      // Schon bei der nächsten, und die erste liegt noch hier.
      expect(headline('Der Kiosk'), findsOneWidget);
      expect(
        find.text('„Die Uhr, die rückwärts ging“ kommt gleich auf die Karte.'),
        findsOneWidget,
      );
      expect(app.server.approved, isEmpty);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      final StoryApproval sent = app.server.approved.single.approval;
      expect(sent.translation?.title, 'The backwards clock');
      expect(sent.translation?.source, 'From my neighbour');
      expect(sent.quality, 3);
      expect(sent.fixes, isEmpty, reason: 'der Name der Stelle ist abgewählt');
      expect(find.text('Rückgängig'), findsNothing);
    });

    testWidgets('zurückgeben mit Vorlage, in der Sprache der Person', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(<OpenStory>[
        openStory(language: 'en', title: 'The clock', body: 'It ran back.'),
      ]);
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      expect(
        tester
            .widget<TextField>(find.byKey(GiveBackSheet.noteKey))
            .controller!
            .text,
        isEmpty,
      );
      await tap(tester, GiveBackSheet.reasonKey('ad'));
      await tap(tester, GiveBackSheet.reasonKey('more'));
      expect(
        tester
            .widget<TextField>(find.byKey(GiveBackSheet.noteKey))
            .controller!
            .text,
        'Great start! Tell us when it happened and who was there.',
        reason: 'eine Vorlage ersetzt die andere',
      );
      await tap(tester, GiveBackSheet.sendKey);
      expect(headline('Alles gelesen'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(app.server.returned.single.note, startsWith('Great start!'));
      await tap(tester, EditorialKeys.decided);
      expect(find.text('Zurückgegeben'), findsOneWidget);
    });

    testWidgets('ein eigener Satz bleibt, wenn eine Vorlage dazukommt', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      await tester.enterText(find.byKey(GiveBackSheet.noteKey), 'Schön!');
      await tester.pump();
      await tap(tester, GiveBackSheet.reasonKey('source'));
      final String text = tester
          .widget<TextField>(find.byKey(GiveBackSheet.noteKey))
          .controller!
          .text;
      expect(text, startsWith('Schön!\n\nWoher weißt du das?'));
      // Der Satz überlebt auch das Schließen.
      await tapText(tester, 'Abbrechen');
      expect(app.works.read('anna')['s1']?.note, text);
      expect(app.server.returned, isEmpty);
    });

    testWidgets('Rückgängig bringt die Geschichte mit allem zurück', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await toLastLook(tester, app);
      await tap(tester, EditorialKeys.publish);
      await tapText(tester, 'Rückgängig');
      expect(headline('So steht sie auf der Karte'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(app.server.approved, isEmpty);
      await tap(tester, EditorialKeys.language('en'));
      expect(find.text('The clock that ran backwards'), findsOneWidget);
    });

    testWidgets('am Stück übersetzen: erst alle lesen', (tester) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      await tap(tester, EditorialKeys.later);
      expect(headline('Der Kiosk'), findsOneWidget);
      await tap(tester, EditorialKeys.take);
      await tap(tester, EditorialKeys.later);
      expect(headline('Alles gelesen'), findsOneWidget);
      expect(
        find.text('2 hast du schon genommen, da fehlt noch etwas.'),
        findsOneWidget,
      );
      await tapText(tester, 'Weitermachen');
      expect(headline('Jetzt noch auf Englisch'), findsOneWidget);
      app.clipboard = sheet;
      await tap(tester, EditorialKeys.paste);
      await tap(tester, EditorialKeys.fits);
      await tap(tester, EditorialKeys.publish);
      expect(headline('Jetzt noch auf Englisch'), findsOneWidget);
      // Zurück führt zum Lesen, von dort lässt sie sich noch zurückgeben.
      await tap(tester, EditorialFrame.backKey);
      expect(headline('Der Kiosk'), findsOneWidget);
      expect(find.byKey(EditorialKeys.giveBack), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
    });

    testWidgets('Später überspringt, ohne etwas zu ändern', (tester) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.later);
      expect(headline('Der Kiosk'), findsOneWidget);
      await tap(tester, EditorialKeys.later);
      expect(headline('2 Geschichten warten'), findsOneWidget);
      expect(app.works.read('anna'), isEmpty);
    });

    testWidgets('fehlen Kategorie und Quelle, fragt die Seite der Reihe nach', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(<OpenStory>[
        openStory(
          categoryId: null,
          submittedCategoryId: null,
          source: '',
          hasSourceRows: false,
          placeName: null,
        ),
      ]);
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      expect(headline('Welcher Ballon passt?'), findsOneWidget);
      await tap(tester, EditorialKeys.category('hist'));
      expect(headline('Text ausbessern'), findsOneWidget);
      await tester.ensureVisible(find.byKey(EditorialKeys.fits));
      await tester.tap(find.byKey(EditorialKeys.fits));
      await tester.pumpAndSettle();
      expect(headline('Text ausbessern'), findsOneWidget, reason: 'gesperrt');
      await tester.enterText(
        find.byKey(StoryTextsForm.fieldKey('source')),
        'Stadtführung',
      );
      await tester.pump();
      await tap(tester, EditorialKeys.fits);
      expect(headline('Jetzt noch auf Englisch'), findsOneWidget);
      app.clipboard = sheet;
      await tap(tester, EditorialKeys.paste);
      await tap(tester, EditorialKeys.fits);
      await tap(tester, EditorialKeys.publish);
      await tester.pump(const Duration(seconds: 11));
      final StoryApproval sent = app.server.approved.single.approval;
      expect(sent.categoryId, 'hist');
      expect(sent.addedSource, 'Stadtführung');
    });

    testWidgets('halbe Arbeit ist nach einem Neustart noch da', (tester) async {
      final EditorialApp app = EditorialApp();
      await app.works.write('anna', <String, StoryWork>{
        's1': const StoryWork(
          storyId: 's1',
          version: 2,
          isTaken: true,
          translatedTitle: 'The clock',
        ),
      });
      await app.pump(tester);
      await tapText(tester, 'Weitermachen');
      await tap(tester, EditorialKeys.write);
      expect(find.text('The clock'), findsOneWidget);
    });
  });

  group('Einfügen', () {
    Future<EditorialApp> atTranslation(WidgetTester tester) async {
      final EditorialApp app = EditorialApp();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      return app;
    }

    testWidgets('nichts kopiert', (tester) async {
      await atTranslation(tester);
      await tap(tester, EditorialKeys.paste);
      expect(find.text('Es ist noch nichts kopiert.'), findsOneWidget);
    });

    testWidgets('noch das Original', (tester) async {
      final EditorialApp app = await atTranslation(tester);
      await tap(tester, EditorialKeys.copy);
      await tap(tester, EditorialKeys.paste);
      expect(find.textContaining('noch das Original'), findsOneWidget);
      expect(app.works.read('anna')['s1']?.translatedBody, isNull);
    });

    testWidgets('ohne Trennzeichen: alles im Text, und die Seite sagt es', (
      tester,
    ) async {
      final EditorialApp app = await atTranslation(tester);
      app.clipboard = 'The clock\nIt ran backwards.';
      await tap(tester, EditorialKeys.paste);
      expect(find.textContaining('Zahlen in den Klammern fehlen'), findsOne);
      expect(find.text('The clock\nIt ran backwards.'), findsOneWidget);
    });
  });

  group('Was schiefgeht', () {
    testWidgets('leere Schlange', (tester) async {
      await EditorialApp(<OpenStory>[]).pump(tester);
      expect(headline('Alles gelesen'), findsOneWidget);
      expect(find.text('Noch einmal nachsehen'), findsOneWidget);
    });

    testWidgets('keine Rolle: ein Satz und der Weg zurück', (tester) async {
      final EditorialApp app = EditorialApp();
      app.server.hasRole = false;
      await app.pump(tester);
      expect(headline('Hier liest die Redaktion'), findsOneWidget);
      await tapText(tester, 'Zurück zum Profil');
      expect(find.text('PROFIL'), findsOneWidget);
    });

    testWidgets('Server noch ohne die Funktion', (tester) async {
      final EditorialApp app = EditorialApp();
      app.server.failWith = EditorialFailureKind.notAvailableYet;
      await app.pump(tester);
      expect(headline('Noch nicht freigeschaltet'), findsOneWidget);
    });

    testWidgets('kein Konto', (tester) async {
      final EditorialApp app = EditorialApp()..account = null;
      await app.pump(tester);
      await tapText(tester, 'Anmelden');
      expect(app.signIns, 1);
      expect(app.server.loads, 0);
    });

    testWidgets('kein Netz beim Laden', (tester) async {
      final EditorialApp app = EditorialApp();
      app.server.failWith = EditorialFailureKind.offline;
      await app.pump(tester);
      expect(headline('Gerade geht es nicht'), findsOneWidget);
      app.server.failWith = null;
      await tapText(tester, 'Nochmal versuchen');
      expect(headline('1 Geschichte wartet'), findsOneWidget);
    });

    testWidgets('kein Netz beim Abschicken: noch einmal oder zurück', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      await tap(tester, GiveBackSheet.reasonKey('more'));
      await tap(tester, GiveBackSheet.sendKey);
      app.server.failWith = EditorialFailureKind.offline;
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.textContaining('ist nicht angekommen'), findsOneWidget);
      await tapText(tester, 'Ansehen');
      app.server.failWith = null;
      await tap(tester, EditorialKeys.retry);
      expect(find.text('Zurückgegeben'), findsOneWidget);
      expect(app.server.returned, hasLength(2));
    });

    testWidgets('jemand war schneller', (tester) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      await tap(tester, GiveBackSheet.reasonKey('more'));
      await tap(tester, GiveBackSheet.sendKey);
      app.server.stories.removeAt(0);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.textContaining('war jemand schneller'), findsOneWidget);
      await tapText(tester, 'Ansehen');
      expect(find.textContaining('Von dir ist nichts'), findsOneWidget);
      expect(find.byKey(EditorialKeys.retry), findsNothing);
      expect(find.byKey(EditorialKeys.undo), findsNothing);
      // Einmal gelesen, steht der Hinweis nicht weiter auf jeder Seite.
      await tap(tester, EditorialFrame.backKey);
      expect(find.textContaining('war jemand schneller'), findsNothing);
    });

    testWidgets('zurückgezogen und neu eingereicht ist sie wieder da', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp();
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      await tap(tester, GiveBackSheet.reasonKey('more'));
      await tap(tester, GiveBackSheet.sendKey);
      app.server.stories = <OpenStory>[openStory(version: 4)];
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(headline('1 Geschichte wartet'), findsOneWidget);
    });

    testWidgets('die offene Geschichte verschwindet beim Lesen', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      app.server.stories.removeAt(0);
      app.container.invalidate(app.openStories);
      await tester.pumpAndSettle();
      expect(headline('Diese Geschichte ist nicht mehr offen'), findsOneWidget);
      await tapText(tester, 'Weiter');
      expect(headline('Der Kiosk'), findsOneWidget);
    });

    testWidgets('Kontowechsel: von vorn, nichts vom vorigen', (tester) async {
      final EditorialApp app = EditorialApp(two());
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.take);
      app.signIn('bert');
      await tester.pumpAndSettle();
      expect(headline('2 Geschichten warten'), findsOneWidget);
      expect(app.works.read('bert'), isEmpty);
    });

    testWidgets('eine Änderung an Erschienenem lässt sich nur zurückgeben', (
      tester,
    ) async {
      await EditorialApp(<OpenStory>[openStory(targetFactId: 5)]).pump(tester);
      await tap(tester, EditorialKeys.begin);
      expect(find.textContaining('Übernehmen geht noch nicht'), findsOneWidget);
      expect(find.byKey(EditorialKeys.take), findsNothing);
      expect(find.byKey(EditorialKeys.giveBack), findsOneWidget);
    });

    testWidgets('eigene Geschichte: Hinweis beim Lesen und am Schluss', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp(<OpenStory>[
        openStory(isMine: true),
      ]);
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      expect(find.textContaining('selbst geschrieben'), findsOneWidget);
      await tap(tester, EditorialKeys.take);
      app.clipboard = sheet;
      await tap(tester, EditorialKeys.paste);
      await tap(tester, EditorialKeys.fits);
      expect(find.textContaining('selbst geschrieben'), findsOneWidget);
    });

    testWidgets('steht schon eine daneben, lässt sie sich lesen', (
      tester,
    ) async {
      await EditorialApp(<OpenStory>[
        openStory(
          nearby: const <NearbyStory>[
            NearbyStory(factId: 7, title: 'Der Brunnen', distanceMeters: 12),
          ],
        ),
      ]).pump(tester);
      await tap(tester, EditorialKeys.begin);
      expect(find.textContaining('Gleich daneben'), findsOneWidget);
      await tap(tester, EditorialKeys.nearby(7));
      expect(find.text('NACHBAR 7'), findsOneWidget);
    });

    testWidgets('mit Vorlesehilfe bleibt mehr Zeit', (tester) async {
      final EditorialApp app = EditorialApp()..hasScreenReader = true;
      await app.pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      await tap(tester, GiveBackSheet.reasonKey('more'));
      await tap(tester, GiveBackSheet.sendKey);
      await tester.pump(const Duration(seconds: 20));
      expect(app.server.returned, isEmpty);
      await tester.pump(const Duration(seconds: 11));
      expect(app.server.returned, hasLength(1));
    });

    testWidgets('Zurück am Handy geht einen Schritt, nicht hinaus', (
      tester,
    ) async {
      await EditorialApp().pump(tester);
      await tap(tester, EditorialKeys.begin);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(headline('1 Geschichte wartet'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('PROFIL'), findsOneWidget);
    });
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
            EditorialApp(<OpenStory>[
                openStory(
                  categoryId: null,
                  body: 'Ruf an unter 0551 1234567 oder www.beispiel.de.',
                  nearby: const <NearbyStory>[
                    NearbyStory(
                      factId: 7,
                      title: 'Der Brunnen',
                      distanceMeters: 12,
                    ),
                  ],
                  earlier: const EarlierVersion(
                    title: 'Uhr',
                    reason: 'Welche Uhr?',
                  ),
                ),
                openStory(id: 's2', title: 'Der Kiosk'),
              ])
              ..isDark = isDark
              ..language = language;
        await app.pump(tester, size: size, textScale: scale);
        Future<void> check(String where) async {
          expect(tester.takeException(), isNull, reason: where);
          expectNoBrokenWords(tester);
          expect(labelsCutOff(), isEmpty, reason: where);
          await expectMeetsGuidelines(tester);
        }

        await check('Übersicht');
        await tap(tester, EditorialKeys.begin);
        await check('Lesen');
        await tap(tester, EditorialKeys.giveBack);
        await check('Zurückgeben');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, EditorialKeys.take);
        await check('Kategorie');
        await tap(tester, EditorialKeys.category('hist'));
        await check('Übersetzung');
        app.clipboard = sheet;
        await tap(tester, EditorialKeys.paste);
        await check('Vergleichen');
        await tap(tester, EditorialKeys.fits);
        await check('Letzter Blick');
        await tap(tester, EditorialKeys.publish);
        await check('Nach der Entscheidung');
        await tap(tester, EditorialFrame.backKey);
        await tap(tester, EditorialKeys.decided);
        await check('Zuletzt entschieden');
        await tester.pump(const Duration(seconds: 11));
        await tester.pumpAndSettle();
      });
    }

    testWidgets('der Satz und sein Knopf stehen über der Tastatur', (
      tester,
    ) async {
      final EditorialApp app = EditorialApp();
      await app.pump(tester, size: const Size(320, 568));
      await tap(tester, EditorialKeys.begin);
      await tap(tester, EditorialKeys.giveBack);
      await tester.tap(find.byKey(GiveBackSheet.noteKey));
      await openKeyboard(tester, height: 250);
      await tester.enterText(find.byKey(GiveBackSheet.noteKey), 'Hallo');
      await tester.pumpAndSettle();
      expectAboveKeyboard(tester, find.byKey(GiveBackSheet.sendKey));
    });
  });
}
