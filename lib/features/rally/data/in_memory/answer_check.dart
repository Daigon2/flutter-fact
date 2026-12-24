/// Antworten lesen wie der Server (`20261216110000_puzzle_answers.sql`).
library;

import 'dart:math' as math;

import 'package:fact_app/features/rally/domain/typed_number.dart';
import 'package:fact_app/features/rally/domain/value_objects/name_folding.dart';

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

const Set<String> _articles = <String>{
  'der', 'die', 'das', 'den', 'dem', 'des', //
  'ein', 'eine', 'einen', 'einem', 'einer', 'eines',
  'the', 'a', 'an',
};

final RegExp _symbol = RegExp(r'[^\p{L}\p{M}\p{N}\p{Z}]', unicode: true);
final RegExp _umlautPair = RegExp('([aou])e');
final RegExp _digit = RegExp('[0-9]');

/// Ab so vielen Zeichen darf eins daneben sein. „Tim“ ist nicht „Tom“.
const int _typoFrom = 5;

/// Eine Antwort auf eine eigene Frage, nur noch Buchstaben und Ziffern: ohne
/// Artikel davor, ohne Akzente, „ue“ wie „ü“.
String _foldedAnswer(String text) {
  final List<String> words = text
      .toLowerCase()
      .replaceAll(_symbol, '')
      .replaceAll(_space, ' ')
      .trim()
      .split(' ');
  if (words.length > 1 && _articles.contains(words.first)) {
    words.removeAt(0);
  }
  return withoutAccents(
    words.map(_word).join(' '),
  ).replaceAllMapped(_umlautPair, (Match m) => m[1]!);
}

/// Gilt [answer] auf eine eigene Frage mit den Schreibweisen [accepted]?
///
/// Großzügiger als bei einem Rätsel von FACT: Dort hat die Redaktion alle
/// Schreibweisen gesammelt, hier hat jemand eine getippt. Ab [_typoFrom]
/// Zeichen darf eins falsch sein, bei einer Zahl nie. `null`, wenn nichts
/// Lesbares dasteht.
bool? fitsOwnAnswer(Iterable<String> accepted, String answer) {
  final String given = _foldedAnswer(answer);
  if (given.isEmpty) {
    // Vielleicht ist die Antwort selbst nur ein Zeichen, etwa „?“.
    return accepted.any((String a) => a.trim() == answer.trim()) ? true : null;
  }
  return accepted.map(_foldedAnswer).any((String right) {
    final bool mayHaveTypo =
        math.min(given.length, right.length) >= _typoFrom &&
        !given.contains(_digit) &&
        !right.contains(_digit);
    return given == right || mayHaveTypo && isOneTypo(given, right);
  });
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
  return readDigits(raw, languageCode);
}
