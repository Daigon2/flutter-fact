import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/data/key_value_audio_settings_store.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tempo, Stimme, Kopfhörer und Hilfe (P61, E-71).
void main() {
  group('SpeechTempo', () {
    test('die drei Stufen der Quelle in der Einheit des Vertrags', () {
      expect(SpeechTempo.slow.rate, 0.85);
      expect(SpeechTempo.normal.rate, 1);
      expect(SpeechTempo.fast.rate, 1.25);
    });

    test('ohne Eintrag oder mit Unsinn normal, wie `getAudioRate`', () {
      for (final String? value in <String?>[
        null,
        '',
        'abc',
        'NaN',
        '-1',
        '0',
      ]) {
        expect(
          SpeechTempo.fromStorage(value),
          SpeechTempo.normal,
          reason: value,
        );
      }
    });

    test('was die PWA schreibt, kommt als dieselbe Stufe zurück', () {
      // `String(parseFloat('1.0'))` ist `'1'`: genau die Zahl, an der die
      // Auswahlliste der Quelle „Normal“ nicht mehr findet (E-161).
      expect(SpeechTempo.fromStorage('0.85'), SpeechTempo.slow);
      expect(SpeechTempo.fromStorage('1'), SpeechTempo.normal);
      expect(SpeechTempo.fromStorage('1.0'), SpeechTempo.normal);
      expect(SpeechTempo.fromStorage('1.25'), SpeechTempo.fast);
    });

    test('jede andere Zahl wird die nächste Stufe', () {
      expect(SpeechTempo.fromStorage('0.5'), SpeechTempo.slow);
      expect(SpeechTempo.fromStorage('1.1'), SpeechTempo.normal);
      expect(SpeechTempo.fromStorage('2'), SpeechTempo.fast);
    });

    test('Schreiben und Lesen ergeben dieselbe Stufe', () {
      for (final SpeechTempo tempo in SpeechTempo.values) {
        expect(SpeechTempo.fromStorage(tempo.storageValue), tempo);
      }
    });
  });

  group('KeyValueAudioSettingsStore', () {
    test('Schlüssel wie in der Quelle', () {
      expect(KeyValueAudioSettingsStore.tempoKey, 'fact_audio_rate');
      expect(KeyValueAudioSettingsStore.voiceKey, 'fact_audio_voice');
      expect(KeyValueAudioSettingsStore.headphonesKey, 'fact_headphone_mode');
      expect(KeyValueAudioSettingsStore.helpKey, 'fact_audio_help_shown');
    });

    test('ohne Einträge: normal, Standard, aus, Hilfe nie gelaufen', () {
      final store = KeyValueAudioSettingsStore(InMemoryKeyValueStore());
      expect(store.readTempo(), SpeechTempo.normal);
      expect(store.readVoiceId(), isNull);
      expect(store.readHeadphones(), isFalse);
      expect(store.readHelpAnnounced(), isFalse);
    });

    test('schreibt und liest alle vier', () async {
      final device = InMemoryKeyValueStore();
      final store = KeyValueAudioSettingsStore(device);
      await store.writeTempo(SpeechTempo.fast);
      await store.writeVoiceId('Helena');
      await store.writeHeadphones(on: true);
      await store.markHelpAnnounced();

      final reread = KeyValueAudioSettingsStore(device);
      expect(reread.readTempo(), SpeechTempo.fast);
      expect(reread.readVoiceId(), 'Helena');
      expect(reread.readHeadphones(), isTrue);
      expect(reread.readHelpAnnounced(), isTrue);
    });

    test('„Standard“ ist ein leerer Eintrag, wie in der Quelle', () async {
      final device = InMemoryKeyValueStore();
      final store = KeyValueAudioSettingsStore(device);
      await store.writeVoiceId('Helena');
      await store.writeVoiceId(null);

      expect(device.readString(KeyValueAudioSettingsStore.voiceKey), '');
      expect(store.readVoiceId(), isNull);
    });
  });

  group('Provider', () {
    late InMemoryAudioSettingsStore settings;
    late _Speech speech;

    ProviderContainer newContainer({
      AppLanguage language = AppLanguage.de,
      AudioModeStore? audioMode,
    }) {
      final container = ProviderContainer(
        overrides: [
          audioSettingsStoreProvider.overrideWithValue(settings),
          audioModeStoreProvider.overrideWithValue(
            audioMode ?? InMemoryAudioModeStore(),
          ),
          speechServiceProvider.overrideWithValue(speech),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    setUp(() {
      settings = InMemoryAudioSettingsStore();
      speech = _Speech();
    });

    test('Tempo und Stimme landen in den Werten jedes Vortrags', () async {
      final container = newContainer();
      expect(
        container.read(speechPreferencesProvider),
        const SpeechPreferences(rate: 1),
      );

      await container
          .read(speechTempoProvider.notifier)
          .select(SpeechTempo.slow);
      await container.read(speechVoiceChoiceProvider.notifier).select('Anna');

      expect(
        container.read(speechPreferencesProvider),
        const SpeechPreferences(rate: 0.85, voiceId: 'Anna'),
      );
      expect(settings.tempo, SpeechTempo.slow);
      expect(settings.voiceId, 'Anna');
    });

    test('der Kopfhörer-Modus wird gemerkt', () async {
      final container = newContainer();
      await container.read(headphoneModeProvider.notifier).set(on: true);

      expect(container.read(headphoneModeProvider), isTrue);
      expect(settings.headphones, isTrue);
    });

    test('ein vorgelesener Fakt nimmt Tempo und Stimme mit', () async {
      // Die Kette vom Profil bis zum Dienst. Das Tempo bleibt in der
      // menschlichen Einheit; halbiert wird es erst im Adapter, und nur dort.
      settings = InMemoryAudioSettingsStore(
        tempo: SpeechTempo.fast,
        voiceId: 'Helena',
      );
      final container = newContainer();

      await container
          .read(factSpeechProvider.notifier)
          .read(
            const Fact(
              id: FactId(7),
              content: FactText(title: 'Ein Fakt'),
            ),
            whole: true,
          );

      expect(speech.calls.single.rate, 1.25);
      expect(speech.calls.single.voiceId, 'Helena');
    });

    test(
      'die Stimmen der Sprache der App, jede einmal, nur installierte',
      () async {
        speech.deviceVoices = const <SpeechVoice>[
          SpeechVoice(name: 'Anna', locale: 'de-DE'),
          SpeechVoice(name: 'Daniel', locale: 'en-GB'),
          SpeechVoice(name: 'Anna', locale: 'de-DE'),
          SpeechVoice(name: 'Petra', locale: 'de_AT'),
          SpeechVoice(name: 'Fehlt', locale: 'de-DE', isInstalled: false),
        ];
        final container = newContainer();

        final List<SpeechVoice> voices = await container.read(
          speechVoiceOptionsProvider.future,
        );

        expect(voices.map((SpeechVoice v) => v.name), <String>[
          'Anna',
          'Petra',
        ]);
      },
    );

    test('ohne Stimmen des Geräts eine leere Liste', () async {
      final container = newContainer();
      expect(await container.read(speechVoiceOptionsProvider.future), isEmpty);
    });

    group('Hilfe', () {
      test('beim ersten Einschalten einmal, danach nie von selbst', () async {
        final container = newContainer();
        final notifier = container.read(audioModeProvider.notifier);

        await notifier.set(on: true);
        await notifier.set(on: false);
        await notifier.enable();

        expect(speech.calls, hasLength(1));
        expect(speech.calls.single.text, startsWith('Audio-Guide aktiviert. '));
        expect(settings.helpAnnounced, isTrue);
      });

      test('Ausschalten liest nichts vor', () async {
        final container = newContainer();
        await container.read(audioModeProvider.notifier).set(on: false);
        expect(speech.calls, isEmpty);
        expect(settings.helpAnnounced, isFalse);
      });

      test(
        'der Knopf: Sprache der App, Tempo und Stimme aus dem Profil',
        () async {
          settings = InMemoryAudioSettingsStore(
            tempo: SpeechTempo.slow,
            voiceId: 'Daniel',
          );
          final container = newContainer(language: AppLanguage.en);

          await container.read(audioModeProvider.notifier).announceHelp();

          final _Call call = speech.calls.single;
          // Der Audio-Modus ist hier aus, und so sagt es auch die Hilfe.
          expect(call.text, startsWith('The audio guide is off'));
          expect(call.languageTag, 'en-GB');
          expect(call.rate, 0.85);
          expect(call.voiceId, 'Daniel');
        },
      );

      test('sagt nur „aktiviert“, wenn er es ist', () async {
        final container = newContainer();
        await container.read(audioModeProvider.notifier).announceHelp();
        expect(
          speech.calls.single.text,
          startsWith('Der Audio-Guide ist gerade aus.'),
        );
      });

      for (final (AppLanguage language, String promise)
          in <(AppLanguage, String)>[
            (
              AppLanguage.de,
              'Öffnest du die Geschichte, lese ich sie dir vor.',
            ),
            (AppLanguage.en, 'Open the story and I will read it to you'),
          ]) {
        test(
          'nennt keine Geste, die es nicht gibt (E-421, ${language.code})',
          () async {
            final container = newContainer(language: language);

            await container.read(audioModeProvider.notifier).announceHelp();

            final String spoken = speech.calls.single.text;
            expect(spoken, contains(promise));
            expect(spoken, isNot(matches(missingGesture)));
          },
        );
      }

      test('dieselbe Sprachzuordnung wie die Fakten', () {
        for (final String code in <String>['de', 'en', 'fr', '']) {
          expect(helpLanguageTagFor(code), speechLanguageTagFor(code));
        }
      });
    });
  });
}

/// Doppelt tippen, wischen und schütteln steuern in der App kein Vorlesen.
final RegExp missingGesture = RegExp(
  'tipp|wisch|schüttel|tap|swipe|shake',
  caseSensitive: false,
);

typedef _Call = ({
  String text,
  String languageTag,
  double rate,
  String? voiceId,
});

final class _Speech implements SpeechService {
  final List<_Call> calls = <_Call>[];
  List<SpeechVoice> deviceVoices = const <SpeechVoice>[];

  @override
  Stream<SpeechState> stateUpdates() => const Stream<SpeechState>.empty();

  @override
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) async => calls.add((
    text: text,
    languageTag: languageTag,
    rate: rate,
    voiceId: voiceId,
  ));

  @override
  Future<List<SpeechVoice>> voices() async => deviceVoices;

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}
}
