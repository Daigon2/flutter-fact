import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/widgets/story_player_bar.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/fake_speech.dart';

/// Der Mini-Player (P131b).
void main() {
  setUpAll(loadAppFonts);

  late FakeSpeech speech;
  setUp(() => speech = FakeSpeech());
  tearDown(() => speech.close());

  const Fact first = Fact(
    id: FactId(7),
    content: FactText(title: 'Die Glyptothek und der König'),
  );
  const Fact second = Fact(
    id: FactId(3),
    content: FactText(title: 'Zweiter'),
  );

  Future<FactSpeechNotifier> pumpBar(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          speechServiceProvider.overrideWithValue(speech),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: const Scaffold(bottomNavigationBar: StoryPlayerBar()),
          ),
        ),
      ),
    );
    await tester.pump();
    return ProviderScope.containerOf(
      tester.element(find.byType(StoryPlayerBar)),
    ).read(factSpeechProvider.notifier);
  }

  Future<void> deviceSays(WidgetTester tester, SpeechState state) async {
    speech.emit(state);
    await tester.pumpAndSettle();
  }

  testWidgets('ohne Geschichte nimmt er keinen Platz ein', (tester) async {
    await pumpBar(tester);

    expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
    expect(tester.getSize(find.byType(StoryPlayerBar)).height, 0);
  });

  testWidgets('Titel, anhalten, weiter und beenden', (tester) async {
    final FactSpeechNotifier story = await pumpBar(tester);
    await story.read(first, whole: true);
    await tester.pump();
    expect(find.text('Die Glyptothek und der König'), findsOneWidget);
    expect(find.byKey(StoryPlayerBar.nextKey), findsNothing);
    expect(find.byKey(StoryPlayerBar.againKey), findsNothing);

    await tester.tap(find.bySemanticsLabel('Pause'));
    await deviceSays(tester, SpeechState.paused);
    await tester.tap(find.bySemanticsLabel('Abspielen'));
    await deviceSays(tester, SpeechState.speaking);
    await tester.tap(find.bySemanticsLabel('Schließen'));
    await tester.pump();

    expect(speech.commands, <String>['pause', 'resume', 'stop']);
    expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
  });

  testWidgets('nach dem Ende verschwindet er', (tester) async {
    final FactSpeechNotifier story = await pumpBar(tester);
    await story.read(first, whole: true);
    await deviceSays(tester, SpeechState.finished);

    expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
  });

  testWidgets('aus dem Reisebuch bleibt er am Ende und liest weiter', (
    tester,
  ) async {
    final FactSpeechNotifier story = await pumpBar(tester);
    await story.read(first, whole: true, book: const <Fact>[first, second]);
    await deviceSays(tester, SpeechState.finished);

    await tester.tap(find.byKey(StoryPlayerBar.againKey));
    await deviceSays(tester, SpeechState.finished);
    await tester.tap(find.byKey(StoryPlayerBar.toggleKey));
    await deviceSays(tester, SpeechState.finished);
    await tester.tap(find.byKey(StoryPlayerBar.nextKey));
    await tester.pump();

    expect(speech.spoken.map((String line) => line.split('|').first), <String>[
      'Die Glyptothek und der König',
      'Die Glyptothek und der König',
      'Die Glyptothek und der König',
      'Zweiter',
    ]);
  });

  testWidgets('nach der letzten Geschichte ist „nächste“ aus', (tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final FactSpeechNotifier story = await pumpBar(tester);
    await story.read(second, whole: true, book: const <Fact>[first, second]);
    await tester.pump();

    await tester.tap(find.byKey(StoryPlayerBar.nextKey));

    expect(speech.spoken, hasLength(1));
    expect(
      tester.getSemantics(find.byKey(StoryPlayerBar.nextKey)),
      isSemantics(
        label: 'Nächste Geschichte',
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('ohne Stimme sagt er es und bietet nur das Schließen', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final FactSpeechNotifier story = await pumpBar(tester);
    await story.read(first, whole: true, book: const <Fact>[first, second]);
    await deviceSays(tester, SpeechState.failed);

    final Finder message = find.textContaining('Vorlesen klappt gerade nicht');
    expect(message, findsOneWidget);
    expect(tester.getSemantics(message), isSemantics(isLiveRegion: true));
    expect(find.byKey(StoryPlayerBar.toggleKey), findsNothing);
    expect(find.byKey(StoryPlayerBar.nextKey), findsNothing);

    await tester.tap(find.byKey(StoryPlayerBar.closeKey));
    await tester.pump();
    expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
    semantics.dispose();
  });

  testWidgets('320 breit, bis Schrift 3.0, hell und dunkel, auf Englisch', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final SemanticsHandle semantics = tester.ensureSemantics();
    for (final (ThemeData theme, double scale) in <(ThemeData, double)>[
      (FactTheme.light(), 1),
      (FactTheme.dark(), 1),
      (FactTheme.light(), 3),
      (FactTheme.dark(), 3),
    ]) {
      final FactSpeechNotifier story = await pumpBar(
        tester,
        language: AppLanguage.en,
        theme: theme,
        textScale: scale,
      );
      for (final SpeechState state in <SpeechState>[
        SpeechState.speaking,
        SpeechState.failed,
      ]) {
        await story.read(first, whole: true, book: const <Fact>[first, second]);
        await deviceSays(tester, state);
        expect(tester.takeException(), isNull, reason: '$scale $state');
        await expectMeetsGuidelines(tester);
      }
    }
    semantics.dispose();
  });
}
