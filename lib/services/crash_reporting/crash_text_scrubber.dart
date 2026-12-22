/// Entfernt persönliche Angaben aus einem Text, bevor er das Gerät verlässt
/// (P88). Reines Dart, ohne Sentry.
///
/// Im Zweifel fällt zu viel weg und nicht zu wenig: für die Fehlersuche zählen
/// der Typ des Fehlers und die Stapelspur, der Text hilft nur.
///
/// **Was kein Muster erkennen kann:** einen Namen, der ohne Anführungszeichen
/// mitten in einem Satz steht. Wer eigene Ausnahmen wirft, schreibt deshalb
/// keine Eingaben hinein.
library;

/// Länger wird kein Text gesendet.
const int maxCrashTextLength = 1000;

/// So viel wird überhaupt gelesen. Hält die Muster unten schnell, auch wenn
/// eine Ausnahme eine ganze Serverantwort im Text trägt.
const int _maxInputLength = 4000;

/// Ein Muster und wodurch ein Treffer ersetzt wird.
typedef _Rule = (RegExp pattern, String Function(Match match) replacement);

/// Die Regeln, **in dieser Reihenfolge**. Schlüssel und Tokens zuerst, weil
/// spätere Muster ihre Teile sonst schon verändert hätten; Adressen vor den
/// Mails, damit `nutzer:passwort@host` nicht halb stehen bleibt.
final List<_Rule> _rules = <_Rule>[
  // `FormatException.toString` hängt die Eingabe ab der zweiten Zeile an.
  (RegExp(r'(\w*FormatException\b[^\n]*)\n[\s\S]*'), (Match m) => m.group(1)!),
  // JWT, auch abgeschnitten.
  (RegExp(r'\beyJ[\w-]+(?:\.[\w-]*)*'), (_) => '[token]'),
  (
    RegExp(r'\b(bearer|basic)\s+(?!\[)[^\s,;"]+', caseSensitive: false),
    (Match m) => '${m.group(1)} [token]',
  ),
  (RegExp(r'\bsb_(?:publishable|secret)_[\w-]+'), (_) => '[token]'),
  (
    RegExp(
      '\\b(\\w*(?:token|password|passwort|apikey|api_key|secret))'
      '["\']?\\s*[:=]\\s*["\']?(?!\\[)[^\\s"\',;&})]+',
      caseSensitive: false,
    ),
    (Match m) => '${m.group(1)}=[token]',
  ),
  // Zugangsdaten in einer Adresse.
  (RegExp(r'://[^/\s@"]+@'), (_) => '://'),
  // Abfrage und Fragment, in ganzen Adressen und in bloßen Pfaden.
  (
    RegExp(r'''(://[^\s?#"'<>]*)[?#](?!\[)[^\s"'<>]*'''),
    (Match m) => '${m.group(1)}?[query]',
  ),
  (RegExp(r'''[?#][\w.%~\[\]-]+=[^\s"'<>]*'''), (_) => '?[query]'),
  // Mail, auch mit `%40`. Der Rückblick lässt nur am Wortanfang beginnen: ohne
  // ihn probiert das Muster in einem langen Wort jede Stelle aus, gemessen bis
  // zu 38 Sekunden für 4000 Zeichen.
  (RegExp('%40'), (_) => '@'),
  (
    RegExp(
      r'''(?<![^\s@<>()\[\]{}"'=:,;/])[^\s@<>()\[\]{}"'=:,;/]+@[^\s@<>()\[\]{}"'=:,;/]+\.[^\s@<>()\[\]{}"'=:,;/.\d]{2,}''',
    ),
    (_) => '[mail]',
  ),
  // Benutzername im Heimatordner. Unter Windows darf er Leerzeichen haben.
  (
    RegExp(
      r'''(?:file:/+)?\b[a-z]:[\\/]+users[\\/]+[^\\/\n"']+''',
      caseSensitive: false,
    ),
    (_) => '[home]',
  ),
  (RegExp(r'''(?:file://)?/(?:home|Users)/[^/\s"']+'''), (_) => '[home]'),
  // Konto, Sitzung, Installation.
  (
    RegExp(
      r'\b[0-9a-f]{8}-?(?:[0-9a-f]{4}-?){3}[0-9a-f]{12}\b',
      caseSensitive: false,
    ),
    (_) => '[id]',
  ),
  // IPv4 und IPv6. Eine Dauer wie 0:00:05 hat nur zwei Doppelpunkte.
  (RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}\b'), (_) => '[ip]'),
  (
    RegExp(
      r'(?<![\w:])[0-9a-f]{0,4}(?::[0-9a-f]{0,4}){3,7}(?![\w:])',
      caseSensitive: false,
    ),
    (_) => '[ip]',
  ),
  // Koordinaten: in Grad und Minuten, nach ihrem Namen, als Paar, und jede
  // Zahl mit drei oder mehr Nachkommastellen, die keine Dauer ist.
  (
    RegExp(r'''\d{1,3}\s*°(?:\s*[\d.,]+\s*['′"″]*)*\s*[NSEWO]?\b'''),
    (_) => '[position]',
  ),
  (
    RegExp(
      '\\b(\\w*(?:latitude|longitude|breite|länge|lat|lng|lon))'
      '["\']?\\s*[:=(]?\\s*-?\\d+(?:[.,]\\d+)?',
      caseSensitive: false,
    ),
    (Match m) => '${m.group(1)}=[position]',
  ),
  (
    RegExp(r'(?<![\d.:])-?\d{1,3}\.\d+\s*[,;/ ]\s*-?\d{1,3}\.\d+(?![\d.])'),
    (_) => '[position]',
  ),
  (
    RegExp(r'(?<!\d:\d{2}:)(?<![\d.])-?\d{1,3}(?:\.\d{3,}|,\d{4,})(?![\d.])'),
    (_) => '[position]',
  ),
  // Postgres nennt bei doppelten Werten den Wert selbst.
  (RegExp(r'=\((?!\[)[^)]*\)'), (_) => '=([text])'),
  // In Anführungszeichen steht fremder Text: Suchworte, Namen, Serverantworten.
  // Ein offenes Zeichen gilt bis zum Ende.
  (RegExp(r'"[^"]*(?:"|$)'), (_) => '"[text]"'),
  (RegExp('[„“][^“”]*(?:[“”]|\$)'), (_) => '„[text]“'),
];

/// [text] ohne Mail-Adressen, Koordinaten, Tokens, Abfragen, Kennungen und
/// Benutzernamen in Pfaden, höchstens [maxCrashTextLength] Zeichen lang.
String scrubCrashText(String text) {
  String out = text;
  final bool cut = out.length > _maxInputLength;
  if (cut) {
    // Bis zum letzten Leerraum zurück: eine halbe Mail-Adresse am Ende
    // erkennt kein Muster mehr.
    out = out.substring(0, _maxInputLength);
    final int lastSpace = out.lastIndexOf(RegExp(r'\s'));
    out = lastSpace < 0 ? '' : out.substring(0, lastSpace);
  }
  for (final (RegExp pattern, String Function(Match) replacement) in _rules) {
    out = out.replaceAllMapped(pattern, replacement);
  }
  if (out.length > maxCrashTextLength) {
    return '${out.substring(0, maxCrashTextLength)}…';
  }
  return cut ? '$out…' : out;
}
