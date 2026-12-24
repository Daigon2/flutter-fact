/// Womit die Spielleitung unterwegs antwortet (R17): eigene Worte, Punkte, wer
/// mitleitet.
///
/// Alle stehen in einem `StepSheet`.
library;

import 'dart:math';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ein Feld für einen eigenen Satz. Mehr als [maxLength] nimmt es nicht an.
class OwnWordsField extends StatelessWidget {
  /// Erzeugt es.
  const OwnWordsField({
    required this.label,
    required this.controller,
    required this.maxLength,
    required this.onChanged,
    super.key,
  });

  /// Das Eingabefeld.
  static const Key fieldKey = Key('lead-own-words');

  /// Was hineingehört.
  final String label;

  /// Der Text.
  final TextEditingController controller;

  /// So viele Zeichen, gezählt wie der Server.
  final int maxLength;

  /// Meldet jede Änderung.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => LabelledField(
    label: label,
    field: MeetTextField(
      key: fieldKey,
      controller: controller,
      maxLines: 4,
      isSentence: true,
      formatters: <TextInputFormatter>[
        TextInputFormatter.withFunction(
          (TextEditingValue before, TextEditingValue after) =>
              after.text.runes.length > maxLength ? before : after,
        ),
      ],
      onChanged: (_) => onChanged(),
    ),
  );
}

/// Punkte in Schritten, hinauf und hinunter.
class PointsStepper extends StatelessWidget {
  /// Erzeugt ihn.
  const PointsStepper({
    required this.points,
    required this.strings,
    required this.onChange,
    super.key,
  });

  /// Weniger.
  static const Key lessKey = Key('lead-points-less');

  /// Mehr.
  static const Key moreKey = Key('lead-points-more');

  /// Die Schrittweite.
  static const int step = 25;

  /// Bisher.
  final int points;

  /// Die Texte.
  final AppStrings strings;

  /// Meldet die neue Zahl.
  final ValueChanged<int> onChange;

  Widget _button(FactColors colors, Key key, IconData icon, int by) {
    const int most = PlanRules.maxAdjustment;
    final int next = max(-most, min(most, points + by));
    final VoidCallback? onTap = next == points ? null : () => onChange(next);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: strings.text(
        by < 0 ? 'rally.lead.points.less' : 'rally.lead.points.more',
        params: const <String, String>{'n': '$step'},
      ),
      excludeSemantics: true,
      onTap: onTap,
      child: IconButton.outlined(
        key: key,
        onPressed: onTap,
        icon: Icon(icon, size: 26),
        color: colors.ink,
        style: IconButton.styleFrom(
          minimumSize: const Size(56, 56),
          backgroundColor: colors.surface2,
          side: BorderSide(color: colors.border2, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String sign = points > 0
        ? '+'
        : points < 0
        ? '\u2212'
        : '';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        _button(colors, lessKey, Icons.remove, -step),
        Expanded(
          child: Semantics(
            container: true,
            liveRegion: true,
            label: pointsText(strings, points),
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '$sign${points.abs()}',
                  style: roundHeading(colors, 44),
                ),
              ),
            ),
          ),
        ),
        _button(colors, moreKey, Icons.add, step),
      ],
    );
  }
}

/// Was die Leitung einem Team schon gegeben oder abgezogen hat. Ein Eintrag
/// bleibt stehen, zurücknehmen heißt gegenbuchen.
class AdjustmentList extends StatelessWidget {
  /// Erzeugt die Liste.
  const AdjustmentList({
    required this.entries,
    required this.strings,
    required this.onUndo,
    super.key,
  });

  /// „Zurücknehmen“ am [i]-ten Eintrag.
  static Key undoKey(int i) => Key('lead-undo-$i');

  /// Die Einträge, der älteste zuerst.
  final List<PointsAdjustment> entries;

  /// Die Texte.
  final AppStrings strings;

  /// Bucht einen dagegen.
  final ValueChanged<PointsAdjustment> onUndo;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          Semantics(
            header: true,
            child: WholeWordText(
              strings.text('rally.lead.entries'),
              style: roundHeading(colors, 17),
            ),
          ),
          for (final (int i, PointsAdjustment entry) in entries.indexed)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: <Widget>[
                Semantics(
                  container: true,
                  child: WholeWordText(
                    '${pointsText(strings, entry.points)}: ${entry.reason}',
                    style: roundText(colors, size: 15, color: colors.ink),
                  ),
                ),
                Semantics(
                  container: true,
                  button: true,
                  label: strings.text(
                    'rally.lead.undoOf',
                    params: <String, String>{
                      'entry': pointsText(strings, entry.points),
                    },
                  ),
                  excludeSemantics: true,
                  onTap: () => onUndo(entry),
                  child: TextButton(
                    key: undoKey(i),
                    onPressed: () => onUndo(entry),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      foregroundColor: colors.redText,
                    ),
                    child: WholeWordText(
                      strings.text('rally.lead.undo'),
                      style: FactTypography.heading.copyWith(fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Wie [member] heißt. Ein Teamhandy hat keinen Namen, aber meist ein Team.
String leaderName(AppStrings strings, RoundSnapshot round, RoundMember member) {
  if (member.name case final String name) {
    return name;
  }
  final int? team = member.team;
  return team == null
      ? strings.text('rally.lead.leads.loose')
      : strings.text(
          'rally.lead.leads.phone',
          params: <String, String>{'team': teamName(strings, team)},
        );
}

/// „Nur du“ oder „Tom und Ben“.
String leadsText(AppStrings strings, RoundSnapshot round) {
  final List<RoundMember> leads = <RoundMember>[
    for (final RoundMember member in round.present)
      if (member.isLead) member,
  ];
  return leads.length < 2
      ? strings.text('rally.lead.leads.onlyMe')
      : joinedNames(strings, <String>[
          for (final RoundMember member in leads)
            leaderName(strings, round, member),
        ]);
}

/// „Wer leitet mit?“ (J244), vor dem Start und unterwegs.
class LeadsQuestion extends StatelessWidget {
  /// Erzeugt die Frage.
  const LeadsQuestion({
    required this.round,
    required this.strings,
    required this.isBusy,
    required this.onRun,
    super.key,
  });

  /// Jemand, der mitleiten kann.
  static Key memberKey(RoundMember member) =>
      Key('lead-member-${member.id.value}');

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Ist etwas unterwegs?
  final bool isBusy;

  /// Führt etwas aus.
  final Future<bool> Function(RoundAction action) onRun;

  Future<void> _toggle(BuildContext context, RoundMember member) async {
    final bool stops = member.isLead;
    final bool isSure = await confirmRound(
      context,
      title: strings.text(
        stops
            ? 'rally.lead.leads.stop'
            : member.name == null
            ? 'rally.lead.leads.askPhone'
            : 'rally.lead.leads.ask',
        params: <String, String>{'name': member.name ?? ''},
      ),
      body: strings.text(
        stops ? 'rally.lead.leads.stopBody' : 'rally.lead.leads.askBody',
      ),
      confirm: strings.text(
        stops ? 'rally.lead.leads.stopYes' : 'rally.lead.leads.yes',
      ),
      cancel: strings.text('rally.ui.cancel'),
    );
    if (isSure) {
      await onRun(stops ? DismissLead(member.id) : AppointLead(member.id));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      QuestionNote(strings.text('rally.lead.leads.body')),
      if (round.present.length < 2)
        QuestionNote(strings.text('rally.lead.leads.nobody')),
      for (final RoundMember member in round.present)
        StepChoice(
          key: memberKey(member),
          title: leaderName(strings, round, member),
          detail: member.isHost
              ? strings.text('rally.lead.leads.host')
              : member.isLead
              ? strings.text('rally.lead.leads.leads')
              : null,
          leading: TonedSymbol(
            member.name == null
                ? PlaySymbols.phone
                : member.isLead
                ? AppSymbols.team
                : BookSymbols.nameTag,
            size: 24,
          ),
          isChosen: member.isLead,
          onTap: member.isHost || isBusy
              ? null
              : () => reportDetached(
                  _toggle(context, member),
                  origin: 'rally.lead.leads',
                ),
        ),
    ],
  );
}
