/// Die vier Prüfungen von `flutter_test` für Barrierefreiheit, in einem Aufruf
/// (P20).
library;

import 'package:flutter_test/flutter_test.dart';

/// Tippflächen nach Android und iOS, Beschriftung jeder Tippfläche und
/// Textkontrast.
const Map<String, AccessibilityGuideline> fourGuidelines =
    <String, AccessibilityGuideline>{
      'androidTapTarget': androidTapTargetGuideline,
      'iOSTapTarget': iOSTapTargetGuideline,
      'labeledTapTarget': labeledTapTargetGuideline,
      'textContrast': textContrastGuideline,
    };

/// Prüfungen, die auf eine Entscheidung warten, mit Verweis auf die Frage.
///
/// Gemessen am 18.12.2026 (P20) auf Karte, Akte, Reisebuch, Profil, Daily
/// und Anmeldung. Ist eine Frage entschieden und gebaut, fliegt ihre Zeile
/// hier heraus, und jeder Test prüft sie wieder.
const Map<String, String> guidelinesAwaitingDecision = <String, String>{
  'textContrast':
      'J45: Gold, ink3 und weitere Farbtöne liegen unter 4,5 : 1 '
      '(gemessen ab 1,3 : 1), das ist eine Farbentscheidung.',
  'androidTapTarget':
      'J46: die runden Knöpfe und Wahlchips der Quelle messen 44 Pixel, '
      'Android verlangt 48; größer heißt anderes Layout.',
};

/// Prüft den aktuellen Bildschirm gegen [fourGuidelines] und meldet alle
/// Verstöße auf einmal, nicht nur den ersten.
///
/// [skip] nennt eine Prüfung mit dem Grund, warum sie hier ausgelassen wird;
/// der Grund verweist auf eine offene Frage in `docs/rebuild/fragen.md`.
/// `testWidgets` schaltet die Semantik selbst ein, ein `SemanticsHandle`
/// braucht es nicht.
Future<void> expectMeetsGuidelines(
  WidgetTester tester, {
  Map<String, String> skip = const <String, String>{},
}) async {
  expect(
    skip.keys.where((k) => !fourGuidelines.containsKey(k)),
    isEmpty,
    reason: 'unbekannte Prüfung in skip',
  );
  final failures = <String>[];
  for (final MapEntry(key: name, value: guideline) in fourGuidelines.entries) {
    if (skip.containsKey(name)) continue;
    final evaluation = await guideline.evaluate(tester);
    if (!evaluation.passed) failures.add('$name: ${evaluation.reason}');
  }
  expect(failures, isEmpty);
}
