/// Was Finale und Ergebnis gemeinsam haben: die rote Karte, eine Zeile je Team
/// und Zahlen in Worten.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/number_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:flutter/material.dart';

/// Eine Zahl, wie man sie liest. Vierstellige ohne Tausenderpunkt: Es könnte
/// ein Jahr sein, und das weiß die App nicht.
String planNumberText(PlanNumber number, AppLanguage language) {
  final num value = number.isWhole
      ? number.thousandths ~/ 1000
      : number.thousandths / 1000;
  return number.isWhole && value.abs() < 10000
      ? '$value'
      : numberText(value, language);
}

/// Der Name von Team [no], das eigene mit „(ihr)“.
String ownTeamName(AppStrings strings, RoundSnapshot round, int no) =>
    no == round.myTeam
    ? strings.text(
        'rally.reveal.you',
        params: <String, String>{'team': teamName(strings, no)},
      )
    : teamName(strings, no);

/// Die rote Karte mit dem Wichtigsten in einem Satz.
class RallyHero extends StatelessWidget {
  /// Erzeugt sie.
  const RallyHero({
    required this.kicker,
    required this.title,
    this.animals,
    this.lines = const <String>[],
    super.key,
  });

  /// Die Zeile darüber.
  final String kicker;

  /// Das Wichtigste.
  final String title;

  /// Tiere, die groß darüber stehen.
  final String? animals;

  /// Was darunter steht.
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    TextStyle white(TextStyle style, double size) =>
        style.copyWith(fontSize: size, height: 1.2, color: Colors.white);
    return MergeSemantics(
      child: Semantics(
        container: true,
        liveRegion: true,
        header: true,
        child: Container(
          // Platz für den Schatten.
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          decoration: BoxDecoration(
            color: colors.redFill,
            borderRadius: const BorderRadius.all(Radius.circular(22)),
            boxShadow: <BoxShadow>[
              BoxShadow(color: colors.redDark, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: <Widget>[
              if (animals case final String animals)
                ExcludeSemantics(
                  child: Text(
                    animals,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontSize: 46, height: 1.15),
                  ),
                ),
              WholeWordText(
                kicker,
                textAlign: TextAlign.center,
                style: white(FactTypography.emphasis, 14),
              ),
              WholeWordText(
                title,
                textAlign: TextAlign.center,
                style: white(FactTypography.emphasis, 28),
              ),
              for (final String line in lines)
                WholeWordText(
                  line,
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

/// Wie sich eine Zeile vom Rest abhebt.
enum TallyTone {
  /// Gar nicht.
  plain,

  /// Das eigene Team, rot umrandet.
  own,

  /// Platz 1, auf Gold.
  winner,
}

/// Ein Team mit einer Zahl: Platz, Fahne, Name, was dazu zu sagen ist.
class TallyRow extends StatelessWidget {
  /// Erzeugt die Zeile.
  const TallyRow({
    required this.team,
    required this.name,
    required this.strings,
    this.place,
    this.details = const <String>[],
    this.number,
    this.ink,
    super.key,
  });

  /// Welches Team.
  final int team;

  /// Sein Name.
  final String name;

  /// Die Texte.
  final AppStrings strings;

  /// „2.“, wenn es Plätze gibt.
  final String? place;

  /// Zeilen unter dem Namen.
  final List<String> details;

  /// Rechts.
  final String? number;

  /// Die Schriftfarbe auf farbigem Grund.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color ink = this.ink ?? colors.ink;
    final Color soft = this.ink ?? colors.ink2;
    // Bei großer Schrift braucht der Name die ganze Breite.
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 15;
    final TextStyle mono = FactTypography.mono.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: ink,
    );
    final List<Widget> ahead = <Widget>[
      if (place case final String place)
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 24),
          child: Text(place, style: roundHeading(colors, 18, color: ink)),
        ),
      TeamFlag(team, strings: strings, size: 32),
    ];
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: <Widget>[
        WholeWordText(
          name,
          style: FactTypography.heading.copyWith(
            fontSize: 16,
            height: 1.25,
            color: ink,
          ),
        ),
        for (final String detail in details)
          WholeWordText(
            detail,
            style: roundText(colors, size: 13.5, color: soft),
          ),
      ],
    );
    final Widget? figure = number == null ? null : Text(number!, style: mono);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: isLarge
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: <Widget>[
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[...ahead, ?figure],
                  ),
                  words,
                ],
              )
            : Row(
                spacing: 12,
                children: <Widget>[
                  ...ahead,
                  Expanded(child: words),
                  ?figure,
                ],
              ),
      ),
    );
  }
}

/// Ein Platz auf der Rangliste, im Finale und danach gleich.
class RankRow extends StatelessWidget {
  /// Erzeugt ihn.
  const RankRow({
    required this.rank,
    required this.round,
    required this.strings,
    this.isFaster = false,
    this.notes = const <String>[],
    super.key,
  });

  /// Die Zeile des Servers.
  final RoundRank rank;

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Steht dahinter jemand mit genauso vielen Punkten?
  final bool isFaster;

  /// Was nur das eigene Team liest.
  final List<String> notes;

  /// Die Zeilen zu [ranks], bester zuerst. Bei gleichen Punkten steht dabei,
  /// warum eins trotzdem vorn liegt.
  static List<RankRow> all(
    List<RoundRank> ranks,
    RoundSnapshot round,
    AppStrings strings, {
    List<String> Function(RoundRank rank)? notesOf,
  }) => <RankRow>[
    for (final (int i, RoundRank rank) in ranks.indexed)
      RankRow(
        key: ValueKey<int>(rank.team),
        rank: rank,
        round: round,
        strings: strings,
        isFaster:
            rank.rank != null &&
            ranks
                .skip(i + 1)
                .any(
                  (RoundRank other) =>
                      other.rank != null &&
                      other.rank != rank.rank &&
                      other.points.total == rank.points.total,
                ),
        notes: notesOf?.call(rank) ?? const <String>[],
      ),
  ];

  List<String> _details() {
    String part(String key, int n) =>
        strings.text(key, params: <String, String>{'n': '$n'});
    final RankPoints points = rank.points;
    return <String>[
      if (rank.isExcluded) strings.text('rally.lead.excluded'),
      <String>[
        part('rally.play.st.base', points.answers),
        if (points.estimates > 0)
          part('rally.play.st.estimate', points.estimates),
        if (points.speed > 0) part('rally.play.st.speed', points.speed),
      ].join(', '),
      for (final PointsAdjustment entry in rank.adjustments)
        '${pointsText(strings, entry.points)}: ${entry.reason}',
      if (isFaster) strings.text('rally.reveal.faster'),
      ...notes,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final TallyTone tone = rank.rank == 1
        ? TallyTone.winner
        : rank.team == round.myTeam
        ? TallyTone.own
        : TallyTone.plain;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone == TallyTone.winner ? colors.gold : colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(
          color: switch (tone) {
            TallyTone.winner => colors.gold,
            TallyTone.own => colors.red,
            TallyTone.plain => colors.border,
          },
          width: tone == TallyTone.own ? 2 : 1.5,
        ),
      ),
      child: TallyRow(
        team: rank.team,
        name: ownTeamName(strings, round, rank.team),
        strings: strings,
        place: rank.rank == null ? null : '${rank.rank}.',
        details: _details(),
        number: '${rank.points.total}',
        // Auf dem Gold steht in beiden Themes dunkle Schrift.
        ink: tone == TallyTone.winner ? const Color(0xFF2B1A05) : null,
      ),
    );
  }
}

/// Die rote Karte für Platz 1, für alle gleich.
class WinnerHero extends StatelessWidget {
  /// Erzeugt sie.
  const WinnerHero({
    required this.winners,
    required this.round,
    required this.strings,
    super.key,
  });

  /// Die Teams auf Platz 1. Leer, wenn alle außer Wertung spielen.
  final List<RoundRank> winners;

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Wer in Team [no] war, so weit es dieses Handy weiß.
  List<String> _names(int no) {
    final PlannedRound? planned = round.planned;
    return <String>[
      for (final RoundGuest guest
          in planned?.guestsOf(no) ?? const <RoundGuest>[])
        if (guest.isThere) guest.name,
      if (!(planned?.isTeamPhones ?? false))
        for (final RoundMember member in round.present)
          if (member.team == no) ?member.name,
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (winners.isEmpty) {
      return RallyHero(
        kicker: strings.text('rally.reveal.places'),
        title: strings.text('rally.reveal.nobody'),
        lines: <String>[strings.text('rally.reveal.nobodyBody')],
      );
    }
    final List<int> teams = <int>[
      for (final RoundRank winner in winners) winner.team,
    ];
    final List<String> names = teams.length == 1
        ? _names(teams.single)
        : const <String>[];
    final bool isOwn = teams.contains(round.myTeam);
    return RallyHero(
      kicker: strings.text(
        teams.length > 1
            ? 'rally.reveal.tie'
            : isOwn
            ? 'rally.play.end.won'
            : 'rally.reveal.winner',
      ),
      title: joinedNames(strings, <String>[
        for (final int no in teams) teamName(strings, no),
      ]),
      animals: <String>[
        for (final int no in teams) teamLabel(strings, no).emoji,
      ].join(' '),
      lines: <String>[
        strings.plural('rally.play.end.points', winners.first.points.total),
        if (names.isNotEmpty) joinedNames(strings, names),
      ],
    );
  }
}

/// Wie weit eine Schätzung daneben lag, oder „Genau getroffen“.
String offByText(AppStrings strings, EstimateResult result, TeamGuess guess) {
  final PlanNumber off = result.offBy(guess);
  return off.thousandths == 0
      ? strings.text('rally.reveal.exact')
      : strings.text(
          'rally.reveal.off',
          params: <String, String>{'n': planNumberText(off, strings.language)},
        );
}
