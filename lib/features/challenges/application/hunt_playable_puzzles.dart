/// Welche Rätsel sich für eine neue Schnitzeljagd lohnen (P52).
///
/// Die PWA unterscheidet das nicht, sie schickt einen auch zu gelösten Rätseln.
/// Dort gibt es keine Coins mehr, die Station war sofort erledigt (E-136).
library;

import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';

/// Ist [puzzle] in [languageCode] da und für dieses Konto noch offen?
///
/// [progress] enthält nur, was der Server sicher gesagt hat. Was darin fehlt,
/// gilt als spielbar: eine Vermutung darf niemanden vom Spielen abhalten.
bool isPuzzleWorthAStation(
  FactPuzzle puzzle, {
  required String languageCode,
  required Map<String, PuzzleProgress> progress,
  required DateTime now,
}) =>
    puzzle.isAvailableIn(languageCode) &&
    !(progress[puzzle.id]?.isDoneAt(now) ?? false);

/// Warum keine Jagd zustande kommt.
enum NoHuntReason {
  /// In dieser Stadt gibt es keine Rätsel.
  noPuzzles,

  /// Zu den gewählten Themen gibt es keine.
  noneForThemes,

  /// Es gibt welche, aber nicht in der Sprache der App.
  noneInLanguage,

  /// Alle sind gelöst oder für heute gesperrt.
  allDone,
}

/// Nennt den Grund, nachdem `generateHuntRoute` nichts gefunden hat.
///
/// Von außen nach innen: erst die Stadt, dann die Themen, dann die Sprache. Was
/// danach noch übrig wäre, kann nur am Konto liegen.
NoHuntReason whyNoHunt({
  required List<Fact> facts,
  required Set<FactCategory> categories,
  required String languageCode,
}) {
  final List<Fact> withPuzzles = <Fact>[
    for (final Fact fact in facts)
      if (fact.hasPuzzles && fact.coordinates != null) fact,
  ];
  if (withPuzzles.isEmpty) {
    return NoHuntReason.noPuzzles;
  }
  final List<Fact> inThemes = categories.isEmpty
      ? withPuzzles
      : <Fact>[
          for (final Fact fact in withPuzzles)
            if (categories.contains(FactCategory.ofId(fact.categoryId))) fact,
        ];
  if (inThemes.isEmpty) {
    return NoHuntReason.noneForThemes;
  }
  final bool anyInLanguage = inThemes.any(
    (Fact fact) => fact.puzzles.any(
      (FactPuzzle puzzle) => puzzle.isAvailableIn(languageCode),
    ),
  );
  return anyInLanguage ? NoHuntReason.allDone : NoHuntReason.noneInLanguage;
}

/// Zu welchen Themen es unter [facts] Stationen gibt.
///
/// Was nur gerade gelöst oder gesperrt ist, zählt mit: Das sagt der Start
/// selbst. In München stand „Natur“ da, ohne eine einzige Geschichte (E-524).
List<FactTopic> playableTopics(
  List<Fact> facts, {
  required String languageCode,
}) => <FactTopic>[
  for (final FactTopic topic in FactTopic.values)
    if (whyNoHunt(
          facts: facts,
          categories: topic.categories,
          languageCode: languageCode,
        ) ==
        NoHuntReason.allDone)
      topic,
];
