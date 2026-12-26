/// Die ganze App auf einem Handy, mit der Verdrahtung aus `rallyOverrides()`
/// und dem gespielten Server der Rallye.
library;

import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/identity/fake_auth_repository.dart';
import '../../features/rally/support/city_facts.dart';
import '../../features/rally/support/rally_game.dart';
import '../../support/fake_notifiers.dart';

/// Ein Gitter aus Fakten mit Rätseln, die `trialAnswerOf` lösen kann.
final List<Fact> rallyFacts = <Fact>[
  for (int row = -3; row <= 3; row++)
    for (int column = -3; column <= 3; column++)
      _fact((row + 3) * 7 + column + 4, north: row * 170, east: column * 170),
];

Fact _fact(int no, {required double north, required double east}) => place(
  no,
  north: north,
  east: east,
  puzzles: <FactPuzzle>[
    FactPuzzle(
      question: 'Was siehst du? ($no)',
      id: 'p$no',
      versionId: 'v$no',
      type: 'mcq',
      choices: const <String>['Einen Löwen', 'Einen Baum'],
      choiceIds: const <String>['a', 'b'],
      languageCodes: const <String>['de', 'en'],
    ),
  ],
);

/// Ein Handy mit der ganzen App.
final class RallyApp {
  /// Die App für [player]. Ohne [rounds] ist sein Handy der Server.
  RallyApp(
    this.tester,
    this.player, {
    this.isOn = true,
    RallyRounds Function(Ref ref)? rounds,
    KeyValueStore? storage,
    HuntRun? hunt,
    this.language = AppLanguage.de,
    this.theme = ThemeChoice.light,
    RallyTrial? trial,
  }) : storage = storage ?? InMemoryKeyValueStore(),
       auth = FakeAuthRepository(
         initial: player.person.isGuest
             ? const AuthSession.signedOut()
             : AuthSession.signedIn(userId: player.person.name),
       )..ownUsernames[player.person.name] = player.person.name {
    addTearDown(auth.close);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          // P157: die Rallye liegt unter „Spielen“.
          NewFeature.play,
          if (isOn) NewFeature.rally,
        }),
        ...switch (player.phone) {
          // Ohne Probebetrieb liegen auch die Pläne beim gespielten Server.
          final RallyPlans plans when trial == null => rallyOverrides(
            rounds ?? (_) => player.phone,
            (_) => plans,
          ),
          _ => rallyOverrides(rounds ?? (_) => player.phone),
        },
        rallyTrialProvider.overrideWithValue(trial),
        rallyAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        roundQueueStoreProvider.overrideWith(
          (Ref ref, String? account) =>
              KeyValueRoundQueueStore(this.storage, account: account),
        ),
        planDraftStoreProvider.overrideWith(
          (Ref ref, String? account) =>
              KeyValuePlanDraftStore(this.storage, account: account),
        ),
        huntRunProvider.overrideWith(() => SeededHuntRunNotifier(hunt)),
        authRepositoryProvider.overrideWithValue(auth),
        collectionSignedInProvider.overrideWithValue(!player.person.isGuest),
        collectionRepositoryProvider.overrideWithValue(collection),
        progressionAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        progressRepositoryProvider.overrideWithValue(RallyProgress()),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        themeChoiceStoreProvider.overrideWithValue(
          InMemoryThemeChoiceStore(choice: theme),
        ),
        firstLaunchStoreProvider.overrideWithValue(
          InMemoryFirstLaunchStore(hasLaunched: true),
        ),
        tutorialStoreProvider.overrideWithValue(
          InMemoryTutorialStore(hasSeenTutorial: true),
        ),
        factRepositoryProvider.overrideWithValue(_Facts()),
        locationAccessProvider.overrideWith(_Access.new),
        userLocationProvider.overrideWith(_Location.new),
      ],
    );
    addTearDown(container.dispose);
  }

  /// Der Test.
  final WidgetTester tester;

  /// Wer das Handy hält.
  final RallyPlayer player;

  /// Ist der Schalter `rally` an?
  final bool isOn;

  /// Die Sprache der App.
  final AppLanguage language;

  /// Hell oder dunkel, wie im Profil gewählt.
  final ThemeChoice theme;

  /// Was am Gerät liegt.
  final KeyValueStore storage;

  /// Die Konten.
  final FakeAuthRepository auth;

  /// Was dieses Handy gesammelt hat.
  final RallyCollection collection = RallyCollection();

  /// Die laufende App.
  late final ProviderContainer container;

  /// Die Texte.
  AppStrings get strings => AppStrings.of(language);

  /// Die Runde, wie das Handy sie kennt.
  RoundSnapshot? get round => container.read(currentRoundProvider).snapshot;

  /// Der Weg, auf dem die App gerade steht.
  String get path => container.read(appRouterProvider).state.uri.path;

  /// Holt das Handy nach vorn.
  Future<void> show() async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: ObjectKey(container),
        container: container,
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Geht direkt nach [location].
  Future<void> go(String location) async {
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  /// Tippt auf [target].
  Future<void> tap(Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Tippt auf das, was [textKey] sagt.
  Future<void> tapText(
    String textKey, [
    Map<String, String> params = const <String, String>{},
  ]) => tap(find.text(strings.text(textKey, params: params)));

  /// Bestätigt das Abmelden. Der Startbildschirm danach bewegt sich immer.
  Future<void> confirmSignOut() async {
    await tester.tap(find.byType(PrimaryButton).last);
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  /// Steht [textKey] da?
  Finder text(String textKey) => find.textContaining(strings.text(textKey));

  /// Bringt das Handy nach [point].
  Future<void> walkTo(RoundPoint point) async {
    (container.read(userLocationProvider.notifier) as _Location).goTo(point);
    await tester.pumpAndSettle();
  }

  /// Das System beendet die App. Neu gestartet hat sie nur noch den Speicher.
  Future<RallyApp> restart() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    return RallyApp(
      tester,
      player,
      isOn: isOn,
      storage: storage,
      language: language,
      theme: theme,
    );
  }

  /// Räumt auf, damit kein Zeitgeber über das Ende des Tests lebt.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 11));
  }
}

/// Eine Sammlung, die jeden Fund annimmt.
class RallyCollection implements CollectionRepository {
  /// Was gesammelt wurde.
  final List<int> factIds = <int>[];

  /// Hält die Antwort auf, solange gesetzt.
  Completer<void>? hold;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    factIds.add(attempt.factId);
    await hold?.future;
    return CollectOutcome(
      factId: attempt.factId,
      confirmedAtUtc: attempt.measuredAtUtc,
      rewarded: true,
      alreadyClaimed: false,
      creditedCoins: 50,
      creditedXp: 0,
      creditedScore: 0,
      coinBalance: 100,
      xp: 0,
      score: 0,
    );
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async => <int>[];

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

/// Ein Punktestand, der zählt, wie oft ihn jemand liest.
class RallyProgress implements ProgressRepository {
  /// Wie oft jemand gelesen hat.
  int reads = 0;

  @override
  Future<ProgressSnapshot> read(String userId) async {
    reads++;
    return const ProgressSnapshot(coinBalance: 50, xp: 0, score: 0);
  }
}

class _Facts implements FactRepository {
  FactBatch _batch(Iterable<Fact> facts) =>
      FactBatch(facts: facts.toList(), report: FactBatch.empty.report);

  @override
  Future<FactBatch> fetchFactById(FactId id) async =>
      _batch(rallyFacts.where((Fact fact) => fact.id == id));

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async =>
      _batch(rallyFacts);

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      const Stream<FactBatch>.empty();
}

class _Access extends LocationAccessNotifier {
  @override
  LocationPhase build() => LocationPhase.active;
}

class _Location extends UserLocationNotifier {
  @override
  UserLocationState build() => _at(home);

  void goTo(RoundPoint point) => state = _at(point);

  UserLocationState _at(RoundPoint point) => UserLocationState(
    fix: DevicePosition(
      latitude: point.latitude,
      longitude: point.longitude,
      accuracyInMeters: 5,
      measuredAtUtc: DateTime.now().toUtc(),
    ),
  );
}
