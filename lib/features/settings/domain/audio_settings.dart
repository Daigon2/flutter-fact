/// Die Audio-Einstellungen aus dem Profil, P61 (E-71).
///
/// Tempo, Stimme, Kopfhörer-Modus und ob die gesprochene Hilfe schon einmal
/// lief. Alle vier liegen in der PWA im Gerätespeicher (`storage.jsx:296-306`)
/// und am Server gibt es für keinen ein Feld, also bleiben sie am Gerät wie
/// Design und Figur (P60). Der Audio-Modus selbst hat seinen eigenen Vertrag
/// (`AudioModeStore`), weil er älter ist und mehr Leser hat.
library;

/// Das Vorlese-Tempo, `audio.settings.rate` (`screen-profil.jsx:2077-2094`).
///
/// **Drei Stufen und keine freie Zahl.** Die Quelle bietet genau diese drei
/// an und speichert trotzdem jede Zahl, die im Speicher steht
/// (`parseFloat`, `storage.jsx:296`). Hier wird beim Lesen auf die nächste
/// Stufe gerundet: ein Wert, den die Oberfläche nicht zeigen kann, wäre eine
/// Einstellung, die niemand mehr zurückstellen kann.
///
/// [rate] ist die menschliche Einheit des Sprachvertrags, `1.0` ist normal.
/// Die Umrechnung in die Skala von `flutter_tts` macht allein
/// `FlutterTtsSpeechService._pluginRate`; wer diese Zahl direkt an das Paket
/// gibt, verdoppelt das Tempo (E-71).
enum SpeechTempo {
  /// `audio.settings.rate.slow`, `0.85`.
  slow(0.85),

  /// `audio.settings.rate.normal`, `1.0`, die Vorgabe.
  normal(1),

  /// `audio.settings.rate.fast`, `1.25`.
  fast(1.25);

  const SpeechTempo(this.rate);

  /// Die Sprechgeschwindigkeit, `1.0` ist normal.
  final double rate;

  /// Der gespeicherte Wert, wie `fact_audio_rate` der PWA ihn schreibt
  /// (`String(v)`: `0.85`, `1`, `1.25`).
  String get storageValue => switch (this) {
    slow => '0.85',
    normal => '1',
    fast => '1.25',
  };

  /// Liest [value] wie `Storage.getAudioRate` (`storage.jsx:296`): ohne
  /// Eintrag oder mit Unsinn normal. Jede andere Zahl wird die nächste Stufe,
  /// bei Gleichstand die langsamere.
  static SpeechTempo fromStorage(String? value) {
    final double? parsed = value == null ? null : double.tryParse(value.trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return normal;
    }
    SpeechTempo best = normal;
    double bestDistance = double.infinity;
    for (final SpeechTempo tempo in values) {
      final double distance = (tempo.rate - parsed).abs();
      if (distance < bestDistance) {
        best = tempo;
        bestDistance = distance;
      }
    }
    return best;
  }
}

/// Ablage der Audio-Einstellungen. Synchron lesbar wie die anderen
/// Geräteeinstellungen: der erste Vortrag soll schon im gewählten Tempo laufen.
abstract interface class AudioSettingsStore {
  /// Das gespeicherte Tempo, [SpeechTempo.normal] ohne Eintrag.
  SpeechTempo readTempo();

  /// Speichert [tempo]. Wirft nicht.
  Future<void> writeTempo(SpeechTempo tempo);

  /// Die Kennung der gewählten Stimme, `null` für „Standard“.
  String? readVoiceId();

  /// Speichert [voiceId], `null` heißt „Standard“. Wirft nicht.
  Future<void> writeVoiceId(String? voiceId);

  /// Ob der Kopfhörer-Modus an ist, ohne Eintrag aus.
  bool readHeadphones();

  /// Speichert [on]. Wirft nicht.
  Future<void> writeHeadphones({required bool on});

  /// Ob die gesprochene Hilfe schon einmal von selbst lief.
  bool readHelpAnnounced();

  /// Merkt, dass die Hilfe lief. Wirft nicht.
  Future<void> markHelpAnnounced();
}

/// Flüchtige Ablage, Vorgabe für Tests.
class InMemoryAudioSettingsStore implements AudioSettingsStore {
  /// Startwerte für Tests.
  InMemoryAudioSettingsStore({
    this.tempo = SpeechTempo.normal,
    this.voiceId,
    this.headphones = false,
    this.helpAnnounced = false,
  });

  /// Das Tempo.
  SpeechTempo tempo;

  /// Die gewählte Stimme.
  String? voiceId;

  /// Der Kopfhörer-Modus.
  bool headphones;

  /// Ob die Hilfe lief.
  bool helpAnnounced;

  @override
  SpeechTempo readTempo() => tempo;

  @override
  Future<void> writeTempo(SpeechTempo tempo) async {
    this.tempo = tempo;
  }

  @override
  String? readVoiceId() => voiceId;

  @override
  Future<void> writeVoiceId(String? voiceId) async {
    this.voiceId = voiceId;
  }

  @override
  bool readHeadphones() => headphones;

  @override
  Future<void> writeHeadphones({required bool on}) async {
    headphones = on;
  }

  @override
  bool readHelpAnnounced() => helpAnnounced;

  @override
  Future<void> markHelpAnnounced() async {
    helpAnnounced = true;
  }
}
