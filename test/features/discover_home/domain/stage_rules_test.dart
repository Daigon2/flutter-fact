import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/stage_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  StageCard card(StageKind kind, [int n = 1]) =>
      StageCard(id: '${kind.name}-$n', kind: kind, title: '${kind.name} $n');

  final List<StageCard> oneEach = <StageCard>[
    for (final StageKind kind in StageKind.values) card(kind),
  ];

  List<StageKind> kinds(List<StageCard> cards) => <StageKind>[
    for (final StageCard c in cards) c.kind,
  ];

  test('höchstens fünf Karten', () {
    final List<StageCard> many = <StageCard>[
      for (int n = 1; n <= 3; n++)
        for (final StageKind kind in StageKind.values) card(kind, n),
    ];

    expect(composeStage(many, mix: 0), hasLength(5));
  });

  test('nie zwei gleiche Arten nebeneinander, bei jeder Mischung', () {
    final List<List<StageCard>> pools = <List<StageCard>>[
      <StageCard>[
        for (int n = 1; n <= 6; n++) card(StageKind.tour, n),
        card(StageKind.theme),
      ],
      <StageCard>[
        card(StageKind.tour),
        card(StageKind.tour, 2),
        card(StageKind.theme),
        card(StageKind.theme, 2),
      ],
      oneEach,
    ];

    for (final List<StageCard> pool in pools) {
      for (int mix = 0; mix < 12; mix++) {
        final List<StageKind> order = kinds(composeStage(pool, mix: mix));
        for (int i = 1; i < order.length; i++) {
          expect(order[i], isNot(order[i - 1]), reason: 'Mischung $mix $order');
        }
      }
    }
  });

  test('nur eine Art ergibt genau eine Karte', () {
    final List<StageCard> tours = <StageCard>[
      card(StageKind.tour),
      card(StageKind.tour, 2),
    ];

    expect(composeStage(tours, mix: 3), hasLength(1));
  });

  test('welche Art vorn steht, dreht sich mit der Mischung', () {
    expect(
      <StageKind>[
        for (int mix = 0; mix < 6; mix++)
          composeStage(oneEach, mix: mix).first.kind,
      ],
      <StageKind>[...StageKind.values, StageKind.values.first],
    );
  });

  test('gedreht wird nur über vorhandene Arten', () {
    final List<StageCard> two = <StageCard>[
      card(StageKind.theme),
      card(StageKind.dailyStory),
    ];

    expect(composeStage(two, mix: 0).first.kind, StageKind.dailyStory);
    expect(composeStage(two, mix: 1).first.kind, StageKind.theme);
    expect(composeStage(two, mix: 2).first.kind, StageKind.dailyStory);
  });

  test('dieselbe Mischung liefert dieselbe Bühne', () {
    expect(composeStage(oneEach, mix: 7), composeStage(oneEach, mix: 7));
  });

  test('ohne Karten keine Bühne', () {
    expect(composeStage(const <StageCard>[], mix: 4), isEmpty);
  });
}
