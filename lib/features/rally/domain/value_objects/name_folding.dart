/// Namen ohne Akzente, zum Vergleichen. Der Wortfilter und die Gästeliste
/// nehmen dieselbe Tabelle, die Datenbank auch.
library;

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
