import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Platzregeln aus `docs/rebuild/p133-einrichten.md`, Abschnitt 3.
///
/// 104 ist die Unterkante des Umschalters, wenn er beim Planen oben steht.
void main() {
  StepSheetRoom room(double height, {double textScale = 1}) =>
      StepSheetRoom(height: height, mapTop: 104, textScale: textScale);

  group('höchste Blatthöhe', () {
    // Höhe, Art, höchstens.
    for (final (double height, StepSheetKind kind, double most)
        in <(double, StepSheetKind, double)>[
          // 66, 58 und 45 Prozent.
          (844, StepSheetKind.question, 557.04),
          (844, StepSheetKind.list, 489.52),
          (844, StepSheetKind.pin, 379.8),
          (640, StepSheetKind.question, 422.4),
          (640, StepSheetKind.list, 371.2),
          (640, StepSheetKind.pin, 288),
          // Hier gewinnt die freie Karte: 700 - 104 - 170 und 568 - 104 - 110.
          (700, StepSheetKind.question, 426),
          (568, StepSheetKind.question, 354),
        ]) {
      test('${kind.name} bei $height dp', () {
        expect(room(height).maxHeight(kind), closeTo(most, 0.01));
      });
    }

    test('ab Schrift 1,3 darf jedes Blatt 78 Prozent nehmen', () {
      for (final StepSheetKind kind in StepSheetKind.values) {
        expect(
          room(568, textScale: 1.3).maxHeight(kind),
          closeTo(443.04, 0.01),
        );
      }
      expect(
        room(568, textScale: 1.29).maxHeight(StepSheetKind.question),
        closeTo(354, 0.01),
      );
    });

    test('auf einem geteilten Bildschirm bleibt das Blatt benutzbar', () {
      expect(room(400).maxHeight(StepSheetKind.question), 240);
      expect(room(250).maxHeight(StepSheetKind.pin), closeTo(195, 0.01));
    });

    test('über der Tastatur nimmt es fast alles, was noch zu sehen ist', () {
      const StepSheetRoom typing = StepSheetRoom(
        height: 640,
        mapTop: 104,
        textScale: 1,
        aboveKeyboard: 340,
      );
      expect(typing.maxHeight(StepSheetKind.list), 328);
      expect(typing.isDense, isTrue);
    });
  });

  test('unter 700 dp wird es dichter', () {
    final StepSheetRoom small = room(699);
    final StepSheetRoom tall = room(700);
    expect(
      <double>[small.titleSize, small.tileHeight, small.rowHeight],
      <double>[25, 44, 52],
    );
    expect(
      <double>[tall.titleSize, tall.tileHeight, tall.rowHeight],
      <double>[28, 50, 58],
    );
  });
}
