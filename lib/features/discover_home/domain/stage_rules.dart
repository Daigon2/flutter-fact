/// Die Regel der Bühne oben auf „Entdecken“.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// So viele Karten hat die Bühne höchstens.
const int stageLimit = 5;

/// Wählt aus [candidates] die Bühne für die Mischung [mix]: höchstens
/// [stageLimit] Karten, reihum nach Art, nie zwei gleiche Arten nebeneinander.
/// Welche Art vorn steht, rückt mit [mix] weiter.
///
/// Bleibt nur noch eine Art übrig, endet die Bühne lieber früher, als sie
/// doppelt zu zeigen.
List<StageCard> composeStage(
  Iterable<StageCard> candidates, {
  required int mix,
}) {
  final Map<StageKind, List<StageCard>> byKind = <StageKind, List<StageCard>>{};
  for (final StageCard card in candidates) {
    (byKind[card.kind] ??= <StageCard>[]).add(card);
  }
  final List<StageKind> present = <StageKind>[
    for (final StageKind kind in StageKind.values)
      if (byKind.containsKey(kind)) kind,
  ];
  if (present.isEmpty) {
    return const <StageCard>[];
  }
  final int start = mix % present.length;
  final List<StageKind> order = <StageKind>[
    ...present.sublist(start),
    ...present.sublist(0, start),
  ];

  final List<StageCard> stage = <StageCard>[];
  bool added = true;
  while (added && stage.length < stageLimit) {
    added = false;
    for (final StageKind kind in order) {
      final List<StageCard> left = byKind[kind]!;
      if (stage.length < stageLimit &&
          left.isNotEmpty &&
          (stage.isEmpty || stage.last.kind != kind)) {
        stage.add(left.removeAt(0));
        added = true;
      }
    }
  }
  return List<StageCard>.unmodifiable(stage);
}
