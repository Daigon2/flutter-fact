// Was bei einer eigenen Frage als richtig gilt (R15).
import 'package:fact_app/features/rally/data/in_memory/answer_check.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectAll(String right, Map<String, bool?> answers) {
    for (final MapEntry<String, bool?>(:String key, :bool? value)
        in answers.entries) {
      expect(
        fitsOwnAnswer(<String>[right], key),
        value,
        reason: '„$key“ statt „$right“',
      );
    }
  }

  test('Artikel, Akzente, Umlaute, Leerraum und Satzzeichen zählen nicht', () {
    expectAll('Der Löwe', <String, bool?>{
      'löwe': true,
      '  die   LÖWE! ': true,
      'loewe': true,
      'lowe': true,
      'Bär': false,
    });
    expectAll('Café', <String, bool?>{'cafe': true, 'das Café.': true});
  });

  test('Ein Tippfehler geht ab fünf Zeichen, bei Ziffern nie', () {
    expectAll('Hamburg', <String, bool?>{
      'Hambrug': true,
      'Hamburk': true,
      'Hamhurk': false,
    });
    expectAll('Tom', <String, bool?>{'Tim': false});
    expectAll('Raum 1204', <String, bool?>{
      'Raum 1205': false,
      'raum 1204': true,
    });
  });

  test('Zahlen als Wort und als Ziffer sind dasselbe', () {
    expectAll('drei', <String, bool?>{'3': true, 'three': true, '4': false});
  });

  test('Leer und nur Satzzeichen ist keine Antwort, außer sie ist es', () {
    expectAll('Rom', <String, bool?>{'': null, ' ': null, '!!': null});
    expectAll('?', <String, bool?>{'?': true, '!': null});
  });
}
