import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/app/shell/story_voice_guard.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/widgets/story_player_bar.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/active_hunt_fixtures.dart';
import '../../support/app_fonts.dart';
import '../../support/fake_speech.dart';
import '../../support/test_clock.dart';

/// Wann die App das Vorlesen von sich aus beendet oder anhält (P131b), im
/// echten Router.
void main() {
  setUpAll(loadAppFonts);

  late FakeSpeech speech;
  late TestClock clock;
  setUp(() {
    speech = FakeSpeech();
    clock = TestClock();
  });
  tearDown(() => speech.close());

  final List<Fact> facts = <Fact>[
    for (final (int id, String title) in <(int, String)>[
      (7, 'Erster'),
      (3, 'Zweiter'),
    ])
      Fact(
        id: FactId(id),
        content: FactText(title: title, body: 'Text'),
      ),
  ];

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    String? account = 'ich',
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // P157: hier geht es um „Spielen“.
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          allFactsProvider.overrideWith((ref) async => facts),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(const <FactId>[]),
          ),
          authSessionProvider.overrideWith(() => _Session(account)),
          activeHuntProvider.overrideWith((ref) => ref.watch(_hunt)),
          speechServiceProvider.overrideWithValue(speech),
          storyVoiceClockProvider.overrideWithValue(clock.call),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(FactApp)));
  }

  Future<ProviderContainer> pumpReading(
    WidgetTester tester, {
    String? account = 'ich',
  }) async {
    final ProviderContainer container = await pumpApp(tester, account: account);
    await container
        .read(factSpeechProvider.notifier)
        .read(facts.first, whole: true);
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> goTo(
    WidgetTester tester,
    ProviderContainer container,
    String location,
  ) async {
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> deviceSays(WidgetTester tester, SpeechState state) async {
    speech.emit(state);
    await tester.pumpAndSettle();
  }

  group('die Geschichte läuft weiter', () {
    testWidgets('beim Wechsel des Reiters, mit dem Player darüber', (
      tester,
    ) async {
      final ProviderContainer container = await pumpReading(tester);

      for (final String tab in <String>['/challenges', '/profile', '/map']) {
        await goTo(tester, container, tab);
        expect(find.byKey(StoryPlayerBar.barKey), findsOneWidget, reason: tab);
      }

      expect(speech.commands, isEmpty);
      expect(
        tester.getBottomLeft(find.byKey(StoryPlayerBar.barKey)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(FloatingTabBar)).dy),
      );
    });

    testWidgets('beim Verlassen ihrer Akte', (tester) async {
      final ProviderContainer container = await pumpApp(tester);
      await goTo(tester, container, '/map/fact/7');
      await container
          .read(factSpeechProvider.notifier)
          .read(facts.first, whole: true);

      await goTo(tester, container, '/map');

      expect(speech.commands, isEmpty);
      expect(find.byKey(StoryPlayerBar.barKey), findsOneWidget);
    });

    testWidgets('nach der Anmeldung eines Gasts', (tester) async {
      final ProviderContainer container = await pumpReading(
        tester,
        account: null,
      );

      _session(container).put('neu');
      await tester.pumpAndSettle();

      expect(speech.commands, isEmpty);
    });

    testWidgets('eine andere Akte beendet sie', (tester) async {
      final ProviderContainer container = await pumpReading(tester);

      await goTo(tester, container, '/map/fact/3');

      expect(speech.commands, <String>['stop']);
      expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
    });
  });

  group('die App macht sie still', () {
    testWidgets('im Hintergrund und bei gesperrtem Bildschirm (J15)', (
      tester,
    ) async {
      final ProviderContainer container = await pumpReading(tester);

      container
          .read(appForegroundProvider.notifier)
          .apply(AppLifecycleState.hidden);
      await tester.pumpAndSettle();

      expect(speech.commands, <String>['stop']);
      expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
    });

    testWidgets('eine heruntergezogene Mitteilungsleiste nicht', (
      tester,
    ) async {
      // `inactive` zählt als Vordergrund (`isForegroundLifecycle`).
      final ProviderContainer container = await pumpReading(tester);

      container
          .read(appForegroundProvider.notifier)
          .apply(AppLifecycleState.inactive);
      await tester.pumpAndSettle();

      expect(speech.commands, isEmpty);
    });

    for (final (String what, String? next) in <(String, String?)>[
      ('beim Abmelden', null),
      ('beim Wechsel des Kontos', 'anderes'),
    ]) {
      testWidgets(what, (tester) async {
        final ProviderContainer container = await pumpReading(tester);

        _session(container).put(next);
        await tester.pumpAndSettle();

        expect(speech.commands, <String>['stop']);
      });
    }

    testWidgets('wenn der Audio-Modus ausgeht', (tester) async {
      final ProviderContainer container = await pumpReading(tester);
      await container.read(audioModeProvider.notifier).enable();
      expect(speech.commands, isEmpty);

      await container.read(audioModeProvider.notifier).set(on: false);

      expect(speech.commands, <String>['stop']);
    });

    testWidgets('wenn eine Schnitzeljagd beginnt, aber nur dann', (
      tester,
    ) async {
      final ProviderContainer container = await pumpReading(tester);

      container.read(_hunt.notifier).put(_huntAt(1));
      await tester.pumpAndSettle();
      expect(speech.commands, <String>['stop']);

      // Die nächste Station ist keine neue Jagd.
      await container
          .read(factSpeechProvider.notifier)
          .read(facts.first, whole: true);
      container.read(_hunt.notifier).put(_huntAt(2));
      container.read(_hunt.notifier).put(null);
      await tester.pumpAndSettle();
      expect(speech.commands, <String>['stop']);
    });

    testWidgets('wenn ein Rätsel aufgeht', (tester) async {
      final ProviderContainer container = await pumpReading(tester);

      await goTo(
        tester,
        container,
        const FactPuzzleRoute(factId: 7, puzzleId: 'p').location,
      );

      expect(speech.commands, <String>['stop']);
    });
  });

  group('auf einer Seite ohne Mini-Player', () {
    testWidgets('wartet sie und spricht danach weiter', (tester) async {
      final ProviderContainer container = await pumpReading(tester);

      await goTo(tester, container, '/login');
      expect(speech.commands, <String>['pause']);
      await deviceSays(tester, SpeechState.paused);

      clock.now += const Duration(minutes: 1);
      await goTo(tester, container, '/map');

      expect(speech.commands, <String>['pause', 'resume']);
    });

    testWidgets('nach langer Zeit wartet sie auf den Knopf', (tester) async {
      final ProviderContainer container = await pumpReading(tester);
      await goTo(tester, container, '/login');
      await deviceSays(tester, SpeechState.paused);

      clock.now += storyVoiceResumeWithin + const Duration(seconds: 1);
      await goTo(tester, container, '/map');

      expect(speech.commands, <String>['pause']);
      expect(find.byKey(StoryPlayerBar.barKey), findsOneWidget);
    });

    testWidgets('was vorher angehalten war, bleibt es', (tester) async {
      final ProviderContainer container = await pumpReading(tester);
      await deviceSays(tester, SpeechState.paused);

      await goTo(tester, container, '/login');
      await goTo(tester, container, '/map');

      expect(speech.commands, isEmpty);
    });
  });
}

final NotifierProvider<_Hunt, ActiveHunt?> _hunt =
    NotifierProvider<_Hunt, ActiveHunt?>(_Hunt.new);

class _Hunt extends Notifier<ActiveHunt?> {
  @override
  ActiveHunt? build() => null;

  void put(ActiveHunt? value) => state = value;
}

ActiveHunt _huntAt(int station) => ActiveHunt.tryFrom(
  stationOrdinal: station,
  stationCount: 7,
  stationTitle: 'Station',
  stationLatitude: 48.1467,
  stationLongitude: 11.5661,
  stations: pendingHuntStations(7),
  startedAt: activeHuntStartedAt,
  difficulty: null,
  duration: HuntDuration.sixty,
)!;

_Session _session(ProviderContainer container) =>
    container.read(authSessionProvider.notifier) as _Session;

class _Session extends AuthSessionNotifier {
  _Session(this._initial);

  final String? _initial;

  @override
  AuthSession build() => _of(_initial);

  void put(String? account) => state = _of(account);

  static AuthSession _of(String? account) => account == null
      ? const AuthSession.signedOut()
      : AuthSession.signedIn(userId: account);
}
