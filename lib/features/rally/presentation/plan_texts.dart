/// Die Sätze des Planers (R14).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';

/// Das Zeichen eines Anlasses.
AppSymbol occasionSymbol(PlanOccasion occasion) => switch (occasion) {
  PlanOccasion.birthday => PlaySymbols.partyPopper,
  PlanOccasion.company => AppSymbols.suitcase,
  PlanOccasion.bachelorParty => BookSymbols.sunglasses,
  PlanOccasion.kids => AppSymbols.backpack,
  PlanOccasion.justSo => BookSymbols.star,
};

/// „Geburtstag“.
String occasionName(PlanOccasion occasion, AppStrings strings) =>
    strings.text('rally.plan.occasion.${occasion.name}');

/// Wie eine Rallye heißt, solange niemand ihr einen Namen gegeben hat.
String occasionTitle(PlanOccasion occasion, AppStrings strings) =>
    strings.text('rally.plan.name.${occasion.name}');

/// „8 Stationen“.
String stationCount(int count, AppStrings strings) =>
    strings.plural('rally.plan.stationCount', count);

/// „8 Stationen, Treffpunkt Marienplatz“.
String planDetail(RallyPlan plan, AppStrings strings) {
  final String stations = stationCount(plan.stations.length, strings);
  final String place = plan.start.name;
  return place.isEmpty
      ? stations
      : strings.text(
          'rally.meet.plan.place',
          params: <String, String>{'stations': stations, 'place': place},
        );
}

/// „5 Teams zu je 4 Leuten.“ oder „3 Teams mit 4 oder 5 Leuten.“
String teamSizes(int people, int teams, AppStrings strings) {
  final int size = people ~/ teams;
  final Map<String, String> params = <String, String>{
    'teams': strings.plural('rally.plan.teamCount', teams),
    'n': '$size',
    'more': '${size + 1}',
  };
  return people % teams == 0
      ? strings.text(
          size == 1 ? 'rally.plan.people.alone' : 'rally.plan.people.even',
          params: params,
        )
      : strings.text('rally.plan.people.uneven', params: params);
}

/// Was eine Station fragt: „Frage von FACT“, „Deine Schätzfrage“, „Nur ein
/// Text“.
String stationKindText(PlanStation station, AppStrings strings) => strings.text(
  switch (station.question) {
    FactQuestion() => 'rally.plan.station.from',
    OwnQuestion(kind: AnswerKind.estimate) => 'rally.plan.station.yourEstimate',
    OwnQuestion() => 'rally.plan.station.yours',
    null when station.text.isEmpty => 'rally.plan.station.nothing',
    null => 'rally.plan.station.textOnly',
  },
);

/// „8, alle von FACT“, „8, 2 davon mit etwas von dir“.
String stationsRowText(RallyPlan plan, AppStrings strings) {
  final int all = plan.stations.length;
  final int own = plan.stations.where((PlanStation s) => s.isOwn).length;
  return all == 0
      ? '0'
      : own == 0
      ? strings.text(
          'rally.plan.row.allFact',
          params: <String, String>{'n': '$all'},
        )
      : own == all
      ? strings.text(
          'rally.plan.row.allOwn',
          params: <String, String>{'n': '$all'},
        )
      : strings.plural(
          'rally.plan.row.someOwn',
          own,
          params: <String, String>{'all': '$all'},
        );
}

/// Was zu [issue] zu sagen ist, `null`, wenn der Planer dazu schweigt.
String? planIssueText(PlanIssue issue, RallyPlan plan, AppStrings strings) {
  final Map<String, String> params = <String, String>{
    'n': '${issue.station}',
    'other': '${issue.otherStation}',
    'teams': '${plan.settings.teamCount}',
    'minutes': '${issue.time?.inMinutes}',
  };
  return switch (issue.kind) {
    PlanIssueKind.titleMissing => strings.text('rally.plan.issue.title'),
    PlanIssueKind.titleUnreadable => strings.text('rally.meet.name.bad'),
    PlanIssueKind.textTooLong when issue.field == PlanField.title =>
      strings.text(
        'round.name.tooLong',
        params: <String, String>{'n': '${PlanRules.maxTitle}'},
      ),
    PlanIssueKind.noStations => strings.text('rally.plan.issue.none'),
    PlanIssueKind.fewStations => strings.plural(
      'rally.plan.issue.few',
      plan.stations.length,
    ),
    PlanIssueKind.tooManyStations => strings.text(
      'rally.plan.issue.many',
      params: <String, String>{'n': '${PlanRules.maxStations}'},
    ),
    PlanIssueKind.factGone => strings.text(
      'rally.plan.issue.gone',
      params: params,
    ),
    PlanIssueKind.puzzleGone ||
    PlanIssueKind.puzzleNotTranslated ||
    PlanIssueKind.puzzleNotForRounds => strings.text(
      'rally.plan.issue.puzzle',
      params: params,
    ),
    PlanIssueKind.puzzleRepeated => strings.text(
      'rally.plan.issue.repeated',
      params: params,
    ),
    PlanIssueKind.tooClose => strings.text(
      'rally.plan.issue.close',
      params: params,
    ),
    PlanIssueKind.mayNeedEntry => strings.text(
      'rally.plan.issue.entry',
      params: params,
    ),
    PlanIssueKind.moreTeamsThanStations => strings.text(
      'rally.plan.issue.crowded',
    ),
    PlanIssueKind.unfairRoutes => strings.text(
      'rally.plan.issue.unfair',
      params: params,
    ),
    PlanIssueKind.overTimeLimit => strings.text(
      'rally.plan.issue.limit',
      params: params,
    ),
    PlanIssueKind.longTour => strings.text(
      'rally.plan.issue.long',
      params: params,
    ),
    PlanIssueKind.noEstimate => strings.text('rally.plan.issue.noEstimate'),
    PlanIssueKind.questionMissing => strings.text(
      'rally.plan.issue.noQuestion',
      params: params,
    ),
    PlanIssueKind.correctChoiceMissing ||
    PlanIssueKind.numberMissing ||
    PlanIssueKind.answerMissing => strings.text(
      'rally.plan.issue.noAnswer',
      params: params,
    ),
    PlanIssueKind.choiceMissing => strings.text(
      'rally.plan.issue.noWrong',
      params: params,
    ),
    PlanIssueKind.choiceRepeated => strings.text(
      'rally.plan.issue.sameAnswers',
      params: params,
    ),
    PlanIssueKind.numberOutOfRange => strings.text(
      'rally.plan.issue.number',
      params: params,
    ),
    PlanIssueKind.toleranceMissing => strings.text(
      'rally.plan.issue.tolerance',
      params: params,
    ),
    PlanIssueKind.nothingToDo => strings.text(
      'rally.plan.issue.nothing',
      params: params,
    ),
    PlanIssueKind.placeNameMissing => strings.text(
      'rally.plan.issue.noName',
      params: params,
    ),
    // Eine andere Zahl von Teams steht gerade nicht zur Wahl.
    PlanIssueKind.unfairForOthers => null,
    // Die Felder nehmen gar nicht erst zu viel an. Nur ein Plan von anderswo
    // käme hierher.
    PlanIssueKind.textTooLong ||
    PlanIssueKind.tooManyChoices ||
    PlanIssueKind.tooManyAnswers =>
      issue.station == null
          ? null
          : strings.text('rally.plan.issue.open', params: params),
  };
}

/// Wo man [issue] beheben kann.
PlannerStep issueStep(PlanIssue issue) => switch (issue.kind) {
  PlanIssueKind.titleMissing ||
  PlanIssueKind.titleUnreadable => PlannerStep.title,
  PlanIssueKind.textTooLong when issue.field == PlanField.title =>
    PlannerStep.title,
  PlanIssueKind.moreTeamsThanStations ||
  PlanIssueKind.unfairRoutes => PlannerStep.people,
  PlanIssueKind.overTimeLimit || PlanIssueKind.longTour => PlannerStep.duration,
  PlanIssueKind.noEstimate || PlanIssueKind.questionMissing => PlannerStep.own,
  PlanIssueKind.correctChoiceMissing ||
  PlanIssueKind.choiceMissing ||
  PlanIssueKind.choiceRepeated ||
  PlanIssueKind.numberMissing ||
  PlanIssueKind.numberOutOfRange ||
  PlanIssueKind.toleranceMissing ||
  PlanIssueKind.answerMissing => PlannerStep.solution,
  PlanIssueKind.placeNameMissing => PlannerStep.spotName,
  _ => issue.station == null ? PlannerStep.stations : PlannerStep.station,
};
