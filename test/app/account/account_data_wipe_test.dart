import 'dart:async';
import 'dart:convert';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_sign_out.dart';
import 'package:fact_app/app/onboarding/key_value_tutorial_store.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_city_count_store.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_read_store.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/creator/data/key_value_creator_draft_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_zone_version_store.dart';
import 'package:fact_app/features/daily/data/key_value_trip_wishlist_store.dart';
import 'package:fact_app/features/discovery/data/key_value_location_prime_store.dart';
import 'package:fact_app/features/discovery/data/key_value_map_orientation_store.dart';
import 'package:fact_app/features/editorial/data/key_value_photo_work_store.dart';
import 'package:fact_app/features/editorial/data/key_value_story_work_store.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/data/key_value_read_days_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/data/key_value_first_launch_store.dart';
import 'package:fact_app/features/identity/data/key_value_last_username_store.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/place_questions/data/key_value_place_question_store.dart';
import 'package:fact_app/features/progression/data/key_value_kiosk_nudge_store.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/data/key_value_level_up_seen_store.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/settings/data/key_value_appearance_stores.dart';
import 'package:fact_app/features/settings/data/key_value_audio_mode_store.dart';
import 'package:fact_app/features/settings/data/key_value_audio_settings_store.dart';
import 'package:fact_app/features/settings/data/key_value_language_preference_store.dart';
import 'package:fact_app/features/settings/data/key_value_text_size_store.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/data/key_value_tour_choice_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/creator/fake_photos.dart';
import '../../features/identity/fake_auth_repository.dart';
import '../../features/rally/support/plans.dart';
import '../../features/tours/tour_run_fixtures.dart';
import '../../support/active_hunt_fixtures.dart';

/// Abmelden löscht kontobezogene Daten am Gerät (P40), gegen denselben
/// Gerätespeicher wie im Betrieb.
///
/// Die Einteilung Konto oder Gerät steht mit Fundstelle in
/// `docs/rebuild/p40-anmeldung-profil.md`. Ein Schlüssel, der hier fehlt, ist
/// einer, über den noch niemand entschieden hat.
void main() {
  late InMemoryKeyValueStore device;
  late FakeAuthRepository auth;
  late _Server server;
  late FakePhotoFiles photos;
  late ProviderContainer container;

  final String accountCollection = KeyValueCollectedFactsStore.storageKeyFor(
    'user-1',
  );
  final String otherCollection = KeyValueCollectedFactsStore.storageKeyFor(
    'user-2',
  );
  String savedOf(String? account) => KeyValueCollectedFactsStore.storageKeyFor(
    account,
    baseKey: KeyValueCollectedFactsStore.savedStorageKey,
  );

  /// Was dem Gerät gehört und das Abmelden überlebt.
  final Map<String, Object> deviceValues = <String, Object>{
    KeyValueCollectedFactsStore.storageKey: '[9]',
    KeyValueCollectedFactsStore.savedStorageKey: '[8]',
    KeyValueTutorialStore.storageKey: true,
    KeyValueTutorialStore.deviceSeenKey: true,
    KeyValueTutorialStore.firstLaunchAtKey: '1760000000000',
    KeyValueAudioModeStore.storageKey: true,
    KeyValueMapOrientationStore.storageKey: 'heading',
    KeyValueLocationPrimeStore.storageKey: 'granted',
    KeyValueLanguagePreferenceStore.storageKey: 'en',
    KeyValueTextSizeStore.storageKey: 'large',
    // P60: Design und Figur bleiben wie in der PWA (`storage.jsx:97`).
    KeyValueThemeChoiceStore.storageKey: 'dark',
    KeyValueFigureChoiceStore.storageKey: 'female',
    // P61: die Audio-Einstellungen gehören zum Gerät.
    KeyValueAudioSettingsStore.tempoKey: '1.25',
    KeyValueAudioSettingsStore.voiceKey: 'Helena',
    KeyValueAudioSettingsStore.headphonesKey: true,
    KeyValueAudioSettingsStore.helpKey: true,
    // P64: die Reiseliste des Gastes gehört dem Gast.
    KeyValueTripWishlistStore.storageKey: '["gast-stadt"]',
  };

  Object? stored(String key) => device.readString(key) ?? device.readBool(key);

  /// Eine gültige Jagd des Gastes. Gültig muss sie sein: der Speicher löscht
  /// eine unlesbare Nutzlast beim Lesen, und nach dem Abmelden liest die App
  /// die Jagd des Gastes.
  final String guestHunt = jsonEncode(
    ActiveHunt.tryFrom(
      stationOrdinal: 1,
      stationCount: 7,
      stationTitle: 'Gast',
      stationLatitude: 48.1,
      stationLongitude: 11.5,
      stations: pendingHuntStations(7),
      startedAt: activeHuntStartedAt,
      difficulty: PuzzleDifficulty.leicht,
      duration: HuntDuration.sixty,
    )!.toPayload(),
  );

  setUp(() {
    device = InMemoryKeyValueStore(<String, Object>{
      ...deviceValues,
      KeyValueFirstLaunchStore.storageKey: true,
      KeyValueActiveHuntStore.storageKeyFor('user-1'): '{}',
      KeyValueActiveHuntStore.storageKey: guestHunt,
      KeyValueActiveTourStore.storageKeyFor('user-1'): '{}',
      KeyValueActiveTourStore.storageKeyFor('user-2'): '{}',
      accountCollection: '[1,2]',
      otherCollection: '[3]',
      savedOf('user-1'): '[1]',
      savedOf('user-2'): '[4]',
      KeyValueTripWishlistStore.storageKeyFor('user-1'): '["rom"]',
      KeyValueTripWishlistStore.storageKeyFor('user-2'): '["wien"]',
      KeyValueDailyZoneVersionStore.storageKeyFor('user-1'): '3',
      KeyValueCreatorDraftStore.storageKeyFor('user-1'): '{"title":"A"}',
      KeyValueCreatorDraftStore.storageKeyFor('user-2'): '{"title":"B"}',
      KeyValueCreatorDraftStore.discardedKeyFor('user-1'): '["s1"]',
      KeyValueCreatorDraftStore.discardedKeyFor('user-2'): '["s2"]',
      KeyValueCreatorDraftStore.lostSavesKeyFor('user-1'): '[]',
      // P117: der letzte bekannte Stand für den Start ohne Netz.
      KeyValueLastStandingStore.progressKeyFor('user-1'): '150,60,30',
      KeyValueLastStandingStore.progressKeyFor('user-2'): '7,0,0',
      KeyValueLastStandingStore.medalsKeyFor('user-1'): '3',
      KeyValueLastStandingStore.medalsKeyFor('user-2'): '1',
      KeyValueLastStandingStore.outfitKeyFor('user-1'): '{"worn":{}}',
      KeyValueLastStandingStore.outfitKeyFor('user-2'): '{"worn":{"a":"b"}}',
      KeyValueLastUsernameStore.storageKeyFor('user-1'): 'janek',
      KeyValueLastUsernameStore.storageKeyFor('user-2'): 'mia',
      KeyValueLastCityCountStore.storageKeyFor('user-1'): '2',
      KeyValueLastCityCountStore.storageKeyFor('user-2'): '5',
      KeyValueLastReadStore.storageKeyFor('user-1'): '1,40',
      KeyValueLastReadStore.storageKeyFor('user-2'): '2,80',
      KeyValueTourChoiceStore.storageKeyFor('user-1'): '{}',
      KeyValueTourChoiceStore.storageKeyFor('user-2'): '{}',
      KeyValueRoundQueueStore.storageKeyFor('user-1'): '[]',
      KeyValueRoundQueueStore.storageKeyFor('user-2'): '[]',
      KeyValuePlanDraftStore.storageKeyFor('user-1'): '[]',
      KeyValuePlanDraftStore.storageKeyFor('user-2'): '[]',
      KeyValueStoryWorkStore.storageKeyFor('user-1'): '[]',
      KeyValueStoryWorkStore.storageKeyFor('user-2'): '[]',
      KeyValuePhotoWorkStore.storageKeyFor('user-1'): '[]',
      KeyValuePhotoWorkStore.storageKeyFor('user-2'): '[]',
      KeyValueKioskNudgeStore.storageKeyFor('user-1'): '1',
      KeyValueKioskNudgeStore.storageKeyFor('user-2'): '1',
      // P129: angefangene Kommentare.
      KeyValueCommentDraftStore.storageKeyFor('user-1'): '[]',
      KeyValueCommentDraftStore.storageKeyFor('user-2'): '[{}]',
      // P130: Fragen und Antworten.
      KeyValuePlaceQuestionStore.questionsKeyFor('user-1'): '[]',
      KeyValuePlaceQuestionStore.questionsKeyFor('user-2'): '[{}]',
      KeyValuePlaceQuestionStore.answersKeyFor('user-1'): '[]',
      KeyValuePlaceQuestionStore.answersKeyFor('user-2'): '[{}]',
      KeyValueLevelUpSeenStore.storageKeyFor('user-1'): '4',
      KeyValueLevelUpSeenStore.storageKeyFor('user-2'): '6',
    });
    auth = FakeAuthRepository(
      initial: const AuthSession.signedIn(userId: 'user-1'),
    );
    server = _Server(<int>[1, 2]);
    photos = FakePhotoFiles();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        firstLaunchStoreProvider.overrideWithValue(
          KeyValueFirstLaunchStore(device),
        ),
        huntAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        activeHuntStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveHuntStore(device, account: account),
        ),
        collectedFactsAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        collectedFactsStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueCollectedFactsStore(device, account: account),
        ),
        tourClockProvider.overrideWithValue(() => tourStartedAt),
        tourAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveTourStore(device, account: account),
        ),
        rallyAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        roundQueueStoreProvider.overrideWith(
          (ref, String? account) =>
              KeyValueRoundQueueStore(device, account: account),
        ),
        planDraftStoreProvider.overrideWith(
          (ref, String? account) =>
              KeyValuePlanDraftStore(device, account: account),
        ),
        collectionRepositoryProvider.overrideWithValue(server),
        photoFilesProvider.overrideWithValue(photos),
        readDaysStoreProvider.overrideWithValue(KeyValueReadDaysStore(device)),
        serverCopiesWipeProvider.overrideWithValue(
          (String userId, {required Set<int> confirmed}) =>
              wipeServerCopies(device, userId, confirmed: confirmed),
        ),
        accountDataWipeProvider.overrideWithValue(
          (
            String userId, {
            required Set<int> confirmed,
            bool keepUnconfirmed = true,
          }) => wipeAccountData(
            device,
            userId,
            confirmed: confirmed,
            keepUnconfirmed: keepUnconfirmed,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(auth.close);
    container.listen<void>(accountDataWipeGuardProvider, (_, _) {});
  });

  test('der Knopf löscht Sammlung, Jagd und Erstlauf, sonst nichts', () async {
    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();

    expect(auth.signOutCount, 1);
    expect(stored(accountCollection), isNull);
    expect(stored(savedOf('user-1')), isNull);
    // P64: Reiseliste und Zonen-Fassung des Kontos gehen, die des anderen
    // Kontos bleibt.
    expect(stored(KeyValueTripWishlistStore.storageKeyFor('user-1')), isNull);
    expect(
      stored(KeyValueDailyZoneVersionStore.storageKeyFor('user-1')),
      isNull,
    );
    expect(
      stored(KeyValueTripWishlistStore.storageKeyFor('user-2')),
      '["wien"]',
    );
    expect(stored(savedOf('user-2')), '[4]');
    // P66: der Creator-Entwurf des Kontos geht, der des anderen bleibt.
    expect(stored(KeyValueCreatorDraftStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueCreatorDraftStore.discardedKeyFor('user-1')), isNull);
    expect(stored(KeyValueCreatorDraftStore.lostSavesKeyFor('user-1')), isNull);
    expect(
      stored(KeyValueCreatorDraftStore.discardedKeyFor('user-2')),
      '["s2"]',
    );
    expect(
      stored(KeyValueCreatorDraftStore.storageKeyFor('user-2')),
      '{"title":"B"}',
    );
    // P44b: das gemeldete Level des Kontos geht, das des anderen bleibt.
    for (final (String own, String other, String kept)
        in <(String, String, String)>[
          (
            KeyValueLastStandingStore.progressKeyFor('user-1'),
            KeyValueLastStandingStore.progressKeyFor('user-2'),
            '7,0,0',
          ),
          (
            KeyValueLastStandingStore.medalsKeyFor('user-1'),
            KeyValueLastStandingStore.medalsKeyFor('user-2'),
            '1',
          ),
          (
            KeyValueLastStandingStore.outfitKeyFor('user-1'),
            KeyValueLastStandingStore.outfitKeyFor('user-2'),
            '{"worn":{"a":"b"}}',
          ),
          (
            KeyValueLastUsernameStore.storageKeyFor('user-1'),
            KeyValueLastUsernameStore.storageKeyFor('user-2'),
            'mia',
          ),
          (
            KeyValueLastCityCountStore.storageKeyFor('user-1'),
            KeyValueLastCityCountStore.storageKeyFor('user-2'),
            '5',
          ),
          (
            KeyValueLastReadStore.storageKeyFor('user-1'),
            KeyValueLastReadStore.storageKeyFor('user-2'),
            '2,80',
          ),
          (
            KeyValueCommentDraftStore.storageKeyFor('user-1'),
            KeyValueCommentDraftStore.storageKeyFor('user-2'),
            '[{}]',
          ),
          (
            KeyValuePlaceQuestionStore.questionsKeyFor('user-1'),
            KeyValuePlaceQuestionStore.questionsKeyFor('user-2'),
            '[{}]',
          ),
          (
            KeyValuePlaceQuestionStore.answersKeyFor('user-1'),
            KeyValuePlaceQuestionStore.answersKeyFor('user-2'),
            '[{}]',
          ),
        ]) {
      expect(stored(own), isNull, reason: own);
      expect(stored(other), kept, reason: other);
    }
    expect(stored(KeyValueKioskNudgeStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueKioskNudgeStore.storageKeyFor('user-2')), '1');
    expect(stored(KeyValueLevelUpSeenStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueLevelUpSeenStore.storageKeyFor('user-2')), '6');
    expect(stored(KeyValueActiveHuntStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueActiveHuntStore.storageKey), guestHunt);
    // P125, E-434: im Rundgang steht ein Ort. Er geht auch dann, wenn ihn
    // niemand geöffnet hat, etwa weil der Schalter aus ist.
    expect(stored(KeyValueActiveTourStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueActiveTourStore.storageKeyFor('user-2')), '{}');
    expect(container.exists(activeTourProvider), isFalse);
    // P133, F9: die letzte Wahl geht mit, die des anderen Kontos bleibt.
    expect(stored(KeyValueTourChoiceStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueTourChoiceStore.storageKeyFor('user-2')), '{}');
    // P126: was in der Rallye noch wartet, geht mit dem Konto.
    expect(stored(KeyValueRoundQueueStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueRoundQueueStore.storageKeyFor('user-2')), '[]');
    // P126, R14: Entwürfe von Rallyes ebenso.
    expect(stored(KeyValuePlanDraftStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValuePlanDraftStore.storageKeyFor('user-2')), '[]');
    // P141: halbe Übersetzungen der Redaktion.
    expect(stored(KeyValueStoryWorkStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueStoryWorkStore.storageKeyFor('user-2')), '[]');
    // P127, F11: Urteile und Beschreibungen zu Fotos.
    expect(stored(KeyValuePhotoWorkStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValuePhotoWorkStore.storageKeyFor('user-2')), '[]');
    expect(container.exists(roundActionsProvider), isFalse);
    expect(stored(KeyValueFirstLaunchStore.storageKey), isNull);
    // Das Gerät und das andere Konto bleiben unberührt. Die Gast-Liste hat der
    // Abgleich vor dem Abmelden ins Konto übernommen, wie bei jedem Abgleich.
    for (final MapEntry<String, Object> entry in deviceValues.entries) {
      if (entry.key == KeyValueCollectedFactsStore.storageKey) {
        continue;
      }
      expect(stored(entry.key), entry.value, reason: entry.key);
    }
    expect(stored(otherCollection), '[3]');
  });

  test('C4: das Foto am Entwurf geht mit dem Abmelden, das des anderen '
      'Kontos bleibt', () async {
    await photos.keep('user-1', Uint8List(1));
    await photos.keep('user-2', Uint8List(1));
    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();
    expect(photos.files.keys, <String>['user-2/foto-1.jpg']);
  });

  test('hakt der Ordner der Fotos, geht der Entwurf trotzdem', () async {
    photos.isStuck = true;
    final FlutterExceptionHandler? before = FlutterError.onError;
    final List<Object> reported = <Object>[];
    FlutterError.onError = (FlutterErrorDetails details) =>
        reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();

    expect(reported.single, isA<PhotoFailure>());
    expect(stored(KeyValueCreatorDraftStore.storageKeyFor('user-1')), isNull);
  });

  test('endet die Sitzung von außen, bleibt das Foto beim Entwurf', () async {
    await photos.keep('user-1', Uint8List(1));
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    expect(photos.files.keys, <String>['user-1/foto-0.jpg']);
    expect(
      stored(KeyValueCreatorDraftStore.storageKeyFor('user-1')),
      isNotNull,
    );
  });

  test('ein laufender Rundgang ist nach dem Abmelden weg (E-434)', () async {
    final String key = KeyValueActiveTourStore.storageKeyFor('user-1');
    await device.writeString(
      key,
      jsonEncode(SavedTourRun(runOf(3)).toPayload()),
    );
    container.listen<ActiveTour?>(activeTourProvider, (_, _) {});
    expect(container.read(activeTourProvider), isNotNull);

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();
    expect(container.read(activeTourProvider), isNull);
    expect(stored(key), isNull);
  });

  test('eine wartende Antwort der Rallye geht mit dem Abmelden', () async {
    final String key = KeyValueRoundQueueStore.storageKeyFor('user-1');
    await KeyValueRoundQueueStore(device, account: 'user-1').write(
      const <WaitingAction>[
        WaitingAction(
          round: RoundId('r'),
          action: SkipStation(1),
          operationId: 'op',
        ),
      ],
    );
    container.listen<RoundActions>(roundActionsProvider, (_, _) {});
    expect(container.read(roundActionsProvider).waiting, hasLength(1));

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();
    expect(container.read(roundActionsProvider).waiting, isEmpty);
    expect(stored(key), isNull);
  });

  test('ein ungesendeter Rallye-Plan geht mit dem Abmelden', () async {
    final String key = KeyValuePlanDraftStore.storageKeyFor('user-1');
    container.listen<List<DraftEntry>>(planDraftsProvider, (_, _) {});
    container
        .read(planDraftsProvider.notifier)
        .open(
          PlanDraft(
            key: 'k',
            plan: planOf(
              const <PlanStation>[],
            ).copyWith(occasion: PlanOccasion.justSo),
          ),
        );
    await pumpEventQueue();
    expect(stored(key), isNotNull);

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();
    expect(container.read(planDraftsProvider), isEmpty);
    expect(stored(key), isNull);
  });

  test('beendet der Server die Sitzung, geht nur, was er selbst hat, und der '
      'Startbildschirm kommt nicht zurück', () async {
    await device.remove(KeyValueCollectedFactsStore.storageKey);
    await container.read(collectionSyncProvider.future);
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();

    expect(stored(accountCollection), isNull);
    // E-690: niemand hat zugestimmt. Mehr dazu in `session_end_test.dart`.
    expect(stored(KeyValueActiveHuntStore.storageKeyFor('user-1')), '{}');
    expect(stored(KeyValueActiveHuntStore.storageKey), guestHunt);
    expect(stored(KeyValueFirstLaunchStore.storageKey), isTrue);
    for (final MapEntry<String, Object> entry in deviceValues.entries) {
      if (entry.key == KeyValueCollectedFactsStore.storageKey) {
        continue;
      }
      expect(stored(entry.key), entry.value, reason: entry.key);
    }
  });

  test('ein direkter Kontowechsel löscht nur das verlassene Konto', () async {
    await container.read(collectionSyncProvider.future);
    auth.emit(const AuthSession.signedIn(userId: 'user-2'));
    await pumpEventQueue();

    expect(stored(accountCollection), isNull);
    expect(stored(otherCollection), '[3]');
  });

  test('eine Token-Erneuerung löscht nichts', () async {
    auth.emit(const AuthSession.signedIn(userId: 'user-1'));
    await pumpEventQueue();

    expect(stored(accountCollection), '[1,2]');
    expect(stored(KeyValueActiveHuntStore.storageKeyFor('user-1')), '{}');
  });

  test('das Anmelden eines Gastes löscht nichts', () async {
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();
    await device.writeString(KeyValueActiveHuntStore.storageKey, '{}');

    auth.emit(const AuthSession.signedIn(userId: 'user-2'));
    await pumpEventQueue();

    expect(stored(KeyValueActiveHuntStore.storageKey), '{}');
  });

  test('die gespeicherte Jagd verschwindet auch aus dem Zustand', () async {
    final ActiveHunt hunt = ActiveHunt.tryFrom(
      stationOrdinal: 3,
      stationCount: 7,
      stationTitle: 'Station 3',
      stationLatitude: 48.1467,
      stationLongitude: 11.5661,
      stations: pendingHuntStations(7),
      startedAt: activeHuntStartedAt,
      difficulty: null,
      duration: HuntDuration.sixty,
    )!;
    await KeyValueActiveHuntStore(
      device,
      account: 'user-1',
    ).writeActiveHunt(hunt);
    // Schon gelesen, also im Provider festgehalten.
    container.listen(activeHuntProvider, (_, _) {});
    expect(container.read(activeHuntProvider), hunt);

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();

    // Der Gast sieht danach seine eigene Jagd, nie die des Kontos.
    expect(container.read(activeHuntProvider)!.stationTitle, 'Gast');
    expect(stored(KeyValueActiveHuntStore.storageKeyFor('user-1')), isNull);
  });

  test('eine laufende Jagd endet und schreibt sich nicht zurück', () async {
    const FactPuzzle puzzle = FactPuzzle(
      question: 'Wie viele Löwen bewachen das Tor?',
      type: 'inschrift',
      difficulty: PuzzleDifficulty.leicht,
      confidence: 'curated',
    );
    await container
        .read(huntRunProvider.notifier)
        .start(
          HuntPlan(
            stops: <HuntStop>[
              for (int i = 1; i <= 3; i++)
                HuntStop(
                  fact: Fact(
                    id: FactId(i),
                    content: FactText(title: 'Fakt $i'),
                    coordinates: FactCoordinates(
                      latitude: 48.0 + i,
                      longitude: 11,
                    ),
                    puzzles: const <FactPuzzle>[puzzle],
                  ),
                  puzzle: puzzle,
                ),
            ],
            difficulty: PuzzleDifficulty.leicht,
            duration: HuntDuration.thirty,
          ),
        );
    expect(container.read(huntRunProvider), isNotNull);

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();

    expect(container.read(huntRunProvider), isNull);
    expect(stored(KeyValueActiveHuntStore.storageKeyFor('user-1')), isNull);
    expect(stored(KeyValueActiveHuntStore.storageKey), guestHunt);
  });

  test('offline Gesammeltes geht vor dem Abmelden noch hoch', () async {
    await device.writeString(accountCollection, '[1,2,5]');

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();

    expect(server.recorded, contains(5));
    expect(stored(accountCollection), isNull);
  });

  test('ohne Netz bleiben genau die Funde liegen, die der Server nicht '
      'bestätigt hat', () async {
    await container.read(collectionSyncProvider.future);
    await container.read(collectedFactsProvider.notifier).replaceAll(
      const <FactId>[FactId(1), FactId(2), FactId(5)],
    );
    server.offline = true;

    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();

    expect(auth.signOutCount, 1);
    expect(stored(accountCollection), '[5]');
  });

  test('beendet der Server die Sitzung vor dem ersten Abgleich, geht kein '
      'Fund verloren', () async {
    auth.emit(const AuthSession.signedOut());
    await pumpEventQueue();

    expect(stored(accountCollection), '[1,2]');
  });

  test('ein liegen gebliebener Fund geht beim nächsten Anmelden hoch und ist '
      'für andere Konten unsichtbar', () async {
    server.offline = true;
    await device.writeString(accountCollection, '[1,2,5]');
    await container.read(accountSignOutProvider.notifier).signOut();
    await pumpEventQueue();
    server.offline = false;

    auth.emit(const AuthSession.signedIn(userId: 'user-2'));
    await pumpEventQueue();
    expect(
      container.read(collectedFactsProvider),
      isNot(contains(const FactId(5))),
    );

    auth.emit(const AuthSession.signedIn(userId: 'user-1'));
    await pumpEventQueue();
    await container.read(collectionSyncProvider.future);
    expect(server.recorded, contains(5));
  });

  testWidgets('antwortet der Server nicht, wartet das Abmelden höchstens vier '
      'Sekunden', (WidgetTester tester) async {
    server.silent = true;
    unawaited(container.read(accountSignOutProvider.notifier).signOut());

    await tester.pump(const Duration(seconds: 3));
    expect(auth.signOutCount, 0);
    expect(container.read(accountSignOutProvider), isTrue);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(auth.signOutCount, 1);
  });

  test(
    'P60: die Lese-Serie geht mit dem Konto, auch aus dem Zustand',
    () async {
      await device.writeString(
        KeyValueReadDaysStore.storageKeyFor('user-1'),
        '2026-12-18,2026-12-19',
      );
      expect(container.read(readDaysProvider), hasLength(2));

      await container.read(accountSignOutProvider.notifier).signOut();
      await pumpEventQueue();

      expect(stored(KeyValueReadDaysStore.storageKeyFor('user-1')), isNull);
      expect(container.read(readDaysProvider), isEmpty);
    },
  );
}

class _Server implements CollectionRepository {
  _Server(this.collected);

  final List<int> collected;
  final List<int> recorded = <int>[];

  /// Antwortet nie, wie ein Funkloch.
  bool silent = false;

  /// Lehnt jeden Aufruf ab, wie ohne Netz.
  bool offline = false;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) =>
      throw UnimplementedError();

  @override
  Future<List<int>> collectedFactIds(String userId) {
    if (offline) {
      return Future<List<int>>.error(const CollectUnavailable());
    }
    return silent
        ? Completer<List<int>>().future
        : Future<List<int>>.value(collected);
  }

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {
    if (offline) {
      throw const CollectUnavailable();
    }
    recorded.add(factId);
  }
}
