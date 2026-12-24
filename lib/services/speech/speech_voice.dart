/// Die Stimmen des Geräts und welche davon vorliest (P39).
///
/// Reines Dart ohne `flutter_tts`: die Eingabe ist die Liste, wie das Paket
/// sie über den Plattformkanal meldet, also Abbildungen aus Zeichenketten.
/// Damit ist die Wahl ohne Gerät prüfbar, und Regel 25 bleibt gewahrt.
///
/// ## Was die Plattformen melden, in `flutter_tts 4.2.5` nachgelesen
///
/// * Android (`FlutterTtsPlugin.kt:618-627`): `name`, `locale`, `quality`
///   (`very high`, `high`, `normal`, `low`, `very low`, `unknown`),
///   `latency`, `network_required` (`"1"`/`"0"`) und `features`, durch
///   Tabulator getrennt.
/// * iOS (`SwiftFlutterTtsPlugin.swift:337-350`): `name`, `locale`,
///   `quality` (`default`, `enhanced`, `premium`), `gender`, `identifier`.
///
/// ## Die Quelle und warum die Wahl hier anders rechnet
///
/// `selectVoice` in `02_Frontend/app/audio-player.jsx:85-112` vergibt Punkte
/// nach dem **Namen** der Browserstimme. Am Gerät heißen Stimmen anders:
/// Android etwa `de-de-x-deb-local`, und darin steht keines der Wörter der
/// Quelle. Die Qualität meldet das Gerät aber selbst, und die geht deshalb
/// vor. Die Namenshinweise der Quelle bleiben als nachgeordnete Stufe. Die
/// ganze Rangfolge mit Begründung steht in `docs/rebuild/p39-audio.md`.
library;

/// Eine Stimme, wie das Gerät sie meldet.
final class SpeechVoice {
  /// Erzeugt eine Stimme.
  const SpeechVoice({
    required this.name,
    required this.locale,
    this.quality,
    this.identifier,
    this.requiresNetwork = false,
    this.isInstalled = true,
  });

  /// Liest einen Eintrag aus `getVoices`.
  ///
  /// `null`, wenn Name oder Sprache fehlen: ohne beides kann `setVoice` die
  /// Stimme auf Android nicht wiederfinden (`FlutterTtsPlugin.kt:514-525`).
  static SpeechVoice? fromPlatform(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final String? name = _text(raw['name']);
    final String? locale = _text(raw['locale']);
    if (name == null || locale == null) {
      return null;
    }
    final String features = _text(raw['features']) ?? '';
    return SpeechVoice(
      name: name,
      locale: locale,
      quality: _text(raw['quality']),
      identifier: _text(raw['identifier']),
      requiresNetwork: _text(raw['network_required']) == '1',
      // `TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED`. Eine solche Stimme
      // zu wählen hieße Stille oder ein Download mitten im Vortrag.
      isInstalled: !features.split('\t').contains('notInstalled'),
    );
  }

  /// Der Name, unter dem das Gerät die Stimme führt.
  final String name;

  /// Die Sprache der Stimme, etwa `de-DE`.
  final String locale;

  /// Die gemeldete Qualität, roh. `null`, wenn das Gerät keine meldet.
  final String? quality;

  /// Die eindeutige Kennung, nur iOS.
  final String? identifier;

  /// Ob die Stimme Netz braucht (Android `network_required`).
  final bool requiresNetwork;

  /// Ob die Daten der Stimme auf dem Gerät liegen.
  final bool isInstalled;

  /// Die Kennung, unter der eine Wahl gespeichert wird (P61).
  ///
  /// Auf iOS die eindeutige Kennung, auf Android der Name, der dort schon
  /// eindeutig ist (`de-de-x-deb-local`). Die Quelle speichert dafür
  /// `voiceURI` (`screen-profil.jsx:2102`).
  String get id => identifier ?? name;

  /// Die Form, die `setVoice` erwartet.
  ///
  /// iOS sucht zuerst über die Kennung (`SwiftFlutterTtsPlugin.swift:359-370`),
  /// Android über Name und Sprache.
  Map<String, String> toPlatform() => <String, String>{
    'name': name,
    'locale': locale,
    if (identifier case final String id) 'identifier': id,
  };

  @override
  String toString() => 'SpeechVoice($name, $locale, $quality)';

  static String? _text(Object? value) {
    if (value == null) {
      return null;
    }
    final String text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
}

/// Liest die ganze Antwort von `getVoices`. Unbrauchbare Einträge fallen
/// heraus, eine Antwort, die keine Liste ist, ergibt keine Stimme.
List<SpeechVoice> speechVoicesFromPlatform(Object? raw) {
  if (raw is! List) {
    return const <SpeechVoice>[];
  }
  return <SpeechVoice>[
    for (final Object? entry in raw)
      if (SpeechVoice.fromPlatform(entry) case final SpeechVoice voice) voice,
  ];
}

/// Die Stimme, die Text in [languageTag] vorlesen soll, oder `null`.
///
/// `null` heißt: keine passende Stimme, und das Gerät wählt über die
/// Sprache selbst (`ap:98`). Die Stufen, die erste unterschiedliche
/// entscheidet:
///
/// 1. Sprache muss passen, verglichen wird das erste Teilkennzeichen.
/// 2. Ausgeschlossen: nicht installiert, Spaßstimmen.
/// 3. Nicht roboterhaft vor roboterhaft.
/// 4. Qualität des Geräts.
/// 5. Namenshinweis der Quelle.
/// 6. Genaue Region.
/// 7. Auf dem Gerät vor Netz.
/// 8. Gleichstand: die erste der Liste, wie `sort` der Quelle (`ap:111`).
SpeechVoice? bestSpeechVoice(Iterable<SpeechVoice> voices, String languageTag) {
  final String wanted = _normalized(languageTag);
  final String language = _primary(wanted);
  SpeechVoice? best;
  List<int>? bestKey;
  for (final SpeechVoice voice in voices) {
    final String locale = _normalized(voice.locale);
    if (_primary(locale) != language || !voice.isInstalled) {
      continue;
    }
    final String label = _label(voice);
    if (_novelty.hasMatch(label)) {
      continue;
    }
    final List<int> key = <int>[
      if (_robotic.hasMatch(label)) 0 else 1,
      _qualityTier(voice.quality),
      _hintScore(label),
      if (locale == wanted) 1 else 0,
      if (voice.requiresNetwork) 0 else 1,
    ];
    // Nur ein echtes Mehr verdrängt: bei Gleichstand bleibt die erste.
    if (bestKey == null || _compare(key, bestKey) > 0) {
      best = voice;
      bestKey = key;
    }
  }
  return best;
}

/// Die Stimme für [languageTag], mit der Wahl des Nutzers [preferredId] (P61).
///
/// Die gewählte Stimme gilt, wenn es sie gibt, sie installiert ist und ihre
/// Sprache zu der des Textes passt, wie `selectVoice` der Quelle
/// (`audio-player.jsx:90-93`). Sonst wählt [bestSpeechVoice]: eine englische
/// Stimme liest keinen deutschen Text, auch wenn sie gewählt ist.
SpeechVoice? chosenSpeechVoice(
  Iterable<SpeechVoice> voices,
  String languageTag, {
  String? preferredId,
}) {
  if (preferredId != null) {
    final String language = _primary(_normalized(languageTag));
    for (final SpeechVoice voice in voices) {
      if (voice.id == preferredId &&
          voice.isInstalled &&
          _primary(_normalized(voice.locale)) == language) {
        return voice;
      }
    }
  }
  return bestSpeechVoice(voices, languageTag);
}

/// Die Stimmen, die das Profil für [languageCode] zur Wahl stellt (P61).
///
/// Nur installierte Stimmen der Sprache, wie die Liste der Quelle
/// (`screen-profil.jsx:1449`), und jede Kennung nur einmal: dieselbe Kennung
/// zweimal machte eine Auswahlliste mehrdeutig. Die Reihenfolge ist die des
/// Geräts.
List<SpeechVoice> selectableSpeechVoices(
  Iterable<SpeechVoice> voices,
  String languageCode,
) {
  final String language = _primary(_normalized(languageCode));
  final Set<String> seen = <String>{};
  return <SpeechVoice>[
    for (final SpeechVoice voice in voices)
      if (voice.isInstalled &&
          _primary(_normalized(voice.locale)) == language &&
          seen.add(voice.id))
        voice,
  ];
}

/// Eine Stimme und wie sie in der Auswahl heißt.
typedef NamedSpeechVoice = ({
  SpeechVoice voice,

  /// Der Name des Geräts, `null`, wenn er nur eine technische Kennung ist.
  String? name,

  /// Die Nummer einer Stimme ohne Namen, ab 1.
  int? number,

  /// Das Land aus der Sprachkennung, etwa `GB`.
  String? region,
});

/// Namen für [voices] (P121, E-558).
///
/// Android nennt seine Stimmen `en-gb-x-gba-local`, und damit kann niemand
/// etwas anfangen. Solche Stimmen bekommen eine Nummer. `…-local` und
/// `…-network` sind dieselbe Stimme und tragen dieselbe, die vom Gerät zuerst.
/// Sortiert wird nach der Kennung, weil Android die Liste jedes Mal in anderer
/// Reihenfolge melden darf und „Stimme 2“ sonst morgen eine andere wäre.
List<NamedSpeechVoice> namedSpeechVoices(Iterable<SpeechVoice> voices) {
  final List<SpeechVoice> unnamed =
      voices.where((SpeechVoice v) => _technical.hasMatch(v.name)).toList()
        ..sort((SpeechVoice a, SpeechVoice b) {
          final int byName = _baseName(a).compareTo(_baseName(b));
          return byName != 0 ? byName : a.name.compareTo(b.name);
        });
  final List<String> bases = <String>{
    for (final SpeechVoice voice in unnamed) _baseName(voice),
  }.toList();
  return <NamedSpeechVoice>[
    for (final SpeechVoice voice in voices)
      if (!_technical.hasMatch(voice.name))
        (
          voice: voice,
          name: voice.name,
          number: null,
          region: _regionOf(voice),
        ),
    for (final SpeechVoice voice in unnamed)
      (
        voice: voice,
        name: null,
        number: bases.indexOf(_baseName(voice)) + 1,
        region: _regionOf(voice),
      ),
  ];
}

/// `en-gb-x-gba-local`, `de-DE-language`.
final RegExp _technical = RegExp(
  r'^[a-z]{2,3}[-_][a-z]{2,3}[-_]',
  caseSensitive: false,
);

String _baseName(SpeechVoice voice) =>
    voice.name.toLowerCase().replaceFirst(RegExp(r'-(local|network)$'), '');

String? _regionOf(SpeechVoice voice) {
  final List<String> parts = _normalized(voice.locale).split('-');
  return parts.length < 2 ? null : parts[1].toUpperCase();
}

/// Spaßstimmen, `ap:108`. Wortgrenzen, damit „Morgan“ nicht als „organ“ gilt.
final RegExp _novelty = RegExp(
  r'\b(novelty|whisper|bad news|bells|boing|bubbles|cellos|zarvox|trinoids|'
  r'albert|jester|organ|superstar)\b',
);

/// Roboterhafte Stimmen: `compact` und `espeak` aus `ap:108`, dazu die
/// Eloquence-Stimmen von iOS (`com.apple.eloquence.*`).
final RegExp _robotic = RegExp('compact|espeak|eloquence');

int _qualityTier(String? quality) => switch (quality?.toLowerCase()) {
  'premium' || 'very high' => 4,
  'enhanced' || 'high' => 3,
  'low' => 1,
  'very low' => 0,
  // `default`, `normal`, `unknown` und nichts gemeldet: neutral.
  _ => 2,
};

/// Die Punkte der Quelle für den Namen (`ap:103-105`).
int _hintScore(String label) {
  int score = 0;
  if (RegExp(
    'natural|neural|premium|enhanced|erweitert|siri',
  ).hasMatch(label)) {
    score += 50;
  }
  if (label.contains('google')) {
    score += 30;
  }
  if (label.contains('online')) {
    score += 20;
  }
  return score;
}

String _label(SpeechVoice voice) =>
    '${voice.name} ${voice.identifier ?? ''}'.toLowerCase();

String _normalized(String tag) => tag.trim().toLowerCase().replaceAll('_', '-');

String _primary(String normalizedTag) => normalizedTag.split('-').first;

int _compare(List<int> a, List<int> b) {
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return a[i].compareTo(b[i]);
    }
  }
  return 0;
}
