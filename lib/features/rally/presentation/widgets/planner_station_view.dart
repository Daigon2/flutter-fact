/// Eine Station im Planer (R14, R15): was dort steht und was sich damit machen
/// lässt.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/presentation/own_question_text.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_stations.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_writing.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Station: was dort steht und was sich mit ihr machen lässt.
class StationView extends ConsumerWidget {
  /// Erzeugt sie.
  const StationView({
    required this.no,
    required this.plan,
    required this.facts,
    required this.canUndo,
    required this.strings,
    super.key,
  });

  /// „Eigene Frage stellen“ oder „Frage ändern“.
  static const Key ownKey = Key('plan-station-own');

  /// „Hinweis und Auflösung“.
  static const Key tipKey = Key('plan-station-tip');

  /// „Keine Frage, nur ein Text“ oder „Text ändern“.
  static const Key wordsKey = Key('plan-station-words');

  /// „Wieder die Frage von FACT“.
  static const Key factKey = Key('plan-station-fact');

  /// „Nachricht für danach“.
  static const Key noteKey = Key('plan-station-note');

  /// „So sehen es die Teams“.
  static const Key previewKey = Key('plan-station-preview');

  /// „Ort umbenennen“.
  static const Key renameKey = Key('plan-station-rename');

  /// „Anderen Ort nehmen“.
  static const Key swapKey = Key('plan-station-swap');

  /// „Rückgängig“.
  static const Key undoKey = Key('plan-station-undo');

  /// „Station entfernen“.
  static const Key removeKey = Key('plan-station-remove');

  /// „Früher dran“ und „Später dran“.
  static Key moveKey({required bool isEarlier}) =>
      Key('plan-station-${isEarlier ? 'earlier' : 'later'}');

  /// Die wievielte.
  final int no;

  /// Der Plan.
  final RallyPlan plan;

  /// Seine Fakten.
  final StationFacts facts;

  /// Lässt sich etwas zurücknehmen?
  final bool canUndo;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final PlanStation station = plan.stations[no - 1];
    final OwnQuestion? own = switch (station.question) {
      final OwnQuestion own => own,
      _ => null,
    };
    final String? question = switch ((station.place, station.question)) {
      (FactPlace(:final int factId), FactQuestion(:final String puzzleId)) =>
        facts(factId)?.puzzle(puzzleId)?.question,
      _ => null,
    };
    Widget choice(
      Key key,
      AppSymbol symbol,
      String text,
      VoidCallback? onTap, {
      String detail = '',
    }) => StepChoice(
      key: key,
      leading: InkSymbol(symbol),
      title: strings.text('rally.plan.station.$text'),
      detail: detail.isEmpty ? null : detail,
      onTap: onTap,
    );
    final bool isWritten = station.question == null || station.text.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (stationIsGone(station, facts))
          RoundNotice(
            symbol: OutingSymbols.warning,
            tone: RoundTone.warning,
            text: strings.text('rally.plan.station.gone'),
          )
        else ...<Widget>[
          WholeWordText(
            stationName(station, facts, strings),
            style: roundHeading(colors, 18),
          ),
          if (question != null) ...<Widget>[
            const SizedBox(height: 10),
            RoundNotice(
              symbol: AppSymbols.questionMark,
              title: strings.text('rally.plan.station.from'),
              text: question,
            ),
            const SizedBox(height: 8),
            QuestionNote(strings.text('rally.plan.station.secret')),
          ] else ...<Widget>[
            const SizedBox(height: 10),
            _Written(station: station, strings: strings),
            const SizedBox(height: 12),
          ],
        ],
        if (canUndo) ...<Widget>[
          RoundQuietButton(
            key: undoKey,
            symbol: BookSymbols.replay,
            label: strings.text('rally.plan.undo'),
            onPressed: planner.undo,
          ),
          const SizedBox(height: 10),
        ],
        choice(
          ownKey,
          BookSymbols.pencil,
          own == null ? 'own' : 'ownChange',
          () => planner.write(PlannerStep.own),
        ),
        if (own != null)
          choice(
            tipKey,
            AppSymbols.lightBulb,
            own.kind == AnswerKind.estimate ? 'explanation' : 'tip',
            () => planner.write(PlannerStep.tip),
            detail: own.hint.isNotEmpty ? own.hint : own.explanation,
          ),
        choice(
          wordsKey,
          BookSymbols.document,
          isWritten ? 'words' : 'wordsOnly',
          isWritten
              ? () => planner.write(PlannerStep.words)
              : planner.dropQuestion,
        ),
        if (station.question is! FactQuestion && planner.hasFactQuestion)
          choice(
            factKey,
            AppSymbols.questionMark,
            'fact',
            planner.takeFactQuestion,
          ),
        choice(
          noteKey,
          BookSymbols.envelope,
          'note',
          () => planner.write(PlannerStep.note),
          detail: station.playerNote.isEmpty
              ? strings.text('rally.plan.station.noteBody')
              : station.playerNote,
        ),
        choice(
          previewKey,
          AppSymbols.eye,
          'preview',
          () => planner.write(PlannerStep.preview),
        ),
        const SizedBox(height: 10),
        QuestionNote(strings.text('rally.plan.station.placeTitle')),
        choice(
          swapKey,
          AppSymbols.pin,
          'swap',
          () => planner.show(PlannerStep.swap),
        ),
        if (station.place is OwnPlace)
          choice(
            renameKey,
            BookSymbols.nameTag,
            'rename',
            () => planner.write(PlannerStep.spotName),
          ),
        choice(
          moveKey(isEarlier: true),
          TextSymbols.chevronUp,
          'earlier',
          no > 1 ? () => planner.moveStation(no, isEarlier: true) : null,
        ),
        choice(
          moveKey(isEarlier: false),
          TextSymbols.chevronDown,
          'later',
          no < plan.stations.length
              ? () => planner.moveStation(no, isEarlier: false)
              : null,
        ),
        choice(
          removeKey,
          TextSymbols.cross,
          'remove',
          () => planner.removeStation(no),
        ),
      ],
    );
  }
}

/// Was die planende Person hier geschrieben hat, samt der Lösung: Sie kennt sie
/// ja.
class _Written extends StatelessWidget {
  const _Written({required this.station, required this.strings});

  final PlanStation station;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => RoundNotice(
    symbol: switch (station.question) {
      OwnQuestion(:final AnswerKind kind) => answerKindSymbol(kind),
      OwnQuestion() => BookSymbols.pencil,
      _ => BookSymbols.document,
    },
    title: stationKindText(station, strings),
    text: <String>[
      if (station.text.isNotEmpty) station.text,
      if (station.question case final OwnQuestion own) ...<String>[
        if (own.question.isNotEmpty) own.question,
        solutionLine(own, strings) ??
            strings.text('rally.plan.station.unsolved'),
      ] else if (station.text.isEmpty)
        strings.text('rally.plan.station.empty'),
    ].join('\n'),
  );
}
