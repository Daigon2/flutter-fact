/// „Die Antworten“ unter dem Ergebnis einer geplanten Rallye: jede Station,
/// wer sie wusste und was das eigene Team daraus gemacht hat.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/own_question_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/score_sheet.dart';
import 'package:flutter/material.dart';

/// Die Karte. Was bei einer eigenen Frage richtig war, steht dabei. Die Lösung
/// eines FACT-Rätsels verrät sie nicht (E-440).
class RoundAnswers extends StatelessWidget {
  /// Erzeugt sie.
  const RoundAnswers({
    required this.round,
    required this.strings,
    required this.onOpen,
    super.key,
  });

  /// Eine Station.
  static Key rowKey(int no) => Key('answers-$no');

  /// Die beendete Rallye.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Zeigt, was das eigene Team an einer Station gemacht hat.
  final ValueChanged<int> onOpen;

  List<StationSummary> get _stations => round.planned!.summary;

  RoundStation? _ownAt(int no) => round.stations
      .where((RoundStation station) => station.no == no)
      .firstOrNull;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isSomethingUnknown = _stations.any(
      (StationSummary station) =>
          station.estimate == null &&
          station.own == null &&
          station.question.isNotEmpty &&
          !station.isClosed &&
          station.right < station.teams,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: <Widget>[
        Semantics(
          header: true,
          child: WholeWordText(
            strings.text('rally.result.answers'),
            style: roundHeading(colors, 20),
          ),
        ),
        MeetRows(<Widget>[
          for (final StationSummary station in _stations) _row(colors, station),
        ]),
        if (isSomethingUnknown)
          WholeWordText(
            strings.text('rally.result.noSolutions'),
            style: roundText(colors, size: 13.5),
          ),
      ],
    );
  }

  Widget _row(FactColors colors, StationSummary station) {
    final RoundStation? own = _ownAt(station.no);
    final VoidCallback? onTap =
        own == null || station.isClosed || !hasStationResult(own)
        ? null
        : () => onOpen(station.no);
    final List<Widget> lines = <Widget>[
      WholeWordText(station.place, style: roundHeading(colors, 16)),
      WholeWordText(
        station.question.isEmpty
            ? strings.text('rally.result.noQuestion')
            : station.question,
        style: roundText(colors),
      ),
      const SizedBox(height: 2),
      if (station.isClosed)
        WholeWordText(
          strings.text('rally.result.closed'),
          style: roundText(colors, color: colors.ink),
        )
      else ...<Widget>[
        for (final String line in _all(station))
          WholeWordText(line, style: roundText(colors, color: colors.ink)),
        if (own != null)
          WholeWordText(
            strings.text(
              'rally.result.own',
              params: <String, String>{'text': _own(station, own)},
            ),
            style: roundHeading(colors, 14),
          ),
      ],
    ];
    return MergeSemantics(
      key: rowKey(station.no),
      child: Semantics(
        container: true,
        button: onTap != null,
        onTap: onTap,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  spacing: 8,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 2,
                        children: lines,
                      ),
                    ),
                    if (onTap != null)
                      Icon(Icons.chevron_right, size: 20, color: colors.ink3),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Wie es allen ging.
  List<String> _all(StationSummary station) {
    final EstimateResult? estimate = station.estimate;
    if (station.question.isEmpty) {
      return const <String>[];
    }
    if (estimate == null) {
      return <String>[
        if (station.own case final OwnQuestion own) ?solutionLine(own, strings),
        if (station.right == 0)
          strings.text('rally.result.knewNone')
        else
          strings.plural(
            'rally.result.knew',
            station.right,
            params: <String, String>{'total': '${station.teams}'},
          ),
      ];
    }
    final List<TeamGuess> closest = estimate.byCloseness;
    final List<TeamGuess> best = <TeamGuess>[
      for (final TeamGuess guess in closest)
        if (estimate.offBy(guess) == estimate.offBy(closest.first)) guess,
    ];
    return <String>[
      strings.text(
        'rally.own.solution',
        params: <String, String>{
          'answer': planNumberText(estimate.value!, strings.language),
        },
      ),
      if (best.isEmpty)
        strings.text('rally.reveal.noGuess')
      else
        strings.text(
          'rally.result.best',
          params: <String, String>{
            'teams': joinedNames(strings, <String>[
              for (final TeamGuess guess in best) teamName(strings, guess.team),
            ]),
          },
        ),
    ];
  }

  /// Wie es dem eigenen Team ging.
  String _own(StationSummary station, RoundStation own) {
    final TeamGuess? guess = station.estimate?.guesses
        .where((TeamGuess each) => each.team == round.myTeam)
        .firstOrNull;
    return <String>[
      if (guess != null) ...<String>[
        planNumberText(guess.value, strings.language),
        offByText(strings, station.estimate!, guess),
      ],
      stationStateText(strings, round, own),
    ].join(', ');
  }
}
