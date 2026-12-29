import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/account/account_deletion_marker.dart';
import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/broken_screen.dart';
import 'package:fact_app/app/comments/comments_composition.dart';
import 'package:fact_app/app/creator/creator_account.dart';
import 'package:fact_app/app/creator/creator_city.dart';
import 'package:fact_app/app/creator/creator_photos.dart';
import 'package:fact_app/app/creator/place_search_choice.dart';
import 'package:fact_app/app/daily/daily_city_links.dart';
import 'package:fact_app/app/daily/map_daily_composition.dart';
import 'package:fact_app/app/discover/discover_composition.dart';
import 'package:fact_app/app/editorial/editorial_composition.dart';
import 'package:fact_app/app/kiosk/avatar_outfit_composition.dart';
import 'package:fact_app/app/kiosk/kiosk_effect_preview.dart';
import 'package:fact_app/app/kiosk/kiosk_effects_composition.dart';
import 'package:fact_app/app/launch/launch_veil.dart';
import 'package:fact_app/app/licenses/bundled_licenses.dart';
import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/app/moderation/story_photos.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/key_value_tutorial_store.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/place_questions/place_questions_composition.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/startup_failure_app.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/active_hunt_store.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/data/key_value_city_intro_seen_store.dart';
import 'package:fact_app/features/city/data/supabase_city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_city_count_store.dart';
import 'package:fact_app/features/collection/data/repositories/key_value_last_read_store.dart';
import 'package:fact_app/features/collection/data/repositories/supabase_collection_repository.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/data/supabase_comment_repository.dart';
import 'package:fact_app/features/comments/data/supabase_comment_review_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_repository.dart';
import 'package:fact_app/features/comments/domain/repositories/comment_review_repository.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/data/key_value_creator_draft_store.dart';
import 'package:fact_app/features/creator/data/supabase_submission_repository.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_map_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/data/key_value_daily_guest_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_map_settings_store.dart';
import 'package:fact_app/features/daily/data/key_value_daily_zone_version_store.dart';
import 'package:fact_app/features/daily/data/key_value_trip_wishlist_store.dart';
import 'package:fact_app/features/daily/data/supabase_daily_repository.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/data/key_value_discover_mix_store.dart';
import 'package:fact_app/features/discover_home/data/sample_discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/application/map_orientation_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/data/key_value_location_prime_store.dart';
import 'package:fact_app/features/discovery/data/key_value_map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/data/key_value_map_orientation_store.dart';
import 'package:fact_app/features/discovery/data/server_walking_routes.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/data/key_value_read_days_store.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_fact_repository.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_saved_facts_repository.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_then_and_now_repository.dart';
import 'package:fact_app/features/facts/domain/repositories/then_and_now_repository.dart';
import 'package:fact_app/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart';
import 'package:fact_app/features/identity/data/key_value_first_launch_store.dart';
import 'package:fact_app/features/identity/data/key_value_last_username_store.dart';
import 'package:fact_app/features/identity/data/key_value_signed_in_account_store.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/features/identity/data/repositories/supabase_auth_repository.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/data/supabase_moderation_repository.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/data/key_value_kiosk_nudge_store.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/data/key_value_level_up_seen_store.dart';
import 'package:fact_app/features/progression/data/key_value_medal_seen_store.dart';
import 'package:fact_app/features/progression/data/supabase_kiosk_repository.dart';
import 'package:fact_app/features/progression/data/supabase_leaderboard_repository.dart';
import 'package:fact_app/features/progression/data/supabase_medal_repository.dart';
import 'package:fact_app/features/progression/data/supabase_progress_repository.dart';
import 'package:fact_app/features/progression/data/supabase_showcase_repository.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/data/repositories/supabase_puzzle_repository.dart';
import 'package:fact_app/features/puzzles/domain/repositories/picture_puzzle_repository.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/data/key_value_appearance_stores.dart';
import 'package:fact_app/features/settings/data/key_value_audio_mode_store.dart';
import 'package:fact_app/features/settings/data/key_value_audio_settings_store.dart';
import 'package:fact_app/features/settings/data/key_value_language_preference_store.dart';
import 'package:fact_app/features/settings/data/key_value_text_size_store.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_first_choice.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/data/key_value_tour_choice_store.dart';
import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_providers.dart';
import 'package:fact_app/services/audio/audioplayers_tone_service.dart';
import 'package:fact_app/services/audio/tone_providers.dart';
import 'package:fact_app/services/crash_reporting/crash_reporter.dart';
import 'package:fact_app/services/crash_reporting/crash_reporting_setup.dart';
import 'package:fact_app/services/crash_reporting/sentry_crash_reporter.dart';
import 'package:fact_app/services/diagnostics/console_diagnostic_sink.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:fact_app/services/links/url_launcher_link_opener.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/geolocator_location_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/orientation/orientation_providers.dart';
import 'package:fact_app/services/orientation/rotation_sensor_orientation_service.dart';
import 'package:fact_app/services/preferences/shared_preferences_key_value_store.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:fact_app/services/reachability/socket_server_probe.dart';
import 'package:fact_app/services/share/share_plus_link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:fact_app/services/speech/flutter_tts_speech_service.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:fact_app/services/supabase/supabase_initializer.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:fact_app/services/time_zone/platform_time_zone.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Einziger Startpunkt der App. Alles, was vor dem ersten Frame passieren muss
/// (Supabase-Init, Locale-Laden, Fehler-Handler), gehört hierher und nicht in
/// einen Widget-Konstruktor.
///
/// ## Was ohne Supabase-Konfiguration passiert
///
/// Die App startet **nicht**. Statt dessen erscheint [StartupFailureApp] mit
/// der Meldung aus [SupabaseConfigurationError], die den vollständigen
/// `--dart-define`-Befehl enthält.
///
/// Die beiden verworfenen Alternativen und warum:
///
/// - *Harter Abbruch*, also die Ausnahme aus `bootstrap` herauslassen. Die
///   Meldung landet dann nur auf der Konsole. Auf einem angeschlossenen Gerät
///   sieht man sie, in einem Release-Build, über TestFlight oder auf dem Handy
///   eines Kollegen nicht. Sichtbar wäre nur eine App, die beim Start
///   verschwindet. Das ist dieselbe Information wie vorher, nur schlechter
///   auffindbar.
/// - *Trotzdem starten* und Supabase später scheitern lassen. Genau davor
///   warnt `services/supabase/supabase_providers.dart`: aus einem Startfehler
///   würde eine leere Faktenliste, und der eigentliche Grund verschwindet.
///
/// Gefangen wird ausschließlich [SupabaseConfigurationError]. Jeder andere
/// Fehler beim Start bleibt ein Absturz, weil er nichts ist, wofür es eine
/// vorbereitete Erklärung gibt.
///
/// `flutter test` ist davon nicht betroffen: Widget-Tests bauen `FactApp`
/// direkt und rufen `bootstrap` nie, sehen also die Standardimplementierungen
/// der Feature-Provider statt der Overrides aus [productionOverrides].
/// `supabaseClientProvider` wird erst beim ersten Lesen ausgewertet, also nur in
/// Tests, die ihn selbst überschreiben. Ohne `--dart-define` laufen die Tests
/// deshalb unverändert.
///
/// ## Absturzberichte (P88)
///
/// [crashReporter] startet nur mit einer gültigen [crashReportingDsn], und der
/// Start wartet nicht darauf. Beide sind Parameter, damit ein Test genau das
/// zeigen kann.
Future<void> bootstrap({
  CrashReporter crashReporter = const SentryCrashReporter(),
  String crashReportingDsn = crashReportingDsnFromEnvironment,
}) async {
  // P34: die Mindestzeit des Lade-Splashs zählt ab hier, wie `MIN_MS` der PWA
  // ab dem Laden der Seite. Was Supabase und der Gerätespeicher davon schon
  // verbrauchen, sieht der Nutzer bereits als Startbild des Systems, mit
  // derselben Marke.
  final Stopwatch launchClock = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();

  // P124: ein Tippfehler in `NEW_FEATURES` soll hier auffallen und nicht erst
  // dort, wo jemand den ersten Schalter liest.
  newFeaturesOf(newFeatureNames);

  // P95: Schriften und three.js auf der Lizenzseite.
  registerBundledLicenses();

  // P88: so früh wie möglich, damit auch ein Fehler beim Start ankommt. Ohne
  // `--dart-define=SENTRY_DSN=…` geschieht hier nichts.
  startCrashReporting(
    dsn: crashReportingDsn,
    reporter: crashReporter,
    sink: diagnosticSinkForBuild(debugBuild: kDebugMode),
  );

  // P74: der Link aus der Passwort-Mail kommt beim Kaltstart schon während
  // `initializeSupabase`. Der Briefkasten hebt ihn auf, bis die Anmeldung
  // zuhört, und muss deshalb vor dem SDK stehen.
  // P131d: statt der grauen Fläche, wenn später ein Bildschirm bricht.
  installBrokenScreen(debugBuild: kDebugMode);

  final PasswordResetLinkInbox passwordResetLinks = PasswordResetLinkInbox();
  try {
    await initializeSupabase(
      SupabaseConfig.fromEnvironment,
      exchangeIncomingLink: passwordResetLinks.offer,
    );
  } on SupabaseConfigurationError catch (error) {
    runApp(StartupFailureApp(problem: error.toString()));
    return;
  }

  // Der Gerätespeicher wird **einmal** geladen, vor `runApp`. Das ist die
  // Bedingung dafür, dass die fünf Speicher synchron lesen dürfen: ihre
  // Verträge begründen das je einzeln, und die Begründung lautet überall, dass
  // `bootstrap()` vorlädt und den Provider überschreibt.
  //
  // Die Senke wird hier ein zweites Mal gebaut und ist trotzdem dieselbe:
  // `diagnosticSinkForBuild` liefert eine `const`-Instanz, Dart kanonisiert
  // sie, und `productionOverrides` bekommt damit identisch dasselbe Objekt.
  // Ohne die Senke hier wäre ein gescheiterter Ladevorgang die einzige Stelle
  // des Starts, die niemandem etwas sagt.
  final KeyValueStore preferences = await loadKeyValueStore(
    sink: diagnosticSinkForBuild(debugBuild: kDebugMode),
  );

  // P33: einmal je Gerät merken, ob es neu ist. Vor `runApp`, weil der
  // Neuling-Status beim ersten Lesen feststeht. Werfen kann das nicht: kein
  // Schreibvorgang von `KeyValueStore` wirft (`key_value_store.dart`).
  await markTourDevice(preferences, now: DateTime.now());

  runApp(
    ProviderScope(
      overrides: productionOverrides(
        preferences: preferences,
        passwordResetLinks: passwordResetLinks,
      ),
      child: FactApp(launchVeilHold: LaunchVeil.holdAfter(launchClock.elapsed)),
    ),
  );
}

/// Markiert das Gerät für die Neulingsfrage des Tutorials (P33).
///
/// Hier und nicht in `KeyValueTutorialStore`, weil nur die Komposition die
/// Schlüssel der anderen Speicher kennt: „schon benutzt“ heißt wie in der
/// Quelle (`app.jsx:90-91`) Startbildschirm gesehen, Tour gesehen oder als
/// Gast etwas gesammelt. `fact_user` der Quelle gibt es hier nicht; die
/// Sitzung liegt bei Supabase.
Future<void> markTourDevice(
  KeyValueStore preferences, {
  required DateTime now,
}) => KeyValueTutorialStore(preferences).markDevice(
  now: now,
  usedBeforeKeys: const <String>[
    KeyValueFirstLaunchStore.storageKey,
    KeyValueCollectedFactsStore.storageKey,
  ],
);

/// Die Overrides der laufenden App: alles, was der Betrieb anders macht als
/// der Test.
///
/// ## Warum das eine benannte Funktion ist und nicht inline in [bootstrap]
///
/// Damit ein Test sie prüfen kann. Die Standardimplementierungen der Feature-
/// Provider sind absichtlich still und untätig (`unavailableAuthRepository`),
/// und ein stiller Standard ohne Netz ist ein Risiko: fehlt der Override hier,
/// startet die App, sieht heil aus, und niemand kann sich anmelden. Der Test
/// dazu steht in `test/app/bootstrap_test.dart` und baut aus der Liste einen
/// `ProviderContainer`.
///
/// ## Warum eine Liste und kein Widget (P19)
///
/// Die Liste ist reine Komposition und hängt an keinem Widget-Baum. Ein
/// `ProviderContainer` nimmt sie genauso wie die `ProviderScope` in
/// [bootstrap], und genau das braucht später ein Hintergrunddienst, der ohne
/// `runApp` startet. `test/app/production_overrides_test.dart` belegt es ohne
/// jede Flutter-Bindung.
///
/// Der Typ `Override` fehlt in `flutter_riverpod.dart`, steht aber in
/// `package:flutter_riverpod/misc.dart` (`show`-Liste), siehe P19.
///
/// Eine Ausnahme bleibt: `deviceLanguageProvider` liest beim ersten Zugriff
/// `WidgetsBinding.instance`. Ein Dienst ohne Bindung darf ihn nicht lesen
/// oder muss ihn selbst überschreiben.
///
/// ## Warum `overrideWith` und nicht `overrideWithValue`
///
/// `overrideWithValue` bräuchte die Instanz **jetzt**, und die braucht
/// `supabaseClientProvider`, der `Supabase.instance.client` liest. Der Wert
/// würde also beim Start ausgewertet, statt beim ersten Zugriff. `overrideWith`
/// bleibt faul: solange niemand die Anmeldung anfasst, entsteht nichts.
/// Vorbild ist `factRemoteDataSourceProvider`.
///
/// ## Warum [preferences] ein Pflichtparameter ist
///
/// Weil ein Standardwert hier genau den Ausfall baute, gegen den diese Funktion
/// samt Test überhaupt existiert. Ein `KeyValueStore preferences =
/// InMemoryKeyValueStore()` wäre bequem und würde bedeuten: wer den Aufruf in
/// [bootstrap] einmal falsch ergänzt, bekommt eine App, die startet, heil
/// aussieht und sich nichts merkt. Dasselbe Muster wie bei
/// `unavailableAuthRepository`, nur ohne Fehlermeldung.
///
/// Der Preis ist, dass jeder Testaufruf den Speicher mitgeben muss. Das ist der
/// richtige Preis: er ist einmal zu zahlen und im Test sichtbar.
///
/// [passwordResetLinks] ist aus demselben Grund Pflicht (P74): es muss
/// **derselbe** Briefkasten sein, den [bootstrap] an `initializeSupabase`
/// gibt. Ein frischer als Standardwert nähme nie einen Link an, und der Link
/// aus der Passwort-Mail öffnete die App, ohne dass etwas geschieht.
///
/// ## Warum die Kette hier steht und nicht neben der Implementierung
///
/// `dependency-rules.md` gibt der App-Komposition Zugriff auf "all public
/// feature entry points and services", und nur ihr. Ein Provider neben der
/// Supabase-Implementierung wäre für `presentation` unerreichbar (Regel: kein
/// Import aus `data`) und damit eine Falle für den nächsten Aufrufer.
List<Override> productionOverrides({
  required KeyValueStore preferences,
  required PasswordResetLinkInbox passwordResetLinks,
}) {
  return <Override>[
    // Ohne diesen Override bleibt `SilentDiagnosticSink` stehen, und die
    // nimmt jedes Ereignis an und verwirft es. Das ist der teuerste stille
    // Ausfall der drei hier, weil er die anderen unsichtbar macht: eine
    // verworfene Kameraabsicht, eine unbekannte Stil-Kennung und eine
    // gescheiterte Projektion melden sich alle nur über diese Senke.
    //
    // `overrideWithValue` und nicht `overrideWith`: die Senke braucht weder
    // Supabase noch sonst einen Provider, es gibt also nichts, was faul
    // bleiben müsste.
    diagnosticSinkProvider.overrideWithValue(
      diagnosticSinkForBuild(debugBuild: kDebugMode),
    ),
    // P117, E-336: ohne Konfiguration gibt es keinen Server zu erreichen.
    serverProbeProvider.overrideWithValue(
      socketServerProbe(
        Uri.tryParse(SupabaseConfig.fromEnvironment.url) ?? Uri(),
      ),
    ),
    // P121, E-553: dieselbe Probe, bevor Gescheitertes noch einmal lädt.
    loadRecoveryProbeProvider.overrideWith(
      (ref) => ref.watch(serverProbeProvider),
    ),
    authRepositoryProvider.overrideWith(
      (ref) => SupabaseAuthRepository(
        SupabaseAuthRemoteDataSource(
          ref.watch(supabaseClientProvider),
          passwordResetLinks: passwordResetLinks.links,
        ),
      ),
    ),
    // Ohne diesen Override bleibt der Standard stehen, und der liefert nie
    // eine Position: die Karte stünde für immer auf der Rückfallstadt, ohne
    // Fehler und ohne Meldung. Das ist derselbe stille Ausfall wie bei der
    // Anmeldung, deshalb prüft `test/app/bootstrap_test.dart` auch diesen
    // Eintrag.
    locationServiceProvider.overrideWith((ref) => GeolocatorLocationService()),
    // E-425: der Kompass. Fehlte seit Schritt 14; ohne diesen Override dreht
    // sich die Karte nie mit, und nach fünf Sekunden gilt er als tot.
    orientationServiceProvider.overrideWith(
      (ref) => RotationSensorOrientationService(
        sink: ref.watch(diagnosticSinkProvider),
      ),
    ),
    // P36: Freigabe lesen und erst nach der Erklärkarte erfragen. Ohne
    // diesen Override gälte der Standard „freigegeben“, und die Karte
    // zeigte nie die Erklärkarte und nie „Standort aus“.
    locationPermissionServiceProvider.overrideWith(
      (ref) => GeolocatorLocationService(),
    ),
    // P11: die Städteliste. Ohne diesen Override gälte eine leere Liste, und
    // die App stünde überall „Unterwegs“, ohne Fehler.
    cityRepositoryProvider.overrideWith(
      (ref) => SupabaseCityRepository(
        ref.watch(supabaseClientProvider),
        diagnostics: ref.watch(diagnosticSinkProvider),
      ),
    ),
    // P11: der gefilterte Standort der Karte. `city` sieht
    // `discovery/presentation` nicht, die Komposition reicht ihn hinein.
    cityPositionProvider.overrideWith((ref) {
      final DevicePosition? fix = ref.watch(
        userLocationProvider.select((state) => state.fix),
      );
      return CityPoint.tryFrom(
        latitude: fix?.latitude,
        longitude: fix?.longitude,
      );
    }),
    // P36: die Erklärkarte wartet, solange das Tutorial noch kommen kann
    // (`mapTourDone`, `screen-map.jsx:5856`). `discovery` sieht
    // `app/onboarding` nicht, die Komposition reicht die Antwort hinein.
    locationPrimeHeldProvider.overrideWith(
      (ref) => ref.watch(tutorialPendingProvider),
    ),
    // P08c: Sammeln bucht auf dem Server. Ohne diesen Override antwortet
    // jedes Sammeln mit `CollectUnavailable`, und Münzen blieben aus.
    collectionRepositoryProvider.overrideWith(
      (ref) => SupabaseCollectionRepository(ref.watch(supabaseClientProvider)),
    ),
    // Die Sammlung darf `identity` nicht importieren (Regel 10); die
    // Komposition reicht ihr nur, ob jemand angemeldet ist.
    collectionSignedInProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).isSignedIn,
    ),
    // P09: Münzen, XP und Level vom Server. Der Kontoschlüssel kommt aus der
    // Sitzung; jedes Konto hat seinen eigenen `progressProvider`, der
    // Stand des vorigen bleibt also nicht stehen.
    progressRepositoryProvider.overrideWith(
      (ref) => SupabaseProgressRepository(ref.watch(supabaseClientProvider)),
    ),
    // P21: ohne diesen Override gäbe es an keinem Fakt ein Rätsel.
    puzzleRepositoryProvider.overrideWith(
      (ref) => SupabasePuzzleRepository(ref.watch(supabaseClientProvider)),
    ),
    // F4: Bildrätsel hinter ihrem Schalter. Ist er aus, geht keine Anfrage
    // hinaus. Kennt der Server die Funktion noch nicht (D47), fehlen sie auch
    // mit Schalter.
    picturePuzzleRepositoryProvider.overrideWith(
      (ref) => ref.watch(newFeaturesProvider).isOn(NewFeature.picturePuzzles)
          ? SupabasePuzzleRepository(ref.watch(supabaseClientProvider))
          : noPicturePuzzles,
    ),
    // F2: Damals-Bilder, ebenso.
    thenAndNowRepositoryProvider.overrideWith(
      (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.thenAndNow)
          ? SupabaseThenAndNowRepository(ref.watch(supabaseClientProvider))
          : noThenAndNow,
    ),
    // P10: Rangliste und Spielerkarte.
    leaderboardRepositoryProvider.overrideWith(
      (ref) => SupabaseLeaderboardRepository(
        ref.watch(supabaseClientProvider),
        diagnostics: ref.watch(diagnosticSinkProvider),
      ),
    ),
    // P84: Melden und Blockieren. Ohne diesen Override sagt jeder Knopf
    // „hat nicht geklappt“. `moderation` darf `identity` nicht importieren,
    // die Komposition reicht nur die Kennung des Kontos.
    moderationRepositoryProvider.overrideWith(
      (ref) => SupabaseModerationRepository(
        ref.watch(supabaseClientProvider),
        diagnostics: ref.watch(diagnosticSinkProvider),
      ),
    ),
    moderationAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // P129: Kommentare und Herzen. Ohne den Schalter `comments` bleibt der
    // untätige Standard stehen, der keine einzige Anfrage stellt.
    ...commentsOverrides(preferences),
    // P125: der Rundgang, hinter dem Schalter `walking-tour`.
    ...toursOverrides(),
    // E20: „Entdecken“ hinter `discover`. Touren, Themen und Viertel sind
    // Beispielinhalt, die Tabellen gibt es noch nicht. Städte, Geschichten und
    // die Geschichte des Tages kommen aus dem, was die App schon hat (P171).
    // Die Mischung bleibt am Gerät.
    discoverLiveProvider.overrideWith(discoverLiveOf),
    discoverRepositoryProvider.overrideWith(
      (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.discover)
          ? const SampleDiscoverRepository()
          : noDiscoverRepository,
    ),
    discoverMixStoreProvider.overrideWithValue(
      KeyValueDiscoverMixStore(preferences),
    ),
    commentRepositoryProvider.overrideWith(
      (ref) => ref.watch(commentsAreOnProvider)
          ? SupabaseCommentRepository(
              ref.watch(supabaseClientProvider),
              diagnostics: ref.watch(diagnosticSinkProvider),
            )
          : unavailableCommentRepository,
    ),
    commentReviewRepositoryProvider.overrideWith(
      (ref) => ref.watch(commentsAreOnProvider)
          ? SupabaseCommentReviewRepository(
              ref.watch(supabaseClientProvider),
              diagnostics: ref.watch(diagnosticSinkProvider),
            )
          : unavailableCommentReviewRepository,
    ),
    // P141: die Seite der Redaktion und ihr Eintrag im Profil.
    ...editorialOverrides(preferences),
    // P130: Ortsfragen. Der Weg zum Server fehlt noch (P130e), der untätige
    // Standard stellt keine einzige Anfrage.
    ...placeQuestionsOverrides(preferences),
    // P98: ohne ihn blieben Geschichten und Zeilen nach dem Aufheben eines
    // Blocks bis zum nächsten Start verschwunden.
    moderationReloadProvider.overrideWith(reloadHiddenByBlock),
    // P23: Medaillen und Stufen vom Server.
    medalRepositoryProvider.overrideWith(
      (ref) => SupabaseMedalRepository(ref.watch(supabaseClientProvider)),
    ),
    // P62: Vitrine auf dem Server, Merkzettel des Aufstiegs-Hinweises am
    // Gerät. Ohne den ersten bliebe die Vitrine leer, ohne den zweiten käme
    // nach jedem Neustart kein Hinweis für das, was dazwischen geschah.
    showcaseRepositoryProvider.overrideWith(
      (ref) => SupabaseShowcaseRepository(ref.watch(supabaseClientProvider)),
    ),
    medalSeenStoreProvider.overrideWithValue(
      KeyValueMedalSeenStore(preferences),
    ),
    // P44b: Kiosk, Auswahl und Level-Münzen auf dem Server, der Merkzettel
    // der gemeldeten Level am Gerät.
    kioskRepositoryProvider.overrideWith(
      (ref) => SupabaseKioskRepository(ref.watch(supabaseClientProvider)),
    ),
    // P117, E-330: der letzte bekannte Stand für den Start ohne Netz.
    lastStandingStoreProvider.overrideWithValue(
      KeyValueLastStandingStore(preferences),
    ),
    lastUsernameStoreProvider.overrideWithValue(
      KeyValueLastUsernameStore(preferences),
    ),
    lastCityCountStoreProvider.overrideWithValue(
      KeyValueLastCityCountStore(preferences),
    ),
    lastReadStoreProvider.overrideWithValue(KeyValueLastReadStore(preferences)),
    kioskNudgeStoreProvider.overrideWithValue(
      KeyValueKioskNudgeStore(preferences),
    ),
    levelUpSeenStoreProvider.overrideWithValue(
      KeyValueLevelUpSeenStore(preferences),
    ),
    progressionAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // Der Sprachdienst, und ohne diesen Override ist der Audio-Modus
    // wieder ein Schalter ohne Wirkung: `unavailableSpeechService`
    // schweigt, ohne Fehler und ohne Meldung. Dasselbe Muster wie beim
    // Ortungsdienst zwei Zeilen darüber, deshalb steht auch dieser Eintrag
    // in `test/app/bootstrap_test.dart`.
    //
    // **Mit `ref.onDispose`**, anders als die Dienste davor. Die beiden
    // anderen halten nichts, was aufzuräumen wäre; dieser hält einen
    // Ereignisstrom und die laufende Sprachausgabe. Ohne das Aufräumen
    // spricht die App nach dem Entsorgen ihrer Scope weiter.
    speechServiceProvider.overrideWith((ref) {
      final FlutterTtsSpeechService service = FlutterTtsSpeechService();
      ref.onDispose(service.dispose);
      return service;
    }),
    // Der Hinweiston des Audio-Modus. Ohne diesen Override bleibt der
    // Beacon stumm und spricht nur; mit `ref.onDispose` aus demselben
    // Grund wie beim Sprachdienst, der Adapter hält einen Plattform-Spieler.
    toneServiceProvider.overrideWith((ref) {
      final AudioplayersToneService service = AudioplayersToneService();
      ref.onDispose(service.dispose);
      return service;
    }),
    // P72: die Datenschutzerklärung im Browser. Ohne diesen Override meldet
    // jeder Link „ließ sich nicht öffnen“. Kein `onDispose`, der Adapter hält
    // nichts.
    linkOpenerProvider.overrideWithValue(const UrlLauncherLinkOpener()),
    // P94: Teilen von Akte und Tagesgeschichte. Ohne diesen Override zeigt
    // jeder Teilen-Knopf nur den Link als Hinweis. Kein `onDispose`, der
    // Adapter hält nichts.
    linkSharerProvider.overrideWithValue(const SharePlusLinkSharer()),
    // Der Standard `unavailableFactRepository` wirft, statt eine leere Liste
    // zu liefern, und genau deshalb ist dieser Override kein stiller Ausfall
    // mehr, sondern ein sichtbarer. Er steht trotzdem im Test, weil ohne ihn
    // die Karte leer bliebe und der Fehler erst am Gerät sichtbar würde.
    //
    // `overrideWith` und nicht `overrideWithValue`, wie oben: der Provider
    // daneben braucht den Supabase-Client, und der entsteht erst beim ersten
    // Zugriff.
    factRepositoryProvider.overrideWith(
      (ref) => ref.watch(supabaseFactRepositoryProvider),
    ),
    // Die sechs Speicher. Ohne diese Overrides bleiben die flüchtigen
    // Standards stehen, und dann tut die App vier Unbequemlichkeiten und
    // **zwei** echte Schäden: Startbildschirm, Tutorial, Sprachauswahl und
    // Audio-Modus kämen bei jedem Start zurück, eine laufende Jagd wäre
    // nach einem Neustart weg, und **die eingesammelten Fakten wären es
    // auch**. Den Jagd-Fall schließt ADR-007 als Produktvorgabe aus, und
    // der Sammel-Fall ist derselbe Schaden an der Kernhandlung der App:
    // man geht hin, sammelt, und am nächsten Tag war man nie dort.
    //
    // Jeder der sechs Verträge hat diesen Weg vorgeschrieben: „Wer später
    // persistiert, lädt in `bootstrap()` vor und überschreibt den Provider
    // mit einer gefüllten Implementierung." Dies ist diese Stelle.
    //
    // `overrideWithValue` und nicht `overrideWith` bei den ersten vier: die
    // Instanzen brauchen nur [preferences], das schon geladen ist. Es gibt
    // nichts, was faul bleiben müsste.
    firstLaunchStoreProvider.overrideWithValue(
      KeyValueFirstLaunchStore(preferences),
    ),
    tutorialStoreProvider.overrideWithValue(KeyValueTutorialStore(preferences)),
    audioModeStoreProvider.overrideWithValue(
      KeyValueAudioModeStore(preferences),
    ),
    // P61: Tempo, Stimme, Kopfhörer und die Hilfe, je Gerät wie in der PWA.
    audioSettingsStoreProvider.overrideWithValue(
      KeyValueAudioSettingsStore(preferences),
    ),
    // P26c: Norden oben oder Mitdrehen, je Gerät wie in der PWA.
    mapOrientationStoreProvider.overrideWithValue(
      KeyValueMapOrientationStore(preferences),
    ),
    // P36: die Wahl auf der Erklärkarte, `fact_loc_primed`.
    locationPrimeStoreProvider.overrideWithValue(
      KeyValueLocationPrimeStore(preferences),
    ),
    // P43: für welche Städte die Einladung schon kam, je Gerät.
    cityIntroSeenStoreProvider.overrideWithValue(
      KeyValueCityIntroSeenStore(preferences),
    ),
    languagePreferenceStoreProvider.overrideWithValue(
      KeyValueLanguagePreferenceStore(preferences),
    ),
    // E-123: beim ersten Start gilt die Gerätesprache. Über die Bindung und
    // nicht über `PlatformDispatcher.instance`, damit ein Test sie setzen
    // kann.
    deviceLanguageProvider.overrideWith(
      (ref) => AppLanguage.forDevice(
        WidgetsBinding.instance.platformDispatcher.locale.languageCode,
      ),
    ),
    // P40: Schriftgröße, Geräteeinstellung wie in der PWA.
    textSizeStoreProvider.overrideWithValue(KeyValueTextSizeStore(preferences)),
    // P60: Design und Figur, Geräteeinstellungen wie in der PWA.
    themeChoiceStoreProvider.overrideWithValue(
      KeyValueThemeChoiceStore(preferences),
    ),
    figureChoiceStoreProvider.overrideWithValue(
      KeyValueFigureChoiceStore(preferences),
    ),
    // P60, E-84: die Figur auf der Karte folgt der Wahl im Profil. Hier und
    // nicht im Karten-Host, weil der kein Feature sehen darf (Regel 18).
    avatarGenderProvider.overrideWith(
      (ref) => switch (ref.watch(shownFigureProvider)) {
        FigureChoice.male => AvatarGender.male,
        FigureChoice.female => AvatarGender.female,
      },
    ),
    // P44c: die Figur trägt, was das Konto im Kiosk angezogen hat. Derselbe
    // Grund wie eine Zeile darüber.
    avatarOutfitProvider.overrideWith(
      (ref) => avatarOutfitOfItems(ref.watch(equippedItemKeysProvider)),
    ),
    // P44d: Spur und Funkeln auf der Karte, Einband und Sticker im
    // Reisebuch. Derselbe Grund: `discovery` und `collection` sehen den Kiosk
    // nicht.
    mapWalkTrailStyleProvider.overrideWith(
      (ref) => mapWalkTrailStyleOfItems(ref.watch(equippedItemKeysProvider)),
    ),
    mapCollectSparkleProvider.overrideWith(
      (ref) => collectSparkleOfItems(ref.watch(equippedItemKeysProvider)),
    ),
    kioskEffectPreviewProvider.overrideWithValue(kioskEffectPreviewOf),
    libraryCoverProvider.overrideWith(
      (ref) => libraryCoverOfItems(ref.watch(equippedItemKeysProvider)),
    ),
    libraryStickersProvider.overrideWith(
      (ref) => libraryStickersOf(
        ref.watch(ownedItemKeysProvider),
        ref.watch(appStringsProvider),
      ),
    ),
    // P60: gelesene Tage für die Lese-Serie im Pass. Ohne diesen Override
    // stünde sie nach jedem Neustart auf 0.
    readDaysStoreProvider.overrideWithValue(KeyValueReadDaysStore(preferences)),
    // P40: Kontodaten am Gerät. Ohne diesen Override löschte das Abmelden
    // nichts, ohne Fehler und ohne Meldung.
    accountDataWipeProvider.overrideWithValue(
      (
        String userId, {
        required Set<int> confirmed,
        bool keepUnconfirmed = true,
      }) => wipeAccountData(
        preferences,
        userId,
        confirmed: confirmed,
        keepUnconfirmed: keepUnconfirmed,
      ),
    ),
    // P121, E-690: was nur auf diesem Handy liegt, übersteht ein Ende der
    // Sitzung von außen.
    serverCopiesWipeProvider.overrideWithValue(
      (String userId, {required Set<int> confirmed}) =>
          wipeServerCopies(preferences, userId, confirmed: confirmed),
    ),
    // Ohne ihn hielte die App jedes Ende der Sitzung für gewollt.
    signedInAccountStoreProvider.overrideWithValue(
      KeyValueSignedInAccountStore(preferences),
    ),
    // P14: ohne diesen Override wäre ein Löschen vergessen, wenn die App
    // zwischen Server und Aufräumen endet.
    accountDeletionMarkerProvider.overrideWithValue(
      KeyValueAccountDeletionMarker(preferences),
    ),
    // Die letzten zwei brauchen `overrideWith`, und zwar nicht aus
    // Faulheit, sondern weil sie die Diagnosesenke brauchen. Über
    // `ref.watch` bekommen sie die **überschriebene** Senke aus dem Eintrag
    // ganz oben; eine hier direkt gebaute wäre eine zweite Wahrheit
    // darüber, wohin Meldungen gehen.
    // P21b: die Jagd je Konto, der Gast unter dem Schlüssel der Quelle. Ohne
    // den Kontoschlüssel fände ein zweites Konto nach einem Neustart die
    // Jagd des ersten vor.
    // P157: ohne „Spielen“ liest niemand eine gespeicherte Jagd, sonst kämen
    // Pille, Hinweis und Sperren ohne einen Weg zu ihr zurück. Der Stand
    // bleibt auf dem Gerät.
    activeHuntStoreForAccountProvider.overrideWith(
      (ref, String? account) => ref.watch(playIsOnProvider)
          ? KeyValueActiveHuntStore(
              preferences,
              sink: ref.watch(diagnosticSinkProvider),
              account: account,
            )
          : InMemoryActiveHuntStore(),
    ),
    huntAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // P125: Vorschlag und Rundgang je Konto. Die Umsetzung ordnet ihre
    // Schreibaufträge selbst, deshalb genau eine je Konto.
    activeTourStoreForAccountProvider.overrideWith(
      (ref, String? account) => KeyValueActiveTourStore(
        preferences,
        sink: ref.watch(diagnosticSinkProvider),
        account: account,
      ),
    ),
    // P133: die letzte Wahl von Highlights und Themen, je Konto.
    tourChoiceStoreForAccountProvider.overrideWith(
      (ref, String? account) =>
          KeyValueTourChoiceStore(preferences, account: account),
    ),
    tourAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // P126: was in der Rallye noch nicht gesendet ist, je Konto. Genau eine
    // Umsetzung je Konto, sie ordnet ihre Schreibaufträge selbst.
    roundQueueStoreProvider.overrideWith(
      (ref, String? account) => KeyValueRoundQueueStore(
        preferences,
        sink: ref.watch(diagnosticSinkProvider),
        account: account,
      ),
    ),
    // P126: Entwürfe und ungesendete Änderungen an Rallye-Plänen, je Konto.
    planDraftStoreProvider.overrideWith(
      (ref, String? account) => KeyValuePlanDraftStore(
        preferences,
        sink: ref.watch(diagnosticSinkProvider),
        account: account,
      ),
    ),
    rallyAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // P126: Konto, Fakten und Ortung für die Rallye, und der Server der Runde.
    // Den gibt es noch nicht, siehe `rally_composition.dart`.
    ...rallyOverrides(),
    // P09b: je Konto eine eigene Liste, der Gast unter dem Schlüssel der
    // Quelle. Der Kontoschlüssel kommt aus der Sitzung; ein Wechsel liest
    // die Liste des neuen Kontos, nichts vom vorigen bleibt sichtbar.
    collectedFactsStoreForAccountProvider.overrideWith(
      (ref, String? account) => KeyValueCollectedFactsStore(
        preferences,
        sink: ref.watch(diagnosticSinkProvider),
        account: account,
      ),
    ),
    // P09c: die Merkliste, am Gerät und auf dem Server.
    savedFactsStoreForAccountProvider.overrideWith(
      (ref, String? account) => KeyValueCollectedFactsStore(
        preferences,
        sink: ref.watch(diagnosticSinkProvider),
        account: account,
        baseKey: KeyValueCollectedFactsStore.savedStorageKey,
      ),
    ),
    savedFactsRepositoryProvider.overrideWith(
      (ref) => SupabaseSavedFactsRepository(ref.watch(supabaseClientProvider)),
    ),
    collectedFactsAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // P22: die Geschichte des Tages. Ohne den Repository-Override zeigte das
    // Vollbild immer „ließ sich nicht laden“, und die Zeile im Reisebuch
    // bliebe weg. Der Gast-Speicher liegt am Gerät, das Konto kommt aus der
    // Sitzung.
    dailyRepositoryProvider.overrideWith(
      (ref) => SupabaseDailyRepository(ref.watch(supabaseClientProvider)),
    ),
    dailyGuestStoreProvider.overrideWith(
      (ref) => KeyValueDailyGuestStore(
        preferences,
        sink: ref.watch(diagnosticSinkProvider),
      ),
    ),
    dailyAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    // P54: Kreis und Karte auf der Karte. Schalter und ausgeblendeter Tag
    // liegen am Gerät, wie in der PWA. Die Einladung setzt
    // `lib/app/daily/` aus dem Feed zusammen; ohne diesen Override bliebe
    // die Karte still.
    dailyMapSettingsStoreProvider.overrideWithValue(
      KeyValueDailyMapSettingsStore(preferences),
    ),
    mapDailySpeechStoreProvider.overrideWithValue(
      KeyValueMapDailySpeechStore(preferences),
    ),
    mapDailyInviteProvider.overrideWith(mapDailyInviteOf),
    // P64: Reiseliste und Fassung der Zone je Konto am Gerät, die Zone des
    // Geräts über den Kanal zur Plattform, Städte und Sammlung aus `city`
    // und `facts`.
    tripWishlistStoreProvider.overrideWithValue(
      KeyValueTripWishlistStore(preferences),
    ),
    dailyZoneVersionStoreProvider.overrideWithValue(
      KeyValueDailyZoneVersionStore(preferences),
    ),
    dailyDeviceZoneProvider.overrideWithValue(const PlatformTimeZone().read),
    dailyCitiesProvider.overrideWith(dailyCitiesOf),
    dailyCollectedFactIdsProvider.overrideWith(dailyCollectedOf),
    // P66: der Creator. Der Entwurf liegt je Konto am Gerät (das Abmelden
    // nimmt ihn mit), Einreichungen gehen an den Server, die Stadt kommt aus
    // `city`.
    creatorAccountProvider.overrideWith(
      (ref) => ref.watch(authSessionProvider).userId,
    ),
    creatorDraftStoreProvider.overrideWithValue(
      KeyValueCreatorDraftStore(preferences),
    ),
    submissionRepositoryProvider.overrideWith(
      (ref) => SupabaseSubmissionRepository(ref.watch(supabaseClientProvider)),
    ),
    // P107: wer Adressen sucht. Hier und nur hier wird der Anbieter gewählt.
    placeSearchProvider.overrideWith(placeSearchOf),
    placeSearchCreditProvider.overrideWith(placeSearchCreditOf),
    // P41: der Fußweg zu „Weg zeigen“. Ohne diesen Override bliebe es überall
    // bei der Luftlinie, ohne Fehler.
    walkingRoutesProvider.overrideWith(
      (ref) => ServerWalkingRoutes(ref.watch(guestFunctionsProvider)),
    ),
    creatorCityAtProvider.overrideWith(creatorCityAtOf),
    creatorCitiesKnownProvider.overrideWith(creatorCitiesKnownOf),
    creatorCitiesLoadProvider.overrideWith(creatorCitiesLoadOf),
    creatorMapStartProvider.overrideWith(creatorMapStartOf),
    // P111: der eigene Name aus `identity`, und nach einer Entscheidung der
    // Redaktion der neue Münzstand aus `progression`.
    creatorUsernameProvider.overrideWith(creatorUsernameOf),
    storyDecidedProvider.overrideWith(storyDecidedOf),
    // P127: eigene Fotos, hinter dem Schalter `creator-photo`.
    ...creatorPhotoOverrides(),
    ...storyPhotoOverrides(),
  ];
}
