/// „Gleich wird aufgelöst“: Alle kommen an, die Leitung kann noch korrigieren.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';

/// Der erste Schritt des Finales.
class RevealStartView extends StatelessWidget {
  /// Erzeugt die Ansicht.
  const RevealStartView({
    required this.stage,
    required this.round,
    required this.strings,
    required this.mayTurn,
    super.key,
  });

  /// Der Schritt.
  final RevealStart stage;

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Blättert dieses Handy?
  final bool mayTurn;

  @override
  Widget build(BuildContext context) {
    final bool isLead = round.me.isLead;
    final int? team = round.myTeam;
    final String? why = switch (round.closedBecause) {
      RoundClosing.timeUp => 'rally.end.timeUp',
      // Wer es selbst war, weiß es.
      RoundClosing.endedByLead when !isLead => 'rally.reveal.byLead',
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: <Widget>[
        RallyHero(
          kicker: isLead || team == null
              ? strings.text('rally.reveal.here')
              : teamName(strings, team),
          title: strings.text('rally.reveal.soon'),
          lines: <String>[
            if (mayTurn && stage.estimates == 0)
              strings.text('rally.reveal.open.none')
            else if (mayTurn)
              strings.plural('rally.reveal.open', stage.estimates)
            else
              strings.text(
                'rally.reveal.follows',
                params: <String, String>{'lead': leadName(strings, round)},
              ),
          ],
        ),
        if (why != null)
          WholeWordText(
            strings.text(why),
            textAlign: TextAlign.center,
            style: roundText(context.factColors, size: 15),
          ),
        if (team != null) _own(context, team),
        if (isLead) ...<Widget>[
          MeetRows(<Widget>[
            for (final RoundTeam each in round.teams) _team(context, each),
          ]),
          WholeWordText(
            strings.text('rally.reveal.leadBody'),
            style: roundText(context.factColors, size: 15),
          ),
        ],
      ],
    );
  }

  /// Womit das eigene Team ins Finale geht.
  Widget _own(BuildContext context, int no) {
    final FactColors colors = context.factColors;
    final RoundTeam? team = round.teams
        .where((RoundTeam each) => each.no == no)
        .firstOrNull;
    if (team == null) {
      return const SizedBox.shrink();
    }
    final Map<String, String> points = <String, String>{
      'points': strings.plural('rally.play.end.points', team.points ?? 0),
    };
    return RoundCard(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: <Widget>[
            // Die Leitung sieht oben nicht, für wen sie spielt.
            if (round.me.isLead) PlayKicker(teamName(strings, no)),
            WholeWordText(
              strings.text(
                'rally.meet.run.progress',
                params: <String, String>{
                  'done': '${team.done}',
                  'total': '${team.total}',
                },
              ),
              style: roundHeading(colors, 19),
            ),
            WholeWordText(
              stage.estimates == 0
                  ? strings.text('rally.reveal.points', params: points)
                  : strings.plural(
                      'rally.reveal.pointsAnd',
                      stage.estimates,
                      params: points,
                    ),
              style: roundText(colors, size: 15),
            ),
          ],
        ),
      ),
    );
  }

  Widget _team(BuildContext context, RoundTeam team) {
    final bool isExcluded =
        round.planned?.lead?.team(team.no)?.isExcluded ?? false;
    return MeetRow(
      leading: TeamFlag(team.no, strings: strings),
      title: teamName(strings, team.no),
      detail: <String>[
        if (team.isFinished)
          strings.text('rally.meet.run.finished')
        else
          strings.text(
            'rally.meet.run.progress',
            params: <String, String>{
              'done': '${team.done}',
              'total': '${team.total}',
            },
          ),
        if (isExcluded) strings.text('rally.lead.excluded'),
      ].join(', '),
      trailing: team.isFinished
          ? Icon(Icons.check, size: 22, color: context.factColors.ink2)
          : const SizedBox.shrink(),
    );
  }
}
