import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/moderation/presentation/photo_report_button.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/unbroken_words.dart';
import '../fake_moderation_repository.dart';

/// Ein Foto melden (P127, F14; E5 in `docs/rebuild/nv1-fotos-faelle.md`).
void main() {
  setUpAll(loadAppFonts);

  const PhotoTarget target = PhotoTarget('p1');
  const Color yellow = Color(0xFFE8C547);
  late FakeModerationRepository repository;
  late List<String> gone;
  late List<Uri> opened;
  late int signIns;
  setUp(() {
    repository = FakeModerationRepository();
    gone = <String>[];
    opened = <Uri>[];
    signIns = 0;
  });

  Future<void> pump(
    WidgetTester tester, {
    bool signedIn = true,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          // Wie auf der Seite: ist das Foto weg, ist es der Knopf auch.
          builder: (_, _) => Scaffold(
            backgroundColor: yellow,
            body: Center(
              child: Consumer(
                builder: (_, WidgetRef ref, _) => ref.watch(_isGone)
                    ? const Text('OHNE FOTO')
                    : PhotoReportButton(
                        photoId: 'p1',
                        onSignIn: () => signIns++,
                      ),
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          moderationRepositoryProvider.overrideWithValue(repository),
          moderationSignedInProvider.overrideWithValue(signedIn),
          linkOpenerProvider.overrideWithValue(_Opener(opened)),
          moderationPhotoGoneProvider.overrideWith(
            (ref) => (String id) {
              gone.add(id);
              ref.read(_isGone.notifier).set();
            },
          ),
        ],
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> report(WidgetTester tester, String reason) async {
    await tester.tap(find.byKey(PhotoReportButton.buttonKey));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(reason));
    await tester.tap(find.text(reason));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
    await tester.tap(find.byKey(ModerationActions.sendButtonKey));
    await tester.pumpAndSettle();
  }

  testWidgets('E5: ein Gast bekommt „Anmelden“ und die Adresse, und keine '
      'Anfrage geht hinaus', (tester) async {
    await pump(tester, signedIn: false);
    await tester.tap(find.byKey(PhotoReportButton.buttonKey));
    await tester.pumpAndSettle();
    expect(find.byKey(ModerationActions.sendButtonKey), findsNothing);
    expect(find.textContaining('support@fact-guide.com'), findsOneWidget);

    await tester.tap(find.byKey(ModerationActions.mailKey));
    await tester.pumpAndSettle();
    expect(opened.single.scheme, 'mailto');
    expect(opened.single.path, 'support@fact-guide.com');
    // Damit die Redaktion das Foto findet.
    expect(Uri.decodeComponent(opened.single.query), contains('p1'));
    // Geht kein Mailprogramm auf, muss die Adresse noch dastehen.
    expect(find.textContaining('support@fact-guide.com'), findsOneWidget);

    await tester.tap(find.byKey(ModerationActions.signInKey));
    await tester.pumpAndSettle();
    expect(signIns, 1);
    expect(find.textContaining('support@fact-guide.com'), findsNothing);
    expect(repository.reports, isEmpty);
    expect(gone, isEmpty);
  });

  testWidgets('die zwei neuen Gründe stehen oben, und was zu einem Foto nicht '
      'passt, fehlt', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(PhotoReportButton.buttonKey));
    await tester.pumpAndSettle();
    expect(find.text('Foto melden'), findsOneWidget);
    expect(ReportReason.forTarget(target).take(2), <ReportReason>[
      ReportReason.depictsMe,
      ReportReason.myPhoto,
    ]);
    expect(find.text('Ich bin darauf zu sehen'), findsOneWidget);
    expect(find.text('Das ist mein Foto'), findsOneWidget);
    expect(find.text('Zeigt nicht diesen Ort'), findsOneWidget);
    expect(find.text('Das stimmt nicht'), findsNothing);
    expect(find.text('Gibt sich als jemand anderes aus'), findsNothing);
  });

  test('an einer Geschichte gibt es die neuen Gründe nicht, der Server lehnte '
      'sie ab', () {
    for (final ModerationTarget other in <ModerationTarget>[
      const StoryTarget(1),
      const PlayerTarget('h'),
      const CommentTarget('c'),
    ]) {
      expect(
        ReportReason.forTarget(other),
        isNot(
          anyOf(
            contains(ReportReason.depictsMe),
            contains(ReportReason.myPhoto),
          ),
        ),
      );
    }
  });

  testWidgets('eine dringende Meldung: das Foto ist weg, und der Dank steht '
      'trotzdem da', (tester) async {
    repository.outcome = ReportOutcome.hidden;
    await pump(tester);
    await report(tester, 'Ich bin darauf zu sehen');
    expect(repository.reports.single, (target, ReportReason.depictsMe, ''));
    expect(gone, <String>['p1']);
    expect(find.text('OHNE FOTO'), findsOneWidget);
    expect(
      find.text(
        'Danke für deine Meldung. Das Foto ist jetzt ausgeblendet, und wir '
        'sehen es uns an.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('wischt jemand das Blatt weg, während die Meldung läuft, '
      'verschwindet das Foto trotzdem', (tester) async {
    repository
      ..outcome = ReportOutcome.hidden
      ..gate = Completer<void>();
    await pump(tester);
    await report(tester, 'Das ist mein Foto');
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(gone, isEmpty);
    repository.gate!.complete();
    await tester.pumpAndSettle();
    expect(gone, <String>['p1']);
  });

  testWidgets('jede andere Meldung lässt das Foto stehen, auch nach einer '
      'Wiederherstellung', (tester) async {
    for (final ReportOutcome outcome in <ReportOutcome>[
      ReportOutcome.reported,
      ReportOutcome.alreadyReported,
    ]) {
      repository.outcome = outcome;
      await pump(tester);
      await report(tester, 'Ich bin darauf zu sehen');
      expect(gone, isEmpty);
      expect(find.byKey(PhotoReportButton.buttonKey), findsOneWidget);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('ist das Foto inzwischen weg, sagt die App das und nimmt es '
      'auch hier weg', (tester) async {
    repository.failure = const ModerationFailure(
      ModerationFailureKind.targetGone,
      '22023',
    );
    await pump(tester);
    await report(tester, 'Etwas anderes');
    expect(find.text('Das Foto ist nicht mehr zu sehen.'), findsOneWidget);
    expect(gone, <String>['p1']);
  });

  testWidgets('kein Netz: der Satz dazu, das Foto bleibt', (tester) async {
    repository.failure = const ModerationFailure(
      ModerationFailureKind.unavailable,
      'x',
    );
    await pump(tester);
    await report(tester, 'Ich bin darauf zu sehen');
    expect(gone, isEmpty);
    expect(find.textContaining('Prüf deine Verbindung'), findsOneWidget);
  });

  testWidgets('der Knopf hat einen Namen und lässt sich per Vorleser tippen', (
    tester,
  ) async {
    await pump(tester);
    await expectMeetsGuidelines(tester);
    expect(
      tester.getSemantics(find.byKey(PhotoReportButton.buttonKey)),
      isSemantics(
        label: 'Foto melden',
        isButton: true,
        hasTapAction: true,
        isEnabled: true,
        hasEnabledState: true,
      ),
    );
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('320 × 568, Schrift 3,0 (${language.code}): Hinweis an Gäste '
        'und Blatt bleiben lesbar', (tester) async {
      Future<void> open({required bool signedIn}) async {
        await pump(
          tester,
          signedIn: signedIn,
          language: language,
          size: const Size(320, 568),
          textScale: 3,
        );
        await tester.tap(find.byKey(PhotoReportButton.buttonKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await open(signedIn: false);
      expectNoBrokenWords(tester, within: find.byType(Dialog));
      await tester.ensureVisible(find.byKey(ModerationActions.mailKey));
      await open(signedIn: true);
      expectNoBrokenWords(
        tester,
        within: find.byType(RadioGroup<ReportReason>),
      );
      await tester.ensureVisible(find.byKey(ModerationActions.sendButtonKey));
    });
  }
}

final NotifierProvider<_Gone, bool> _isGone = NotifierProvider<_Gone, bool>(
  _Gone.new,
);

class _Gone extends Notifier<bool> {
  @override
  bool build() => false;

  void set() => state = true;
}

class _Opener implements LinkOpener {
  const _Opener(this.opened);

  final List<Uri> opened;

  /// Als gäbe es kein Mailprogramm.
  @override
  Future<bool> open(Uri link) async {
    opened.add(link);
    return false;
  }
}
