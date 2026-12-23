import 'dart:convert';
import 'dart:io';

import 'package:fact_app/features/place_questions/domain/place_question_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Dieselbe Datei prüft `place-question-test.ts` gegen die Function.
  final List<Object?> examples =
      jsonDecode(
            File(
              'test/features/place_questions/domain/place_question_examples.json',
            ).readAsStringSync(),
          )
          as List<Object?>;

  for (final Object? example in examples) {
    final Map<String, Object?> fields = example! as Map<String, Object?>;
    test('${fields['what']}', () {
      expect(cleanPlaceQuestion(fields['raw']! as String), fields['clean']);
    });
  }

  test('zählt Codepunkte, eine Familie sind sieben (G6)', () {
    expect(placeQuestionLength('👨‍👩‍👧‍👦'), 7);
    expect(placeQuestionLength('ä' * 300), 300);
  });

  test('zwei sind zu wenig, drei gehen, 300 auch, 301 nicht (G6)', () {
    expect(canAskPlaceQuestion('ab'), isFalse);
    expect(canAskPlaceQuestion('abc'), isTrue);
    expect(canAskPlaceQuestion('🏰' * 300), isTrue);
    expect(canAskPlaceQuestion('🏰' * 301), isFalse);
    expect(canAskPlaceQuestion('          '), isFalse);
  });

  test('ein halbes Zeichen geht nicht hinaus (E-490)', () {
    final String broken = 'Wie hoch?${String.fromCharCode(0xd800)}';
    expect(cleanPlaceQuestion(broken), 'Wie hoch?');
  });
}
