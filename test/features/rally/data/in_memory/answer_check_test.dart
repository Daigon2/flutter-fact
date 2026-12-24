import 'package:fact_app/features/rally/data/in_memory/answer_check.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dieselben Lesarten wie `private.puzzle_*` in `20261216110000_puzzle_answers.sql`.
void main() {
  test('Text: Schreibung, Satzzeichen und Zahlwörter zählen nicht', () {
    expect(normalizeAnswer('  Drei   Löwen! '), '3 löwen');
    expect(normalizeAnswer('Three Löwen'), '3 löwen');
    expect(normalizeAnswer('Ja.'), normalizeAnswer('yes'));
    expect(normalizeAnswer('ein\u00a0Tor'), '1 tor');
    expect(normalizeAnswer('?!'), isEmpty);
    // iPhones tippen ’ statt ' (E-805).
    expect(normalizeAnswer('St George’s'), normalizeAnswer("St George's"));
    expect(normalizeAnswer('„Zum Löwen“'), 'zum löwen');
  });

  test('Zahlen: Tausenderpunkt und Komma je nach Sprache', () {
    for (final (String text, String language, num? expected)
        in <(String, String, num?)>[
          ('1.200', 'de', 1200),
          ('1.200', 'en', 1.2),
          ('1,200', 'en', 1200),
          ('1,200', 'de', 1.2),
          ('1.234.567,5', 'de', 1234567.5),
          ('1,5', 'de', 1.5),
          ('1.5', 'de', 1.5),
          ('-3', 'de', -3),
          (' 7 ', 'de', 7),
          ('zwölf', 'de', 12),
          ('twelve', 'de', 12),
          ('eine', 'de', 1),
          ('12 Stück', 'de', null),
          ('1,2,3', 'de', null),
          ('viele', 'de', null),
          ('', 'de', null),
        ]) {
      expect(readNumber(text, language), expected, reason: '$text, $language');
    }
  });

  test('Himmelsrichtungen in beiden Sprachen', () {
    expect(compassCode('Nord-Osten'), 'NE');
    expect(compassCode('NO'), 'NE');
    expect(compassCode('north east'), 'NE');
    expect(compassCode('südwesten'), 'SW');
    expect(compassCode('links'), isNull);
  });
}
