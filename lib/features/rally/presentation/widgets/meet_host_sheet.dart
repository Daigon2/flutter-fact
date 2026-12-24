/// Das Frageblatt über „Deine Rallye“ (R16): dieselben Fragen wie beim Anlegen,
/// jede für sich.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:flutter/material.dart';

/// Was sich ändern lässt.
enum MeetEdit {
  /// Tag und Uhrzeit.
  when,

  /// Die Gästeliste.
  guests,

  /// Ein Handy je Team oder jeder mit eigenem.
  phones,

  /// Wie viele Teams.
  teams,

  /// Wie sie entstehen.
  split,

  /// Eine Person in ein anderes Team setzen.
  move,

  /// Das Handy der Leitung spielt für ein Team.
  mine,

  /// Wer mitleitet (R17).
  leads,
}

/// Das Zeichen zu jeder Art, die Leute einzuteilen.
AppSymbol splitSymbol(TeamAssignment how) => switch (how) {
  TeamAssignment.draw => PlaySymbols.dice,
  TeamAssignment.choose => OutingSymbols.hand,
  TeamAssignment.fixed => BookSymbols.pencil,
};

/// Jemand, den die Leitung abhakt oder umsetzt: ein Name von der Liste oder
/// eine Person mit eigenem Handy.
sealed class Mover {
  const Mover();

  /// Der Name.
  String get name;

  /// Das Team, wenn es schon eins gibt.
  int? get team;

  /// Ist die Person da?
  bool get isThere;

  /// Der Chip mit dem Namen.
  Key get key => ValueKey<String>('meet-person-$name');

  /// Hakt sie ab.
  RoundAction mark({required bool isThere});

  /// Setzt sie in [team].
  RoundAction moveTo(int team);
}

/// Ein Name von der Gästeliste.
final class GuestMover extends Mover {
  /// Erzeugt ihn.
  const GuestMover(this.guest);

  /// Der Eintrag.
  final RoundGuest guest;

  @override
  String get name => guest.name;

  @override
  int? get team => guest.team;

  @override
  bool get isThere => guest.isThere;

  @override
  RoundAction mark({required bool isThere}) =>
      MarkGuest(guest.name, isThere: isThere);

  @override
  RoundAction moveTo(int team) => PlaceGuest(guest.name, team);

  // Der Stand kommt laufend neu, gemeint ist derselbe Name.
  @override
  bool operator ==(Object other) =>
      other is GuestMover && other.guest.name == guest.name;

  @override
  int get hashCode => guest.name.hashCode;
}

/// Eine Person mit eigenem Handy.
final class MemberMover extends Mover {
  /// Erzeugt sie.
  const MemberMover(this.member, this.name);

  /// Die Person.
  final RoundMember member;

  @override
  final String name;

  @override
  int? get team => member.team;

  @override
  bool get isThere => member.isThere;

  @override
  Key get key => ValueKey<String>('meet-person-${member.id.value}');

  @override
  RoundAction mark({required bool isThere}) =>
      MarkMember(member.id, isThere: isThere);

  @override
  RoundAction moveTo(int team) => MoveMember(member.id, team);

  @override
  bool operator ==(Object other) =>
      other is MemberMover && other.member.id == member.id;

  @override
  int get hashCode => member.id.hashCode;
}

/// Das Blatt. Was angetippt ist, gilt erst mit „Fertig“, außer eine Antwort
/// führt gleich weiter.
class MeetHostSheet extends StatefulWidget {
  /// Erzeugt das Blatt.
  const MeetHostSheet({
    required this.edit,
    required this.round,
    required this.cityTime,
    required this.failure,
    required this.isBusy,
    required this.mover,
    required this.strings,
    required this.onRun,
    required this.onClose,
    super.key,
  });

  /// „Fertig“.
  static const Key doneKey = Key('meet-sheet-done');

  /// Ein Team zur Wahl.
  static Key teamKey(int no) => Key('meet-sheet-team-$no');

  /// Eine Art, die Teams zu bilden.
  static Key splitKey(TeamAssignment how) => Key('meet-split-${how.name}');

  /// „Ich spiele selbst mit“.
  static const Key leadPlaysKey = Key('meet-lead-plays');

  /// Die Frage.
  final MeetEdit edit;

  /// Die Verabredung.
  final RoundSnapshot round;

  /// Was die Uhr der Stadt zeigt.
  final DateTime Function() cityTime;

  /// Warum das Letzte nicht ging.
  final RallyFailure? failure;

  /// Ist etwas unterwegs?
  final bool isBusy;

  /// Um wen es bei [MeetEdit.move] geht.
  final Mover? mover;

  /// Die Texte.
  final AppStrings strings;

  /// Führt etwas aus.
  final Future<bool> Function(RoundAction action) onRun;

  /// Schließt das Blatt.
  final VoidCallback onClose;

  @override
  State<MeetHostSheet> createState() => _MeetHostSheetState();
}

class _MeetHostSheetState extends State<MeetHostSheet> {
  final GlobalKey<GuestsQuestionState> _guestField =
      GlobalKey<GuestsQuestionState>();
  final GlobalKey<WhenQuestionState> _whenField =
      GlobalKey<WhenQuestionState>();

  late RoundAppointment? _when = _settings.appointment;
  late List<String> _guests = <String>[
    for (final RoundGuest guest in _planned.guests) guest.name,
  ];
  late int _teams = widget.round.teamCount;

  PlannedRound get _planned => widget.round.planned!;
  RoundSettings get _settings => _planned.settings;

  Future<void> _finish(RoundAction? action) async {
    final bool isDone = action == null || await widget.onRun(action);
    if (isDone && mounted) {
      widget.onClose();
    }
  }

  void _send(RoundAction? action) =>
      reportDetached(_finish(action), origin: 'rally.meet.edit');

  void _done() {
    switch (widget.edit) {
      case MeetEdit.when:
        if (_when == _settings.appointment) {
          _send(null);
        } else if (_whenField.currentState?.confirm() ?? true) {
          _send(ChangeSettings(_settings.at(_when)));
        }
      case MeetEdit.guests:
        // Was noch im Feld steht, war auch gemeint. Danach ist [_guests] neu.
        if (_guestField.currentState?.addTyped() ?? true) {
          _send(SetGuests(_guests));
        }
      case MeetEdit.teams:
        _send(
          _teams == widget.round.teamCount
              ? null
              : ChangeSettings(_settings.copyWith(teamCount: _teams)),
        );
      case MeetEdit.phones ||
          MeetEdit.split ||
          MeetEdit.move ||
          MeetEdit.mine ||
          MeetEdit.leads:
        widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = widget.strings;
    // Diese beiden sind mit einem Tipp beantwortet.
    final bool isOneTap =
        widget.edit == MeetEdit.move || widget.edit == MeetEdit.mine;
    return StepSheet(
      page: 0,
      step: 1,
      stepCount: 1,
      kind: StepSheetKind.list,
      title: switch (widget.edit) {
        MeetEdit.when => strings.text('rally.meet.when.title'),
        MeetEdit.guests => strings.text('rally.meet.guests.title'),
        MeetEdit.phones => strings.text('rally.meet.phones.title'),
        MeetEdit.teams => strings.text('rally.meet.teams.title'),
        MeetEdit.split => strings.text('rally.meet.split.title'),
        MeetEdit.move => strings.text(
          'rally.meet.split.move',
          params: <String, String>{'name': widget.mover?.name ?? ''},
        ),
        MeetEdit.mine => strings.text('rally.meet.connect.mine'),
        MeetEdit.leads => strings.text('rally.lead.leads'),
      },
      onClose: widget.onClose,
      action: isOneTap
          ? null
          : PrimaryButton(
              key: MeetHostSheet.doneKey,
              label: strings.text(
                widget.isBusy ? 'round.sending' : 'rally.meet.done',
              ),
              onPressed: widget.isBusy ? null : _done,
            ),
      children: <Widget>[
        if (widget.failure case final RallyFailure failure
            when failure is! AppointmentPast)
          QuestionNote(
            roundFailureText(context, failure, strings),
            isProblem: true,
          ),
        switch (widget.edit) {
          MeetEdit.when => WhenQuestion(
            key: _whenField,
            appointment: _when,
            cityTime: widget.cityTime,
            isRefused: widget.failure is AppointmentPast,
            strings: strings,
            onChange: (RoundAppointment? when) => setState(() => _when = when),
          ),
          MeetEdit.guests => GuestsQuestion(
            key: _guestField,
            guests: _guests,
            body: strings.text(
              guestsBodyKey(_planned.naming, hidesNames: _planned.hidesNames),
            ),
            strings: strings,
            onChange: (List<String> guests) => setState(() => _guests = guests),
          ),
          MeetEdit.phones => _phones(strings),
          MeetEdit.teams => TeamsQuestion(
            count: _teams,
            strings: strings,
            onChoose: (int teams) => setState(() => _teams = teams),
          ),
          MeetEdit.split => _split(strings),
          MeetEdit.move => _pick(strings, widget.mover!.team, (int no) {
            _send(widget.mover!.moveTo(no));
          }),
          MeetEdit.mine => _mine(strings),
          MeetEdit.leads => LeadsQuestion(
            round: widget.round,
            strings: strings,
            isBusy: widget.isBusy,
            onRun: widget.onRun,
          ),
        },
      ],
    );
  }

  Widget _phones(AppStrings strings) => widget.round.present.length > 1
      ? QuestionNote(strings.text('rally.meet.phones.fixed'))
      : PhonesQuestion(
          naming: _planned.naming,
          strings: strings,
          onChoose: (RoundNaming naming) => _send(
            naming == _planned.naming
                ? null
                : ChangeSettings(
                    _settings.copyWith(
                      naming: naming,
                      // Teamhandys haben keine Namen, also wählt dort niemand.
                      assignment: TeamAssignment.draw,
                    ),
                  ),
          ),
        );

  Widget _split(AppStrings strings) {
    StepChoice choice(TeamAssignment how, String title, String detail) =>
        StepChoice(
          key: MeetHostSheet.splitKey(how),
          title: strings.text(title),
          detail: strings.text(detail),
          leading: InkSymbol(splitSymbol(how)),
          isChosen: _settings.assignment == how,
          onTap: () => reportDetached(
            widget.onRun(ChangeSettings(_settings.copyWith(assignment: how))),
            origin: 'rally.meet.split',
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        choice(
          TeamAssignment.draw,
          'rally.meet.split.draw',
          'rally.meet.split.drawBody',
        ),
        choice(
          TeamAssignment.choose,
          'rally.meet.split.choose',
          'rally.meet.split.chooseBody',
        ),
        choice(
          TeamAssignment.fixed,
          'rally.meet.split.fixed',
          'rally.meet.split.fixedBody',
        ),
        // „Ich spiele mit“ meint, wer die Rallye angelegt hat.
        if (widget.round.me.isHost) ...<Widget>[
          const SizedBox(height: 10),
          StepChoice(
            key: MeetHostSheet.leadPlaysKey,
            title: strings.text('rally.meet.split.leadPlays'),
            detail: strings.text('rally.meet.split.leadPlaysBody'),
            leading: Icon(
              _planned.leadPlays
                  ? Icons.check_box
                  : Icons.check_box_outline_blank,
            ),
            isChosen: _planned.leadPlays,
            onTap: () => reportDetached(
              widget.onRun(SetLeadPlays(plays: !_planned.leadPlays)),
              origin: 'rally.meet.lead_plays',
            ),
          ),
        ],
      ],
    );
  }

  Widget _pick(
    AppStrings strings,
    int? chosen,
    ValueChanged<int> onPick, {
    bool Function(int no)? isFree,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final int no in teamNumbers(widget.round))
        if (isFree?.call(no) ?? true)
          StepChoice(
            key: MeetHostSheet.teamKey(no),
            title: teamName(strings, no),
            leading: TeamFlag(no, strings: strings, size: 32),
            isChosen: no == chosen,
            onTap: no == chosen ? widget.onClose : () => onPick(no),
          ),
    ],
  );

  Widget _mine(AppStrings strings) {
    final int? mine = widget.round.me.team;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        QuestionNote(strings.text('rally.meet.guest.coins')),
        _pick(
          strings,
          mine,
          (int no) => _send(ChooseTeam(no)),
          isFree: (int no) => no == mine || widget.round.phoneOf(no) == null,
        ),
        if (mine != null)
          StepChoice(
            title: strings.text('rally.meet.connect.mineNone'),
            leading: const Icon(Icons.close),
            onTap: () => _send(const ChooseTeam(null)),
          ),
      ],
    );
  }
}
