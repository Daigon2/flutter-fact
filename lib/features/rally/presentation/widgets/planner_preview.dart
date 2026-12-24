/// „So sehen es die Teams“ (R15): dieselben Karten wie beim Spielen, gefüllt
/// aus dem Plan. Was richtig ist, kommt darin nicht vor.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/guess_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_stations.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:flutter/material.dart';

/// Station [no] aus [plan], wie ein Team sie nach der Ankunft vor sich hat.
RoundStation previewStation(
  int no,
  RallyPlan plan,
  StationFacts facts,
  AppStrings strings,
) {
  final PlanStation station = plan.stations[no - 1];
  final StationFact? fact = switch (station.place) {
    FactPlace(:final int factId) => facts(factId),
    OwnPlace() => null,
  };
  final RoundQuestion? question = switch (station.question) {
    null => null,
    final OwnQuestion own => RoundQuestion(
      text: own.question,
      hasHint: own.hint.isNotEmpty,
      isOwn: true,
      isEstimate: own.solution is EstimateSolution,
      type: own.solution is NumberSolution ? RoundQuestion.numberType : null,
      choices: switch (own.solution) {
        // Beim Spielen mischt der Server. Nach dem Alphabet verrät die
        // Vorschau nicht, welche zuerst getippt wurde.
        ChoiceSolution(:final List<String> choices) => <RoundChoice>[
          for (final (int i, String choice) in (<String>[
            ...choices,
          ]..sort()).indexed)
            if (choice.isNotEmpty) RoundChoice(id: '$i', label: choice),
        ],
        _ => const <RoundChoice>[],
      },
    ),
    FactQuestion(:final String puzzleId) => switch (fact?.puzzle(puzzleId)) {
      null => null,
      final StationPuzzle puzzle => RoundQuestion(
        text: puzzle.question,
        hasHint: puzzle.hint != null,
      ),
    },
  };
  return RoundStation(
    no: no,
    place: stationName(station, facts, strings),
    point: pointOfPlace(station.place, facts) ?? plan.start.point,
    state: question == null ? StationState.visited : StationState.open,
    factId: fact?.factId,
    question: question,
    text: station.text,
  );
}

/// Die Vorschau einer Station.
class StationPreview extends StatelessWidget {
  /// Erzeugt sie.
  const StationPreview({
    required this.no,
    required this.plan,
    required this.facts,
    required this.strings,
    required this.answerInput,
    super.key,
  });

  /// Die wievielte.
  final int no;

  /// Der Plan.
  final RallyPlan plan;

  /// Seine Fakten.
  final StationFacts facts;

  /// Die Texte.
  final AppStrings strings;

  /// Das Eingabefeld, dasselbe wie beim Spielen.
  final Widget Function(AnswerField field) answerInput;

  @override
  Widget build(BuildContext context) {
    final RoundStation station = previewStation(no, plan, facts, strings);
    final RoundQuestion? question = station.question;
    final String note = plan.stations[no - 1].playerNote;
    final DateTime now = DateTime.utc(2027);
    final RoundSnapshot round = RoundSnapshot(
      id: const RoundId('preview'),
      version: 0,
      serverNow: now,
      state: RoundState.running,
      cityId: plan.cityId,
      startPoint: plan.start.point,
      limit: null,
      teamCount: plan.settings.teamCount,
      stationCount: plan.stations.length,
      createdAt: now,
      members: const <RoundMember>[],
      stations: <RoundStation>[
        for (int each = 1; each <= plan.stations.length; each++)
          each == no ? station : previewStation(each, plan, facts, strings),
      ],
      planned: PlannedRound(
        settings: RoundSettings(
          title: plan.title,
          teamCount: plan.settings.teamCount,
        ),
        place: plan.start.name,
        cityOffset: Duration.zero,
      ),
    );
    final AnswerField field = AnswerField(
      station: station,
      draft: '',
      enabled: true,
      onChanged: (_) {},
      onSubmitted: () {},
    );
    void nothing() {}
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        QuestionNote(strings.text('rally.preview.body')),
        // Zum Ansehen, nicht zum Spielen.
        ExcludeFocus(
          child: IgnorePointer(
            child: question == null
                ? VisitCard(
                    round: round,
                    station: station,
                    nextLabel: strings.text('rally.play.r.next'),
                    onNext: nothing,
                  )
                : QuestionCard(
                    round: round,
                    station: station,
                    isSecondTry: false,
                    isSending: false,
                    hintNeedsNet: false,
                    canSend: true,
                    input: question.isEstimate || question.isNumber
                        ? GuessField(field: field, strings: strings)
                        : question.isOwn
                        ? answerInput(field)
                        // Wie man ein Rätsel von FACT löst, kennt der Planer
                        // nicht. Das verrät manchmal schon etwas.
                        : PlayText(strings.text('rally.preview.fact')),
                    onSend: nothing,
                    onHint: nothing,
                    onSkip: nothing,
                  ),
          ),
        ),
        if (note.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          QuestionNote(strings.text('rally.preview.after')),
          StationNote(note, strings: strings),
        ],
      ],
    );
  }
}
