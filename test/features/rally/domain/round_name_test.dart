import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fixtures.dart';

void main() {
  // Dieselbe Datei prüft der Datenbanktest (R8).
  for (final NameCase name in nameCases) {
    test('T6: ${name.title}', () {
      final RoundNameProblem? problem = RoundName.problemOf(name.input);
      expect(problem?.name, name.problem);
      if (name.saved case final String saved) {
        expect(RoundName.clean(name.input), saved);
      }
    });
  }
}
