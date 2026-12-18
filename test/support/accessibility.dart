/// Die vier Prüfungen von `flutter_test` für Barrierefreiheit, in einem Aufruf
/// (P20).
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'text_contrast.dart';

/// Tippflächen nach Android und iOS, Beschriftung jeder Tippfläche und
/// Textkontrast.
const Map<String, AccessibilityGuideline> fourGuidelines =
    <String, AccessibilityGuideline>{
      'androidTapTarget': androidTapTargetGuideline,
      'iOSTapTarget': iOSTapTargetGuideline,
      'labeledTapTarget': labeledTapTargetGuideline,
      // Eigene Prüfung statt `textContrastGuideline`, Begründung mit
      // Messung in `text_contrast.dart` (P57).
      'textContrast': specifiedTextContrastGuideline,
    };

/// Prüfungen, die auf eine Entscheidung warten, mit Verweis auf die Frage.
///
/// Gemessen am 18.12.2026 (P20) auf Karte, Akte, Reisebuch, Profil, Daily
/// und Anmeldung. Ist eine Frage entschieden und gebaut, fliegt ihre Zeile
/// hier heraus, und jeder Test prüft sie wieder.
const Map<String, String> guidelinesAwaitingDecision = <String, String>{};

/// Prüft den aktuellen Bildschirm gegen [fourGuidelines] und meldet alle
/// Verstöße auf einmal, nicht nur den ersten.
///
/// [skip] nennt eine Prüfung mit dem Grund, warum sie hier ausgelassen wird;
/// der Grund verweist auf eine offene Frage in `docs/rebuild/fragen.md`.
/// `testWidgets` schaltet die Semantik selbst ein, ein `SemanticsHandle`
/// braucht es nicht.
///
/// Bis P58 ließen sich einzelne Teilbäume aus der Kontrastprüfung nehmen
/// (`textAwaitingDecision`, für J47). Seit J47 gebaut ist, prüft jede Seite
/// wieder vollständig, und der Mechanismus ist entfernt.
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

/// Nimmt den Kanal der Plattformansichten ab, vor dem ersten `pump`.
///
/// Die Kontrastprüfung braucht ein Bildschirmfoto und dafür echte
/// Asynchronität (`runAsync`). Liegt unter der Seite eine Plattformansicht
/// (die Karte unter dem Profil), kommt deren Antwort auf `create` erst dann
/// an, und ohne Gegenstelle ist das eine `MissingPluginException`. Gemessen
/// am 18.12.2026 mit der Prüfung aus `flutter_test` genauso wie mit der
/// eigenen (P57). Die Anfrage geht schon beim Aufbau raus, deshalb muss die
/// Gegenstelle vorher stehen.
void holdPlatformViews(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    // `create` bleibt ohne Antwort: mit einer Antwort legte die Karte los
    // und fragte ihren eigenen Kanal, der hier auch keine Gegenstelle hat.
    (call) => call.method == 'create'
        ? Completer<Object?>().future
        : Future<Object?>.value(),
  );
  addTearDown(
    () =>
        messenger.setMockMethodCallHandler(SystemChannels.platform_views, null),
  );
}
