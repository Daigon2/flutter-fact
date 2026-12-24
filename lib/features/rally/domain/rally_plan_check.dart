/// Was an einem Rallyeplan fehlt oder auffällt (`nv1-rallye-faelle.md` 2.6).
library;

import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';

/// Wie ernst eine Meldung ist.
enum PlanIssueLevel {
  /// So lässt sich keine Runde anlegen. Speichern geht trotzdem.
  error,

  /// Geht, ist aber wahrscheinlich nicht gewollt.
  warning,

  /// Gut zu wissen.
  info,
}

/// Was auffällt.
enum PlanIssueKind {
  /// Der Titel fehlt.
  titleMissing(PlanIssueLevel.error),

  /// Der Titel hat keinen Buchstaben oder unsichtbare Zeichen. Verbotene Wörter
  /// kennt nur der Server, er prüft sie beim Anlegen der Runde.
  titleUnreadable(PlanIssueLevel.error),

  /// Ein Text ist zu lang, [PlanIssue.field] sagt welcher.
  textTooLong(PlanIssueLevel.error, isOverLimit: true),

  /// Der Plan hat keine Station.
  noStations(PlanIssueLevel.error),

  /// Weniger als [PlanRules.fewStations].
  fewStations(PlanIssueLevel.warning),

  /// Mehr als [PlanRules.maxStations].
  tooManyStations(PlanIssueLevel.error, isOverLimit: true),

  /// Den Fakt gibt es nicht mehr. Die Station braucht einen anderen Ort, siehe
  /// `replacementsFor`.
  factGone(PlanIssueLevel.error),

  /// Das Rätsel gibt es nicht mehr, den Fakt schon. Ersatz sind seine übrigen
  /// Rätsel (`StationFact.choosable`) oder eine eigene Frage.
  puzzleGone(PlanIssueLevel.error),

  /// Das Rätsel fehlt in einer Sprache der App.
  puzzleNotTranslated(PlanIssueLevel.error),

  /// Das Rätsel taugt nicht für eine Runde, etwa eine Schätzfrage von FACT.
  puzzleNotForRounds(PlanIssueLevel.error),

  /// Dasselbe Rätsel steht schon an [PlanIssue.otherStation].
  puzzleRepeated(PlanIssueLevel.error),

  /// Die eigene Frage ist leer.
  questionMissing(PlanIssueLevel.error),

  /// Bei einer Auswahl ist keine Antwort als richtig markiert.
  correctChoiceMissing(PlanIssueLevel.error),

  /// Eine Auswahl hat weniger als zwei Antworten oder eine leere.
  choiceMissing(PlanIssueLevel.error),

  /// Mehr als [PlanRules.maxChoices].
  tooManyChoices(PlanIssueLevel.error, isOverLimit: true),

  /// Zwei Antworten einer Auswahl lauten gleich.
  choiceRepeated(PlanIssueLevel.error),

  /// Die richtige Zahl fehlt.
  numberMissing(PlanIssueLevel.error),

  /// Die Zahl ist zu groß oder der Spielraum negativ.
  numberOutOfRange(PlanIssueLevel.error, isOverLimit: true),

  /// Es gilt keine Antwort als richtig.
  answerMissing(PlanIssueLevel.error),

  /// Mehr als [PlanRules.maxAcceptedTexts] Schreibweisen.
  tooManyAnswers(PlanIssueLevel.error, isOverLimit: true),

  /// Hier gibt es weder eine Frage noch einen Text.
  nothingToDo(PlanIssueLevel.warning),

  /// Ein eigener Ort ohne Namen.
  placeNameMissing(PlanIssueLevel.warning),

  /// Näher als [PlanRules.tooCloseMeters] an [PlanIssue.otherStation].
  tooClose(PlanIssueLevel.warning),

  /// Die Frage klingt nach Eintritt oder einem Aufstieg.
  mayNeedEntry(PlanIssueLevel.warning),

  /// Eine große Zahl muss genau stimmen.
  toleranceMissing(PlanIssueLevel.warning),

  /// Ohne Schätzfrage gibt es im Finale nichts aufzudecken.
  noEstimate(PlanIssueLevel.warning),

  /// Einige Teams laufen dieselbe Reihenfolge.
  moreTeamsThanStations(PlanIssueLevel.warning),

  /// Bei dieser Zahl von Teams laufen manche viel weiter.
  /// [PlanIssue.teamCounts] nennt alle, für die das gilt.
  unfairRoutes(PlanIssueLevel.warning),

  /// Hier passt es, bei [PlanIssue.teamCounts] Teams nicht.
  unfairForOthers(PlanIssueLevel.info),

  /// Das langsamste Team braucht mit [PlanIssue.time] länger als das Zeitlimit.
  overTimeLimit(PlanIssueLevel.warning),

  /// Ohne Zeitlimit und länger als [PlanRules.longTour].
  longTour(PlanIssueLevel.info);

  const PlanIssueKind(this.level, {this.isOverLimit = false});

  /// Wie ernst.
  final PlanIssueLevel level;

  /// Geht über eine Grenze, die auch der Server zieht. So ein Plan lässt sich
  /// nicht einmal speichern; die Eingabefelder lassen ihn nicht entstehen.
  final bool isOverLimit;
}

/// Ein Feld im Editor.
enum PlanField {
  /// Der Titel.
  title,

  /// Der Name des Treffpunkts.
  start,

  /// Der Name des Ziels.
  finish,

  /// Der Name der Station.
  placeName,

  /// Der Text an der Station.
  text,

  /// Die Nachricht nach der Antwort.
  playerNote,

  /// Die eigene Frage.
  question,

  /// Ihr Hinweis.
  hint,

  /// Ihre Auflösung.
  explanation,

  /// Eine Antwort, zum Auswählen oder Eintippen.
  answer,
}

/// Eine Meldung des Editors.
final class PlanIssue {
  /// Erzeugt eine Meldung.
  const PlanIssue(
    this.kind, {
    this.station,
    this.field,
    this.otherStation,
    this.teamCounts = const <int>[],
    this.time,
  });

  /// Was auffällt.
  final PlanIssueKind kind;

  /// An welcher Station, ab 1. `null` betrifft den ganzen Plan.
  final int? station;

  /// In welchem Feld, bei [PlanIssueKind.textTooLong].
  final PlanField? field;

  /// Die Station davor, mit der diese sich beißt.
  final int? otherStation;

  /// Zahlen von Teams.
  final List<int> teamCounts;

  /// Eine geschätzte Dauer.
  final Duration? time;

  Object get _content =>
      (kind, station, field, otherStation, teamCounts.join(','), time);

  @override
  bool operator ==(Object other) =>
      other is PlanIssue && other._content == _content;

  @override
  int get hashCode => _content.hashCode;

  @override
  String toString() => 'PlanIssue$_content';
}

/// Prüft einen Plan. Rein, also bei jeder Änderung neu.
final class RallyPlanCheck {
  /// Prüft [plan] gegen die Fakten von heute.
  RallyPlanCheck(RallyPlan plan, StationFacts facts)
    : issues = List<PlanIssue>.unmodifiable(<PlanIssue>[
        ..._ofPlan(plan),
        ..._ofStations(plan, facts),
        if (plan.stations.isNotEmpty) ..._ofRoute(plan, facts),
      ]);

  /// Alle Meldungen: erst der Plan, dann Station für Station, dann der Weg.
  final List<PlanIssue> issues;

  /// Lässt sich daraus eine Runde anlegen?
  bool get isPlayable =>
      issues.every((PlanIssue i) => i.kind.level != PlanIssueLevel.error);

  /// Lässt er sich speichern?
  bool get isSavable => issues.every((PlanIssue i) => !i.kind.isOverLimit);
}

Iterable<PlanIssue> _ofPlan(RallyPlan plan) sync* {
  if (_isLonger(plan.title, PlanRules.maxTitle)) {
    yield const PlanIssue(PlanIssueKind.textTooLong, field: PlanField.title);
  } else {
    switch (RoundName.problemOf(plan.title, maxLength: PlanRules.maxTitle)) {
      case null || RoundNameProblem.tooLong:
        break;
      case RoundNameProblem.empty:
        yield const PlanIssue(PlanIssueKind.titleMissing);
      case RoundNameProblem.noLetterOrDigit || RoundNameProblem.hiddenCharacter:
        yield const PlanIssue(PlanIssueKind.titleUnreadable);
    }
  }
  if (_isLonger(plan.start.name, PlanRules.maxPlaceName)) {
    yield const PlanIssue(PlanIssueKind.textTooLong, field: PlanField.start);
  }
  if (_isLonger(plan.finish?.name ?? '', PlanRules.maxPlaceName)) {
    yield const PlanIssue(PlanIssueKind.textTooLong, field: PlanField.finish);
  }
  final int count = plan.stations.length;
  if (count == 0) {
    yield const PlanIssue(PlanIssueKind.noStations);
  } else if (count < PlanRules.fewStations) {
    yield const PlanIssue(PlanIssueKind.fewStations);
  } else if (count > PlanRules.maxStations) {
    yield const PlanIssue(PlanIssueKind.tooManyStations);
  }
}

Iterable<PlanIssue> _ofStations(RallyPlan plan, StationFacts facts) sync* {
  final Map<String, int> stationOfPuzzle = <String, int>{};
  final List<RoundPoint?> points = <RoundPoint?>[];
  for (final (int i, PlanStation station) in plan.stations.indexed) {
    final int no = i + 1;
    PlanIssue issue(PlanIssueKind kind) => PlanIssue(kind, station: no);
    PlanIssue tooLong(PlanField field) =>
        PlanIssue(PlanIssueKind.textTooLong, station: no, field: field);

    final StationFact? fact = switch (station.place) {
      FactPlace(:final int factId) => facts(factId),
      OwnPlace() => null,
    };
    final bool isFactGone =
        station.place is FactPlace && (fact == null || fact.isArchived);
    if (isFactGone) {
      yield issue(PlanIssueKind.factGone);
    }
    if (station.place case OwnPlace(:final String name)) {
      if (name.trim().isEmpty) {
        yield issue(PlanIssueKind.placeNameMissing);
      } else if (_isLonger(name, PlanRules.maxPlaceName)) {
        yield tooLong(PlanField.placeName);
      }
    }
    if (_isLonger(station.text, PlanRules.maxText)) {
      yield tooLong(PlanField.text);
    }
    if (_isLonger(station.playerNote, PlanRules.maxPlayerNote)) {
      yield tooLong(PlanField.playerNote);
    }

    switch (station.question) {
      case null:
        if (station.text.trim().isEmpty) {
          yield issue(PlanIssueKind.nothingToDo);
        }
      case FactQuestion(:final String puzzleId):
        final int? other = stationOfPuzzle[puzzleId];
        if (other != null) {
          yield PlanIssue(
            PlanIssueKind.puzzleRepeated,
            station: no,
            otherStation: other,
          );
        }
        stationOfPuzzle[puzzleId] ??= no;
        // Ist schon der Fakt weg, hilft ein anderes Rätsel nicht.
        if (!isFactGone) {
          final StationPuzzle? puzzle = fact?.puzzle(puzzleId);
          final PlanIssueKind? problem = _problemOf(puzzle);
          if (problem != null) {
            yield issue(problem);
          } else if (mayNeedEntry(puzzle!)) {
            yield issue(PlanIssueKind.mayNeedEntry);
          }
        }
      case final OwnQuestion question:
        if (question.question.trim().isEmpty) {
          yield issue(PlanIssueKind.questionMissing);
        }
        if (_isLonger(question.question, PlanRules.maxQuestion)) {
          yield tooLong(PlanField.question);
        }
        if (_isLonger(question.hint, PlanRules.maxHint)) {
          yield tooLong(PlanField.hint);
        }
        if (_isLonger(question.explanation, PlanRules.maxExplanation)) {
          yield tooLong(PlanField.explanation);
        }
        yield* _ofSolution(question.solution).map(
          (PlanIssueKind kind) => kind == PlanIssueKind.textTooLong
              ? tooLong(PlanField.answer)
              : issue(kind),
        );
        if (_soundsLikeEntry(question.question, question.hint)) {
          yield issue(PlanIssueKind.mayNeedEntry);
        }
        if (_needsTolerance(question)) {
          yield issue(PlanIssueKind.toleranceMissing);
        }
    }

    final RoundPoint? point = pointOfPlace(station.place, facts);
    final int near = point == null
        ? -1
        : points.indexWhere(
            (RoundPoint? other) =>
                other != null &&
                other.metersTo(point) < PlanRules.tooCloseMeters,
          );
    if (near >= 0) {
      yield PlanIssue(
        PlanIssueKind.tooClose,
        station: no,
        otherStation: near + 1,
      );
    }
    points.add(point);
  }
}

PlanIssueKind? _problemOf(StationPuzzle? puzzle) => switch (puzzle?.fit) {
  null => PlanIssueKind.puzzleGone,
  PuzzleFit.good => null,
  PuzzleFit.missingLanguage => PlanIssueKind.puzzleNotTranslated,
  PuzzleFit.notForRounds => PlanIssueKind.puzzleNotForRounds,
};

Iterable<PlanIssueKind> _ofSolution(OwnSolution solution) sync* {
  switch (solution) {
    case TextSolution(:final List<String> accepted):
      if (!accepted.any((String text) => text.contains(_letterOrDigit))) {
        yield PlanIssueKind.answerMissing;
      }
      if (accepted.length > PlanRules.maxAcceptedTexts) {
        yield PlanIssueKind.tooManyAnswers;
      }
      if (accepted.any(_isAnswerTooLong)) {
        yield PlanIssueKind.textTooLong;
      }
    case ChoiceSolution(:final List<String> choices, :final int? correct):
      if (correct == null || correct < 0 || correct >= choices.length) {
        yield PlanIssueKind.correctChoiceMissing;
      }
      final List<String> written = <String>[
        for (final String choice in choices)
          if (choice.trim().isNotEmpty) RoundName.clean(choice).toLowerCase(),
      ];
      if (written.length < choices.length ||
          choices.length < PlanRules.minChoices) {
        yield PlanIssueKind.choiceMissing;
      }
      if (choices.length > PlanRules.maxChoices) {
        yield PlanIssueKind.tooManyChoices;
      }
      if (written.toSet().length < written.length) {
        yield PlanIssueKind.choiceRepeated;
      }
      if (choices.any(_isAnswerTooLong)) {
        yield PlanIssueKind.textTooLong;
      }
    case NumberSolution(:final PlanNumber? value, :final PlanNumber? tolerance):
      if (value == null) {
        yield PlanIssueKind.numberMissing;
      }
      if (_isTooLarge(value) ||
          _isTooLarge(tolerance) ||
          (tolerance != null && tolerance.thousandths < 0)) {
        yield PlanIssueKind.numberOutOfRange;
      }
    case EstimateSolution(:final PlanNumber? value):
      if (value == null) {
        yield PlanIssueKind.numberMissing;
      }
      if (_isTooLarge(value)) {
        yield PlanIssueKind.numberOutOfRange;
      }
  }
}

Iterable<PlanIssue> _ofRoute(RallyPlan plan, StationFacts facts) sync* {
  if (!plan.stations.any(
    (PlanStation station) => switch (station.question) {
      OwnQuestion(solution: EstimateSolution()) => true,
      _ => false,
    },
  )) {
    yield const PlanIssue(PlanIssueKind.noEstimate);
  }
  final int teams = plan.settings.teamCount;
  if (teams > plan.stations.length) {
    yield const PlanIssue(PlanIssueKind.moreTeamsThanStations);
  }
  final PlanRoute route = PlanRoute(plan, facts);
  final List<int> unfair = route.unfairTeamCounts;
  if (unfair.isNotEmpty) {
    yield PlanIssue(
      unfair.contains(teams)
          ? PlanIssueKind.unfairRoutes
          : PlanIssueKind.unfairForOthers,
      teamCounts: unfair,
    );
  }
  final Duration? limit = plan.settings.limit;
  if (limit != null) {
    final Duration needed = route.playingTime(teams);
    if (needed > limit) {
      yield PlanIssue(PlanIssueKind.overTimeLimit, time: needed);
    }
  } else if (route.time > PlanRules.longTour) {
    yield PlanIssue(PlanIssueKind.longTour, time: route.time);
  }
}

final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

// Wörterliste des Prototyps (`rally-engine.js`, `ENTRY_HINT_RE`).
final RegExp _entry = RegExp(
  'besteig|aufstieg|im inneren|innenraum|drinnen|eintritt|ticket|krypta|gruft|'
  'museum|ausstellung|climb|inside|interior|admission|entry fee|crypt|'
  'exhibition|stufen[^.?!]{0,40}turm|turm[^.?!]{0,40}stufen|'
  'steps[^.?!]{0,40}tower|tower[^.?!]{0,40}steps',
  caseSensitive: false,
);
final RegExp _aboutYears = RegExp('jahr|year|century', caseSensitive: false);

bool _isLonger(String text, int most) => text.runes.length > most;

bool _isAnswerTooLong(String text) => _isLonger(text, PlanRules.maxAnswer);

bool _isTooLarge(PlanNumber? number) =>
    number != null && number.thousandths.abs() > PlanRules.maxThousandths;

/// Klingt [puzzle] nach Eintritt oder einem Aufstieg?
bool mayNeedEntry(StationPuzzle puzzle) =>
    _soundsLikeEntry(puzzle.question, puzzle.hint ?? '');

bool _soundsLikeEntry(String question, String hint) =>
    question.contains(_entry) || hint.contains(_entry);

/// „Wie viele Fenster?“, 128, muss niemand auf eins genau zählen. Jahreszahlen
/// schon, und bis 20 verzählt man sich selten.
bool _needsTolerance(OwnQuestion question) {
  final OwnSolution solution = question.solution;
  if (solution is! NumberSolution ||
      (solution.tolerance?.thousandths ?? 0) > 0) {
    return false;
  }
  final PlanNumber? value = solution.value;
  return value != null &&
      value.thousandths.abs() > 20 * 1000 &&
      !question.question.contains(_aboutYears) &&
      !(value.isWhole &&
          value.thousandths >= 1000 * 1000 &&
          value.thousandths <= 2100 * 1000);
}
