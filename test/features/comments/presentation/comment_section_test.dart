import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_card.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_field.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_pieces.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_reactions.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_section.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_sheet.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/text_layout.dart';
import '../fake_comment_server.dart';
import 'comment_harness.dart';

/// Feld, Karten, Herz und Blatt auf der echten Akte, gegen den Fake.
void main() {
  setUpAll(loadAppFonts);
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  late FakeCommentServer server;
  setUp(() {
    server = FakeCommentServer()..story(storyId);
  });

  final AppStrings de = AppStrings.of(AppLanguage.de);
  final AppStrings en = AppStrings.of(AppLanguage.en);

  String member([String name = 'anna']) {
    server.account(name)
      ..collected.add(storyId)
      ..visited.add(storyId);
    return name;
  }

  void seed(int count) {
    for (int i = 1; i <= count; i++) {
      server.seed(
        storyId,
        'bert$i',
        'Kommentar Nummer $i',
        age: Duration(hours: i),
      );
    }
  }

  Finder field() => find.byKey(CommentField.inputKey);
  Finder sendButton() => find.byKey(CommentField.sendKey);

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder target) async {
    await scrollTo(tester, target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> write(WidgetTester tester, String text) async {
    await scrollTo(tester, field());
    await tester.enterText(field(), text);
    await tester.pump();
  }

  bool canSend(WidgetTester tester) => tester
      .getSemantics(sendButton())
      .getSemanticsData()
      .flagsCollection
      .isEnabled
      .toBoolOrNull()!;

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(field()).controller!.text;

  group('Lesen', () {
    for (final (int count, int cards, String? all) in <(int, int, String?)>[
      (0, 0, null),
      (1, 1, null),
      (3, 3, null),
      (4, 3, 'Alle 4 Kommentare'),
      (12, 3, 'Alle 12 Kommentare'),
    ]) {
      testWidgets('$count Kommentare als Gast (A1)', (
        WidgetTester tester,
      ) async {
        seed(count);
        await CommentApp(server).pump(tester);
        expect(find.byType(CommentCard), findsNWidgets(cards));
        expect(
          find.text(de.text('comments.empty')),
          count == 0 ? findsOneWidget : findsNothing,
        );
        expect(find.byKey(CommentSection.allKey), switch (all) {
          null => findsNothing,
          _ => findsOneWidget,
        });
        if (all != null) expect(find.text(all), findsOneWidget);
        expect(find.textContaining('0 Komm'), findsNothing);
      });
    }

    testWidgets('fern steht nichts da und geht keine Anfrage hinaus, vor Ort '
        'schon (A2)', (WidgetTester tester) async {
      seed(1);
      final CommentApp far = CommentApp(server)
        ..isCollected = false
        ..gate = FactCollectGate.tooFar;
      await far.pump(tester);
      expect(find.byType(CommentSection), findsNothing);
      expect(find.byType(CommentReactions), findsNothing);
      expect(server.calls, isEmpty);

      final CommentApp near = CommentApp(server)
        ..isCollected = false
        ..gate = FactCollectGate.collectable;
      await tester.pumpWidget(const SizedBox());
      await near.pump(tester);
      expect(find.byType(CommentCard), findsOneWidget);
    });

    testWidgets('was der Server abschaltet oder nicht kennt, fehlt ohne '
        'Fehlerkasten (A3)', (WidgetTester tester) async {
      seed(1);
      server.commentsEnabled = false;
      await CommentApp(server).pump(tester);
      expect(find.byKey(CommentReactions.likeKey), findsOneWidget);
      expect(find.byKey(CommentReactions.countKey), findsNothing);
      expect(field(), findsNothing);
      expect(find.byType(CommentCard), findsNothing);

      for (final CommentFailureKind kind in <CommentFailureKind>[
        CommentFailureKind.notAvailableYet,
        CommentFailureKind.factUnavailable,
      ]) {
        server
          ..commentsEnabled = true
          ..failNext['page'] = <CommentFailure>[CommentFailure(kind)];
        await tester.pumpWidget(const SizedBox());
        await CommentApp(server).pump(tester);
        expect(find.byType(CommentNotice), findsNothing);
        expect(find.byKey(CommentReactions.likeKey), findsNothing);
        expect(field(), findsNothing);
      }

      server
        ..commentsEnabled = false
        ..likesEnabled = false;
      await tester.pumpWidget(const SizedBox());
      await CommentApp(server).pump(tester);
      expect(find.byKey(CommentReactions.likeKey), findsNothing);
      expect(field(), findsNothing);
    });

    testWidgets('ohne Netz ein Satz, „Noch einmal“ holt die Liste (A4)', (
      WidgetTester tester,
    ) async {
      seed(1);
      server.failNext['page'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.offline),
      ];
      await CommentApp(server).pump(tester);
      expect(find.text('Kommentare brauchen Netz.'), findsOneWidget);
      await tapOn(tester, find.byKey(CommentSection.retryKey));
      expect(find.byType(CommentCard), findsOneWidget);
    });

    testWidgets('solange geladen wird, steht ein Platzhalter da (A4)', (
      WidgetTester tester,
    ) async {
      seed(1);
      final Completer<void> gate = Completer<void>();
      server.gates['page'] = gate;
      await CommentApp(server).pump(tester, settle: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(CommentSection.loadingKey), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CommentCard), findsOneWidget);
    });

    testWidgets('die Zeit rechnet mit der Uhr des Servers (A5)', (
      WidgetTester tester,
    ) async {
      server
        ..now = DateTime.now().toUtc().add(const Duration(days: 2))
        ..seed(storyId, 'bert', 'Hallo');
      await CommentApp(server).pump(tester);
      expect(find.text('vor 2 Stunden'), findsOneWidget);
    });

    testWidgets('nur der fremdsprachige trägt sein Zeichen, und der Vorleser '
        'bekommt ein Element je Kommentar (A6)', (WidgetTester tester) async {
      server
        ..seed(storyId, 'bert', 'Die Glocke läutet.')
        ..seed(storyId, 'carl', 'Nice place.', language: 'en');
      final CommentApp app = CommentApp(server)..language = AppLanguage.en;
      await app.pump(tester);
      expect(find.text('DE'), findsOneWidget);
      expect(find.text('EN'), findsNothing);
      final Finder german = find.bySemanticsLabel(
        'bert, 2 hours ago, in German, Die Glocke läutet.',
      );
      expect(german, findsOneWidget);
      expect(
        tester
            .getSemantics(german)
            .attributedLabel
            .attributes
            .whereType<LocaleStringAttribute>()
            .single
            .locale,
        const Locale('de'),
      );
      expect(
        find.bySemanticsLabel('carl, 2 hours ago, Nice place.'),
        findsOneWidget,
      );
    });

    testWidgets('ein langer Text klappt nach acht Zeilen ein (A7)', (
      WidgetTester tester,
    ) async {
      final FakeCommentRow long = server.seed(
        storyId,
        'bert',
        List<String>.generate(100, (int i) => 'Zeile $i').join('\n'),
      );
      await CommentApp(server).pump(tester);
      final Finder text = find.textContaining('Zeile 99');
      final double folded = tester.getSize(text).height;
      await tapOn(tester, find.byKey(CommentCard.moreKey(long.id)));
      expect(tester.getSize(text).height, greaterThan(folded * 10));
      expect(find.text('Weniger anzeigen'), findsOneWidget);
    });

    testWidgets('das Blatt lädt je 20 nach, ohne einen doppelt oder keinen '
        'zu zeigen', (WidgetTester tester) async {
      seed(45);
      await CommentApp(server).pump(tester);
      await tapOn(tester, find.byKey(CommentSection.allKey));
      final Finder list = find.descendant(
        of: find.byType(CommentSheet),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.descendant(
          of: find.byType(CommentSheet),
          matching: find.text('Kommentar Nummer 45'),
        ),
        600,
        scrollable: list,
        maxScrolls: 100,
      );
      expect(server.calls.where((String c) => c.startsWith('page')).length, 3);
      await tapOn(tester, find.byKey(CommentSheet.closeKey));
      expect(find.byType(CommentSheet), findsNothing);
    });

    testWidgets('scheitert das Nachladen, steht dort ein Knopf', (
      WidgetTester tester,
    ) async {
      seed(25);
      await CommentApp(server).pump(tester);
      server.failNext['page'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.offline),
      ];
      await tapOn(tester, find.byKey(CommentSection.allKey));
      final Finder list = find.descendant(
        of: find.byType(CommentSheet),
        matching: find.byType(Scrollable),
      );
      final Finder retry = find.byKey(CommentListEnd.retryKey);
      await tester.scrollUntilVisible(retry, 600, scrollable: list);
      await tapOn(tester, retry);
      await tester.scrollUntilVisible(
        find.descendant(
          of: find.byType(CommentSheet),
          matching: find.text('Kommentar Nummer 25'),
        ),
        600,
        scrollable: list,
      );
    });

    testWidgets('ein Tipp auf die Zahl springt zu den Kommentaren', (
      WidgetTester tester,
    ) async {
      seed(2);
      await CommentApp(server).pump(tester, size: const Size(390, 600));
      await tapOn(tester, find.byKey(CommentReactions.countKey));
      expect(tester.getTopLeft(field()).dy, lessThan(600));
    });

    testWidgets('nach einem Block fehlt der Name nicht: ohne steht „Name '
        'ausgeblendet“, und Melden geht', (WidgetTester tester) async {
      server
        ..bannedNames.add('bert')
        ..seed(storyId, 'bert', 'Hallo');
      final String id = server.rows.single.id;
      await CommentApp(server).pump(tester);
      expect(find.text('Name ausgeblendet'), findsOneWidget);
      expect(find.text('MELDEN $id'), findsNothing);
      await tapOn(tester, find.byKey(CommentCard.optionsKey(id)));
      expect(find.text('MELDEN $id'), findsOneWidget);
    });
  });

  group('Schreiben', () {
    testWidgets('abgeschickt steht er oben mit „Wird noch geprüft“, das Feld '
        'ist leer (B1)', (WidgetTester tester) async {
      seed(1);
      await CommentApp(server, account: member()).pump(tester);
      await write(tester, '  Die Glocke läutet.  ');
      await tapOn(tester, sendButton());
      final CommentDraft sent = server.drafts.single;
      expect(sent.text, 'Die Glocke läutet.');
      expect(sent.languageCode, 'de');
      expect(fieldText(tester), isEmpty);
      final Finder first = find.byType(CommentCard).first;
      expect(
        find.descendant(of: first, matching: find.text('Die Glocke läutet.')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: first,
          matching: find.text(de.text('comments.pending')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('die Eingabetaste schickt ab, zweimal ist einmal (B2)', (
      WidgetTester tester,
    ) async {
      await CommentApp(server, account: member()).pump(tester);
      await write(tester, 'Hallo');
      final Completer<void> gate = Completer<void>();
      server.gates['post'] = gate;
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(canSend(tester), isFalse);
      await tester.tap(sendButton(), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(server.calls.where((String c) => c.startsWith('post')).length, 1);
    });

    testWidgets('ohne Netz bleibt der Text im offenen Feld (B3)', (
      WidgetTester tester,
    ) async {
      await CommentApp(server, account: member()).pump(tester);
      await write(tester, 'Hallo');
      server.failNext['post'] = <CommentFailure>[
        const CommentFailure(CommentFailureKind.offline),
      ];
      await tapOn(tester, sendButton());
      expect(find.text(de.text('comments.failure.offline')), findsOneWidget);
      expect(fieldText(tester), 'Hallo');
      expect(canSend(tester), isTrue);
    });

    testWidgets('verlorene Antwort: gesperrt, auch nach einem Neustart, und '
        '„Noch einmal senden“ macht daraus einen einzigen (B4, B5)', (
      WidgetTester tester,
    ) async {
      final CommentApp app = CommentApp(server, account: member());
      await app.pump(tester);
      await write(tester, 'Hallo');
      server.loseAnswer.add('post');
      await tapOn(tester, sendButton());
      expect(find.text(de.text('comments.failure.unclear')), findsOneWidget);
      expect(tester.widget<TextField>(field()).enabled, isFalse);

      await tester.pumpWidget(const SizedBox());
      final CommentApp again = CommentApp(server, account: 'anna')
        ..device = app.device;
      await again.pump(tester);
      expect(fieldText(tester), 'Hallo');
      expect(tester.widget<TextField>(field()).enabled, isFalse);
      await tapOn(tester, find.byKey(CommentField.sendAgainKey));
      expect(server.rows, hasLength(1));
      expect(fieldText(tester), isEmpty);
      expect(tester.widget<TextField>(field()).enabled, isTrue);
    });

    group('jeder Grund hat seinen Satz (B6)', () {
      final DateTime until = DateTime.utc(2027, 1, 5, 12);
      for (final (CommentFailureKind kind, String sentence)
          in <(CommentFailureKind, String)>[
            (
              CommentFailureKind.notCollected,
              'Sammle die Geschichte zuerst, dann kannst du schreiben.',
            ),
            (
              CommentFailureKind.usernameRequired,
              'Kommentare stehen unter deinem Benutzernamen. Such dir zuerst '
                  'einen aus.',
            ),
            (
              CommentFailureKind.factArchived,
              'Diese Geschichte ist archiviert. Neue Kommentare gehen nicht '
                  'mehr.',
            ),
            (
              CommentFailureKind.link,
              'Links gehen hier nicht. Schreib es bitte in eigenen Worten.',
            ),
            (
              CommentFailureKind.repeated,
              'Das hast du gerade schon geschrieben.',
            ),
            (
              CommentFailureKind.factLimit,
              'Drei Kommentare je Geschichte sind die Grenze. Lösch einen, '
                  'dann ist wieder Platz.',
            ),
            (
              CommentFailureKind.dayLimit,
              'Zehn Kommentare am Tag sind die Grenze. Weiter geht es ',
            ),
            (
              CommentFailureKind.paused,
              'Drei deiner Kommentare mussten wir ablehnen. Ab ',
            ),
            (
              CommentFailureKind.accountRequired,
              'Du bist nicht mehr angemeldet. Dein Text bleibt hier stehen.',
            ),
            (
              CommentFailureKind.badLength,
              'Ein Kommentar hat höchstens 500 Zeichen.',
            ),
            (
              CommentFailureKind.badLanguage,
              'Das hat nicht geklappt. Versuch es bitte noch einmal.',
            ),
          ]) {
        testWidgets(kind.name, (WidgetTester tester) async {
          await CommentApp(server, account: member()).pump(tester);
          await write(tester, 'Hallo');
          server.failNext['post'] = <CommentFailure>[
            CommentFailure(kind, until: until),
          ];
          await tapOn(tester, sendButton());
          expect(find.textContaining(sentence), findsOneWidget);
          expect(fieldText(tester), 'Hallo');
        });
      }
    });

    testWidgets('was der Server schon beim Laden ablehnt, sperrt das Feld mit '
        'Satz (B6)', (WidgetTester tester) async {
      server.account('anna');
      final CommentApp app = CommentApp(server, account: 'anna')
        ..isCollected = false
        ..gate = FactCollectGate.collectable;
      await app.pump(tester);
      expect(
        find.text(de.text('comments.failure.notCollected')),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(field()).enabled, isFalse);
    });

    testWidgets('gesammelt, aber noch nicht abgeglichen: der andere Satz und '
        'ein Anstoß (B9)', (WidgetTester tester) async {
      server.account('anna');
      final CommentApp app = CommentApp(server, account: 'anna');
      await app.pump(tester);
      expect(find.text(de.text('comments.failure.syncing')), findsOneWidget);
      await tapOn(tester, find.byKey(CommentField.resyncKey));
      expect(app.resyncs, 1);
      server.accounts['anna']!.collected.add(storyId);
      app.container.read(commentReloadsProvider.notifier).request();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field()).enabled, isTrue);
    });

    testWidgets('eine archivierte zeigt kein Feld, es sei denn, ein Text '
        'steht noch darin', (WidgetTester tester) async {
      final CommentApp app = CommentApp(server, account: member());
      await app.pump(tester);
      await write(tester, 'Halb fertig');
      server.stories[storyId]!.isArchived = true;
      app.container.read(commentReloadsProvider.notifier).request();
      await tester.pumpAndSettle();
      expect(fieldText(tester), 'Halb fertig');
      expect(tester.widget<TextField>(field()).enabled, isFalse);

      await tester.pumpWidget(const SizedBox());
      await CommentApp(server, account: 'anna').pump(tester);
      expect(field(), findsNothing);
      expect(
        find.text(de.text('comments.failure.factArchived')),
        findsOneWidget,
      );
    });

    testWidgets('Zähler ab 400, gesperrt ab 501, ein Emoji zählt seine '
        'Codepunkte (B7)', (WidgetTester tester) async {
      await CommentApp(server, account: member()).pump(tester);
      for (final (String text, String? counter, bool isOpen)
          in <(String, String?, bool)>[
            ('a' * 399, null, true),
            ('a' * 400, '400/500', true),
            ('a' * 500, '500/500', true),
            ('a' * 501, '501/500', false),
            ('👨‍👩‍👧' * 100, '500/500', true),
            ('👨‍👩‍👧' * 101, '505/500', false),
            ('\u200b', null, false),
          ]) {
        await write(tester, text);
        expect(
          find.byKey(CommentField.counterKey),
          counter == null ? findsNothing : findsOneWidget,
        );
        if (counter != null) expect(find.text(counter), findsOneWidget);
        expect(canSend(tester), isOpen, reason: '${text.length}');
      }
    });

    testWidgets('ein Gast geht zur Anmeldung und findet seinen Text wieder '
        '(B9)', (WidgetTester tester) async {
      final CommentApp app = CommentApp(server);
      await app.pump(tester);
      await write(tester, 'Mein Text');
      await tapOn(tester, sendButton());
      expect(app.signIns, 1);
      expect(find.text('ANMELDUNG'), findsOneWidget);
      member();
      app.signIn('anna');
      await tester.pump();
      app.router.pop();
      await tester.pumpAndSettle();
      expect(fieldText(tester), 'Mein Text');
      await tapOn(tester, sendButton());
      expect(server.drafts.single.text, 'Mein Text');
    });

    testWidgets('wer die Anmeldung abbricht, gibt seinen Text nicht dem '
        'nächsten Konto (B9)', (WidgetTester tester) async {
      final CommentApp app = CommentApp(server);
      await app.pump(tester);
      await write(tester, 'Mein Text');
      await tapOn(tester, sendButton());
      app.router.pop();
      await tester.pumpAndSettle();
      expect(fieldText(tester), 'Mein Text');
      member();
      app.signIn('anna');
      await tester.pumpAndSettle();
      expect(fieldText(tester), isEmpty);
    });

    testWidgets('ohne Namen erst die Wahl, dann geht derselbe Text hinaus; '
        'abgebrochen bleibt er stehen (B10)', (WidgetTester tester) async {
      member();
      server.accounts['anna']!.username = null;
      final CommentApp app = CommentApp(server, account: 'anna');
      await app.pump(tester);
      expect(
        find.text(de.text('comments.failure.usernameRequired')),
        findsOneWidget,
      );
      await write(tester, 'Hallo');
      await tapOn(tester, sendButton());
      expect(server.drafts, isEmpty);
      expect(fieldText(tester), 'Hallo');
      app.onPickName = () async {
        server.accounts['anna']!.username = 'anna';
        return true;
      };
      await tapOn(tester, sendButton());
      expect(server.drafts.single.text, 'Hallo');
    });

    testWidgets('löschen fragt nach, Abbrechen ändert nichts (B12)', (
      WidgetTester tester,
    ) async {
      member();
      server.seed(storyId, 'anna', 'Meiner');
      final String id = server.rows.single.id;
      await CommentApp(server, account: 'anna').pump(tester);
      await tapOn(tester, find.byKey(CommentCard.deleteKey(id)));
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(find.text('Meiner'), findsOneWidget);
      await tapOn(tester, find.byKey(CommentCard.deleteKey(id)));
      await tester.tap(find.byKey(CommentDialog.primaryKey));
      await tester.pumpAndSettle();
      expect(find.text('Meiner'), findsNothing);
      expect(server.rows.single.state, CommentState.deleted);
    });

    testWidgets('scheitert das Löschen, steht er noch da und ein Dialog sagt '
        'es', (WidgetTester tester) async {
      member();
      server
        ..seed(storyId, 'anna', 'Meiner')
        ..failNext['delete'] = <CommentFailure>[
          const CommentFailure(CommentFailureKind.offline),
        ];
      await CommentApp(server, account: 'anna').pump(tester);
      await tapOn(
        tester,
        find.byKey(CommentCard.deleteKey(server.rows.single.id)),
      );
      await tester.tap(find.byKey(CommentDialog.primaryKey));
      await tester.pumpAndSettle();
      expect(find.text(de.text('comments.deleteFailed')), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.text('Meiner'), findsOneWidget);
    });

    testWidgets('gleich sichtbar: der Satz mit den Coins, und das Guthaben '
        'erfährt es (B13)', (WidgetTester tester) async {
      server.reviewMode = 'none';
      final CommentApp app = CommentApp(server, account: member());
      await app.pump(tester);
      expect(find.text(de.text('comments.coinsHint')), findsOneWidget);
      await write(tester, 'Hallo');
      await tapOn(tester, sendButton());
      expect(find.textContaining('+2 Coins'), findsOneWidget);
      expect(app.coins, hasLength(1));
      expect(find.text(de.text('comments.coinsHint')), findsNothing);
    });

    testWidgets('abgelehnt: Grund, Notiz und der Weg zum Widerspruch', (
      WidgetTester tester,
    ) async {
      member();
      server.seed(
        storyId,
        'anna',
        'Meiner',
        state: CommentState.rejected,
        reason: CommentReason.spam,
        note: 'Bitte ohne Reklame.',
      );
      final CommentApp app = CommentApp(server, account: 'anna');
      await app.pump(tester);
      expect(find.text('Nicht veröffentlicht: Werbung'), findsOneWidget);
      expect(find.text('Bitte ohne Reklame.'), findsOneWidget);
      await tapOn(tester, find.textContaining('support@fact-guide.com'));
      expect(app.opened.single.scheme, 'mailto');
      expect(app.opened.single.toString(), contains(server.rows.single.id));
    });
  });

  group('Herz', () {
    testWidgets('Zahl erst ab eins, der Vorleser hört Zustand und Zahl (C2)', (
      WidgetTester tester,
    ) async {
      await CommentApp(server, account: member()).pump(tester);
      final Finder heart = find.byKey(CommentReactions.likeKey);
      expect(
        find.descendant(of: heart, matching: find.text('0')),
        findsNothing,
      );
      await tapOn(tester, heart);
      expect(
        find.descendant(of: heart, matching: find.text('1')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Gefällt mir, 1'), findsOneWidget);
      expect(
        tester
            .getSemantics(heart)
            .getSemanticsData()
            .flagsCollection
            .isToggled
            .toBoolOrNull(),
        isTrue,
      );
      await tapOn(tester, heart);
      expect(
        find.descendant(of: heart, matching: find.text('1')),
        findsNothing,
      );
    });

    testWidgets('kommt es nicht an, steht es wieder leer da und ein Satz '
        'sagt warum (C5)', (WidgetTester tester) async {
      await CommentApp(server, account: member()).pump(tester);
      for (final (CommentFailureKind kind, String key)
          in <(CommentFailureKind, String)>[
            (CommentFailureKind.offline, 'comments.likeFailed'),
            (CommentFailureKind.likeLimit, 'comments.likeLimit'),
            (CommentFailureKind.factArchived, 'comments.likeGone'),
          ]) {
        server.failNext['like'] = <CommentFailure>[CommentFailure(kind)];
        await tapOn(tester, find.byKey(CommentReactions.likeKey));
        expect(find.text(de.text(key)), findsOneWidget);
        expect(find.text('🤍'), findsOneWidget);
      }
    });
  });

  group('auf jedem Gerät (A7)', () {
    for (final bool isDark in <bool>[false, true]) {
      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('320 dp, Schrift 3.0, '
            '${isDark ? 'dunkel' : 'hell'}, ${language.code}', (
          WidgetTester tester,
        ) async {
          member();
          server
            ..seed(storyId, 'bert', 'x' * 500)
            ..seed(storyId, 'carl', 'Schön dort.', language: 'de')
            ..seed(storyId, 'dora', 'Was there.', language: 'en')
            ..seed(storyId, 'emil', 'Noch einer.')
            ..seed(
              storyId,
              'anna',
              'Meiner',
              state: CommentState.rejected,
              reason: CommentReason.impersonation,
              note: 'Eine Notiz.',
            );
          final CommentApp app = CommentApp(server, account: 'anna')
            ..isDark = isDark
            ..language = language;
          await app.pump(tester, size: const Size(320, 568), textScale: 3);
          expect(tester.takeException(), isNull);
          await write(tester, 'a' * 450);
          expect(tester.takeException(), isNull);
          await tapOn(tester, field());
          await tapOn(
            tester,
            find.byKey(CommentCard.optionsKey(server.rows[1].id)),
          );
          expect(tester.takeException(), isNull);
          await tapOn(tester, find.byKey(CommentSection.allKey));
          expect(tester.takeException(), isNull);
          final AppStrings strings = language == AppLanguage.de ? de : en;
          expect(
            find.text(strings.plural('fact.commentCount', 4)),
            findsWidgets,
          );
        });
      }

      testWidgets('Tippflächen, Beschriftung und Kontrast, '
          '${isDark ? 'dunkel' : 'hell'}', (WidgetTester tester) async {
        member();
        server
          ..seed(storyId, 'bert', 'Die Glocke läutet.')
          ..seed(storyId, 'carl', 'Nice.', language: 'en')
          ..seed(storyId, 'dora', 'Gut.')
          ..seed(storyId, 'emil', 'Noch einer.')
          ..seed(storyId, 'anna', 'Wartet.', state: CommentState.pending);
        final CommentApp app = CommentApp(server, account: 'anna')
          ..isDark = isDark;
        await app.pump(tester, size: const Size(390, 1600));
        await write(tester, 'a' * 501);
        await tester.pumpAndSettle();
        await expectMeetsGuidelines(tester);
        await scrollTo(tester, find.byKey(CommentReactions.countKey));
        await expectMeetsGuidelines(tester);
        await tapOn(tester, find.byKey(CommentSection.allKey));
        await expectMeetsGuidelines(tester);
        expect(
          textsSmallerThan(11).where((String t) => t.contains('Komm')),
          isEmpty,
        );
      });
    }
  });
}
