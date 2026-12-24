/// Alles, was der Planer zu einer einzelnen Station fragt (R15): Titel, Inhalt
/// und Knopf je Schritt. Die Seite reicht nur durch.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_preview.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_writing.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:flutter/material.dart';

/// Schreibt dieser Schritt etwas an eine Station, oder zeigt er es?
bool isStationWriting(PlannerStep step) => switch (step) {
  PlannerStep.spotName ||
  PlannerStep.own ||
  PlannerStep.answer ||
  PlannerStep.solution ||
  PlannerStep.tip ||
  PlannerStep.words ||
  PlannerStep.note ||
  PlannerStep.preview => true,
  _ => false,
};

/// Die Überschrift.
String stationWritingTitle(PlannerStep step, AppStrings strings) =>
    strings.text(switch (step) {
      PlannerStep.spotName => 'rally.own.spot.title',
      PlannerStep.own => 'rally.own.question.title',
      PlannerStep.answer => 'rally.own.kind.title',
      PlannerStep.solution => 'rally.own.answer.title',
      PlannerStep.tip => 'rally.own.tip.title',
      PlannerStep.words => 'rally.own.words.title',
      PlannerStep.note => 'rally.own.message.title',
      _ => 'rally.preview.title',
    });

/// Was an der Lösung von Station [no] noch fehlt oder nicht stimmt.
Iterable<PlanIssue> _open(RallyPlanCheck check, int no) => check.issues
    .where((PlanIssue issue) => issue.station == no)
    .where(
      (PlanIssue issue) => switch (issue.kind) {
        PlanIssueKind.questionMissing ||
        PlanIssueKind.correctChoiceMissing ||
        PlanIssueKind.choiceMissing ||
        PlanIssueKind.tooManyChoices ||
        PlanIssueKind.choiceRepeated ||
        PlanIssueKind.numberMissing ||
        PlanIssueKind.numberOutOfRange ||
        PlanIssueKind.answerMissing ||
        PlanIssueKind.tooManyAnswers => true,
        _ => false,
      },
    );

/// Der Inhalt.
class StationWriting extends StatelessWidget {
  /// Erzeugt ihn.
  const StationWriting({
    required this.step,
    required this.no,
    required this.plan,
    required this.facts,
    required this.check,
    required this.planner,
    required this.strings,
    required this.answerInput,
    super.key,
  });

  /// Welcher Schritt, siehe [isStationWriting].
  final PlannerStep step;

  /// An welcher Station.
  final int no;

  /// Der Plan.
  final RallyPlan plan;

  /// Seine Fakten.
  final StationFacts facts;

  /// Was an ihm auffällt.
  final RallyPlanCheck check;

  /// Der Ablauf.
  final RallyPlannerNotifier planner;

  /// Die Texte.
  final AppStrings strings;

  /// Das Eingabefeld beim Spielen, für die Vorschau.
  final Widget Function(AnswerField field) answerInput;

  @override
  Widget build(BuildContext context) {
    final PlanStation station = plan.stations[no - 1];
    final OwnQuestion? own = switch (station.question) {
      final OwnQuestion own => own,
      _ => null,
    };
    return switch (step) {
      PlannerStep.own => OwnQuestionStep(
        plan: plan,
        question: own,
        strings: strings,
      ),
      PlannerStep.answer when own != null => AnswerKindStep(
        question: own,
        strings: strings,
      ),
      PlannerStep.solution when own?.kind != null => SolutionStep(
        key: ValueKey<AnswerKind>(own!.kind!),
        question: own,
        // Dass noch etwas fehlt, sieht man den leeren Feldern an.
        problem: _open(check, no)
            .where(
              (PlanIssue issue) =>
                  issue.kind == PlanIssueKind.choiceRepeated ||
                  issue.kind == PlanIssueKind.numberOutOfRange,
            )
            .map((PlanIssue issue) => planIssueText(issue, plan, strings))
            .firstOrNull,
        strings: strings,
      ),
      PlannerStep.tip when own != null => TipStep(
        question: own,
        strings: strings,
      ),
      PlannerStep.words => OneTextStep(
        label: strings.text('rally.own.words.field'),
        about: strings.text(
          station.question == null
              ? 'rally.own.words.body'
              : 'rally.own.words.bodyToo',
        ),
        initial: station.text,
        most: PlanRules.maxText,
        strings: strings,
        onChanged: planner.writeWords,
      ),
      PlannerStep.note => OneTextStep(
        label: strings.text('rally.own.message.field'),
        about: strings.text('rally.own.message.body'),
        initial: station.playerNote,
        most: PlanRules.maxPlayerNote,
        strings: strings,
        onChanged: planner.writeNote,
      ),
      PlannerStep.spotName => OneTextStep(
        label: strings.text('rally.own.spot.field'),
        about: strings.text('rally.own.spot.body'),
        initial: switch (station.place) {
          OwnPlace(:final String name) => name,
          FactPlace() => '',
        },
        most: PlanRules.maxPlaceName,
        lines: 2,
        strings: strings,
        onChanged: planner.renameSpot,
      ),
      _ => StationPreview(
        no: no,
        plan: plan,
        facts: facts,
        strings: strings,
        answerInput: answerInput,
      ),
    };
  }
}

/// Der Knopf darunter, `null`, wo eine Antwort schon weiterführt.
Widget? stationWritingAction(
  PlannerStep step, {
  required Key key,
  required int no,
  required RallyPlan plan,
  required RallyPlanCheck check,
  required RallyPlannerNotifier planner,
  required AppStrings strings,
}) {
  final PlanQuestion? question = plan.stations[no - 1].question;
  final bool isAsked =
      question is OwnQuestion && question.question.trim().isNotEmpty;
  void done() => planner.showStation(no);
  final (String label, VoidCallback? onPressed)? button = switch (step) {
    PlannerStep.own => ('rally.meet.next', isAsked ? planner.toSolution : null),
    PlannerStep.answer => null,
    PlannerStep.solution => (
      'rally.own.take',
      _open(check, no).isEmpty ? done : null,
    ),
    _ => ('rally.meet.done', done),
  };
  return button == null
      ? null
      : PrimaryButton(
          key: key,
          label: strings.text(button.$1),
          onPressed: button.$2,
        );
}
