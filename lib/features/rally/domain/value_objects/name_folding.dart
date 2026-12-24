/// Namen und Antworten ohne Akzente, zum Vergleichen. Der Wortfilter, die
/// Gästeliste und eigene Fragen nehmen dieselbe Tabelle, die Datenbank auch.
library;

import 'dart:math' as math;

final RegExp _accent = RegExp(r'\p{M}', unicode: true);
final RegExp _space = RegExp(r'\p{Z}+', unicode: true);

const Map<String, String> _bases = <String, String>{
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđ',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'ìíîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľŀł',
  'n': 'ñńņňŉ',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşšș',
  't': 'ţťŧț',
  'u': 'ùúûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
  'ss': 'ß',
};

final Map<String, String> _baseOf = <String, String>{
  for (final MapEntry<String, String>(:String key, :String value)
      in _bases.entries)
    for (final String accented in value.split('')) accented: key,
};

/// [text] in Kleinbuchstaben mit den Grundbuchstaben statt der Akzente.
String withoutAccents(String text) => text
    .toLowerCase()
    .replaceAll(_accent, '')
    .split('')
    .map((String c) => _baseOf[c] ?? c)
    .join();

/// Zwei Namen mit demselben Ergebnis gelten als gleich: „ Jana“ und „jana“,
/// „René“ und „Rene“.
String foldedName(String name) =>
    withoutAccents(name).replaceAll(_space, ' ').trim();

/// Trennt [a] und [b] höchstens ein Vertippen: ein falsches, ein fehlendes oder
/// ein überzähliges Zeichen, oder zwei vertauschte nebeneinander?
bool isOneTypo(String a, String b) {
  if ((a.length - b.length).abs() > 1) {
    return false;
  }
  final int shorter = math.min(a.length, b.length);
  int start = 0;
  while (start < shorter && a[start] == b[start]) {
    start++;
  }
  int end = 0;
  while (end < shorter - start &&
      a[a.length - 1 - end] == b[b.length - 1 - end]) {
    end++;
  }
  final int differing = math.max(a.length, b.length) - start - end;
  final bool isSwapped =
      a.length == b.length &&
      differing == 2 &&
      a[start] == b[start + 1] &&
      a[start + 1] == b[start];
  return differing <= 1 || isSwapped;
}
