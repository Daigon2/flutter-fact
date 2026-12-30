import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wie das Blatt „Entdecken“ und die Karte zusammenleben (P173, S2; Tabelle im
/// Plan, Abschnitt 2).
void main() {
  test('die Einladung zur Stadt kommt nur bei klein oder mittel', () {
    expect(allowsCityInvite(SheetStage.small), isTrue);
    expect(allowsCityInvite(SheetStage.medium), isTrue);
    expect(allowsCityInvite(SheetStage.full), isFalse);
  });

  test('der Reiter „Karte“ wünscht mittel, auf einer Tour klein (J408)', () {
    expect(stageOnMapTab(isUnderway: false), SheetStage.medium);
    expect(stageOnMapTab(isUnderway: true), SheetStage.small);
  });

  group('was zu sehen ist', () {
    for (final SheetStage wanted in SheetStage.values) {
      test('freie Karte zeigt die gewünschte Stufe ${wanted.name}', () {
        expect(visibleSheetStage(wanted, const <MapSituation>{}), wanted);
      });
    }

    for (final MapSituation situation in <MapSituation>[
      MapSituation.bottomCard,
      MapSituation.planning,
      MapSituation.tour,
      MapSituation.hunt,
      MapSituation.route,
      MapSituation.hint,
      MapSituation.friendsRound,
    ]) {
      test('${situation.name} blendet das Blatt aus', () {
        for (final SheetStage wanted in SheetStage.values) {
          expect(
            visibleSheetStage(wanted, <MapSituation>{situation}),
            isNull,
            reason: wanted.name,
          );
        }
      });
    }

    test('das Tutorial zeigt klein', () {
      for (final SheetStage wanted in SheetStage.values) {
        expect(
          visibleSheetStage(wanted, const <MapSituation>{
            MapSituation.tutorial,
          }),
          SheetStage.small,
          reason: wanted.name,
        );
      }
    });

    test('was ausblendet, geht dem Tutorial vor', () {
      expect(
        visibleSheetStage(SheetStage.full, const <MapSituation>{
          MapSituation.tutorial,
          MapSituation.bottomCard,
        }),
        isNull,
      );
    });
  });
}
