import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/presentation/fact_audio_beacon.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_beacon_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/audio/tone_providers.dart';
import 'package:fact_app/services/audio/tone_service.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/fake_location.dart';
import '../../../../support/test_clock.dart';

/// Der Auslöser des Audio-Beacons.
///
/// **Ohne Widget und ohne echte Zeit.** Die Uhr der Fünf-Sekunden-Sperre ist
/// ein Provider, den dieser Test überschreibt; das ist der ganze Grund, warum
/// sie einer ist.
void main() {
  const MapPosition user = MapPosition(latitude: 48.1372, longitude: 11.5756);

  MapPosition northOf(double meters) => MapPosition(
    latitude: user.latitude + meters * 180 / (math.pi * 6371000),
    longitude: user.longitude,
  );

  MapOverlayPoint pointAt(String id, double meters) => MapOverlayPoint(
    id: id,
    position: northOf(meters),
    styleId: 'hist-uncollected',
    state: 'uncollected',
  );

  Fact factWith(int id, String title) => Fact(
    id: FactId(id),
    content: FactText(title: title, category: 'Historisch'),
    coordinates: const FactCoordinates(latitude: 48.1372, longitude: 11.5756),
  );

  late StreamingFakeLocationService location;
  late _RecordingToneService tone;
  late _RecordingSpeechService speech;
  late TestClock clock;

  setUp(() {
    location = StreamingFakeLocationService();
    tone = _RecordingToneService();
    speech = _RecordingSpeechService();
    clock = TestClock();
  });

  tearDown(() async {
    await location.close();
    speech.close();
  });

  ProviderContainer newContainer({
    List<MapOverlayPoint> points = const <MapOverlayPoint>[],
    List<Fact> facts = const <Fact>[],
    bool audioMode = true,
    MapMode mode = MapMode.factFinder,
    List<FactId> collected = const <FactId>[],
    AppLanguage language = AppLanguage.de,
    AudioSettingsStore? audioSettings,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        audioSettingsStoreProvider.overrideWithValue(
          audioSettings ?? InMemoryAudioSettingsStore(),
        ),
        locationServiceProvider.overrideWithValue(location),
        toneServiceProvider.overrideWithValue(tone),
        speechServiceProvider.overrideWithValue(speech),
        factBeaconClockProvider.overrideWithValue(clock.call),
        audioModeStoreProvider.overrideWithValue(
          InMemoryAudioModeStore(enabled: audioMode),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collected),
        ),
        mapModeProvider.overrideWith(() => _FixedMapModeNotifier(mode)),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        factOverlayProvider.overrideWith(
          (ref) async => MapOverlay(id: factOverlayId, points: points),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Baut den Notifier auf und lässt die Überlagerung eintreffen.
  Future<void> start(ProviderContainer container) async {
    container.read(factBeaconProvider);
    // `factOverlayProvider` ist ein `FutureProvider`; ohne dieses Warten ist
    // sein Wert beim ersten Fix noch `AsyncLoading`, und der Scan kehrt still
    // zurück. Genau das passiert am Gerät auch, deshalb steht der Fall unten
    // als eigener Test.
    await container.read(factOverlayProvider.future);
    // **Und die Faktenliste dazu.** Am Gerät hängt die Überlagerung an
    // `allFactsProvider`, ein geladenes Overlay heißt dort also auch
    // geladene Fakten. Dieser Test überschreibt die Überlagerung direkt
    // und durchtrennt damit die Kette; ohne diese Zeile wäre der Titel in
    // der Ansage leer, und der Test prüfte den Rückfall statt der Regel.
    await container.read(allFactsProvider.future);
  }

  /// Schiebt eine Ortung in den Strom und lässt sie ankommen.
  Future<void> emitFix(ProviderContainer container) async {
    // Halten, sonst klinkt sich `UserLocationNotifier` gar nicht am Dienst
    // ein und die Meldung fällt ins Leere.
    container.read(userLocationProvider);
    location.emit(
      DevicePosition(
        latitude: user.latitude,
        longitude: user.longitude,
        // Unter der 35-Meter-Schranke, sonst verwirft `UserLocationNotifier`.
        accuracyInMeters: 10,
        measuredAtUtc: DateTime.utc(2026, 12, 15, 18),
      ),
    );
    await pumpEventQueue();
  }

  group('wann der Ton kommt', () {
    test('ein naher Fakt löst Ton und Ansage aus', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, <String>['audio/beacon.mp3']);
      expect(container.read(factBeaconProvider), 1);
    });

    test('eine laufende Geschichte unterbricht sie nicht (P131b)', () async {
      // Die Quelle bricht sie ab (`synth.cancel()`), mitten im Satz.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);
      await container
          .read(factSpeechProvider.notifier)
          .read(factWith(3, 'Glyptothek'), whole: true);

      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      expect(tone.played, isEmpty);
      expect(speech.spoken, <String>['Glyptothek']);

      // Danach kommt sie nach: der Fakt galt nicht als angesagt.
      await container.read(factSpeechProvider.notifier).stop();
      clock.now += const Duration(minutes: 1);
      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay * 2);
      await pumpEventQueue();

      expect(tone.played, hasLength(1));
      expect(speech.spoken.last, contains('Alter Peter'));
    });

    test('eine Geschichte im letzten Augenblick geht vor (P131b)', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);
      await emitFix(container);
      await pumpEventQueue();
      expect(tone.played, hasLength(1));

      await container
          .read(factSpeechProvider.notifier)
          .read(factWith(3, 'Glyptothek'), whole: true);
      await Future<void>.delayed(factBeaconSpeechDelay * 2);
      await pumpEventQueue();

      expect(speech.spoken, <String>['Glyptothek']);
    });

    test('der Ton kommt vor der Ansage, mit Pause dazwischen', () async {
      // Die Quelle wartet 300 Millisekunden, damit der Ton nicht in den
      // ersten Wörtern untergeht.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();
      expect(tone.played, hasLength(1));
      expect(
        speech.spoken,
        isEmpty,
        reason: 'die Ansage wartet noch auf die 300 Millisekunden',
      );

      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      expect(speech.spoken, hasLength(1));
    });

    test('die Ansage nennt Titel, Entfernung und Uhrzeit', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);

      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      // Genau nördlich, also zwölf Uhr. Mehr steht nicht da: das doppelte
      // Tippen aus `audio.beacon.prompt` gibt es in der App nicht (E-421).
      expect(speech.spoken.single, 'Alter Peter, 40 Meter, auf 12 Uhr.');
    });

    test('auf Englisch endet die Ansage ebenso nach der Richtung', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        language: AppLanguage.en,
      );
      await start(container);

      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      expect(speech.spoken.single, "Alter Peter, 40 metres, at 12 o'clock.");
    });

    test('auf Englisch geht das englische Kennzeichen mit', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        language: AppLanguage.en,
      );
      await start(container);

      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      expect(speech.languageTags, <String>['en-GB']);
    });

    test('ein Fakt außerhalb der Reichweite löst nichts aus', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 400)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, isEmpty);
    });
  });

  group('die drei Sperren', () {
    test('ohne Audio-Modus bleibt es still', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        audioMode: false,
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, isEmpty);
    });

    test('in einem anderen Kartenmodus bleibt es still', () async {
      // `modeRef.current === "fact-finder"`. Im Tour-Modus hat die Quelle einen
      // eigenen Zweig, der Phase 6 braucht und hier fehlt.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        mode: MapMode.tour,
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, isEmpty);
    });

    test('ohne geladene Überlagerung bleibt es still', () async {
      // Am Gerät der Normalfall der ersten Sekunden: die Ortung ist da, die
      // Fakten sind noch unterwegs.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
      );
      container.read(factBeaconProvider);
      // **Kein `await` auf die Überlagerung**, das ist der Punkt.

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, isEmpty);
    });

    test('ein gesammelter Fakt löst nichts aus', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        collected: const <FactId>[FactId(7)],
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, isEmpty);
    });
  });

  group('die Fünf-Sekunden-Sperre', () {
    test('zwei Fakten in Reichweite geben nur einen Ton', () async {
      // Die Sperre steht **vor** der Suche: höchstens ein Ton je Fenster,
      // nicht einer je Fakt.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40), pointAt('3', 80)],
        facts: <Fact>[factWith(7, 'Erster'), factWith(3, 'Zweiter')],
      );
      await start(container);

      await emitFix(container);
      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, hasLength(1));
    });

    test('nach fünf Sekunden kommt der zweite dran', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40), pointAt('3', 80)],
        facts: <Fact>[factWith(7, 'Erster'), factWith(3, 'Zweiter')],
      );
      await start(container);
      await emitFix(container);
      await pumpEventQueue();

      clock.advance(factBeaconInterval);
      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, hasLength(2));
      expect(container.read(factBeaconProvider), 2);
    });

    test('eine Millisekunde zu früh reicht nicht', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40), pointAt('3', 80)],
        facts: <Fact>[factWith(7, 'Erster'), factWith(3, 'Zweiter')],
      );
      await start(container);
      await emitFix(container);
      await pumpEventQueue();

      clock.advance(factBeaconInterval - const Duration(milliseconds: 1));
      await emitFix(container);
      await pumpEventQueue();

      expect(tone.played, hasLength(1));
    });
  });

  group('die Stereo-Verteilung geht mit', () {
    test('ein Fakt genau im Norden klingt mittig', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.balances.single, closeTo(0, 0.001));
    });

    MapOverlayPoint eastOfUser() => MapOverlayPoint(
      id: '7',
      position: MapPosition(
        latitude: user.latitude,
        longitude: user.longitude + 0.0005,
      ),
      styleId: 'hist-uncollected',
      state: 'uncollected',
    );

    test('ein Fakt im Osten klingt mit Kopfhörer-Modus rechts', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[eastOfUser()],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        audioSettings: InMemoryAudioSettingsStore(headphones: true),
      );
      await start(container);

      await emitFix(container);
      await pumpEventQueue();

      expect(tone.balances.single, closeTo(1, 0.001));
    });

    test(
      'ohne Kopfhörer-Modus klingt er mittig, wie die Quelle (P61)',
      () async {
        // `audio-player.jsx:319`: der StereoPanner hängt nur im
        // Kopfhörer-Modus davor.
        final ProviderContainer container = newContainer(
          points: <MapOverlayPoint>[eastOfUser()],
          facts: <Fact>[factWith(7, 'Alter Peter')],
        );
        await start(container);

        await emitFix(container);
        await pumpEventQueue();

        expect(tone.balances.single, 0);
      },
    );
  });

  group('die Ansage nimmt Tempo und Stimme aus dem Profil (P61)', () {
    test('Langsam und die gewählte Stimme', () async {
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
        facts: <Fact>[factWith(7, 'Alter Peter')],
        audioSettings: InMemoryAudioSettingsStore(
          tempo: SpeechTempo.slow,
          voiceId: 'Anna',
        ),
      );
      await start(container);

      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      expect(speech.rates.single, 0.85);
      expect(speech.voiceIds.single, 'Anna');
    });
  });

  group('ein Fakt ohne Titel', () {
    test('sagt trotzdem Entfernung und Uhrzeit', () async {
      // Die Überlagerung und die Faktenliste sind zwei Provider; ein Punkt
      // ohne passenden Fakt ist möglich. Ein erfundener Ersatztext wäre die
      // schlechtere Antwort.
      final ProviderContainer container = newContainer(
        points: <MapOverlayPoint>[pointAt('7', 40)],
      );
      await start(container);

      await emitFix(container);
      await Future<void>.delayed(factBeaconSpeechDelay);
      await pumpEventQueue();

      expect(speech.spoken.single, contains('40'));
      expect(speech.spoken.single, isNot(contains('{titel}')));
    });
  });
}

/// Ein Kartenmodus, der feststeht.
class _FixedMapModeNotifier extends MapModeNotifier {
  _FixedMapModeNotifier(this._mode);

  final MapMode _mode;

  @override
  MapMode build() => _mode;
}

/// Eine Tonwiedergabe, die mitschreibt.
class _RecordingToneService implements ToneService {
  final List<String> played = <String>[];
  final List<double> balances = <double>[];

  @override
  Future<void> playTone(String assetPath, {double balance = 0}) async {
    played.add(assetPath);
    balances.add(balance);
  }
}

/// Eine Sprachausgabe, die mitschreibt.
class _RecordingSpeechService implements SpeechService {
  final StreamController<SpeechState> _states =
      StreamController<SpeechState>.broadcast();

  final List<String> spoken = <String>[];
  final List<String> languageTags = <String>[];
  final List<double> rates = <double>[];
  final List<String?> voiceIds = <String?>[];

  void close() => _states.close();

  @override
  Stream<SpeechState> stateUpdates() => _states.stream;

  @override
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) async {
    spoken.add(text);
    languageTags.add(languageTag);
    rates.add(rate);
    voiceIds.add(voiceId);
  }

  @override
  Future<List<SpeechVoice>> voices() async => const <SpeechVoice>[];

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}
}
