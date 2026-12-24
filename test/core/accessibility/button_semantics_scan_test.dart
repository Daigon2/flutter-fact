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

  // E-619: ohne eigenen Kasten verschmilzt der Zustand mit dem Text daneben.
  // Eine ganze Geschichte des Tages war so ein einziger Schalter.
  test('was ein Knopf, Link oder Schalter ist, steht für sich', () {
    final List<String> merging = <String>[
      for (final FileSystemEntity file in Directory(
        'lib',
      ).listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          ..._mergingStates(file),
    ]..sort();
    expect(merging, _knownMerging);
  });
}

/// Ein Link **im** Text eines Material-Knopfs: der Knopf ist schon ein Kasten
/// und nimmt den Link in sich auf. Dazu der Ballon aus [_known].
const List<String> _knownMerging = <String>[
  'lib/core/widgets/picture_credit.dart',
  'lib/features/discovery/presentation/map_daily_balloon.dart',
  'lib/features/profile/presentation/pages/profile_page.dart',
];

const Set<String> _states = <String>{
  'button',
  'link',
  'toggled',
  'checked',
  'selected',
  'expanded',
};

List<String> _mergingStates(File file) {
  final String source = file.readAsStringSync();
  return <String>[
    for (final Match match in _start.allMatches(source))
      if (_argumentsAt(source, match.end) case final Map<String, String> given
          when given.keys.any(_states.contains) &&
              given['container'] != 'true' &&
              !_merged.hasMatch(source.substring(0, match.start)))
        file.path.replaceAll(r'\', '/'),
  ];
}

final RegExp _merged = RegExp(r'MergeSemantics\(\s*child: $');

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
    (arguments['excludeSemantics'] ?? 'false') != 'false' &&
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
