import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:fact_app/features/comments/presentation/pages/comment_review_screen.dart';
import 'package:fact_app/features/comments/presentation/pages/my_comments_screen.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_card.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/keyboard.dart';
import '../../../support/text_layout.dart';
import '../../../support/unbroken_words.dart';
import '../fake_comment_server.dart';
import 'comment_harness.dart';

/// „Meine Kommentare“ (D) und die Prüfseite (E) gegen den Fake.
void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  final AppStrings de = AppStrings.of(AppLanguage.de);
  late FakeCommentServer server;
  late List<int> opened;
  late int closed;
  late int signIns;

  setUp(() {
    server = FakeCommentServer()..story(storyId);
    server.account('anna');
    server.account('mod').isModerator = true;
    opened = <int>[];
    closed = 0;
    signIns = 0;
  });

  Future<CommentApp> pump(
    WidgetTester tester,
    Widget page, {
    String? account,
    Size size = const Size(390, 1600),
    double textScale = 1,
    bool isDark = false,
    AppLanguage language = AppLanguage.de,
  }) async {
    await tester.pumpWidget(const SizedBox());
    final CommentApp app = CommentApp(server, account: account)
      ..isDark = isDark
      ..language = language;
    await app.pump(
      tester,
      size: size,
      textScale: textScale,
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) => page,
        ),
      ],
    );
    return app;
  }

  Future<void> tapOn(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  group('Meine Kommentare', () {
    MyCommentsScreen page() => MyCommentsScreen(
      onClose: () => closed++,
      onSignIn: () => signIns++,
      onOpenStory: opened.add,
    );

    testWidgets('jeder Zustand mit Titel und Datum, ohne welche ein Satz '
        '(D1)', (WidgetTester tester) async {
      await pump(tester, page(), account: 'anna');
      expect(find.text(de.text('comments.mine.empty')), findsOneWidget);

      server.now = DateTime.utc(2026, 12, 23, 12);
      for (final CommentState state in <CommentState>[
        CommentState.pending,
        CommentState.visible,
        CommentState.rejected,
        CommentState.removed,
      ]) {
        server.seed(
          storyId,
          'anna',
          'Text ${state.name}',
          state: state,
          reason:
              state == CommentState.rejected || state == CommentState.removed
              ? CommentReason.offTopic
              : null,
        );
      }
      await pump(tester, page(), account: 'anna');
      expect(find.text('Der Turm'), findsNWidgets(4));
      expect(find.text('23. Dez. 2026'), findsNWidgets(4));
      expect(find.text(de.text('comments.pending')), findsOneWidget);
      expect(find.text(de.text('comments.visible')), findsOneWidget);
      expect(
        find.text('Nicht veröffentlicht: Hat nichts mit dem Ort zu tun'),
        findsOneWidget,
      );
      expect(
        find.text('Entfernt: Hat nichts mit dem Ort zu tun'),
        findsOneWidget,
      );
      expect(
        find.text('Siehst du das anders? Schreib an support@fact-guide.com.'),
        findsNWidgets(2),
      );
      await tapOn(tester, find.text('Der Turm').first);
      expect(opened, <int>[storyId]);
    });

    testWidgets('jeder Grund hat seinen Satz, ein unbekannter fehlt ohne Loch '
        '(D2)', (WidgetTester tester) async {
      for (final CommentReason? reason in <CommentReason?>[
        ...CommentReason.values,
        null,
      ]) {
        server.rows.clear();
        server.seed(
          storyId,
          'anna',
          'Meiner',
          state: CommentState.rejected,
          reason: reason,
          note: 'Eine Notiz.',
        );
        await pump(tester, page(), account: 'anna');
        expect(
          find.text(
            reason == null
                ? 'Nicht veröffentlicht'
                : 'Nicht veröffentlicht: '
                      '${de.text('comments.reason.${reason.wireName}')}',
          ),
          findsOneWidget,
        );
        expect(find.text('Eine Notiz.'), findsOneWidget);
      }
    });

    testWidgets('löschen geht auch mit abgeschalteten Kommentaren und ohne '
        'sichtbare Geschichte (D3, D4)', (WidgetTester tester) async {
      server
        ..commentsEnabled = false
        ..stories[storyId]!.author = 'vera'
        ..account('vera')
        ..seed(storyId, 'anna', 'Meiner');
      server.accounts['anna']!.blockedStoryAuthors.add('vera');
      await pump(tester, page(), account: 'anna');
      expect(find.text('Geschichte nicht mehr verfügbar'), findsOneWidget);
      final String id = server.rows.single.id;
      expect(find.byKey(MyCommentsScreen.storyKey(id)), findsNothing);
      await tapOn(tester, find.byKey(CommentCard.deleteKey(id)));
      await tester.tap(find.byKey(CommentDialog.primaryKey));
      await tester.pumpAndSettle();
      expect(server.rows.single.state, CommentState.deleted);
      expect(find.text(de.text('comments.mine.empty')), findsOneWidget);
    });

    testWidgets('ein Gast sieht den Weg zur Anmeldung und keine Anfrage geht '
        'hinaus', (WidgetTester tester) async {
      await pump(tester, page());
      expect(server.calls, isEmpty);
      await tapOn(tester, find.text('Anmelden'));
      expect(signIns, 1);
    });

    testWidgets('ohne Netz ein Satz, „Noch einmal“ holt die Liste', (
      WidgetTester tester,
    ) async {
      server
        ..seed(storyId, 'anna', 'Meiner')
        ..failNext['mine'] = <CommentFailure>[
          const CommentFailure(CommentFailureKind.offline),
        ];
      await pump(tester, page(), account: 'anna');
      expect(find.text(de.text('comments.listFailed')), findsOneWidget);
      await tapOn(tester, find.text('Noch einmal'));
      expect(find.text('Meiner'), findsOneWidget);
    });
  });

  group('Prüfseite', () {
    CommentReviewScreen page() =>
        CommentReviewScreen(onClose: () => closed++, onSignIn: () => signIns++);

    Finder button(String id, CommentDecision decision) =>
        find.byKey(CommentReviewScreen.decisionKey(id, decision));

    testWidgets('51 wartende, der letzte kommt beim Scrollen; Treffer und '
        'gesperrter Name sind zu sehen (E1)', (WidgetTester tester) async {
      for (int i = 0; i < 51; i++) {
        server.seed(
          storyId,
          'anna',
          'Text $i',
          state: CommentState.pending,
          age: Duration(hours: 60 - i),
        );
      }
      server.reviewWords.add('trottel');
      server.rows.first.body = 'So ein Trottel.';
      server.bannedNames.add('anna');
      await pump(tester, page(), account: 'mod');
      expect(find.text('anna'), findsWidgets);
      expect(find.text('Prüfliste: trottel'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Text 50'),
        900,
        maxScrolls: 100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(server.calls.where((String c) => c.startsWith('queue')).length, 2);
    });

    testWidgets('unter „Nicht angesehen“ stehen Konten mit frischer Ablehnung '
        'oben (E1)', (WidgetTester tester) async {
      server
        ..account('carl')
        ..seed(storyId, 'carl', 'Älter', age: const Duration(hours: 9))
        ..seed(
          storyId,
          'anna',
          'Weg',
          state: CommentState.removed,
          reason: CommentReason.spam,
        )
        ..seed(storyId, 'anna', 'Jünger');
      await pump(tester, page(), account: 'mod');
      await tapOn(
        tester,
        find.byKey(CommentReviewScreen.queueKey(CommentQueue.unchecked)),
      );
      expect(
        tester.getTopLeft(find.text('Jünger')).dy,
        lessThan(tester.getTopLeft(find.text('Älter')).dy),
      );
      expect(find.text('1 Ablehnung in 90 Tagen'), findsOneWidget);
    });

    testWidgets('ohne Rolle ein Satz und der Weg zurück (E2)', (
      WidgetTester tester,
    ) async {
      await pump(tester, page(), account: 'anna');
      expect(find.text(de.text('comments.review.notAllowed')), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      await tapOn(tester, find.text('Zurück'));
      expect(closed, 1);
    });

    testWidgets('ohne Funktion auf dem Server steht das da', (
      WidgetTester tester,
    ) async {
      server.failNext['queue'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.notAvailableYet),
      ];
      await pump(tester, page(), account: 'mod');
      expect(find.text(de.text('comments.review.notReady')), findsOneWidget);
    });

    testWidgets('freigeben nimmt ihn aus der Liste und zeigt ihn allen', (
      WidgetTester tester,
    ) async {
      server.seed(storyId, 'anna', 'Meiner', state: CommentState.pending);
      final String id = server.rows.single.id;
      await pump(tester, page(), account: 'mod');
      await tapOn(tester, button(id, CommentDecision.approve));
      expect(server.rows.single.state, CommentState.visible);
      expect(find.text(de.text('comments.review.empty')), findsOneWidget);
    });

    testWidgets('ablehnen braucht einen Grund, „Anderer Grund“ eine Notiz '
        '(E3)', (WidgetTester tester) async {
      server.seed(storyId, 'anna', 'Meiner', state: CommentState.pending);
      final String id = server.rows.single.id;
      await pump(tester, page(), account: 'mod');
      await tapOn(tester, button(id, CommentDecision.reject));
      final Finder confirm = find.byKey(CommentReviewScreen.confirmKey);
      await tapOn(tester, confirm);
      expect(server.rows.single.state, CommentState.pending);
      await tapOn(tester, find.byKey(const Key('review-reason-other')));
      expect(find.text(de.text('comments.review.noteNeeded')), findsOneWidget);
      await tapOn(tester, confirm);
      expect(server.rows.single.state, CommentState.pending);
      await tester.enterText(
        find.byKey(CommentReviewScreen.noteKey),
        'a' * 501,
      );
      await tester.pumpAndSettle();
      await tapOn(tester, confirm);
      expect(server.rows.single.state, CommentState.pending);
      await tester.enterText(
        find.byKey(CommentReviewScreen.noteKey),
        'Bitte ohne Namen.',
      );
      // P121, E-694: beim Schreiben bleibt alles über der Tastatur.
      await openKeyboard(tester);
      expectAboveKeyboard(tester, find.byKey(CommentReviewScreen.noteKey));
      expectAboveKeyboard(tester, confirm);
      expectAboveKeyboard(tester, find.text('Abbrechen'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tapOn(tester, confirm);
      expect(server.rows.single.state, CommentState.rejected);
      expect(server.rows.single.note, 'Bitte ohne Namen.');
      expect(find.text('Meiner'), findsNothing);
    });

    testWidgets('war jemand schneller, steht das da und die Liste ist neu '
        '(E4)', (WidgetTester tester) async {
      server.seed(storyId, 'anna', 'Meiner', state: CommentState.pending);
      final String id = server.rows.single.id;
      await pump(tester, page(), account: 'mod');
      server.rows.single
        ..state = CommentState.visible
        ..visibleAt = server.now;
      await tapOn(tester, button(id, CommentDecision.approve));
      expect(find.text(de.text('comments.review.conflict')), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.text('Meiner'), findsNothing);
    });

    testWidgets('Antwort verloren: derselbe Knopf noch einmal, dieselbe '
        'Kennung (E5)', (WidgetTester tester) async {
      server.seed(storyId, 'anna', 'Meiner', state: CommentState.pending);
      final String id = server.rows.single.id;
      await pump(tester, page(), account: 'mod');
      server.loseAnswer.add('decide');
      await tapOn(tester, button(id, CommentDecision.approve));
      expect(find.text(de.text('comments.review.unclear')), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      await tapOn(tester, button(id, CommentDecision.approve));
      // Mit neuer Kennung stünde hier „Schon entschieden“.
      expect(find.byType(CommentDialog), findsNothing);
      expect(find.text(de.text('comments.review.empty')), findsOneWidget);
    });

    testWidgets('gemeldet und inzwischen gelöscht: die Abschrift steht da, '
        'und „Angesehen“ schließt die Meldung', (WidgetTester tester) async {
      server
        ..account('bert')
        ..seed(storyId, 'anna', 'Meiner');
      final String id = server.rows.single.id;
      server.report(id, 'bert');
      await server.asUser('anna').delete(id, operationId: 'o');
      await pump(tester, page(), account: 'mod');
      await tapOn(
        tester,
        find.byKey(CommentReviewScreen.queueKey(CommentQueue.reported)),
      );
      expect(find.text(de.text('comments.review.deleted')), findsOneWidget);
      expect(find.text('Meiner'), findsOneWidget);
      expect(find.text('1 offene Meldung'), findsOneWidget);
      await tapOn(tester, button(id, CommentDecision.check));
      expect(find.text(de.text('comments.review.empty')), findsOneWidget);
      expect(server.rows.single.refusedAt, isNull);
    });

    testWidgets('nach einem Widerspruch zeigt „Doch zeigen“ ihn wieder', (
      WidgetTester tester,
    ) async {
      server.seed(
        storyId,
        'anna',
        'Meiner',
        state: CommentState.rejected,
        reason: CommentReason.spam,
      );
      final String id = server.rows.single.id;
      await pump(tester, page(), account: 'mod');
      await tapOn(
        tester,
        find.byKey(CommentReviewScreen.queueKey(CommentQueue.refused)),
      );
      await tapOn(tester, button(id, CommentDecision.restore));
      expect(server.rows.single.state, CommentState.visible);
    });
  });

  group('auf jedem Gerät', () {
    for (final (String name, Size size, double scale)
        in <(String, Size, double)>[
          ('390 dp', const Size(390, 1600), 1),
          ('320 dp, Schrift 3.0', const Size(320, 1600), 3),
        ]) {
      for (final bool isDark in <bool>[false, true]) {
        for (final AppLanguage language in AppLanguage.values) {
          testWidgets('$name, ${isDark ? 'dunkel' : 'hell'}, '
              '${language.code}', (WidgetTester tester) async {
            server
              ..account('bert')
              ..seed(
                storyId,
                'anna',
                'x' * 300,
                state: CommentState.rejected,
                reason: CommentReason.outdated,
                note: 'Eine Notiz.',
              )
              ..seed(storyId, 'anna', 'Wartet.', state: CommentState.pending);
            for (final (Widget page, String account) in <(Widget, String)>[
              (
                MyCommentsScreen(
                  onClose: () {},
                  onSignIn: () {},
                  onOpenStory: (_) {},
                ),
                'anna',
              ),
              (CommentReviewScreen(onClose: () {}, onSignIn: () {}), 'mod'),
            ]) {
              await pump(
                tester,
                page,
                account: account,
                size: size,
                textScale: scale,
                isDark: isDark,
                language: language,
              );
              expect(tester.takeException(), isNull);
              expect(textsSmallerThan(11), isEmpty);
              expect(labelsCutOff(), isEmpty);
              await expectMeetsGuidelines(tester);
            }
            for (final CommentQueue queue in CommentQueue.values) {
              expectNoBrokenWords(
                tester,
                within: find.byKey(CommentReviewScreen.queueKey(queue)),
              );
            }
            await tapOn(
              tester,
              decisionButton(server.rows.last.id, CommentDecision.reject),
            );
            expect(tester.takeException(), isNull);
            expect(labelsCutOff(), isEmpty);
            await expectMeetsGuidelines(tester);
          });
        }
      }
    }
  });
}

Finder decisionButton(String id, CommentDecision decision) =>
    find.byKey(CommentReviewScreen.decisionKey(id, decision));
