/// Die Bausteine der geplanten Runde (R16): Fahne, Termin, Zeilen, Namen.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/chip_label.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';

/// Der Name von Team [no].
String teamName(AppStrings strings, int no) => teamLabel(strings, no).name;

/// Die Teams, die es gibt. Nach dem Start fehlen die, die leer blieben.
List<int> teamNumbers(RoundSnapshot round) => round.teams.isNotEmpty
    ? <int>[for (final RoundTeam team in round.teams) team.no]
    : <int>[for (int no = 1; no <= round.teamCount; no++) no];

/// „Füchse, Eulen und Igel“.
String joinedNames(AppStrings strings, List<String> names) => names.length < 2
    ? names.join()
    : strings.text(
        'rally.meet.and',
        params: <String, String>{
          'a': names.take(names.length - 1).join(', '),
          'b': names.last,
        },
      );

/// Wie die Leitung heißt, mitten im Satz. Leiten mehrere, ist es die erste.
String leadName(AppStrings strings, RoundSnapshot round) {
  for (final RoundMember member in round.present) {
    if (member.isHost) {
      return member.name ?? strings.text('rally.meet.guest.host');
    }
  }
  return strings.text('rally.meet.guest.host');
}

/// Der Termin in Worten, wie auf der Uhr der Stadt: „Samstag, 15. Mai 2027,
/// 14:00 Uhr“.
String appointmentText(
  BuildContext context,
  AppStrings strings,
  RoundAppointment? appointment,
) {
  if (appointment == null) {
    return strings.text('rally.meet.home.noDate');
  }
  final MaterialLocalizations words = MaterialLocalizations.of(context);
  final String day = words.formatFullDate(appointment.day);
  return appointment.minuteOfDay == null
      ? day
      : strings.text(
          'rally.meet.home.at',
          params: <String, String>{
            'day': day,
            'time': clockText(context, appointment.minuteOfDay!),
          },
        );
}

/// Eine Uhrzeit ohne „Uhr“.
String clockText(BuildContext context, int minuteOfDay) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

/// „Heute“, „Morgen“, „In 3 Tagen“ oder dass er vorbei ist.
String dayWord(AppStrings strings, int days) => switch (days) {
  0 => strings.text('rally.meet.when.today'),
  1 => strings.text('rally.meet.when.tomorrow'),
  < 0 => strings.text('rally.meet.home.past'),
  _ => strings.plural('rally.meet.home.inDays', days),
};

/// Die Fahne eines Teams: seine Farbe und die ersten Buchstaben, damit niemand
/// Farben unterscheiden muss.
class TeamFlag extends StatelessWidget {
  /// Erzeugt die Fahne.
  const TeamFlag(this.no, {required this.strings, this.size = 36, super.key});

  /// Die Nummer des Teams.
  final int no;

  /// Die Texte.
  final AppStrings strings;

  /// Kantenlänge.
  final double size;

  // Weiß darauf hat überall mindestens 4,5 zu 1, und keine zwei sehen bei
  // einer Farbschwäche gleich aus. Misst `team_look_test.dart` (E-876).
  static const List<Color> _colors = <Color>[
    Color(0xFFB45309),
    Color(0xFFAD1500),
    Color(0xFF7653B6),
    Color(0xFF7A4B2A),
    Color(0xFF4B7C46),
    Color(0xFF076E7E),
    Color(0xFF214E97),
    Color(0xFF4A5160),
  ];

  /// Die Farbe von Team [no].
  static Color colorOf(int no) => _colors[(no - 1) % _colors.length];

  /// Dieselbe Farbe für einen Balken ohne Schrift, im Dunkeln heller.
  static Color lineOf(BuildContext context, int no) {
    final FactColors colors = context.factColors;
    return readableInkOn(
      colorOf(no),
      grounds: <Color>[colors.surface2, colors.surface, colors.bg],
      minimum: readableLargeTextContrast,
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colorOf(no),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        String.fromCharCodes(teamName(strings, no).runes.take(2)),
        textScaler: TextScaler.noScaling,
        style: FactTypography.emphasis.copyWith(
          fontSize: size * 0.42,
          height: 1,
          color: const Color(0xFFFFFFFF),
        ),
      ),
    ),
  );
}

/// Wann und wo, das Wichtigste auf jeder Seite einer Verabredung.
class AppointmentCard extends StatelessWidget {
  /// Erzeugt die Karte.
  const AppointmentCard({
    required this.round,
    required this.strings,
    this.now,
    this.onOpen,
    super.key,
  });

  /// „Ansehen“, wenn die Karte unter „Spielen“ steht.
  static Key openKey(RoundSnapshot round) =>
      Key('appointment-${round.id.value}');

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Serverzeit, ohne Angabe die des Stands.
  final DateTime? now;

  /// Öffnet die Seite.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final PlannedRound planned = round.planned!;
    final DateTime at = now ?? round.serverNow;
    final RoundAppointment? on = planned.settings.appointment;
    final int? days = on?.daysFrom(planned.todayAt(at));
    // Eine Uhrzeit braucht den Zusatz nur, wenn hier eine andere gilt.
    final bool isFarAway =
        on?.minuteOfDay != null &&
        at.toLocal().timeZoneOffset != planned.cityOffset;
    return RoundCard(
      isAccent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: <Widget>[
          if (round.state == RoundState.running)
            RoundKicker(strings.text('rally.meet.home.running'))
          else if (round.state == RoundState.revealing)
            RoundKicker(strings.text('rally.reveal.own.title'))
          else if (days != null)
            RoundKicker(dayWord(strings, days)),
          Semantics(
            header: true,
            child: WholeWordText(
              planned.settings.title,
              style: roundHeading(colors, 23),
            ),
          ),
          WholeWordText(
            appointmentText(context, strings, on),
            style: roundText(colors, size: 15, color: colors.ink),
          ),
          if (isFarAway)
            WholeWordText(
              strings.text('rally.meet.home.localTime'),
              style: roundText(colors, size: 13),
            ),
          if (planned.place.isNotEmpty)
            WholeWordText(
              strings.text(
                'rally.meet.home.place',
                params: <String, String>{'place': planned.place},
              ),
              style: roundText(colors, size: 15),
            ),
          if (round.me.isLead && onOpen != null)
            WholeWordText(
              strings.text('rally.meet.home.leading'),
              style: roundText(colors, size: 13),
            ),
          if (onOpen != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: RoundMainButton(
                key: openKey(round),
                label: strings.text('rally.meet.home.open'),
                onPressed: onOpen,
              ),
            ),
        ],
      ),
    );
  }
}

/// Eine Zeile mit Zeichen, Titel und Wert. Antippen führt weiter.
class MeetRow extends StatelessWidget {
  /// Erzeugt die Zeile.
  const MeetRow({
    required this.leading,
    required this.title,
    this.detail,
    this.label,
    this.trailing,
    this.onTap,
    super.key,
  });

  /// Ein Zeichen in Farbe und Größe der Zeile oder eine [TeamFlag].
  final Widget leading;

  /// Worum es geht.
  final String title;

  /// Was dort gerade gilt.
  final String? detail;

  /// Was der Vorleser sagt, wenn Titel und Wert nicht reichen.
  final String? label;

  /// Rechts, ohne Angabe ein Pfeil, wenn man tippen kann.
  final Widget? trailing;

  /// Antippen.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          spacing: 14,
          children: <Widget>[
            IconTheme.merge(
              data: IconThemeData(size: 24, color: colors.ink2),
              child: ExcludeSemantics(child: leading),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 2,
                children: <Widget>[
                  WholeWordText(
                    title,
                    style: FactTypography.heading.copyWith(
                      fontSize: 16,
                      height: 1.25,
                      color: colors.ink,
                    ),
                  ),
                  if (detail case final String detail)
                    WholeWordText(detail, style: roundText(colors, size: 13.5)),
                ],
              ),
            ),
            ?trailing ??
                (onTap == null
                    ? null
                    : Icon(Icons.chevron_right, size: 20, color: colors.ink3)),
          ],
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: onTap != null,
        label: label,
        excludeSemantics: label != null,
        onTap: onTap,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: onTap, child: row),
        ),
      ),
    );
  }
}

/// Mehrere [MeetRow] untereinander, mit Linien dazwischen.
class MeetRows extends StatelessWidget {
  /// Erzeugt die Liste.
  const MeetRows(this.rows, {super.key});

  /// Die Zeilen.
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => RoundCard(
    padding: EdgeInsets.zero,
    child: ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final (int i, Widget row) in rows.indexed) ...<Widget>[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: context.factColors.border,
              ),
            row,
          ],
        ],
      ),
    ),
  );
}

/// Ein kleiner Knopf mit Wort: ein Name, ein Tag, eine Zahl.
class MeetChip extends StatelessWidget {
  /// Erzeugt ihn.
  const MeetChip({
    required this.label,
    required this.onTap,
    this.isChosen = false,
    this.isCrossed = false,
    this.icon,
    this.spoken,
    super.key,
  });

  /// Was daraufsteht.
  final String label;

  /// Antippen, `null` macht ein Schildchen daraus.
  final VoidCallback? onTap;

  /// Ausgewählt.
  final bool isChosen;

  /// Durchgestrichen und blass: Die Person fehlt.
  final bool isCrossed;

  /// Ein Zeichen dahinter.
  final IconData? icon;

  /// Was der Vorleser sagt, ohne Angabe [label].
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color ink = isCrossed ? colors.ink3Text : colors.ink;
    return Semantics(
      container: true,
      button: onTap != null,
      selected: isChosen ? true : null,
      label: spoken ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: isChosen
            ? Color.alphaBlend(colors.redSoft, colors.surface)
            : isCrossed
            ? colors.surface2
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          side: BorderSide(
            color: isChosen ? colors.red : colors.border2,
            width: isChosen ? 2 : 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: <Widget>[
                  Flexible(
                    child: DefaultTextStyle.merge(
                      style: FactTypography.heading.copyWith(
                        fontSize: 15,
                        height: 1.25,
                        color: ink,
                        decoration: isCrossed
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: ink,
                      ),
                      child: ChipLabel(label),
                    ),
                  ),
                  if (icon case final IconData icon)
                    Icon(icon, size: 18, color: colors.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mehrere [MeetChip] nebeneinander.
class MeetChips extends StatelessWidget {
  /// Erzeugt die Reihe.
  const MeetChips(this.chips, {super.key});

  /// Die Chips.
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: chips);
}
