import 'dart:io';

import 'dart_string_literals.dart';

/// Alle Dart-Dateien unter `lib/` außer der Lokalisierung selbst, nach Pfad.
Map<String, String> appSources() => <String, String>{
  for (final FileSystemEntity file in Directory(
    'lib',
  ).listSync(recursive: true))
    if (file is File && file.path.endsWith('.dart'))
      if (file.path.replaceAll(r'\', '/') case final String path
          when !path.startsWith('lib/core/localization/'))
        path: file.readAsStringSync(),
};

/// Welche von [keys] der Code in [sources] nennt: als Literal, als Vorlage wie
/// `'medal.name.${key}'` oder über `plural`.
///
/// Eine Vorlage zählt für alles, was sie treffen könnte. Was hier fehlt, benutzt
/// also wirklich niemand.
Set<String> usedTextKeys(Set<String> keys, Map<String, String> sources) {
  final Set<String> literals = <String>{};
  final Set<String> templates = <String>{};
  for (final String source in sources.values) {
    for (final DartStringLiteral literal in dartStringLiterals(source)) {
      // `origin: 'rally.meet.$what'` benennt einen Vorgang, keinen Text.
      if (literal.enclosingCall == 'reportDetached') {
        continue;
      }
      if (!literal.hasInterpolation) {
        literals.add(literal.value);
      } else if (_template.hasMatch(literal.value)) {
        templates.add(literal.value);
      }
    }
  }
  final RegExp template = RegExp(
    '^(${templates.map((String t) => t.split('{}').map(RegExp.escape).join('.+')).join('|')})\$',
  );
  bool isNamed(String key) => literals.contains(key) || template.hasMatch(key);
  bool isPlural(String key) {
    final String base = key.replaceFirst(RegExp(r'\.(one|other)$'), '');
    return base != key &&
        keys.contains('$base.one') &&
        keys.contains('$base.other') &&
        isNamed(base);
  }

  return <String>{
    for (final String key in keys)
      if (isNamed(key) || isPlural(key)) key,
  };
}

/// Eine Vorlage mit wenigstens einem festen Teil.
final RegExp _template = RegExp(
  r'^(?=.*[A-Za-z])[A-Za-z0-9_{}\-]+(\.[A-Za-z0-9_{}\-]+)+$',
);
