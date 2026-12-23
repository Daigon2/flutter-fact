// Findet, was der Prototyp zeigt und die App nicht (P131h, E-423).
//
// Jeder sichtbare Text des Prototyps hat einen Schlüssel. Benutzt ihn der
// Prototyp und die App nirgends, fehlt der App dort wahrscheinlich etwas. So
// sind am 23.12.2026 Mini-Player und Kiosk-Hinweis aufgefallen, die in keiner
// Liste standen.
//
// Aufruf:
//   dart run tool/compare_prototype_keys.dart
//   dart run tool/compare_prototype_keys.dart --source "<Pfad zu 02_Frontend/app>"
//   dart run tool/compare_prototype_keys.dart --all
//
// Exit-Code 1, wenn ein Text fehlt, der nicht in
// `tool/prototype_keys_accepted.txt` steht, oder wenn dort ein Eintrag steht,
// den niemand mehr braucht. `--all` zeigt auch die bekannten.
//
// **Läuft nicht in der CI:** das Lese-Repository gibt es nur auf dem Rechner,
// auf dem gebaut wird. Es wird nie beschrieben.
//
// **Was der Abgleich nicht sieht:** alles ohne Text, also Bewegung, Ton und
// Gesten. Und ob ein Text an der richtigen Stelle steht; er weiß nur, dass es
// ihn gibt.
import 'dart:io';

const String _defaultSourceDir =
    r'C:\Users\Janek Postpischil\OneDrive\DokumenteClaudeSortierung\Documents'
    r'\01_Persönliches\12_Claude\Claude Code\Fact\02_Frontend\app';

const String _acceptedFile = 'tool/prototype_keys_accepted.txt';

void main(List<String> args) {
  final int at = args.indexOf('--source');
  if (at != -1 && at + 1 >= args.length) {
    stderr.writeln('--source braucht einen Pfad.');
    exit(2);
  }
  final Directory source = Directory(
    at != -1
        ? args[at + 1]
        : Platform.environment['FACT_PWA_APP_DIR'] ?? _defaultSourceDir,
  );
  if (!source.existsSync()) {
    stderr.writeln(
      'Prototyp nicht gefunden: ${source.path}\n'
      'Pfad über --source oder FACT_PWA_APP_DIR setzen.',
    );
    exit(2);
  }

  final KeyComparison result = comparePrototypeKeys(
    prototype: <String, String>{
      for (final File file in source.listSync().whereType<File>())
        if (_name(file).endsWith('.jsx') && !_name(file).contains('.original.'))
          _name(file): file.readAsStringSync(),
    },
    app: <String, String>{
      for (final File file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && !_isAppDictionary(file.path))
          file.path: file.readAsStringSync(),
    },
    accepted: readAcceptedKeys(),
  );

  stdout.writeln(
    'Der Prototyp benutzt ${result.usedInPrototype} Texte. '
    '${result.known.length} fehlen der App mit bekanntem Grund, '
    '${result.open.length} ohne.',
  );
  if (args.contains('--all')) {
    for (final MissingKey key in result.known) {
      stdout.writeln('  bekannt  ${key.key}  (${key.foundAt})  ${key.reason}');
    }
  }
  for (final MissingKey key in result.open) {
    stdout.writeln('  FEHLT    ${key.key}  (${key.foundAt})');
  }
  for (final String pattern in result.stale) {
    stdout.writeln(
      '  VERALTET $pattern: fehlt nicht mehr, aus $_acceptedFile entfernen',
    );
  }
  exit(result.open.isEmpty && result.stale.isEmpty ? 0 : 1);
}

String _name(File file) => file.path.split(RegExp(r'[\\/]')).last;

/// Die Tabellen der App nennen jeden Schlüssel und benutzen keinen.
bool _isAppDictionary(String path) =>
    path.replaceAll(r'\', '/').startsWith('lib/core/localization/');

/// Die Wörterbücher des Prototyps.
bool _isPrototypeDictionary(String name) =>
    name == 'translations.jsx' || name.contains('-strings');

/// Ein Text des Prototyps, den die App nicht benutzt.
class MissingKey {
  /// Erzeugt den Fund.
  const MissingKey(this.key, this.foundAt, [this.reason]);

  /// Der Schlüssel.
  final String key;

  /// Datei und Zeile der ersten Stelle im Prototyp.
  final String foundAt;

  /// Warum er fehlen darf, `null`, wenn das niemand entschieden hat.
  final String? reason;
}

/// Das Ergebnis des Abgleichs.
class KeyComparison {
  /// Erzeugt das Ergebnis.
  const KeyComparison({
    required this.usedInPrototype,
    required this.open,
    required this.known,
    required this.stale,
  });

  /// Wie viele Texte der Prototyp benutzt.
  final int usedInPrototype;

  /// Fehlt, und niemand weiß warum.
  final List<MissingKey> open;

  /// Fehlt mit Grund.
  final List<MissingKey> known;

  /// Einträge der Liste, auf die nichts mehr passt.
  final List<String> stale;
}

/// Vergleicht die Texte. [prototype] und [app] sind Quelltexte je Dateiname,
/// [accepted] der Grund je Muster.
KeyComparison comparePrototypeKeys({
  required Map<String, String> prototype,
  required Map<String, String> app,
  required Map<String, String> accepted,
}) {
  final Set<String> keys = <String>{};
  final List<_Use> uses = <_Use>[];
  for (final MapEntry<String, String>(key: name, value: text)
      in prototype.entries) {
    final String source = _withoutComments(text);
    if (_isPrototypeDictionary(name)) {
      for (final RegExpMatch match in _definition.allMatches(source)) {
        keys.add(match.group(2)!);
      }
    } else {
      uses.addAll(_usesIn(name, source));
    }
  }
  final Set<String> literals = <String>{};
  final Set<String> patterns = <String>{};
  for (final MapEntry<String, String>(key: name, value: text) in app.entries) {
    for (final _Use use in _usesIn(name, _withoutComments(text))) {
      (use.isPattern ? patterns : literals).add(use.text);
    }
  }
  final List<RegExp> appPatterns = <RegExp>[
    for (final String pattern in patterns) _wildcard(pattern),
  ];

  final Map<String, String> firstUse = <String, String>{};
  for (final _Use use in uses.where((_Use use) => !use.isPattern)) {
    if (keys.contains(use.text)) {
      firstUse.putIfAbsent(use.text, () => use.at);
    }
  }
  for (final _Use use in uses.where((_Use use) => use.isPattern)) {
    final RegExp pattern = _wildcard(use.text);
    for (final String key in keys.where(pattern.hasMatch)) {
      firstUse.putIfAbsent(key, () => use.at);
    }
  }

  final List<MissingKey> open = <MissingKey>[];
  final List<MissingKey> known = <MissingKey>[];
  final Set<String> needed = <String>{};
  for (final String key in firstUse.keys.toList()..sort()) {
    if (literals.contains(key) ||
        appPatterns.any((RegExp pattern) => pattern.hasMatch(key))) {
      continue;
    }
    String? reason;
    for (final MapEntry<String, String>(key: pattern, value: why)
        in accepted.entries) {
      if (_wildcard(pattern).hasMatch(key)) {
        needed.add(pattern);
        reason ??= why;
      }
    }
    (reason == null ? open : known).add(
      MissingKey(key, firstUse[key]!, reason),
    );
  }
  return KeyComparison(
    usedInPrototype: firstUse.length,
    open: open,
    known: known,
    stale: <String>[
      for (final String pattern in accepted.keys)
        if (!needed.contains(pattern)) pattern,
    ],
  );
}

/// Liest die Liste im Projekt.
Map<String, String> readAcceptedKeys() =>
    parseAcceptedKeys(File(_acceptedFile).readAsStringSync());

/// Eine Zeile je Eintrag: `schlüssel | Grund`, `*` steht für beliebig viele
/// Zeichen. Ohne Grund gilt kein Eintrag.
Map<String, String> parseAcceptedKeys(String text) {
  final Map<String, String> accepted = <String, String>{};
  for (final String line in text.split('\n')) {
    final String trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      continue;
    }
    final int bar = trimmed.indexOf('|');
    final String reason = bar == -1 ? '' : trimmed.substring(bar + 1).trim();
    if (reason.isEmpty) {
      throw FormatException('$_acceptedFile: ohne Grund', trimmed);
    }
    accepted[trimmed.substring(0, bar).trim()] = reason;
  }
  return accepted;
}

class _Use {
  const _Use(this.text, this.at, {required this.isPattern});

  final String text;
  final String at;

  /// Ob [text] ein `*` für einen eingesetzten Teil enthält.
  final bool isPattern;
}

/// `'daily.kicker': …` in einem Wörterbuch.
final RegExp _definition = RegExp(
  r'''(['"])([A-Za-z][\w-]*(?:\.[\w-]+)+)\1\s*:''',
);

/// Ein Schlüssel in Anführungszeichen, in JavaScript oder Dart, auch mit
/// eingesetzten Teilen (`'level.${tier}'`) und mitten in einem anderen Text
/// (`'${strings.text('daily.more')} →'`).
///
/// Der Namensraum vorn ist Pflicht: `'$x'` passte sonst auf alles.
final RegExp _keyLiteral = RegExp(
  r'''(['"`])([A-Za-z][\w-]*\.(?:[\w.-]|\$\{[^}]*\}|\$\w+)*)\1''',
);

final RegExp _inserted = RegExp(r'\$\{[^}]*\}|\$\w+');

Iterable<_Use> _usesIn(String name, String source) sync* {
  final List<String> lines = source.split('\n');
  for (int i = 0; i < lines.length; i++) {
    for (final RegExpMatch match in _keyLiteral.allMatches(lines[i])) {
      final String text = match.group(2)!.replaceAll(_inserted, '*');
      // `'cat.' + x` in JavaScript.
      final bool open = text.endsWith('.');
      yield _Use(
        open ? '$text*' : text,
        '$name:${i + 1}',
        isPattern: open || text.contains('*'),
      );
    }
  }
}

RegExp _wildcard(String pattern) =>
    RegExp('^${pattern.split('*').map(RegExp.escape).join('.*')}\$');

/// Ohne Kommentare, die Zeilen bleiben stehen.
///
/// `//` zählt nur am Zeilenanfang oder nach einem Leerzeichen, damit
/// `https://…` in einem Text heil bleibt.
String _withoutComments(String source) => source
    .replaceAll('\r\n', '\n')
    .replaceAllMapped(
      RegExp(r'/\*.*?\*/', dotAll: true),
      (Match match) => '\n' * '\n'.allMatches(match.group(0)!).length,
    )
    .replaceAll(RegExp(r'(^|(?<=\s))//.*$', multiLine: true), '');
