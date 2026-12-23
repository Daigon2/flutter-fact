import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('T5: kleine Buchstaben, Leerzeichen und Striche stören nicht', () {
    for (final String input in <String>['k7m q2', ' K7MQ2\n', 'k7m-q2']) {
      expect(
        RoundCode.read(input),
        isA<RoundCodeRead>().having(
          (RoundCodeRead r) => r.code,
          'code',
          const RoundCode('K7MQ2'),
        ),
      );
    }
  });

  test('T5: ein Zeichen, das es nicht gibt, wird genannt', () {
    String wrong(String input) =>
        (RoundCode.read(input) as RoundCodeWrongCharacter).character;
    expect(wrong('K7MQ0'), '0');
    expect(wrong('k7mqo'), 'O');
    expect(wrong('K7MÖ2'), 'Ö');
    expect(wrong('K7👍'), '👍');
    // Auch bevor alles getippt ist, und in einer eingefügten Adresse.
    expect(wrong('K1'), '1');
    expect(wrong('fact-guide.com/join/K7MQ2'), 'I');
  });

  test('T5: zu kurz und zu lang', () {
    expect(RoundCode.read(''), isA<RoundCodeTooShort>());
    expect(RoundCode.read('K7MQ'), isA<RoundCodeTooShort>());
    expect(RoundCode.read('K7MQ2X'), isA<RoundCodeTooLong>());
  });

  test('das Alphabet hat 32 Zeichen ohne verwechselbare', () {
    expect(RoundCode.alphabet.split('').toSet(), hasLength(32));
    expect(RoundCode.alphabet, isNot(matches('[IO01]')));
  });
}
