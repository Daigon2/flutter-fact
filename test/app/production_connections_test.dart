import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Kein Dienst bleibt in der laufenden App auf seinem stillen Standard (E-425).
///
/// Viele Provider liefern ohne Anschluss etwas Harmloses: einen flüchtigen
/// Speicher oder einen Dienst, der nichts tut. Vergisst `lib/app/` den
/// Override, startet die App und sieht heil aus. So blieb der Kompass von
/// Schritt 14 bis zum 23.12.2026 tot, und kein Test merkte es.
void main() {
  test('jeder Provider mit stillem Standard ist in lib/app angeschlossen', () {
    final Map<String, String> sources = <String, String>{
      for (final FileSystemEntity file in Directory(
        'lib',
      ).listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
    };

    final Set<String> connected = <String>{
      for (final MapEntry<String, String>(key: path, value: source)
          in sources.entries)
        if (path.startsWith('lib/app/'))
          for (final RegExpMatch match in _override.allMatches(source))
            match.group(1)!,
    };

    final Set<String> silent = <String>{};
    final List<String> forgotten = <String>[];
    for (final String source in sources.values) {
      for (final RegExpMatch match in _declaration.allMatches(source)) {
        final String name = match.group(1)!;
        if (!_silentDefault.hasMatch(match.group(2)!)) {
          continue;
        }
        silent.add(name);
        if (!connected.contains(name)) {
          forgotten.add(name);
        }
      }
    }

    // Auch umgekehrt: Wer angeschlossen ist, darf hier nicht mehr stehen.
    expect(forgotten, unorderedEquals(_notInTheAppYet));
    // Gegenprobe gegen einen Scan, der nichts mehr findet: am 23.12.2026
    // waren es über fünfzig.
    expect(silent.length, greaterThan(40));
  });
}

/// Gebaut, aber in der App noch von keiner Seite benutzt. Das Paket, das die
/// Seiten einhängt, schließt den Dienst an und streicht ihn hier.
const List<String> _notInTheAppYet = <String>[
  // Die Rallye mit Freunden (P126), Paket R7.
  'rallyRoundsProvider',
  // Ortsfragen (P130), der Weg zum Server kommt mit P130e.
  'placeQuestionRepositoryProvider',
];

final RegExp _override = RegExp(
  r'(\w+Provider)(?:\([^)]*\))?\s*\.overrideWith',
);

/// `final fooProvider = Provider<…>(…);` samt Rumpf bis zum ersten Semikolon.
final RegExp _declaration = RegExp(
  r'final\s+(?:[\w<>?, ]+\s+)?(\w+Provider)\s*=\s*(\w*Provider\b[^;]*);',
);

/// Die Namen, die flüchtige oder tote Standards in diesem Code tragen.
final RegExp _silentDefault = RegExp(
  r'\bInMemory\w+\(|\bunavailable[A-Z]\w+|\bSilent[A-Z]\w+\(',
);
