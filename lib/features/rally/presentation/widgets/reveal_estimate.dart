/// Eine Schätzfrage im Finale: erst stehen nur die Tipps auf dem Strahl, dann
/// fährt der echte Wert hinein.
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';

/// Frage, Zahlenstrahl und die Tipps der Teams.
class RevealEstimateView extends StatelessWidget {
  /// Erzeugt die Ansicht.
  const RevealEstimateView({
    required this.stage,
    required this.round,
    required this.strings,
    super.key,
  });

  /// So lange braucht der Wert bis an seine Stelle.
  static const Duration ride = Duration(milliseconds: 1600);

  /// Der Schritt.
  final RevealEstimate stage;

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  EstimateResult get _result => stage.result;

  @override
  Widget build(BuildContext context) {
    final bool isStill =
        _result.value == null || MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: isStill ? 1 : 0, end: 1),
      duration: isStill ? Duration.zero : ride,
      builder: (BuildContext context, double t, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: <Widget>[
          RoundCard(child: _question(context, t)),
          if (_result.guesses.isNotEmpty)
            // Wer nah dran war, zeigt sich erst, wenn der Wert steht.
            Opacity(
              opacity: ((t - 0.75) * 4).clamp(0, 1),
              alwaysIncludeSemantics: true,
              child: MeetRows(<Widget>[
                for (final TeamGuess guess
                    in _result.value == null
                        ? _result.bySize
                        : _result.byCloseness)
                  _row(guess),
              ]),
            ),
          if (_missing case final List<String> teams when teams.isNotEmpty)
            WholeWordText(
              strings.text(
                'rally.reveal.noGuessOf',
                params: <String, String>{'teams': joinedNames(strings, teams)},
              ),
              style: roundText(context.factColors),
            ),
        ],
      ),
    );
  }

  /// Wer keinen Tipp abgegeben hat. Tat das niemand, sagt es ein eigener Satz.
  List<String> get _missing => _result.guesses.isEmpty
      ? const <String>[]
      : <String>[
          for (final RoundTeam team in round.teams)
            if (!_result.guesses.any((TeamGuess g) => g.team == team.no))
              teamName(strings, team.no),
        ];

  Widget _question(BuildContext context, double t) {
    final FactColors colors = context.factColors;
    final PlanNumber? value = _result.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: <Widget>[
        MergeSemantics(
          child: Semantics(
            container: true,
            liveRegion: true,
            header: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: <Widget>[
                WholeWordText(
                  strings.text(
                    stage.count > 1 ? 'rally.reveal.atOf' : 'rally.reveal.at',
                    params: <String, String>{
                      'place': _result.place,
                      'n': '${stage.no}',
                      'total': '${stage.count}',
                    },
                  ),
                  style: roundText(colors, size: 13.5),
                ),
                WholeWordText(
                  _result.question,
                  style: roundHeading(colors, 20),
                ),
                if (value != null)
                  Semantics(
                    label: strings.text(
                      'rally.own.solution',
                      params: <String, String>{
                        'answer': planNumberText(value, strings.language),
                      },
                    ),
                    excludeSemantics: true,
                    // Eine zwölfstellige Zahl wird kleiner statt umzubrechen.
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          planNumberText(
                            _EstimateLine.counted(_result, t),
                            strings.language,
                          ),
                          style: FactTypography.emphasis.copyWith(
                            fontSize: 40,
                            height: 1.15,
                            color: colors.goldText,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_result.guesses.isEmpty)
          WholeWordText(
            strings.text('rally.reveal.noGuess'),
            style: roundText(colors, size: 15),
          )
        else ...<Widget>[
          if (value == null)
            WholeWordText(
              strings.text('rally.reveal.guesses'),
              style: roundText(colors, size: 15),
            ),
          const SizedBox(height: 4),
          ExcludeSemantics(
            child: _EstimateLine(result: _result, t: t, strings: strings),
          ),
        ],
      ],
    );
  }

  Widget _row(TeamGuess guess) {
    final String tip = planNumberText(guess.value, strings.language);
    final String name = ownTeamName(strings, round, guess.team);
    if (_result.value == null) {
      return TallyRow(
        team: guess.team,
        name: name,
        strings: strings,
        number: tip,
      );
    }
    return TallyRow(
      team: guess.team,
      name: name,
      strings: strings,
      details: <String>[
        '$tip, ${offByText(strings, _result, guess)}',
        if (guess.isExcluded) strings.text('rally.lead.excluded'),
      ],
      number: guess.isExcluded ? null : '+${guess.points}',
    );
  }
}

/// Der Zahlenstrahl. Liegen zwei Tipps dicht beieinander, steht die zweite
/// Fahne höher.
class _EstimateLine extends StatelessWidget {
  const _EstimateLine({
    required this.result,
    required this.t,
    required this.strings,
  });

  static const double _flag = 28;
  static const double _lane = 32;
  static const double _gap = 3;

  final EstimateResult result;

  /// Wie weit der Wert schon ist, 0 bis 1.
  final double t;
  final AppStrings strings;

  static double _ease(double t) => Curves.easeInOutCubic.transform(t);

  static Iterable<int> _guesses(EstimateResult result) =>
      result.guesses.map((TeamGuess guess) => guess.value.thousandths);

  /// Die Zahl, auf der die Marke bei [t] gerade steht. Sie zählt in ganzen,
  /// wenn der Wert ganz ist.
  static PlanNumber counted(EstimateResult result, double t) {
    final PlanNumber value = result.value!;
    if (t >= 1 || result.guesses.isEmpty) {
      return value;
    }
    final int from = <int>[
      ..._guesses(result),
      value.thousandths,
    ].reduce(math.min);
    final int now = (from + (value.thousandths - from) * _ease(t)).round();
    return PlanNumber.thousandths(
      value.isWhole ? (now ~/ 1000) * 1000 : (now ~/ 100) * 100,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final FactColors colors = context.factColors;
      final int? value = result.value?.thousandths;
      final List<int> before = _guesses(result).toList();
      final List<int> after = <int>[...before, ?value];
      final double width = box.maxWidth - _flag;
      double at(int number, List<int> all) {
        final int low = all.reduce(math.min);
        final int high = all.reduce(math.max);
        return _flag / 2 +
            (high == low ? width / 2 : width * (number - low) / (high - low));
      }

      // Der Strahl rückt zuerst zurecht, dann kommt der Wert.
      final double shift = value == null ? 1 : _ease((t * 2).clamp(0, 1));
      final List<double> spots = <double>[
        for (final TeamGuess guess in result.bySize)
          () {
            final double old = at(guess.value.thousandths, before);
            return old + (at(guess.value.thousandths, after) - old) * shift;
          }(),
      ];
      final List<int> lanes = _lanesOf(<double>[
        for (final TeamGuess guess in result.bySize)
          at(guess.value.thousandths, after),
      ]);
      final double height =
          (lanes.reduce(math.max) + 1) * _lane + (value == null ? 8 : 16);
      final double mark = value == null
          ? 0
          : _flag / 2 + (at(value, after) - _flag / 2) * _ease(t);
      Widget label(int number) => Text(
        planNumberText(PlanNumber.thousandths(number), strings.language),
        style: FactTypography.mono.copyWith(fontSize: 12, color: colors.ink2),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: <Widget>[
          SizedBox(
            height: height + 6,
            child: Stack(
              children: <Widget>[
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border2,
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
                for (final (int i, TeamGuess guess) in result.bySize.indexed)
                  Positioned(
                    left: spots[i] - 1,
                    bottom: 4,
                    child: Container(
                      width: 2,
                      height: lanes[i] * _lane + 6,
                      color: TeamFlag.lineOf(context, guess.team),
                    ),
                  ),
                if (value != null)
                  Positioned(
                    left: mark - 2.5,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 5,
                      decoration: BoxDecoration(
                        color: colors.gold,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                for (final (int i, TeamGuess guess) in result.bySize.indexed)
                  Positioned(
                    left: spots[i] - _flag / 2,
                    bottom: 8 + lanes[i] * _lane,
                    child: TeamFlag(guess.team, strings: strings, size: _flag),
                  ),
              ],
            ),
          ),
          // Dieselbe Zahl zweimal sagt nichts.
          if (after.toSet().length > 1)
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.6,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: <Widget>[
                  label((t < 0.5 ? before : after).reduce(math.min)),
                  label((t < 0.5 ? before : after).reduce(math.max)),
                ],
              ),
            ),
        ],
      );
    },
  );

  /// In welcher Höhe jede Fahne steht, von links nach rechts.
  static List<int> _lanesOf(List<double> spots) {
    final List<double> ends = <double>[];
    return <int>[
      for (final double spot in spots)
        () {
          int lane = ends.indexWhere((double end) => end <= spot - _flag / 2);
          if (lane < 0) {
            lane = ends.length;
            ends.add(0);
          }
          ends[lane] = spot + _flag / 2 + _gap;
          return lane;
        }(),
    ];
  }
}
