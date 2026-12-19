/// Riverpod-Komposition der Audio-Einstellungen, P61 (E-71).
///
/// In `application/`, weil Verbraucher außerhalb von `settings` lesen: die
/// Fakt-Akte und das Reisebuch lesen über `factSpeechProvider` vor, die Karte
/// sagt Fakten mit Hinweiston an, und das Profil schaltet alles (Regel 10).
///
/// **Die Verbraucher lesen [speechPreferencesProvider] und reichen Tempo und
/// Stimme an `SpeechService.speak` weiter.** Das Tempo bleibt dabei in der
/// menschlichen Einheit; die Umrechnung für `flutter_tts` macht allein der
/// Adapter (`_pluginRate`).
library;

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ablage der Audio-Einstellungen. `bootstrap()` setzt
/// `KeyValueAudioSettingsStore` ein.
final audioSettingsStoreProvider = Provider<AudioSettingsStore>(
  (ref) => InMemoryAudioSettingsStore(),
);

/// Das Vorlese-Tempo.
final speechTempoProvider = NotifierProvider<SpeechTempoNotifier, SpeechTempo>(
  SpeechTempoNotifier.new,
);

/// Besitzer des Tempos.
class SpeechTempoNotifier extends Notifier<SpeechTempo> {
  @override
  SpeechTempo build() => ref.watch(audioSettingsStoreProvider).readTempo();

  /// Wählt [tempo]. Die Oberfläche folgt sofort, gespeichert wird danach.
  /// Ein laufender Vortrag behält sein Tempo, wie in der Quelle; das neue
  /// gilt ab dem nächsten.
  Future<void> select(SpeechTempo tempo) async {
    if (state == tempo) {
      return;
    }
    state = tempo;
    await ref.read(audioSettingsStoreProvider).writeTempo(tempo);
  }
}

/// Die gewählte Stimme, `null` für „Standard“.
final speechVoiceChoiceProvider =
    NotifierProvider<SpeechVoiceChoiceNotifier, String?>(
      SpeechVoiceChoiceNotifier.new,
    );

/// Besitzer der Stimmenwahl.
class SpeechVoiceChoiceNotifier extends Notifier<String?> {
  @override
  String? build() => ref.watch(audioSettingsStoreProvider).readVoiceId();

  /// Wählt [voiceId], `null` heißt „Standard“.
  Future<void> select(String? voiceId) async {
    if (state == voiceId) {
      return;
    }
    state = voiceId;
    await ref.read(audioSettingsStoreProvider).writeVoiceId(voiceId);
  }
}

/// Ob der Kopfhörer-Modus an ist. Dann verteilt die Karte den Hinweiston
/// nach der Richtung des Fakts auf die beiden Ohren (`audio-player.jsx:319`).
final headphoneModeProvider = NotifierProvider<HeadphoneModeNotifier, bool>(
  HeadphoneModeNotifier.new,
);

/// Besitzer des Kopfhörer-Modus.
class HeadphoneModeNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(audioSettingsStoreProvider).readHeadphones();

  /// Schaltet den Modus.
  Future<void> set({required bool on}) async {
    if (state == on) {
      return;
    }
    state = on;
    await ref.read(audioSettingsStoreProvider).writeHeadphones(on: on);
  }
}

/// Was jeder Vortrag mitnimmt: Tempo und Stimme.
final class SpeechPreferences {
  /// Erzeugt die Werte.
  const SpeechPreferences({required this.rate, this.voiceId});

  /// Die Sprechgeschwindigkeit, `1.0` ist normal.
  final double rate;

  /// Die gewählte Stimme, `null` für „Standard“.
  final String? voiceId;

  @override
  bool operator ==(Object other) =>
      other is SpeechPreferences &&
      other.rate == rate &&
      other.voiceId == voiceId;

  @override
  int get hashCode => Object.hash(rate, voiceId);
}

/// Tempo und Stimme für den nächsten Vortrag.
final speechPreferencesProvider = Provider<SpeechPreferences>(
  (ref) => SpeechPreferences(
    rate: ref.watch(speechTempoProvider).rate,
    voiceId: ref.watch(speechVoiceChoiceProvider),
  ),
);

/// Die Stimmen, die das Profil für die Sprache der App anbietet.
///
/// Leer, wenn das Gerät keine meldet. Das Profil zeigt die Wahl erst ab zwei
/// Stimmen, wie die Quelle (`voices.length > 1`, `screen-profil.jsx:2097`):
/// mit einer gibt es nichts zu wählen, ohne eine nichts zu zeigen.
final speechVoiceOptionsProvider = FutureProvider<List<SpeechVoice>>((
  ref,
) async {
  final String languageCode = ref.watch(appLanguageProvider).code;
  final List<SpeechVoice> all = await ref.watch(speechServiceProvider).voices();
  return selectableSpeechVoices(all, languageCode);
});
