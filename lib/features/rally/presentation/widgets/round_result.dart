/// Das Ergebnis, `RallyPlayEnd` und `RallyQuickSolo` im Prototyp
/// (`rally-play.jsx:1956`, `rally-quick.jsx:494`).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reward_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:fact_app/features/rally/presentation/widgets/score_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Warum das eigene Team keinen Zielbonus bekam, in einem Satz (E-476).
String speedRefusalText(AppStrings strings, SpeedRefusal reason) =>
    strings.text(switch (reason) {
      SpeedRefusal.notFinished => 'rally.speed.notFinished',
      SpeedRefusal.skipped => 'rally.speed.skipped',
      SpeedRefusal.tooManyReported => 'rally.speed.tooManyReported',
      SpeedRefusal.tooFast => 'rally.speed.tooFast',
    });

/// Platz, Punkte, Endstand, Coins und jede Station.
///
/// Alle Zahlen und Gründe kommen vom Server.
class RoundResult extends ConsumerWidget {
  /// Erzeugt das Ergebnis.
  const RoundResult({
    required this.round,
    required this.onShowStation,
    required this.onCreateAccount,
    required this.onDone,
    this.onReport,
    this.onErase,
    super.key,
  });

  /// Die beendete oder abgesagte Runde.
  final RoundSnapshot round;

  /// Zeigt, was an einer Station war.
  final ValueChanged<int> onShowStation;

  /// Führt zum Anlegen eines Kontos.
  final VoidCallback onCreateAccount;

  /// Meldet eine Person. `null`: Es gibt keinen Weg dorthin.
  final ValueChanged<RoundMember>? onReport;

  /// Löscht die Rallye für alle. Nur für die Leitung einer geplanten.
  final VoidCallback? onErase;

  /// „Fertig“.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final Widget done = PlayMainButton(
      strings.text('rally.play.end.done'),
      key: RoundPageKeys.done,
      onPressed: onDone,
    );
    if (round.state == RoundState.cancelled) {
      return PlayCard(
        children: <Widget>[
          PlayTitle(strings.text('rally.cancelled.title')),
          const SizedBox(height: 8),
          PlayText(
            strings.text(
              round.closedBecause == RoundClosing.expired
                  ? 'rally.cancelled.expired'
                  : 'rally.cancelled.byLead',
            ),
          ),
          const SizedBox(height: 16),
          done,
        ],
      );
    }
    final RoundRank? mine = round.ranking
        .where((RoundRank rank) => rank.team == round.myTeam)
        .firstOrNull;
    final RoundReward? reward = round.reward;
    final String? why = switch (round.closedBecause) {
      RoundClosing.timeUp => strings.text('rally.end.timeUp'),
      RoundClosing.endedByLead => strings.text('rally.end.byLead'),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: <Widget>[
        _Hero(round: round, mine: mine, strings: strings),
        if (why != null) PlayText(why, textAlign: TextAlign.center),
        // Wer nur geleitet hat, hat selbst nichts beantwortet.
        if (round.stations.isNotEmpty) _Stats(round: round, strings: strings),
        if (round.ranking.length > 1) _Standings(round, strings),
        if (reward != null)
          RewardCard(reward: reward, onCreateAccount: onCreateAccount),
        if (round.stations.isNotEmpty)
          PlayCard(
            children: <Widget>[
              StationList(
                round: round,
                onOpen: (RoundStation station) => onShowStation(station.no),
              ),
            ],
          ),
        if (onReport != null && round.present.length > 1)
          RoundPeople(
            present: round.present,
            strings: strings,
            onMore: onReport,
          ),
        done,
        if (onErase != null)
          PlayLink(
            strings.text('rally.lead.erase'),
            key: RoundPageKeys.erase,
            onPressed: onErase,
          ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.round, required this.mine, required this.strings});

  final RoundSnapshot round;
  final RoundRank? mine;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final RoundRank? mine = this.mine;
    final int? rank = mine?.rank;
    final int total = mine?.points.total ?? 0;
    final bool isTied =
        rank != null &&
        round.ranking.where((RoundRank each) => each.rank == rank).length > 1;
    final bool hasAnswered = round.stations.any(
      (RoundStation station) => station.answers.isNotEmpty,
    );
    final (String title, String? below) = isTied
        ? (strings.text('team.results.tied'), null)
        : rank == 1
        ? (strings.text('rally.play.end.won'), null)
        : rank != null
        ? (
            strings.text(
              'rally.play.end.rank',
              params: <String, String>{'rank': '$rank'},
            ),
            strings.plural('rally.play.end.of', round.ranking.length),
          )
        : (
            strings.text(
              hasAnswered ? 'rally.quick.solo.title' : 'rally.play.end.thanks',
            ),
            (mine?.isExcluded ?? false)
                ? strings.text('rally.lead.excluded')
                : null,
          );
    TextStyle white(TextStyle style, double size) =>
        style.copyWith(fontSize: size, height: 1.15, color: Colors.white);
    // Ein Satz zum Vorlesen: Platz, Teams, Punkte.
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        header: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
          decoration: BoxDecoration(
            color: colors.redFill,
            borderRadius: const BorderRadius.all(Radius.circular(22)),
            boxShadow: <BoxShadow>[
              BoxShadow(color: colors.redDark, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            spacing: 8,
            children: <Widget>[
              Text(
                strings.text(
                  rank == null
                      ? 'rally.quick.solo.kicker'
                      : 'rally.play.end.kicker',
                ),
                textAlign: TextAlign.center,
                style: white(FactTypography.emphasis, 13),
              ),
              if (rank != null && round.myTeam != null)
                Text(
                  '${teamLabel(strings, round.myTeam!).emoji} '
                  '${teamLabel(strings, round.myTeam!).name}',
                  textAlign: TextAlign.center,
                  style: white(FactTypography.heading, 18),
                ),
              WholeWordText(
                title,
                textAlign: TextAlign.center,
                style: white(FactTypography.emphasis, 32),
              ),
              if (below != null)
                Text(
                  below,
                  textAlign: TextAlign.center,
                  style: white(FactTypography.heading, 16),
                ),
              // Wer nur geleitet hat, hat keine eigenen Punkte.
              if (mine != null || round.ranking.length < 2)
                WholeWordText(
                  strings.plural('rally.play.end.points', total),
                  textAlign: TextAlign.center,
                  style: white(FactTypography.mono, 28),
                ),
              if (rank == null && round.ranking.length < 2)
                Text(
                  strings.text(
                    'rally.quick.score.max',
                    params: <String, String>{
                      'n': '${round.stationCount * RoundRules.fullPoints}',
                    },
                  ),
                  textAlign: TextAlign.center,
                  style: white(FactTypography.heading, 15),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.round, required this.strings});

  final RoundSnapshot round;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    int count(bool Function(RoundStation station) test) =>
        round.countingStations.where(test).length;
    final int right = count((RoundStation s) => s.state == StationState.right);
    final int answered = count((RoundStation s) => s.answers.isNotEmpty);
    // Bei sehr großer Schrift untereinander, sonst bricht jede Zahl um.
    final bool isLarge = MediaQuery.textScalerOf(context).scale(1) > 1.6;
    return Flex(
      direction: isLarge ? Axis.vertical : Axis.horizontal,
      crossAxisAlignment: isLarge
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      mainAxisSize: isLarge ? MainAxisSize.min : MainAxisSize.max,
      spacing: 8,
      children: <Widget>[
        for (final (int value, String label) in <(int, String)>[
          (right, strings.text('rally.quick.solo.correct')),
          (answered, strings.text('rally.end.stats.answered')),
        ])
          Flexible(
            flex: isLarge ? 0 : 1,
            fit: isLarge ? FlexFit.loose : FlexFit.tight,
            child: MergeSemantics(
              child: PlayCard(
                children: <Widget>[
                  Text(
                    '$value/${round.stationCount}',
                    textAlign: TextAlign.center,
                    style: FactTypography.mono.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: context.factColors.ink,
                    ),
                  ),
                  WholeWordText(
                    label,
                    textAlign: TextAlign.center,
                    style: FactTypography.bodyText.copyWith(
                      fontSize: 14,
                      color: context.factColors.ink2,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Standings extends StatelessWidget {
  const _Standings(this.round, this.strings);

  final RoundSnapshot round;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => PlayCard(
    children: <Widget>[
      PlayKicker(strings.text('rally.play.end.board')),
      for (final RoundRank rank in round.ranking)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 10,
                  children: <Widget>[
                    if (rank.rank != null)
                      PlayText('${rank.rank}.', isStrong: true),
                    PlayText(
                      '${teamLabel(strings, rank.team).emoji} '
                      '${teamLabel(strings, rank.team).name}',
                      isStrong: true,
                    ),
                    PlayText(
                      strings.plural(
                        'rally.play.end.points',
                        rank.points.total,
                      ),
                      isStrong: rank.team == round.myTeam,
                    ),
                  ],
                ),
                PlayText(
                  <String>[
                    strings.text(
                      'rally.play.st.base',
                      params: <String, String>{'n': '${rank.points.answers}'},
                    ),
                    if (rank.points.speed > 0)
                      strings.text(
                        'rally.play.st.speed',
                        params: <String, String>{'n': '${rank.points.speed}'},
                      ),
                  ].join(' · '),
                ),
                if (rank.isExcluded)
                  PlayText(strings.text('rally.lead.excluded')),
                for (final PointsAdjustment entry in rank.adjustments)
                  PlayText(
                    '${pointsText(strings, entry.points)}: ${entry.reason}',
                  ),
                if (rank.speedRefused case final SpeedRefusal reason
                    when rank.team == round.myTeam)
                  PlayText(speedRefusalText(strings, reason)),
              ],
            ),
          ),
        ),
    ],
  );
}
