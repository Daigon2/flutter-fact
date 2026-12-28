import 'dart:async';
import 'dart:convert';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/key_value_tutorial_store.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/data/key_value_city_intro_seen_store.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_city_count_store.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_read_store.dart';
import 'package:fact_app/features/collection/domain/entities/last_read.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/data/key_value_daily_guest_store.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/application/map_orientation_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/data/key_value_map_orientation_store.dart';
import 'package:fact_app/features/discovery/domain/map_orientation.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/repositories/then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/data/key_value_first_launch_store.dart';
import 'package:fact_app/features/identity/data/key_value_last_username_store.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/repositories/picture_puzzle_repository.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/data/key_value_audio_mode_store.dart';
import 'package:fact_app/features/settings/data/key_value_audio_settings_store.dart';
import 'package:fact_app/features/settings/data/key_value_language_preference_store.dart';
import 'package:fact_app/features/settings/data/key_value_text_size_store.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_content_providers.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:fact_app/map/presentation/avatar/avatar_providers.dart';
import 'package:fact_app/services/audio/audioplayers_tone_service.dart';
import 'package:fact_app/services/audio/tone_providers.dart';
import 'package:fact_app/services/audio/tone_service.dart';
import 'package:fact_app/services/diagnostics/console_diagnostic_sink.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/geolocator_location_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:fact_app/services/orientation/orientation_providers.dart';
import 'package:fact_app/services/orientation/rotation_sensor_orientation_service.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_plus_link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:fact_app/services/speech/flutter_tts_speech_service.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../features/tours/tour_run_fixtures.dart';
import '../support/active_hunt_fixtures.dart';
import '../support/fake_notifiers.dart';

/// Die Overrides des Betriebs mit einem flüchtigen Gerätespeicher.
///
/// [productionOverrides] verlangt den Speicher ohne Standardwert: ein
/// Standard dort wäre genau der stille Ausfall, den diese Datei überall
/// sonst nachweist. Der Preis ist dieser Helfer.
List<Override> _overrides({KeyValueStore? preferences}) => productionOverrides(
  preferences: preferences ?? InMemoryKeyValueStore(),
  passwordResetLinks: PasswordResetLinkInbox(),
);

/// Die Overrides des Betriebs.
///
/// Dieser Test ist das Netz unter dem stillen Standard. `authRepositoryProvider`
/// liefert ohne Override [unavailableAuthRepository], also einen Zustand, in dem
/// sich niemand anmelden kann und **nichts** danach aussieht: keine Ausnahme,
/// kein Log, ein Bildschirm, der einfach "Fehler beim Anmelden" sagt. Fehlt der
/// Override in `bootstrap.dart`, fällt genau das erst auf einem Gerät auf.
void main() {
  group('markTourDevice (P33)', () {
    final DateTime now = DateTime.utc(2026, 12, 16, 9);

    test('ein frisches Gerät wird Neuling', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore();

      await markTourDevice(preferences, now: now);

      expect(KeyValueTutorialStore(preferences).firstLaunchAt(), now);
    });

    test('Startbildschirm schon gesehen: kein Neuling', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
        KeyValueFirstLaunchStore.storageKey: true,
      });

      await markTourDevice(preferences, now: now);

      expect(KeyValueTutorialStore(preferences).firstLaunchAt(), isNull);
    });

    test('als Gast schon gesammelt: kein Neuling', () async {
      final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
        KeyValueCollectedFactsStore.storageKey: '[17]',
      });

      await markTourDevice(preferences, now: now);

      expect(KeyValueTutorialStore(preferences).firstLaunchAt(), isNull);
    });
  });
  // **Der Sprachdienst baut im Konstruktor einen Methodenkanal-Handler**,
  // und der verlangt eine initialisierte Bindung. Ohne diese Zeile
  // scheitert allein der Test, der ihn liest, mit "Cannot set the method
  // call handler before the binary messenger has been initialized".
  //
  // **Im Betrieb entsteht das Problem nicht**, und zwar aus zwei Gründen:
  // `bootstrap()` ruft `WidgetsFlutterBinding.ensureInitialized()` als erste
  // Zeile, und der Provider ist faul, der Adapter entsteht also erst beim
  // ersten Lesen und damit lange danach.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('productionOverrides', () {
    test('bindet authRepositoryProvider an die Supabase-Umsetzung', () {
      // Nachgewiesen über die Wirkung statt über die Identität des
      // `Override`-Objekts: mit dem Override braucht das Repository die
      // Supabase-Konfiguration, ohne ihn nicht. Genau daran ist zu erkennen,
      // dass nicht mehr der untätige Standard antwortet.
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          // Erzwingt die fehlende Konfiguration, damit der Test nicht davon
          // abhängt, ob jemand `--dart-define` gesetzt hat.
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Geprüft wird der Text und nicht der Typ: Riverpod 3 verpackt einen
      // Fehler aus einem Provider in `ProviderException` (nur über
      // `flutter_riverpod/misc.dart` erreichbar, P19). Die Meldung von
      // `SupabaseConfigurationError` steht darin, und um die geht es.
      expect(
        () => container.read(authRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            allOf(
              contains('Supabase ist nicht konfiguriert'),
              contains(SupabaseConfig.urlVariable),
            ),
          ),
        ),
      );
    });

    test('bindet collectionRepositoryProvider an die Supabase-Umsetzung', () {
      // P08c. Ohne den Override antwortet jedes Sammeln mit
      // CollectUnavailable, und die Münzen blieben still aus.
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(collectionRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('verbindet collectionSignedInProvider mit der Sitzung', () {
      // Die Sitzung wird fest gesetzt, nicht das Repository: das ersetzt
      // `_overrides()` schon, ein zweiter Override wäre ein Fehler.
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          authSessionProvider.overrideWith(_SignedInSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(collectionSignedInProvider), isTrue);
    });

    test(
      'P116: der Creator fragt nach der echten Städteliste (E-279)',
      () async {
        // Ohne den Override hieße die Antwort immer ja, und eine Geschichte aus
        // München ginge still ohne Stadt hinaus.
        final container = ProviderContainer(
          overrides: [
            ..._overrides(),
            citiesProvider.overrideWith(
              (ref) async => throw const CityListUnavailable('offline'),
            ),
          ],
        );
        addTearDown(container.dispose);

        expect(await container.read(creatorCitiesLoadProvider)(), isFalse);
      },
    );

    test('P84: verbindet moderationSignedInProvider mit der Sitzung', () {
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          authSessionProvider.overrideWith(_SignedInSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(moderationSignedInProvider), isTrue);
    });

    test('P98: das Aufheben eines Blocks lädt die Fakten neu', () async {
      int loads = 0;
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          allFactsProvider.overrideWith((ref) async {
            loads++;
            return const <Fact>[];
          }),
        ],
      );
      addTearDown(container.dispose);
      container.listen(allFactsProvider, (_, _) {});
      await container.read(allFactsProvider.future);

      container.read(moderationReloadProvider)(BlockScope.stories);
      await container.read(allFactsProvider.future);

      expect(loads, 2);
    });

    test('P129: ohne Schalter fragt niemand nach Kommentaren, mit ihm geht es '
        'an Supabase', () {
      final off = ProviderContainer(overrides: _overrides());
      addTearDown(off.dispose);
      expect(
        off.read(commentRepositoryProvider),
        same(unavailableCommentRepository),
      );
      expect(
        off.read(commentReviewRepositoryProvider),
        same(unavailableCommentReviewRepository),
      );

      final on = ProviderContainer(
        overrides: [
          ..._overrides(),
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            NewFeature.comments,
          }),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(on.dispose);
      for (final Object Function() read in <Object Function()>[
        () => on.read(commentRepositoryProvider),
        () => on.read(commentReviewRepositoryProvider),
      ]) {
        expect(
          read,
          throwsA(
            isA<Object>().having(
              (error) => error.toString(),
              'toString',
              contains('Supabase ist nicht konfiguriert'),
            ),
          ),
        );
      }
    });

    test('P125: ohne Schalter bleiben die mitgelieferten Startpunkte, mit ihm '
        'fragt die App Supabase', () {
      final off = ProviderContainer(overrides: _overrides());
      addTearDown(off.dispose);
      expect(off.read(tourContentRepositoryProvider), same(bundledTourContent));

      final on = ProviderContainer(
        overrides: [
          ..._overrides(),
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            NewFeature.walkingTour,
          }),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(on.dispose);
      expect(
        () => on.read(tourContentRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('P84: bindet moderationRepositoryProvider an Supabase', () {
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(moderationRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('P141: bindet editorialRepositoryProvider an Supabase', () {
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(editorialRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('bindet progressRepositoryProvider an die Supabase-Umsetzung', () {
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(progressRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('bindet puzzleRepositoryProvider an die Supabase-Umsetzung', () {
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(puzzleRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    for (final (NewFeature feature, Provider<Object> port, Object off)
        in <(NewFeature, Provider<Object>, Object)>[
          (
            NewFeature.picturePuzzles,
            picturePuzzleRepositoryProvider,
            noPicturePuzzles,
          ),
          (NewFeature.thenAndNow, thenAndNowRepositoryProvider, noThenAndNow),
        ]) {
      test('${feature.switchName} fragt nur mit eingeschaltetem Schalter '
          '(F2, F4)', () {
        Object read(Set<NewFeature> on) {
          final container = ProviderContainer(
            overrides: [
              ..._overrides(),
              newFeaturesProvider.overrideWithValue(on),
              supabaseConfigProvider.overrideWithValue(
                const SupabaseConfig(url: '', publishableKey: ''),
              ),
            ],
          );
          addTearDown(container.dispose);
          return container.read(port);
        }

        expect(
          read(<NewFeature>{
            for (final NewFeature other in NewFeature.values)
              if (other != feature) other,
          }),
          same(off),
        );
        expect(
          // P157: die Bildrätsel brauchen „Spielen“ dazu.
          () => read(<NewFeature>{feature, NewFeature.play}),
          throwsA(
            isA<Object>().having(
              (error) => error.toString(),
              'toString',
              contains('Supabase ist nicht konfiguriert'),
            ),
          ),
        );
      });
    }

    test('bindet dailyRepositoryProvider an die Supabase-Umsetzung (P22)', () {
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(dailyRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('P60: Design, Figur und Lese-Tage liegen am Gerät, und die Figur '
        'auf der Karte folgt der Wahl', () async {
      final InMemoryKeyValueStore preferences = InMemoryKeyValueStore();
      await preferences.writeString('fact_theme', 'dark');
      await preferences.writeString('fact_read_days', '2026-12-19');
      final container = ProviderContainer(
        overrides: [
          ..._overrides(preferences: preferences),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(themeChoiceProvider), ThemeChoice.dark);
      expect(container.read(readDaysProvider), hasLength(1));
      expect(container.read(avatarGenderProvider), AvatarGender.male);

      await container
          .read(figureChoiceProvider.notifier)
          .select(FigureChoice.female);
      expect(container.read(avatarGenderProvider), AvatarGender.female);
      expect(preferences.readString('fact_avatar'), 'female');
    });

    test(
      'P44c: die Figur auf der Karte trägt, was das Konto angezogen hat',
      () {
        final container = ProviderContainer(
          overrides: <Override>[
            ..._overrides(),
            equippedItemKeysProvider.overrideWithValue(const <String, String>{
              'head': 'head_cap_blue',
            }),
          ],
        );
        addTearDown(container.dispose);

        expect(
          container.read(avatarOutfitProvider).pieces[AvatarOutfitSlot.head],
          const AvatarOutfitPiece(AvatarOutfitModel.cap, 0x2b5fa8),
        );
      },
    );

    test('P44d: Spur, Funkeln, Einband und Sticker aus dem Kiosk', () {
      final container = ProviderContainer(
        overrides: <Override>[
          ..._overrides(),
          equippedItemKeysProvider.overrideWithValue(const <String, String>{
            'trail': 'trail_gold',
            'sparkle': 'sparkle_collect',
            'cover': 'cover_ink',
          }),
          ownedItemKeysProvider.overrideWithValue(const <String>{
            'sticker_rom',
          }),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(mapWalkTrailStyleProvider), MapWalkTrailStyle.gold);
      expect(container.read(mapCollectSparkleProvider), isTrue);
      // P121, E-639: und dasselbe als Vorschau vor dem Kauf.
      expect(
        container.read(kioskEffectPreviewProvider)('trail_gold'),
        isNotNull,
      );
      expect(
        container.read(libraryCoverProvider),
        const LibraryCover(from: '#1F2A44', to: '#0E1424'),
      );
      expect(container.read(libraryStickersProvider).keys, <String>['rom']);
    });

    test('legt die Gast-Tipps des Daily in den Gerätespeicher (P22)', () async {
      final InMemoryKeyValueStore preferences = InMemoryKeyValueStore();
      final container = ProviderContainer(
        overrides: _overrides(preferences: preferences),
      );
      addTearDown(container.dispose);

      expect(
        container.read(dailyGuestStoreProvider),
        isA<KeyValueDailyGuestStore>(),
      );
    });

    test('bindet leaderboardRepositoryProvider an die Supabase-Umsetzung', () {
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(leaderboardRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('verbindet progressionAccountProvider mit der Sitzung', () {
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          authSessionProvider.overrideWith(_SignedInSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(progressionAccountProvider), 'u-1');
    });

    test('ohne die Overrides bleibt der untätige Standard', () {
      // Die Gegenprobe. Ohne sie könnte der Test oben auch grün sein, wenn der
      // Standard selbst Supabase anfassen würde.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(authRepositoryProvider),
        same(unavailableAuthRepository),
      );
    });

    test('bindet diagnosticSinkProvider an die meldende Senke', () {
      // Der teuerste stille Ausfall der vier hier, weil er die anderen
      // unsichtbar macht: ohne diesen Override bleibt `SilentDiagnosticSink`
      // stehen, und dann verschwinden eine verworfene Kameraabsicht, eine
      // unbekannte Stil-Kennung und eine gescheiterte Projektion spurlos.
      // Genau daran ist der erste Kartenlauf am Emulator blind gewesen.
      final overrides = _overrides();
      final container = ProviderContainer(overrides: overrides);
      addTearDown(container.dispose);

      // `flutter test` läuft im Debug-Bau, `kDebugMode` ist hier also wahr.
      // Wer `diagnosticSinkForBuild` in `bootstrap.dart` mit einem festen
      // `false` aufruft, fällt hier auf.
      expect(
        container.read(diagnosticSinkProvider),
        isA<ConsoleDiagnosticSink>(),
      );
    });

    test('die eingesetzte Senke gibt Namen und Nutzlast aus', () {
      // Die Zusicherung hinter der Typprüfung. Ohne sie wäre "die Senke ist
      // eingesetzt" eine Aussage über einen Klassennamen, und eine
      // `ConsoleDiagnosticSink`, deren Ausgabekanal ins Leere zeigt, käme
      // damit durch.
      final overrides = _overrides();
      final container = ProviderContainer(overrides: overrides);
      addTearDown(container.dispose);
      final sink = container.read(diagnosticSinkProvider);
      final lines = <String?>[];

      runZoned(
        () => sink.report(
          DiagnosticEvent('map.overlay.unknown_style', const <String, String>{
            'overlay': 'facts',
          }),
        ),
        zoneSpecification: ZoneSpecification(
          print: (Zone self, ZoneDelegate parent, Zone zone, String line) =>
              lines.add(line),
        ),
      );

      expect(lines, <String>[
        'FACT-DIAG map.overlay.unknown_style overlay=facts',
      ]);
    });

    test('ohne die Overrides bleibt die stumme Senke', () {
      // Die Gegenprobe. `same` und nicht `isA`: Dart kanonisiert die
      // Konstante, die Identität ist hier also die schärfere Zusicherung.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(diagnosticSinkProvider),
        same(const SilentDiagnosticSink()),
      );
    });

    test('bindet locationServiceProvider an die geolocator-Umsetzung', () {
      // Derselbe stille Ausfall wie bei der Anmeldung, nur eine Ebene weiter:
      // ohne diesen Override liefert der Standard nie eine Position, die Karte
      // bliebe für immer auf der Rückfallstadt stehen, und es gäbe weder einen
      // Fehler noch ein Log. Auffallen würde es erst auf einem Gerät.
      final overrides = _overrides();
      final container = ProviderContainer(overrides: overrides);
      addTearDown(container.dispose);

      expect(
        container.read(locationServiceProvider),
        isA<GeolocatorLocationService>(),
      );
    });

    test('bindet orientationServiceProvider an den Kompass des Geräts', () {
      // E-425: der Eintrag fehlte seit Schritt 14. Der Standard liefert nie
      // eine Richtung, die Karte drehte sich also auf keinem Gerät mit.
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      expect(
        container.read(orientationServiceProvider),
        isA<RotationSensorOrientationService>(),
      );
    });

    test('ohne die Overrides liefert der Ortungsdienst nichts', () {
      // Die Gegenprobe, wie oben. `same` und nicht `isA`: der Standard ist eine
      // Konstante, damit ein Test ihn identifizieren kann.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(locationServiceProvider),
        same(unavailableLocationService),
      );
    });

    test('bindet factRepositoryProvider an die Supabase-Umsetzung', () {
      // Seit Schritt 15 hängt die Karte daran. Nachgewiesen wieder über die
      // Wirkung: mit dem Override braucht das Repository die
      // Supabase-Konfiguration, ohne ihn nicht.
      final overrides = _overrides();
      final container = ProviderContainer(
        overrides: [
          ...overrides,
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(factRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('P41: bindet die Fußwege an den eigenen Server', () {
      // Ohne den Override bliebe es überall bei der Luftlinie, ohne Fehler.
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(walkingRoutesProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('bindet die Städteliste an die Supabase-Umsetzung', () {
      // Wie bei den Fakten. Ohne den Override wäre die Liste leer, und die App
      // stünde überall „Unterwegs“.
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          supabaseConfigProvider.overrideWithValue(
            const SupabaseConfig(url: '', publishableKey: ''),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(cityRepositoryProvider),
        throwsA(
          isA<Object>().having(
            (error) => error.toString(),
            'toString',
            contains('Supabase ist nicht konfiguriert'),
          ),
        ),
      );
    });

    test('reicht den gefilterten Standort der Karte an die Stadt weiter', () {
      final container = ProviderContainer(
        overrides: [
          ..._overrides(),
          userLocationProvider.overrideWithBuild(
            (ref, notifier) => UserLocationState(
              fix: DevicePosition(
                latitude: 41.9,
                longitude: 12.49,
                accuracyInMeters: 8,
                measuredAtUtc: DateTime.utc(2026, 12, 16),
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(cityPositionProvider),
        const CityPoint(latitude: 41.9, longitude: 12.49),
      );
    });

    test('ohne die Overrides scheitert jeder Faktenabruf sichtbar', () {
      // Die Gegenprobe. **Und der Grund, warum der Standard hier wirft statt
      // eine leere Liste zu liefern:** eine leere Faktenliste ist von einer
      // Stadt ohne Fakten nicht zu unterscheiden, ein fehlender Override wäre
      // also eine leere Karte ohne jede Meldung.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(factRepositoryProvider),
        same(unavailableFactRepository),
      );
    });

    // ── Die fünf Speicher ─────────────────────────────────────────────
    //
    // Geprüft wird jeweils über die **Wirkung** und nicht über den Typ: der
    // vorgesetzte Speicher trägt einen Wert, und der muss durch den Provider
    // hindurch ankommen. Eine Typprüfung allein käme auch dann durch, wenn
    // `bootstrap.dart` einen frisch gebauten, leeren Speicher übergäbe, und
    // genau das wäre der Fehler, der auf dem Gerät wie „nichts wird
    // gespeichert" aussieht.

    test('bindet firstLaunchStoreProvider an den übergebenen Speicher', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueFirstLaunchStore.storageKey: true,
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(container.read(firstLaunchStoreProvider).hasLaunched(), isTrue);
    });

    test('bindet tutorialStoreProvider an den übergebenen Speicher', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueTutorialStore.storageKey: true,
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(container.read(tutorialStoreProvider).hasSeenTutorial(), isTrue);
    });

    test('fragt für die Erreichbarkeit den Server aus der Konfiguration '
        '(P117)', () async {
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);
      // Ohne `--dart-define` gibt es keinen Server, also auch keine Antwort.
      // Die Vorgabe des Providers sagte `true`.
      expect(await container.read(serverProbeProvider)(), isFalse);
      // Vor dem Nachladen dieselbe Frage (E-553).
      expect(await container.read(loadRecoveryProbeProvider)(), isFalse);
    });

    test('bindet den letzten bekannten Stand an den Speicher (P117)', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueLastStandingStore.progressKeyFor('u'): '5,6,7',
            KeyValueLastUsernameStore.storageKeyFor('u'): 'janek',
            KeyValueLastCityCountStore.storageKeyFor('u'): '4',
            KeyValueLastReadStore.storageKeyFor('u'): '41,120',
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(
        container.read(lastStandingStoreProvider).readProgress('u'),
        const ProgressSnapshot(coinBalance: 5, xp: 6, score: 7),
      );
      expect(container.read(lastUsernameStoreProvider).read('u'), 'janek');
      expect(container.read(lastCityCountStoreProvider).read('u'), 4);
      expect(
        container.read(lastReadStoreProvider).read('u'),
        const LastRead(41, offset: 120),
      );
    });

    test('bindet cityIntroSeenStoreProvider an den Speicher (P43)', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueCityIntroSeenStore.storageKey: '["rom"]',
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(container.read(cityIntroSeenProvider), <String>{'rom'});
    });

    test('bindet audioModeStoreProvider an den übergebenen Speicher', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueAudioModeStore.storageKey: true,
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(container.read(audioModeStoreProvider).isEnabled(), isTrue);
    });

    test('bindet die Audio-Einstellungen an den Speicher (P61)', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueAudioSettingsStore.tempoKey: '1.25',
            KeyValueAudioSettingsStore.headphonesKey: true,
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(container.read(speechTempoProvider), SpeechTempo.fast);
      expect(container.read(headphoneModeProvider), isTrue);
    });

    test('bindet die Ausrichtung der Karte an den Speicher (P26c)', () {
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            KeyValueMapOrientationStore.storageKey: 'heading',
          }),
        ),
      );
      addTearDown(container.dispose);

      expect(
        container.read(mapOrientationStoreProvider).read(),
        MapOrientation.heading,
      );
    });

    test(
      'bindet languagePreferenceStoreProvider an den übergebenen Speicher',
      () {
        final container = ProviderContainer(
          overrides: _overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueLanguagePreferenceStore.storageKey: 'en',
            }),
          ),
        );
        addTearDown(container.dispose);

        expect(
          container.read(languagePreferenceStoreProvider).readLanguage(),
          AppLanguage.en,
        );
      },
    );

    testWidgets('E-123: der erste Start folgt der Gerätesprache', (
      tester,
    ) async {
      // Am Emulator gesehen (P46): ein englisches Telefon startete deutsch.
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      for (final (Locale locale, AppLanguage expected)
          in <(Locale, AppLanguage)>[
            (const Locale('en', 'US'), AppLanguage.en),
            (const Locale('de', 'AT'), AppLanguage.de),
            (const Locale('it'), AppLanguage.en),
          ]) {
        tester.platformDispatcher.localeTestValue = locale;
        final container = ProviderContainer(
          overrides: _overrides(preferences: InMemoryKeyValueStore()),
        );
        addTearDown(container.dispose);
        expect(container.read(appLanguageProvider), expected);
      }
    });

    test('bindet Schriftgröße und Löschen beim Abmelden an den übergebenen '
        'Speicher', () async {
      // P40. Ohne den zweiten Override löschte das Abmelden nichts, und kein
      // Fehler sagte es.
      final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
        KeyValueTextSizeStore.storageKey: 'large',
        KeyValueCollectedFactsStore.storageKeyFor('u-1'): '[5]',
      });
      final container = ProviderContainer(
        overrides: _overrides(preferences: preferences),
      );
      addTearDown(container.dispose);

      expect(container.read(textSizeProvider), TextSize.large);

      await container.read(accountDataWipeProvider)('u-1', confirmed: <int>{5});
      expect(
        preferences.readString(
          KeyValueCollectedFactsStore.storageKeyFor('u-1'),
        ),
        isNull,
      );
    });

    test('bindet das Aufräumen nach dem Löschen des Kontos an den übergebenen '
        'Speicher', () async {
      // P14. Ohne die Merkung am Gerät wäre ein offenes Löschen nach einem
      // Neustart vergessen.
      final String collection = KeyValueCollectedFactsStore.storageKeyFor(
        'u-1',
      );
      final KeyValueStore preferences = InMemoryKeyValueStore(<String, Object>{
        collection: '[5]',
        KeyValueAccountDeletionMarker.storageKey: 'u-1',
      });
      final container = ProviderContainer(
        overrides: _overrides(preferences: preferences),
      );
      addTearDown(container.dispose);

      expect(container.read(accountDeletionMarkerProvider).read(), 'u-1');

      final AccountDataWipe wipe = container.read(accountDataWipeProvider);
      await wipe('u-1', confirmed: <int>{});
      expect(preferences.readString(collection), '[5]');
      await wipe('u-1', confirmed: <int>{}, keepUnconfirmed: false);
      expect(preferences.readString(collection), isNull);
    });

    test('bindet activeHuntStoreProvider an den übergebenen Speicher', () {
      // Der teuerste der fünf: ohne diesen Override ist eine laufende Jagd
      // nach einem Neustart weg, und genau das schließt ADR-007 als
      // Produktvorgabe aus.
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
      final container = ProviderContainer(
        overrides: [
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          ..._overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueActiveHuntStore.storageKey: jsonEncode(hunt.toPayload()),
            }),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(activeHuntStoreProvider).readActiveHunt(), hunt);
    });

    test('bindet den Rundgang an Speicher und Konto (P125)', () {
      String saved(int stops) =>
          jsonEncode(SavedTourRun(runOf(stops)).toPayload());
      final container = ProviderContainer(
        overrides: [
          ..._overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueActiveTourStore.storageKey: saved(2),
              KeyValueActiveTourStore.storageKeyFor('u-1'): saved(5),
            }),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);

      int stopsOf(String? account) => switch (container
          .read(activeTourStoreForAccountProvider(account))
          .read()) {
        SavedTourRun(:final TourRun run) => run.stops.length,
        _ => 0,
      };
      expect(stopsOf(null), 2);
      expect(stopsOf('u-1'), 5);
      expect(container.read(tourAccountProvider), isNull);
    });

    test('P126: die Reihe der Rallye liegt am Gerät, je Konto', () async {
      final InMemoryKeyValueStore device = InMemoryKeyValueStore();
      const WaitingAction entry = WaitingAction(
        round: RoundId('r'),
        action: SkipStation(1),
        operationId: 'op',
      );
      await KeyValueRoundQueueStore(
        device,
        account: 'u-1',
      ).write(const <WaitingAction>[entry]);
      final container = ProviderContainer(
        overrides: [
          ..._overrides(preferences: device),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(roundQueueStoreProvider('u-1')).read(), [entry]);
      expect(container.read(roundQueueStoreProvider(null)).read(), isEmpty);
      expect(container.read(rallyAccountProvider), isNull);
    });

    test('bindet toneServiceProvider an die Tonwiedergabe', () {
      // Ohne diesen Override bleibt der Audio-Beacon stumm und spricht nur.
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      expect(
        container.read(toneServiceProvider),
        isA<AudioplayersToneService>(),
      );
    });

    test('ohne den Override bleibt die Tonwiedergabe still', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(toneServiceProvider), same(unavailableToneService));
    });

    test('bindet linkSharerProvider an das Teilen-Menü des Geräts (P94)', () {
      // Ohne diesen Override meldet jeder Teilen-Knopf nur den Link als
      // Hinweis, weil der Standard nichts öffnet.
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      expect(container.read(linkSharerProvider), isA<SharePlusLinkSharer>());
    });

    test('ohne den Override teilt nichts', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(linkSharerProvider), same(unavailableLinkSharer));
    });

    test('bindet speechServiceProvider an die Sprachausgabe des Geräts', () {
      // Ohne diesen Override ist der Audio-Modus wieder ein Schalter ohne
      // Wirkung: `unavailableSpeechService` schweigt, ohne Fehler und ohne
      // Meldung. Geprüft wird der Typ und nicht die Wirkung, denn sprechen
      // kann er hier nicht: `flutter test` hat keinen Plattformkanal.
      final container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      expect(
        container.read(speechServiceProvider),
        isA<FlutterTtsSpeechService>(),
      );
    });

    test('ohne den Override schweigt die Sprachausgabe', () {
      // Die Gegenprobe. Ohne sie könnte der Test darüber auch grün sein, wenn
      // der Standard selbst schon der Geräte-Adapter wäre, und dann fiele
      // jeder Widget-Test über eine `MissingPluginException`.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(speechServiceProvider),
        same(unavailableSpeechService),
      );
    });

    test('bindet collectedFactsStoreProvider an den übergebenen Speicher', () {
      // Der zweite echte Schaden neben der Jagd: ohne diesen Override ist die
      // Sammlung nach einem Neustart weg, und das trifft die Kernhandlung der
      // App. Man geht hin, sammelt, und am nächsten Tag war man nie dort.
      final container = ProviderContainer(
        overrides: [
          ..._overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueCollectedFactsStore.storageKey: '[7,3]',
            }),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(collectedFactsStoreProvider).readCollectedFacts(),
        const <FactId>[FactId(7), FactId(3)],
      );
    });

    test('die Merkliste liegt je Konto im übergebenen Speicher (P09c)', () {
      const String base = KeyValueCollectedFactsStore.savedStorageKey;
      final container = ProviderContainer(
        overrides: _overrides(
          preferences: InMemoryKeyValueStore(<String, Object>{
            base: '[7,3]',
            KeyValueCollectedFactsStore.storageKeyFor('u-1', baseKey: base):
                '[5]',
          }),
        ),
      );
      addTearDown(container.dispose);

      List<FactId> read(String? account) => container
          .read(savedFactsStoreForAccountProvider(account))
          .readCollectedFacts();
      expect(read(null), const <FactId>[FactId(7), FactId(3)]);
      expect(read('u-1'), const <FactId>[FactId(5)]);
      expect(
        () => container.read(savedFactsRepositoryProvider),
        throwsA(anything),
        reason: 'hängt am echten Supabase-Client, den der Test nicht startet',
      );
    });

    test('ein angemeldetes Konto liest seine eigene Liste (P09b)', () {
      final container = ProviderContainer(
        overrides: [
          ..._overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueCollectedFactsStore.storageKey: '[7,3]',
              KeyValueCollectedFactsStore.storageKeyFor('u-1'): '[5]',
            }),
          ),
          authSessionProvider.overrideWith(_SignedInSession.new),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(collectedFactsStoreProvider).readCollectedFacts(),
        const <FactId>[FactId(5)],
      );
    });

    test('der Sammel-Speicher meldet an die überschriebene Senke', () {
      // Der zweite von zwei Einträgen mit `overrideWith` statt
      // `overrideWithValue`, aus demselben Grund wie der Jagd-Speicher: er
      // liest die Diagnosesenke. Ohne `ref.watch` bekäme er eine zweite,
      // selbst gebaute, und ein verworfener Eintrag wäre auf dem Gerät nicht
      // zu sehen.
      final container = ProviderContainer(
        overrides: [
          ..._overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueCollectedFactsStore.storageKey: 'kein json',
            }),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);
      final lines = <String?>[];

      final List<FactId> restored = runZoned(
        () => container.read(collectedFactsStoreProvider).readCollectedFacts(),
        zoneSpecification: ZoneSpecification(
          print: (Zone self, ZoneDelegate parent, Zone zone, String line) =>
              lines.add(line),
        ),
      );

      expect(restored, isEmpty);
      final String expected =
          'FACT-DIAG ${KeyValueCollectedFactsStore.discardedEventName} '
          '${KeyValueCollectedFactsStore.discardedCountField}=1';
      expect(lines, <String>[expected]);
    });

    test('ohne die Overrides bleiben alle sechs Speicher flüchtig', () {
      // Die Gegenprobe zu den sechs Tests darüber, in einem. Ohne sie könnten
      // sie auch grün sein, wenn die Standards selbst schon persistierten.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(firstLaunchStoreProvider),
        isA<InMemoryFirstLaunchStore>(),
      );
      expect(
        container.read(tutorialStoreProvider),
        isA<InMemoryTutorialStore>(),
      );
      expect(
        container.read(audioModeStoreProvider),
        isA<InMemoryAudioModeStore>(),
      );
      expect(
        container.read(languagePreferenceStoreProvider),
        isA<InMemoryLanguagePreferenceStore>(),
      );
      expect(
        container.read(activeHuntStoreProvider),
        isA<InMemoryActiveHuntStore>(),
      );
      expect(
        container.read(collectedFactsStoreProvider),
        isA<InMemoryCollectedFactsStore>(),
      );
    });

    test('der Jagd-Speicher meldet an die überschriebene Senke', () {
      // Der einzige der fünf, der `overrideWith` statt `overrideWithValue`
      // braucht, weil er die Diagnosesenke liest. Ohne `ref.watch` bekäme er
      // eine zweite, selbst gebaute Senke, und eine verworfene Nutzlast wäre
      // auf dem Gerät nicht zu sehen. Nachgewiesen über die erzeugte Zeile.
      final container = ProviderContainer(
        overrides: [
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          ..._overrides(
            preferences: InMemoryKeyValueStore(<String, Object>{
              KeyValueActiveHuntStore.storageKey: 'kein json',
            }),
          ),
          authSessionProvider.overrideWith(SignedOutSession.new),
        ],
      );
      addTearDown(container.dispose);
      final lines = <String?>[];

      final ActiveHunt? restored = runZoned(
        () => container.read(activeHuntStoreProvider).readActiveHunt(),
        zoneSpecification: ZoneSpecification(
          print: (Zone self, ZoneDelegate parent, Zone zone, String line) =>
              lines.add(line),
        ),
      );

      expect(restored, isNull);
      expect(lines, <String>[
        'FACT-DIAG ${KeyValueActiveHuntStore.discardedEventName}',
      ]);
    });

    test('wertet Supabase beim Aufbau noch nicht aus', () {
      // `overrideWith` und nicht `overrideWithValue`: Letzteres bräuchte die
      // Instanz sofort, und die braucht `supabaseClientProvider`, der
      // `Supabase.instance.client` liest. Der Aufbau der Liste allein darf
      // deshalb nichts auswerten, sonst scheitert der Start, bevor
      // `bootstrap()` seine eigene Fehlermeldung zeigen kann.
      expect(() => _overrides(), returnsNormally);
    });
  });
}

class _SignedInSession extends AuthSessionNotifier {
  @override
  AuthSession build() => const AuthSession.signedIn(userId: 'u-1');
}
