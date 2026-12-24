/// Die Punkte bis jetzt, `RallyQuickScore` im Prototyp
/// (`rally-quick.jsx:471-492`), dazu jede Station des Teams.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Zeigt die Punkte. Liefert die Station, deren Ergebnis man sehen will.
/// [onReport] meldet eine Person, `null`: Es gibt keinen Weg dorthin.
Future<int?> showScoreSheet(
  BuildContext context, {
  ValueChanged<RoundMember>? onReport,
}) => showModalBottomSheet<int>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface,
  builder: (BuildContext context) => SafeArea(child: _ScoreSheet(onReport)),
);

class _ScoreSheet extends ConsumerWidget {
  const _ScoreSheet(this.onReport);

  final ValueChanged<RoundMember>? onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundSnapshot? round = ref.watch(currentRoundProvider).snapshot;
    if (round == null) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PlayKicker(strings.text('rally.quick.score.kicker')),
          const SizedBox(height: 4),
          PlayTitle(strings.text('rally.quick.score.title'), size: 22),
          const SizedBox(height: 8),
          for (final RoundTeam team in round.teams)
            // Die Punkte der anderen kommen geplant erst im Finale (J245).
            if (team.points case final int points)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: PlayText(
                  <String>[
                    if (round.teams.length > 1)
                      teamLabel(strings, team.no).emoji,
                    if (round.teams.length > 1)
                      '${teamLabel(strings, team.no).name}:',
                    strings.plural('rally.quick.score.points', points),
                  ].join(' '),
                  isStrong: team.no == round.myTeam,
                ),
              ),
          if (round.teams.any((RoundTeam team) => team.points == null))
            PlayText(strings.text('rally.score.others')),
          StationList(
            round: round,
            onOpen: (RoundStation station) => context.pop(station.no),
          ),
          if (onReport != null && round.present.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: RoundPeople(
                present: round.present,
                strings: strings,
                onMore: onReport,
              ),
            ),
          PlayLink(
            strings.text('common.close'),
            onPressed: () => context.pop(),
          ),
        ],
      ),
    );
  }
}

/// Wie es an [station] steht. [isWaiting]: Die Antwort wartet noch auf Netz.
String stationStateText(
  AppStrings strings,
  RoundSnapshot round,
  RoundStation station, {
  bool isWaiting = false,
}) {
  String points() => strings.plural('rally.quick.score.points', station.points);
  return switch (station.state) {
    StationState.right => points(),
    StationState.guessed when round.state == RoundState.finished => points(),
    StationState.guessed => strings.text('rally.score.guessed'),
    StationState.wrong => strings.text('rally.score.wrong'),
    StationState.visited => strings.text('rally.score.visited'),
    StationState.skipped => strings.text('rally.score.skipped'),
    StationState.closed => strings.text('rally.score.closed'),
    _ when isWaiting => strings.text('rally.score.waiting'),
    _ => strings.text('rally.score.open'),
  };
}

/// Gibt es an [station] etwas nachzulesen: eine Antwort, einen Text oder eine
/// Nachricht?
bool hasStationResult(RoundStation station) => switch (station.state) {
  StationState.ahead ||
  StationState.open ||
  StationState.secondTry ||
  StationState.closed => false,
  StationState.visited => station.text.isNotEmpty || station.note != null,
  StationState.right ||
  StationState.wrong ||
  StationState.guessed ||
  StationState.skipped => station.answers.isNotEmpty || station.note != null,
};

/// Die Stationen des Teams mit Stand. Erledigte öffnen ihr Ergebnis.
class StationList extends ConsumerWidget {
  /// Erzeugt die Liste.
  const StationList({required this.round, required this.onOpen, super.key});

  /// Die Runde.
  final RoundSnapshot round;

  /// Öffnet das Ergebnis einer Station.
  final ValueChanged<RoundStation> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Set<int> waiting = <int>{
      for (final StationAction action
          in ref.watch(roundActionsProvider).of(round.id))
        if (action is AnswerStation) action.station,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 12),
        PlayKicker(strings.text('rally.score.stations')),
        for (final RoundStation station in round.stations)
          MergeSemantics(
            child: InkWell(
              onTap: hasStationResult(station) ? () => onOpen(station) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: <Widget>[
                      Text(
                        station.place,
                        style: FactTypography.bodyEmphasis.copyWith(
                          fontSize: 15,
                          color: colors.ink,
                        ),
                      ),
                      PlayText(
                        stationStateText(
                          strings,
                          round,
                          station,
                          isWaiting: waiting.contains(station.no),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
