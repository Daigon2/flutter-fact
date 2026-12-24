import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Vorschlag je Zielgruppe wie stationCountFor im Prototyp', () {
    const Map<RallyAudience, List<int>> expected = <RallyAudience, List<int>>{
      RallyAudience.adults: <int>[6, 8, 10, 12, 14],
      RallyAudience.bachelorParty: <int>[5, 7, 9, 11, 13],
      RallyAudience.school: <int>[5, 7, 9, 11, 13],
      RallyAudience.kids: <int>[4, 6, 8, 9, 11],
    };
    expect(PlanDuration.values.map((PlanDuration d) => d.minutes), <int>[
      60,
      90,
      120,
      150,
      180,
    ]);
    for (final RallyAudience audience in RallyAudience.values) {
      expect(
        PlanDuration.values.map(audience.suggestedStations),
        expected[audience],
        reason: audience.name,
      );
    }
  });

  test('Zeitlimit: ohne, oder 15 bis 360 Minuten in Schritten von 15', () {
    expect(PlanRules.allowsLimit(null), isTrue);
    for (final int minutes in <int>[15, 30, 345, 360]) {
      expect(
        PlanRules.allowsLimit(Duration(minutes: minutes)),
        isTrue,
        reason: '$minutes',
      );
    }
    for (final int minutes in <int>[-15, 0, 14, 20, 375]) {
      expect(
        PlanRules.allowsLimit(Duration(minutes: minutes)),
        isFalse,
        reason: '$minutes',
      );
    }
    expect(
      PlanRules.allowsLimit(const Duration(minutes: 30, seconds: 1)),
      isFalse,
    );
  });
}
