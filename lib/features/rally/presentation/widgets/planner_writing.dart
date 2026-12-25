/// Eigenes an einer Station (R15): die Frage in drei kurzen Schritten, ein
/// Text, eine Nachricht, der Name eines Orts.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/typed_number.dart';
import 'package:fact_app/features/rally/presentation/question_ideas.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_field.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Zeichen zu einer Art zu antworten.
AppSymbol answerKindSymbol(AnswerKind kind) => switch (kind) {
  AnswerKind.choice => PlaySymbols.tapFinger,
  AnswerKind.text => BookSymbols.pencil,
  AnswerKind.number => PlaySymbols.abacus,
  AnswerKind.estimate => AppSymbols.target,
};

/// „Was willst du wissen?“
class OwnQuestionStep extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const OwnQuestionStep({
    required this.plan,
    required this.question,
    required this.strings,
    super.key,
  });

  /// Das Feld.
  static const Key fieldKey = Key('own-question');

  /// Vorschlag Nummer [i].
  static Key ideaKey(int i) => Key('own-idea-$i');

  /// Der Plan, wegen des Anlasses.
  final RallyPlan plan;

  /// Was schon dasteht.
  final OwnQuestion? question;

  /// Die Texte.
  final AppStrings strings;

  @override
  ConsumerState<OwnQuestionStep> createState() => _OwnQuestionStepState();
}

class _OwnQuestionStepState extends ConsumerState<OwnQuestionStep> {
  /// Mit jedem Vorschlag ein frisches Feld, das ihn enthält.
  int _taken = 0;

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = widget.strings;
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PlannerField(
          key: ValueKey<int>(_taken),
          fieldKey: OwnQuestionStep.fieldKey,
          label: strings.text('rally.own.question.field'),
          initial: widget.question?.question ?? '',
          most: PlanRules.maxQuestion,
          lines: 4,
          strings: strings,
          onChanged: planner.writeQuestion,
        ),
        // Wer schon schreibt, braucht keinen Anfang mehr.
        if (widget.question?.question.isEmpty ?? true) ...<Widget>[
          QuestionNote(strings.text('rally.own.idea.title')),
          for (final (int i, QuestionIdea idea) in ideasFor(
            widget.plan.occasion,
            strings,
            first: planner.wishedKind,
          ).indexed)
            StepChoice(
              key: OwnQuestionStep.ideaKey(i),
              leading: InkSymbol(answerKindSymbol(idea.kind)),
              title: idea.text,
              onTap: () {
                planner.writeQuestion(idea.text, kind: idea.kind);
                setState(() => _taken++);
              },
            ),
        ] else
          QuestionNote(strings.text('rally.own.care')),
      ],
    );
  }
}

/// „Wie antworten die Teams?“
class AnswerKindStep extends ConsumerWidget {
  /// Erzeugt den Schritt.
  const AnswerKindStep({
    required this.question,
    required this.strings,
    super.key,
  });

  /// Eine Art.
  static Key keyOf(AnswerKind kind) => Key('own-kind-${kind.name}');

  /// Die Frage.
  final OwnQuestion question;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      _Asked(question.question),
      for (final AnswerKind kind in AnswerKind.values)
        StepChoice(
          key: keyOf(kind),
          leading: InkSymbol(answerKindSymbol(kind)),
          title: strings.text('rally.own.kind.${kind.name}'),
          detail: strings.text('rally.own.kind.${kind.name}Body'),
          isChosen: question.kind == kind,
          onTap: () => ref.read(rallyPlannerProvider.notifier).chooseKind(kind),
        ),
    ],
  );
}

/// Die Frage noch einmal, über dem, was zu ihr gehört.
class _Asked extends StatelessWidget {
  const _Asked(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: WholeWordText(text, style: roundText(context.factColors, size: 15)),
  );
}

/// „Was ist richtig?“
class SolutionStep extends ConsumerStatefulWidget {
  /// Erzeugt den Schritt.
  const SolutionStep({
    required this.question,
    required this.problem,
    required this.strings,
    super.key,
  });

  /// Antwort Nummer [i], die richtige ist 0. Bei einer Zahl ist 1 der
  /// Spielraum.
  static Key fieldKey(int i) => Key('own-answer-$i');

  /// „Noch eine Antwort“ oder „Andere Schreibweise“.
  static const Key moreKey = Key('own-answer-more');

  /// Die Frage samt dem, was schon als Lösung dasteht.
  final OwnQuestion question;

  /// Was an der Lösung nicht stimmt.
  final String? problem;

  /// Die Texte.
  final AppStrings strings;

  @override
  ConsumerState<SolutionStep> createState() => _SolutionStepState();
}

class _SolutionStepState extends ConsumerState<SolutionStep> {
  /// Was in den Feldern steht, auch was noch keine Lösung ist.
  late List<String> _texts = _initial();

  /// Das Feld, in dem zuletzt jemand schrieb. Dort steht, was nicht stimmt:
  /// Ganz unten läge es hinter der Tastatur.
  int _edited = 0;

  AppStrings get _strings => widget.strings;

  List<String> _initial() {
    final OwnSolution solution = widget.question.solution;
    String number(PlanNumber? value) =>
        value == null ? '' : planNumberText(value, _strings.language);
    List<String> padded(int least) => <String>[
      ...solution.answers,
      for (int i = solution.answers.length; i < least; i++) '',
    ];
    return switch (solution) {
      ChoiceSolution() => padded(3),
      TextSolution() => padded(1),
      NumberSolution(:final PlanNumber? tolerance) => <String>[
        number(solution.number),
        number(tolerance),
      ],
      EstimateSolution() => <String>[number(solution.number)],
    };
  }

  PlanNumber? _numberAt(int i) => readGuess(_texts[i], _strings.language.code);

  /// Steht in Feld [i] etwas, das keine Zahl ist?
  bool _isUnreadable(int i) => !isHalfNumber(_texts[i]) && _numberAt(i) == null;

  void _write(int i, String text) {
    setState(() {
      _texts[i] = text;
      _edited = i;
    });
    final List<String> others = <String>[
      for (final String each in _texts.skip(1))
        if (each.trim().isNotEmpty) each.trim(),
    ];
    final String right = _texts.first.trim();
    ref.read(rallyPlannerProvider.notifier).writeSolution(switch (widget
        .question
        .solution) {
      ChoiceSolution() => ChoiceSolution(<String>[
        right,
        ...others,
        if (others.isEmpty) '',
      ], correct: 0),
      TextSolution() => TextSolution(<String>[
        if (right.isNotEmpty || others.isEmpty) right,
        ...others,
      ]),
      NumberSolution() => NumberSolution(_numberAt(0), tolerance: _numberAt(1)),
      EstimateSolution() => EstimateSolution(_numberAt(0)),
    });
  }

  String _labelOf(AnswerKind kind, int i) => _strings.text(switch (kind) {
    AnswerKind.choice when i == 0 => 'rally.own.answer.right',
    AnswerKind.choice when i == 1 => 'rally.own.answer.wrong',
    AnswerKind.choice => 'rally.own.answer.wrongToo',
    AnswerKind.text when i == 0 => 'rally.own.answer.right',
    AnswerKind.text => 'rally.own.answer.spelling',
    AnswerKind.number when i == 0 => 'rally.own.answer.number',
    AnswerKind.number => 'rally.own.answer.range',
    AnswerKind.estimate => 'rally.own.answer.value',
  });

  @override
  Widget build(BuildContext context) {
    final AnswerKind kind = widget.question.kind!;
    final bool isNumber =
        kind == AnswerKind.number || kind == AnswerKind.estimate;
    final int most = switch (kind) {
      AnswerKind.choice => PlanRules.maxChoices,
      AnswerKind.text => PlanRules.maxAcceptedTexts,
      AnswerKind.number || AnswerKind.estimate => 0,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Asked(widget.question.question),
        for (final (int i, String text) in _texts.indexed)
          PlannerField(
            key: ValueKey<(AnswerKind, int)>((kind, i)),
            fieldKey: SolutionStep.fieldKey(i),
            label: _labelOf(kind, i),
            hint: kind == AnswerKind.number && i == 1 ? '0' : null,
            initial: text,
            most: isNumber ? 20 : PlanRules.maxAnswer,
            isNumber: isNumber,
            problem: isNumber && _isUnreadable(i)
                ? _strings.text('rally.guess.unreadable')
                : i == _edited
                ? widget.problem
                : null,
            strings: _strings,
            onChanged: (String text) => _write(i, text),
          ),
        if (_texts.length < most)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: RoundQuietButton(
                key: SolutionStep.moreKey,
                label: _strings.text(
                  kind == AnswerKind.choice
                      ? 'rally.own.answer.more'
                      : 'rally.own.answer.moreSpelling',
                ),
                onPressed: () =>
                    setState(() => _texts = <String>[..._texts, '']),
              ),
            ),
          ),
        QuestionNote(
          <String>[
            _strings.text('rally.own.answer.${kind.name}Body'),
            _strings.text('rally.own.coins'),
          ].join(' '),
        ),
      ],
    );
  }
}

/// Hinweis und Auflösung, beides freiwillig.
class TipStep extends ConsumerWidget {
  /// Erzeugt den Schritt.
  const TipStep({required this.question, required this.strings, super.key});

  /// Der Hinweis.
  static const Key hintKey = Key('own-hint');

  /// Die Auflösung.
  static const Key explanationKey = Key('own-explanation');

  /// Die Frage.
  final OwnQuestion question;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Asked(question.question),
        // Bei einer Schätzung gibt es keinen, sie hat nur einen Versuch.
        if (question.kind != AnswerKind.estimate) ...<Widget>[
          PlannerField(
            fieldKey: hintKey,
            label: strings.text('rally.own.tip.hint'),
            initial: question.hint,
            most: PlanRules.maxHint,
            lines: 3,
            strings: strings,
            onChanged: (String text) => planner.writeTip(hint: text),
          ),
          QuestionNote(strings.text('rally.own.tip.hintBody')),
        ],
        PlannerField(
          fieldKey: explanationKey,
          label: strings.text('rally.own.tip.explanation'),
          initial: question.explanation,
          most: PlanRules.maxExplanation,
          lines: 5,
          strings: strings,
          onChanged: (String text) => planner.writeTip(explanation: text),
        ),
        QuestionNote(strings.text('rally.own.tip.explanationBody')),
      ],
    );
  }
}

/// Ein Feld und ein Satz dazu: der Text, die Nachricht, der Name eines Orts.
class OneTextStep extends StatelessWidget {
  /// Erzeugt den Schritt.
  const OneTextStep({
    required this.label,
    required this.about,
    required this.initial,
    required this.most,
    required this.strings,
    required this.onChanged,
    this.lines = 6,
    super.key,
  });

  /// Das Feld.
  static const Key fieldKey = Key('own-text');

  /// Was hineingehört.
  final String label;

  /// Was damit geschieht.
  final String about;

  /// Was schon dasteht.
  final String initial;

  /// So viele Zeichen.
  final int most;

  /// So viele Zeilen.
  final int lines;

  /// Die Texte.
  final AppStrings strings;

  /// Meldet jede Änderung.
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      PlannerField(
        fieldKey: fieldKey,
        label: label,
        initial: initial,
        most: most,
        lines: lines,
        strings: strings,
        onChanged: onChanged,
      ),
      QuestionNote(about),
    ],
  );
}
