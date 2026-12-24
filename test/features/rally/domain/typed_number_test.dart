import 'package:fact_app/features/rally/domain/typed_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('was erst halb getippt ist, ist noch kein Fehler (P146)', () {
    for (final (String text, bool isHalf) in <(String, bool)>[
      ('', true),
      ('-', true),
      ('12,', true),
      ('12.', true),
      ('1.200,', true),
      ('12', false),
      ('1,5,2', false),
      (',', false),
      ('12,,', false),
    ]) {
      expect(isHalfNumber(text), isHalf, reason: '„$text“');
    }
  });

  test('eine Schätzung, jede Sprache nach ihrer Art', () {
    for (final (String text, String language, int? thousandths)
        in <(String, String, int?)>[
          ('3500', 'de', 3500000),
          (' 3.500 ', 'de', 3500000),
          ('3.500', 'en', 3500),
          ('3,500', 'en', 3500000),
          ('0,125', 'de', 125),
          ('-4', 'de', -4000),
          ('1000000000', 'de', 1000000000000),
          ('1000000001', 'de', null),
          ('1,2345', 'de', null),
          ('zwölf', 'de', null),
          ('12 km', 'de', null),
          ('-', 'de', null),
          ('', 'de', null),
        ]) {
      expect(
        readGuess(text, language)?.thousandths,
        thousandths,
        reason: '„$text“, $language',
      );
    }
  });
}
