import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/keyboard.dart';
import '../../../support/text_layout.dart';
import '../fake_moderation_repository.dart';

/// Melden und Blockieren an Geschichte und Spielerkarte (P84).
void main() {
  late FakeModerationRepository repository;
  late int blocked;
  late int signIns;
  late List<BlockScope> reloads;
  late GoRouter router;
  late List<Uri> opened;
  setUp(() {
    repository = FakeModerationRepository();
    blocked = 0;
    signIns = 0;
    reloads = <BlockScope>[];
    opened = <Uri>[];
  });

  Future<void> pump(
    WidgetTester tester, {
    required ModerationTarget target,
    bool canBlock = true,
    bool signedIn = true,
    String? playerName,
  }) async {
    tester.view
      ..physicalSize = const Size(390 * 3, 844 * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/anderswo',
          builder: (BuildContext context, GoRouterState state) =>
              const SizedBox.shrink(),
        ),
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            body: Center(
              child: ModerationActions(
                target: target,
                onSignIn: () => signIns++,
                canBlock: canBlock,
                playerName: playerName,
                onBlocked: () => blocked++,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          moderationRepositoryProvider.overrideWithValue(repository),
          moderationSignedInProvider.overrideWithValue(signedIn),
          moderationReloadProvider.overrideWithValue(reloads.add),
          linkOpenerProvider.overrideWithValue(_Opener(opened)),
        ],
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
  }

  Future<void> closeDialog(WidgetTester tester) async {
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
  }

  testWidgets('Geschichte melden: Grund wählen, Satz dazu, absenden', (
    tester,
  ) async {
    await pump(tester, target: const StoryTarget(42));

    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    expect(find.text('Gibt sich als jemand anderes aus'), findsNothing);

    // Ohne Grund ist der Knopf gesperrt.
    await tester.tap(find.byKey(ModerationActions.sendButtonKey));
    await tester.pumpAndSettle();
    expect(repository.reports, isEmpty);

    await tester.tap(find.text('Private Angaben über andere'));
    await tester.enterText(
      find.byKey(ModerationActions.detailsFieldKey),
      'Nennt eine Adresse',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
    await tester.tap(find.byKey(ModerationActions.sendButtonKey));
    await tester.pumpAndSettle();

    expect(repository.reports.single, (
      const StoryTarget(42),
      ReportReason.personalData,
      'Nennt eine Adresse',
    ));
    expect(
      find.text('Danke für deine Meldung. Wir sehen sie uns an.'),
      findsOneWidget,
    );
    await closeDialog(tester);
    expect(blocked, 0);
  });

  testWidgets('beim Schreiben stehen Zähler und beide Knöpfe über der Tastatur '
      '(P121, E-694)', (WidgetTester tester) async {
    await pump(tester, target: const StoryTarget(42));
    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    final Finder field = find.byKey(ModerationActions.detailsFieldKey);
    await tester.ensureVisible(field);
    await tester.tap(field);
    await openKeyboard(tester);
    expectAboveKeyboard(tester, field);
    expectAboveKeyboard(tester, find.text('0/500'));
    expectAboveKeyboard(tester, find.byKey(ModerationActions.sendButtonKey));
    expectAboveKeyboard(tester, find.text('Abbrechen'));

    // Das Feld wächst auf vier Zeilen.
    const String long = 'eins\nzwei\ndrei\nvier\nfünf';
    await tester.enterText(field, long);
    await tester.pumpAndSettle();
    expectAboveKeyboard(tester, find.text('${long.length}/500'));
    expectAboveKeyboard(tester, find.text('Abbrechen'));
  });

  testWidgets('ist für alles zu wenig Platz, bleibt die Zeile im Bild, in der '
      'man schreibt', (WidgetTester tester) async {
    await pump(tester, target: const StoryTarget(42));
    tester.view.physicalSize = const Size(320 * 3, 480 * 3);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ModerationActions.reportButtonKey));
    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    expect(labelsCutOff(), isEmpty);
    final Finder field = find.byKey(ModerationActions.detailsFieldKey);
    await tester.ensureVisible(field);
    await tester.showKeyboard(field);
    await openKeyboard(tester, height: 260);
    final Rect caret = tester
        .state<EditableTextState>(
          find.descendant(of: field, matching: find.byType(EditableText)),
        )
        .renderEditable
        .getLocalRectForCaret(const TextPosition(offset: 0));
    final Offset top = tester.getTopLeft(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(top.dy + caret.top, greaterThanOrEqualTo(0));
    expect(top.dy + caret.bottom, lessThanOrEqualTo(480 - 260));
  });

  // P115, am Emulator gesehen: der Knopf war voll rot und tat nichts.
  testWidgets('ohne Grund ist „Melden“ gesperrt', (tester) async {
    await pump(tester, target: const StoryTarget(42));
    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();

    PrimaryButton button() =>
        tester.widget(find.byKey(ModerationActions.sendButtonKey));
    expect(button().onPressed, isNull);

    await tester.tap(find.byType(RadioListTile<ReportReason>).first);
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('schon gemeldet sagt das', (tester) async {
    repository.outcome = ReportOutcome.alreadyReported;
    await pump(
      tester,
      target: const PlayerTarget('h-bert'),
      playerName: 'bert',
    );

    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    expect(find.text('bert melden'), findsOneWidget);
    await tester.tap(find.text('Gibt sich als jemand anderes aus'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
    await tester.tap(find.byKey(ModerationActions.sendButtonKey));
    await tester.pumpAndSettle();

    expect(
      find.text('Das hast du schon gemeldet. Wir sehen es uns an.'),
      findsOneWidget,
    );
  });

  // E6, E-447: der Server zählt Codepunkte, das Feld zählte sichtbare Zeichen.
  testWidgets('eine Begründung über 500 Codepunkte geht nicht hinaus', (
    tester,
  ) async {
    await pump(tester, target: const StoryTarget(42));
    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Werbung oder Spam'));

    Future<void> send(String details) async {
      await tester.enterText(
        find.byKey(ModerationActions.detailsFieldKey),
        details,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
      await tester.tap(find.byKey(ModerationActions.sendButtonKey));
      await tester.pumpAndSettle();
    }

    // 101 Familien sind 101 sichtbare Zeichen und 505 Codepunkte.
    const String family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
    expect(family.runes, hasLength(5));
    await send(family * 101);
    expect(repository.reports, isEmpty);
    expect(find.text('505/500'), findsOneWidget);

    await send(family * 100);
    expect(repository.reports.single.$3, family * 100);
  });

  testWidgets('Blockieren fragt erst und meldet den Block danach', (
    tester,
  ) async {
    await pump(
      tester,
      target: const PlayerTarget('h-bert'),
      playerName: 'bert',
    );

    await tester.tap(find.byKey(ModerationActions.blockButtonKey));
    await tester.pumpAndSettle();
    expect(find.text('bert blockieren?'), findsOneWidget);
    // P98: vorher sagen, dass es kein Weg ohne Rückkehr ist.
    expect(
      find.textContaining('Das kannst du später wieder aufheben.'),
      findsOneWidget,
    );

    // Abbrechen tut nichts.
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(repository.blocks, isEmpty);

    await tester.tap(find.byKey(ModerationActions.blockButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ModerationActions.confirmBlockKey));
    await tester.pumpAndSettle();

    expect(repository.blocks.single, const PlayerTarget('h-bert'));
    expect(
      find.text(
        'bert ist blockiert. Aufheben kannst du das im Profil unter '
        '„Rechtliches & Konto“ bei „Blockierte Personen“.',
      ),
      findsOneWidget,
    );
    expect(blocked, 0, reason: 'erst nach dem Dialog');
    await closeDialog(tester);
    expect(blocked, 1);
  });

  testWidgets('wer die Seite während des Blocks verlässt, sieht die Inhalte '
      'trotzdem nicht mehr (E-274)', (tester) async {
    repository.gate = Completer<void>();
    await pump(tester, target: const StoryTarget(5));
    await tester.tap(find.byKey(ModerationActions.blockButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ModerationActions.confirmBlockKey));
    await tester.pumpAndSettle();

    router.go('/anderswo');
    await tester.pumpAndSettle();
    repository.gate!.complete();
    await tester.pumpAndSettle();

    expect(reloads, <BlockScope>[BlockScope.stories]);
  });

  testWidgets('eine redaktionelle Geschichte hat niemanden zum Blockieren', (
    tester,
  ) async {
    await pump(tester, target: const StoryTarget(1), canBlock: false);

    expect(find.byKey(ModerationActions.reportButtonKey), findsOneWidget);
    expect(find.byKey(ModerationActions.blockButtonKey), findsNothing);
  });

  testWidgets('fehlt die Funktion auf dem Server, steht das da', (
    tester,
  ) async {
    repository.failure = const ModerationFailure(
      ModerationFailureKind.notAvailableYet,
      'PGRST202',
    );
    await pump(tester, target: const StoryTarget(5));

    await tester.tap(find.byKey(ModerationActions.blockButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ModerationActions.confirmBlockKey));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Melden und Blockieren sind noch nicht freigeschaltet. Versuch es in ein paar Tagen wieder.',
      ),
      findsOneWidget,
    );
    await closeDialog(tester);
    expect(blocked, 0);
  });

  testWidgets('ohne Konto sagt die App das, ohne zu fragen; beim Melden steht '
      'auch die Support-Adresse da (E-818)', (tester) async {
    await pump(tester, target: const StoryTarget(5), signedIn: false);
    const String hint =
        'Melden und Blockieren gehen nur mit Konto. Melde dich an und versuch es noch einmal.';

    await tester.tap(find.byKey(ModerationActions.blockButtonKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ModerationActions.confirmBlockKey), findsNothing);
    expect(find.text(hint), findsOneWidget);
    // Fürs Blockieren gibt es ohne Konto auch per Mail keinen Weg.
    expect(find.byKey(ModerationActions.mailKey), findsNothing);
    await closeDialog(tester);

    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ModerationActions.sendButtonKey), findsNothing);
    expect(
      find.text(
        'Zum Melden brauchst du ein Konto. Ohne Konto schreib uns eine Mail:\n'
        'support@fact-guide.com',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(ModerationActions.mailKey));
    await tester.pumpAndSettle();
    // Damit die Redaktion die Geschichte findet.
    expect(opened.single.path, 'support@fact-guide.com');
    expect(opened.single.queryParameters['subject'], 'Geschichte melden (5)');
    expect(repository.blocks, isEmpty);
    expect(repository.reports, isEmpty);

    // E-337: der Hinweis hatte nur „Schließen“, wer sich anmelden wollte, musste
    // die Stelle dafür selbst suchen.
    expect(signIns, 0);
    await tester.tap(find.byKey(ModerationActions.signInKey));
    await tester.pumpAndSettle();
    expect(signIns, 1);
    expect(find.text(hint), findsNothing);
  });

  // Die Kommentare unter einer Geschichte liest auch ein Gast.
  testWidgets('E-883: ein Gast meldet einen Kommentar per Mail', (
    tester,
  ) async {
    await pump(tester, target: const CommentTarget('k-7'), signedIn: false);
    await tester.tap(find.byKey(ModerationActions.reportButtonKey));
    await tester.pumpAndSettle();
    expect(find.textContaining('support@fact-guide.com'), findsOneWidget);
    await tester.tap(find.byKey(ModerationActions.mailKey));
    await tester.pumpAndSettle();
    expect(opened.single.path, 'support@fact-guide.com');
    expect(opened.single.queryParameters['subject'], 'Kommentar melden (k-7)');
  });
}

final class _Opener implements LinkOpener {
  const _Opener(this.opened);

  final List<Uri> opened;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}
