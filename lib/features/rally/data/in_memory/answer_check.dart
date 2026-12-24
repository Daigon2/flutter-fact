/// Antworten lesen wie der Server (`20261216110000_puzzle_answers.sql`).
library;

const List<String> _germanNumbers = <String>[
  'null',
  'eins',
  'zwei',
  'drei',
  'vier',
  'fünf',
  'sechs',
  'sieben',
  'acht',
  'neun',
  'zehn',
  'elf',
  'zwölf',
  'dreizehn',
  'vierzehn',
  'fünfzehn',
  'sechzehn',
  'siebzehn',
  'achtzehn',
  'neunzehn',
  'zwanzig',
];

const List<String> _englishNumbers = <String>[
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
  'twelve',
  'thirteen',
  'fourteen',
  'fifteen',
  'sixteen',
  'seventeen',
  'eighteen',
  'nineteen',
  'twenty',
];

const Map<String, String> _directions = <String, String>{
  'n': 'N',
  'norden': 'N',
  'north': 'N',
  'ne': 'NE',
  'no': 'NE',
  'nordosten': 'NE',
  'northeast': 'NE',
  'e': 'E',
  'o': 'E',
  'osten': 'E',
  'east': 'E',
  'se': 'SE',
  'so': 'SE',
  'südosten': 'SE',
  'southeast': 'SE',
  's': 'S',
  'süden': 'S',
  'south': 'S',
  'sw': 'SW',
  'südwesten': 'SW',
  'southwest': 'SW',
  'w': 'W',
  'westen': 'W',
  'west': 'W',
  'nw': 'NW',
  'nordwesten': 'NW',
  'northwest': 'NW',
};

final RegExp _punctuation = RegExp('[.,;:!?\'’‘ʼ´`"„“”«»‚‹›]');
final RegExp _space = RegExp(r'\s+');
final RegExp _noLetter = RegExp(r'[^\p{L}]', unicode: true);
final RegExp _shortNumber = RegExp(r'^[0-9]{1,2}$');
final RegExp _plainNumber = RegExp(r'^[+-]?[0-9]+([.,][0-9]+)?$');
final RegExp _germanThousands = RegExp(
  r'^[+-]?[0-9]{1,3}(\.[0-9]{3})+(,[0-9]+)?$',
);
final RegExp _englishThousands = RegExp(
  r'^[+-]?[0-9]{1,3}(,[0-9]{3})+(\.[0-9]+)?$',
);

/// Groß- und Kleinschreibung, Satzzeichen und Leerraum zählen nicht, Zahlwörter
/// bis zwanzig und Ja und Nein sind in beiden Sprachen dasselbe.
String normalizeAnswer(String text) => text
    .toLowerCase()
    .replaceAll(_punctuation, '')
    .replaceAll(_space, ' ')
    .trim()
    .split(' ')
    .map(_word)
    .join(' ');

String _word(String word) {
  final int german = _germanNumbers.indexOf(word);
  final int english = _englishNumbers.indexOf(word);
  if (german >= 0 || english >= 0) {
    return '${german >= 0 ? german : english}';
  }
  return switch (word) {
    'ein' || 'eine' || 'einen' => '1',
    'ja' => 'yes',
    'nein' => 'no',
    _ => word,
  };
}

/// Die Himmelsrichtung als Code, oder `null`.
String? compassCode(String text) =>
    _directions[text.replaceAll(_noLetter, '').toLowerCase()];

/// Eine getippte Zahl, auch als Wort. „1.200“ sind auf Deutsch
/// tausendzweihundert und auf Englisch 1,2.
num? readNumber(String text, String languageCode) {
  final String raw = text.trim();
  if (!raw.contains(RegExp('[0-9]'))) {
    final String word = normalizeAnswer(raw);
    return _shortNumber.hasMatch(word) ? num.parse(word) : null;
  }
  final bool english = languageCode == 'en';
  if ((english ? _englishThousands : _germanThousands).hasMatch(raw)) {
    return num.parse(
      english
          ? raw.replaceAll(',', '')
          : raw.replaceAll('.', '').replaceAll(',', '.'),
    );
  }
  return _plainNumber.hasMatch(raw)
      ? num.parse(raw.replaceAll(',', '.'))
      : null;
}
