import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ein Knopf mit eigener Ansage muss sich auch auslösen lassen (P121, E-566).
///
/// `excludeSemantics: true` nimmt dem Kind mit seinem Text auch die
/// Tipp-Aktion. Ohne `onTap` am `Semantics` sagt der Vorleser „Taste“, und ein
/// Doppeltipp tut nichts oder landet mitten in dem, was daneben steht.
void main() {
  test('kein Knopf verliert seine Tipp-Aktion', () {
    final List<String> silent = <String>[
      for (final FileSystemEntity file in Directory(
        'lib',
      ).listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          ..._silentButtons(file),
    ]..sort();
    expect(silent, _known);
  });
}

/// Der goldene Ballon der Tagesgeschichte wird mit P134 neu gebaut.
const List<String> _known = <String>[
  'lib/features/discovery/presentation/map_daily_balloon.dart',
];

final RegExp _start = RegExp(r'\bSemantics\(');

List<String> _silentButtons(File file) {
  final String source = file.readAsStringSync();
  return <String>[
    for (final Match match in _start.allMatches(source))
      if (_isSilent(_argumentsAt(source, match.end)))
        file.path.replaceAll(r'\', '/'),
  ];
}

bool _isSilent(Map<String, String> arguments) =>
    arguments['excludeSemantics'] == 'true' &&
    !arguments.containsKey('onTap') &&
    RegExp(r'\bon(Tap|Pressed):').hasMatch(arguments['child'] ?? '');

/// Die benannten Argumente des Aufrufs, dessen Klammer vor [start] aufging.
Map<String, String> _argumentsAt(String source, int start) {
  final List<String> parts = <String>[];
  final StringBuffer part = StringBuffer();
  int depth = 1;
  for (int i = start; i < source.length; i++) {
    final String char = source[i];
    if (source.startsWith('//', i)) {
      i = source.indexOf('\n', i);
      continue;
    }
    if (char == "'") {
      final int from = i;
      for (i++; source[i] != "'"; i++) {
        if (source[i] == r'\') {
          i++;
        }
      }
      part.write(source.substring(from, i + 1));
      continue;
    }
    if ('([{'.contains(char)) {
      depth++;
    } else if (')]}'.contains(char) && --depth == 0) {
      break;
    }
    if (char == ',' && depth == 1) {
      parts.add(part.toString());
      part.clear();
    } else {
      part.write(char);
    }
  }
  parts.add(part.toString());
  return <String, String>{
    for (final String argument in parts)
      if (RegExp(r'^\s*(\w+):\s*([\s\S]*)$').firstMatch(argument)
          case final Match named)
        named.group(1)!: named.group(2)!.trim(),
  };
}
