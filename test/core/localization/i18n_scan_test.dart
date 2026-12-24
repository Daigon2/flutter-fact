import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/dart_string_literals.dart';

/// i18n-Scan über `lib/` (P20).
///
/// Fünf Fragen, jede als eigener Test:
///
/// 1. Jedes Literal, das wie ein Textschlüssel aussieht, liefert in DE **und**
///    EN einen Text. Ein Schlüssel nur in DE heißt: englische Nutzer sehen
///    Deutsch, weil DE die Rückfallsprache ist (`CLAUDE.md`, „English-speaking
///    users see English“). Ein Schlüssel in keiner Sprache zeigt im Release
///    den Schlüssel selbst (E-28, E-63).
/// 2. Jede Schlüssel-Vorlage wie `'medal.name.${key}'` trifft Schlüssel, und
///    in beiden Sprachen dieselben.
/// 3. Kein Oberflächentext steht als Literal im Code statt in `AppStrings`.
/// 4. Die Spielwährung heißt auf Deutsch „Coins“ und nirgends „Münzen“ (J113).
/// 5. Texte außerhalb von `AppStrings` schreiben ’, nie den geraden Apostroph
///    (E-738). `AppStrings` setzt ihn selbst.
///
/// Die Ausnahmen stehen unten als Liste mit Begründung. Sie darf schrumpfen,
/// wachsen nur mit Begründung im Review.
void main() {
  final de = _keysOf(AppLanguage.de);
  final en = _keysOf(AppLanguage.en);
  final namespaces = {...de, ...en}.map((k) => k.split('.').first).toSet();
  final sources = _sources();

  bool resolves(Set<String> keys, String key) =>
      keys.contains(key) ||
      (keys.contains('$key.one') && keys.contains('$key.other'));

  test('jedes Schlüssel-Literal in lib/ hat einen Text in DE und EN', () {
    final findings = <String>[];
    for (final MapEntry(key: path, value: source) in sources.entries) {
      for (final lit in dartStringLiterals(source)) {
        final v = lit.value;
        if (lit.hasInterpolation || !_keyShape.hasMatch(v)) continue;
        if (!namespaces.contains(v.split('.').first)) continue;
        if (_isDiagnosticName(source, lit)) continue;
        final missing = <String>[
          if (!resolves(de, v)) 'DE',
          if (!resolves(en, v)) 'EN',
        ];
        if (missing.isNotEmpty) {
          findings.add('$path:${lit.line} $v fehlt in ${missing.join('+')}');
        }
      }
    }
    expect(findings, isEmpty);
  });

  test('jede Schlüssel-Vorlage trifft in DE und EN dieselben Schlüssel', () {
    final findings = <String>[];
    var templates = 0;
    for (final MapEntry(key: path, value: source) in sources.entries) {
      for (final lit in dartStringLiterals(source)) {
        final v = lit.value;
        if (!lit.hasInterpolation || !_templateShape.hasMatch(v)) continue;
        if (!namespaces.contains(v.split('.').first)) continue;
        if (_isDiagnosticName(source, lit)) continue;
        if (_nonKeyTemplates.containsKey('$path|$v')) continue;
        templates++;
        final pattern = RegExp(
          '^${v.split('{}').map(RegExp.escape).join('[A-Za-z0-9_]+')}'
          r'(\.one|\.other)?$',
        );
        final inDe = de.where(pattern.hasMatch).toSet();
        final inEn = en.where(pattern.hasMatch).toSet();
        if (inDe.isEmpty) {
          findings.add('$path:${lit.line} $v trifft keinen Schlüssel');
        } else if (inDe.length != inEn.length || !inDe.containsAll(inEn)) {
          findings.add(
            '$path:${lit.line} $v: nur DE ${inDe.difference(inEn)}, '
            'nur EN ${inEn.difference(inDe)}',
          );
        }
      }
    }
    expect(findings, isEmpty);
    // Gegenprobe gegen einen Scan, der nichts mehr findet: gemessen am
    // 18.12.2026 waren es sieben Vorlagen.
    expect(templates, greaterThanOrEqualTo(7));
  });

  test('kein Oberflächentext als Literal in presentation/ und app/', () {
    final findings = <String>[];
    final seenAllowed = <String>{};
    for (final MapEntry(key: path, value: source) in sources.entries) {
      if (!path.contains('/presentation/') && !path.startsWith('lib/app/')) {
        continue;
      }
      for (final lit in dartStringLiterals(source)) {
        final v = lit.value;
        if (_developerCalls.contains(lit.enclosingCall)) continue;
        final german = _germanHint.hasMatch(v);
        final uiSlot =
            RegExp('[A-Za-z]{2}').hasMatch(v) &&
            _uiSlotBefore.hasMatch(_before(source, lit.offset));
        if (!german && !uiSlot) continue;
        final id = '$path|$v';
        if (_allowedLiterals.containsKey(id)) {
          seenAllowed.add(id);
          continue;
        }
        findings.add('$path:${lit.line} "$v"');
      }
    }
    expect(findings, isEmpty);
    expect(
      _allowedLiterals.keys.toSet().difference(seenAllowed),
      isEmpty,
      reason: 'Ausnahme ohne Treffer: aus der Liste streichen',
    );
  });

  test('kein gerader Apostroph in Texten außerhalb von AppStrings', () {
    final findings = <String>[
      for (final MapEntry(key: path, value: source) in sources.entries)
        if (path != _straightAtSource)
          for (final lit in dartStringLiterals(source))
            if (RegExp(r"[A-Za-z]'[A-Za-z]").hasMatch(lit.value))
              '$path:${lit.line} "${lit.value}"',
    ];
    expect(findings, isEmpty);
  });

  test('die Währung heißt auf Deutsch „Coins“, nie „Münzen“ (J113)', () {
    final Map<String, String> texts = _germanTexts();
    // Gegenprobe gegen einen Scan, der nichts mehr findet.
    expect(texts['tour.step4.title'], contains('Coins'));

    final Set<String> withOldWord = <String>{
      for (final MapEntry(:key, :value) in texts.entries)
        if (_oldCoinWord.hasMatch(value)) key,
    };
    expect(
      withOldWord,
      _oldCoinWordInSource,
      reason:
          'Neuer Text der App: „Coins“ schreiben. Neuer Text der PWA: hier '
          'eintragen und in der App durch einen eigenen Schlüssel ersetzen. '
          'Fehlt einer: aus der Liste streichen.',
    );

    final findings = <String>[];
    for (final MapEntry(key: path, value: source) in sources.entries) {
      for (final lit in dartStringLiterals(source)) {
        final v = lit.value;
        if (_oldCoinWord.hasMatch(v) && !_realCoins.containsKey(path)) {
          findings.add('$path:${lit.line} "$v"');
        }
        if (!_templateShape.hasMatch(v)) continue;
        final pattern = RegExp(
          '^${v.split('{}').map(RegExp.escape).join('.+')}'
          r'(\.one|\.other)?$',
        );
        for (final key in _oldCoinWordInSource.where(pattern.hasMatch)) {
          findings.add('$path:${lit.line} zeigt $key');
        }
      }
    }
    expect(findings, isEmpty);
  });
}

/// Erzeugt aus der PWA, die den geraden schreibt. `tour_start_spots.dart` setzt
/// beim Lesen den typografischen ein.
const String _straightAtSource =
    'lib/features/tours/application/generated/tour_starts.g.dart';

/// „Münze“, „Münzen“, „Münzstand“, auch als „Muenze“.
final RegExp _oldCoinWord = RegExp('m(ü|ue)nz', caseSensitive: false);

/// Texte der Rallye, die die PWA so schreibt. Die App hat keine Rallye und
/// zeigt sie nicht; der Test prüft, dass kein Code sie benutzt.
const Set<String> _oldCoinWordInSource = <String>{
  'rally.play.end.coins.one',
  'rally.play.end.coins.other',
  'rally.play.end.coinsWord.one',
  'rally.play.end.coinsWord.other',
  'rally.play.end.coinsNote',
};

/// Dateien, in denen es um echte Münzen geht.
const Map<String, String> _realCoins = <String, String>{
  'lib/features/city/application/generated/city_intros.g.dart':
      'Die Münzen im Trevi-Brunnen.',
};

/// Jeder deutsche Text der App nach Schlüssel, Listen als `schluessel[0]`.
Map<String, String> _germanTexts() => <String, String>{
  ...?generatedTextsByLanguage[AppLanguage.de.code],
  ...supplementTextsFor(AppLanguage.de),
  for (final MapEntry(:key, :value)
      in (generatedTextListsByLanguage[AppLanguage.de.code] ??
              const <String, List<String>>{})
          .entries)
    for (final (int i, String text) in value.indexed) '$key[$i]': text,
};

/// Ein Textschlüssel: `bereich.name`, beliebig tief, wie in der PWA.
final RegExp _keyShape = RegExp(r'^[a-z][A-Za-z0-9]*(\.[A-Za-z0-9_\-]+)+$');

/// Eine Vorlage, in der jede Interpolation als `{}` steht.
final RegExp _templateShape = RegExp(
  r'^[a-z][A-Za-z0-9]*(\.[A-Za-z0-9_{}\-]+)+$',
);

/// Grobe Erkennung deutscher Wörter. Lieber zu viel melden; die Ausnahmen
/// stehen in [_allowedLiterals].
final RegExp _germanHint = RegExp(
  r'[äöüÄÖÜß]|\b(der|die|das|und|nicht|ist|ein|eine|mit|für|zu|auf|du|dein|'
  r'deine|bitte|noch|jetzt|keine|kein|Fehler|Zurück|Weiter|Abbrechen|oder|'
  r'wird|werden|hier|Stadt|Geschichte|Fakt|Karte|Reisebuch|Sammlung|Anmelden|'
  r'Profil|Laden)\b',
);

/// Argumente, die der Nutzer sieht oder hört, direkt vor einem Literal.
final RegExp _uiSlotBefore = RegExp(
  r'(Text\(|SelectableText\(|label:|Label:|tooltip:|hint\w*:|title:|'
  r'subtitle:|message:|semanticsLabel:|semanticLabel:|value:|text:|'
  r'semanticsValue:)\s*(const\s*)?$',
);

/// Aufrufe, deren Text nur Entwickler lesen.
const Set<String> _developerCalls = <String>{
  'assert',
  'StateError',
  'ArgumentError',
  'RangeError',
  'FormatException',
  'UnsupportedError',
  'UnimplementedError',
  'AssertionError',
  'FlutterError',
  'ErrorDescription',
  'ErrorSummary',
  'Exception',
  'debugPrint',
  'log',
};

/// Vorlagen, die wie Schlüssel aussehen und keine sind.
const Map<String, String> _nonKeyTemplates = <String, String>{
  'lib/features/discovery/presentation/fact_balloon_images.dart|fact.{}.{}':
      'Name eines Ballonbilds im Kartenstil, kein Text.',
  'lib/features/discovery/presentation/fact_balloon_images.dart|fact.{}.{}-target':
      'Name des Ballonbilds mit Ring am Ziel (P65), kein Text.',
};

/// Literale, die als Oberflächentext erlaubt sind, mit Grund.
const Map<String, String> _allowedLiterals = <String, String>{
  'lib/app/app.dart|FACT': 'Marke, `MaterialApp.title`.',
  'lib/features/identity/presentation/widgets/auth_header.dart|FACT': 'Marke.',
  'lib/features/identity/presentation/widgets/fact_wordmark.dart|FACT':
      'Marke.',
  'lib/features/identity/presentation/widgets/splash_language_row.dart|Deutsch':
      'Sprachwahl: jede Sprache heißt in ihrer eigenen Sprache, wie in der '
      'PWA (`screen-splash.jsx`).',
  'lib/features/identity/presentation/widgets/splash_language_row.dart|English':
      'Sprachwahl, wie oben.',
  'lib/app/startup_failure_app.dart|FACT konnte nicht starten':
      'Erscheint nur in einem Build ohne `--dart-define`, also nie beim '
      'Nutzer; läuft bewusst ohne Lokalisierung (Kopfkommentar der Datei).',
};

/// Ob [lit] ein Ereignis- oder Herkunftsname für Fehlermeldungen ist, also
/// `origin: 'app.city.intro_seen'` oder `static const String …Event = '…'`.
bool _isDiagnosticName(String source, DartStringLiteral lit) => RegExp(
  r'(origin:|Event\s*=|_enqueue\()\s*$',
).hasMatch(_before(source, lit.offset));

String _before(String source, int offset) => source
    .substring(offset < 80 ? 0 : offset - 80, offset)
    .replaceAll(RegExp(r'\s+'), ' ');

Set<String> _keysOf(AppLanguage language) => <String>{
  ...?generatedTextsByLanguage[language.code]?.keys,
  ...?generatedTextListsByLanguage[language.code]?.keys,
  ...supplementTextsFor(language).keys,
};

/// Alle Dart-Dateien unter `lib/` außer der Lokalisierung selbst, nach Pfad.
Map<String, String> _sources() {
  final result = <String, String>{};
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    final path = file.path.replaceAll(r'\', '/');
    if (path.startsWith('lib/core/localization/')) continue;
    result[path] = file.readAsStringSync();
  }
  return result;
}
