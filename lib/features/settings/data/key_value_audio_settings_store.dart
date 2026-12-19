import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';

/// [AudioSettingsStore] auf dem Gerätespeicher, P61.
///
/// Schlüssel und Werte wie in der Quelle (`storage.jsx:296-306`), als
/// Nachvollziehbarkeit und nicht als gemeinsame Nutzung. Alle vier bleiben
/// beim Abmelden stehen: sie gehören zum Gerät und nicht zum Konto, wie
/// Design und Figur.
final class KeyValueAudioSettingsStore implements AudioSettingsStore {
  /// [store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueAudioSettingsStore(this._store);

  /// `fact_audio_rate`, die Zahl als Text.
  static const String tempoKey = 'fact_audio_rate';

  /// `fact_audio_voice`, die Kennung der Stimme, leer für „Standard“.
  static const String voiceKey = 'fact_audio_voice';

  /// `fact_headphone_mode`.
  static const String headphonesKey = 'fact_headphone_mode';

  /// `fact_audio_help_shown`.
  static const String helpKey = 'fact_audio_help_shown';

  final KeyValueStore _store;

  @override
  SpeechTempo readTempo() =>
      SpeechTempo.fromStorage(_store.readString(tempoKey));

  @override
  Future<void> writeTempo(SpeechTempo tempo) =>
      _store.writeString(tempoKey, tempo.storageValue);

  /// Leer heißt „Standard“, wie `getAudioVoice() || ''` der Quelle.
  @override
  String? readVoiceId() {
    final String? value = _store.readString(voiceKey)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Future<void> writeVoiceId(String? voiceId) =>
      _store.writeString(voiceKey, voiceId ?? '');

  @override
  bool readHeadphones() => _store.readBool(headphonesKey) ?? false;

  @override
  Future<void> writeHeadphones({required bool on}) =>
      _store.writeBool(headphonesKey, on);

  @override
  bool readHelpAnnounced() => _store.readBool(helpKey) ?? false;

  @override
  Future<void> markHelpAnnounced() => _store.writeBool(helpKey, true);
}
