/// Die Fragen der geplanten Runde (R16). Beim Anlegen stehen sie nacheinander,
/// auf „Deine Rallye“ öffnet jede Zeile ihre eigene.
///
/// Alle stehen in einem `StepSheet`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ein Satz unter einer Frage.
class QuestionNote extends StatelessWidget {
  /// Erzeugt ihn.
  const QuestionNote(
    this.text, {
    this.isProblem = false,
    this.isLive = false,
    super.key,
  });

  /// Der Satz.
  final String text;

  /// Stimmt etwas nicht? Dann rot, und der Vorleser sagt es sofort.
  final bool isProblem;

  /// Liest der Vorleser ihn auch sonst vor, sobald er sich ändert?
  final bool isLive;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      liveRegion: isProblem || isLive,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: WholeWordText(
          text,
          style: roundText(colors, color: isProblem ? colors.redText : null),
        ),
      ),
    );
  }
}

/// „Wer braucht ein Handy?“ (J241)
class PhonesQuestion extends StatelessWidget {
  /// Erzeugt die Frage.
  const PhonesQuestion({
    required this.naming,
    required this.strings,
    required this.onChoose,
    super.key,
  });

  /// Eine Antwort.
  static Key keyOf(RoundNaming naming) => Key('meet-phones-${naming.name}');

  /// Die bisherige Antwort.
  final RoundNaming naming;

  /// Die Texte.
  final AppStrings strings;

  /// Antwortet.
  final ValueChanged<RoundNaming> onChoose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      StepChoice(
        key: keyOf(RoundNaming.teams),
        title: strings.text('rally.meet.phones.team'),
        detail: strings.text('rally.meet.phones.teamBody'),
        leading: const InkSymbol(OutingSymbols.phone),
        isChosen: naming == RoundNaming.teams,
        onTap: () => onChoose(RoundNaming.teams),
      ),
      StepChoice(
        key: keyOf(RoundNaming.people),
        title: strings.text('rally.meet.phones.own'),
        detail: strings.text('rally.meet.phones.ownBody'),
        leading: const InkSymbol(AppSymbols.team),
        isChosen: naming == RoundNaming.people,
        onTap: () => onChoose(RoundNaming.people),
      ),
      // J246: Das gehört vor den Start und nicht erst ins Ergebnis.
      QuestionNote(strings.text('rally.meet.phones.coins')),
    ],
  );
}

/// „Wann trefft ihr euch?“ Für heute nur, was noch kommt (E-869).
class WhenQuestion extends StatefulWidget {
  /// Erzeugt die Frage.
  const WhenQuestion({
    required this.appointment,
    required this.cityTime,
    required this.strings,
    required this.onChange,
    this.isRefused = false,
    super.key,
  });

  /// „Steht noch nicht fest“.
  static const Key openKey = Key('meet-when-open');

  /// Der Tag in so vielen Tagen.
  static Key dayKey(int days) => Key('meet-when-day-$days');

  /// Diese Uhrzeit.
  static Key timeKey(int minute) => Key('meet-when-time-$minute');

  /// „Andere Uhrzeit“.
  static const Key otherTimeKey = Key('meet-when-other-time');

  /// Die Antwort bisher.
  final RoundAppointment? appointment;

  /// Was die Uhr dort zeigt, wo gespielt wird.
  final DateTime Function() cityTime;

  /// Hat der Server den Termin als vergangen abgelehnt?
  final bool isRefused;

  /// Die Texte.
  final AppStrings strings;

  /// Meldet jede Änderung.
  final ValueChanged<RoundAppointment?> onChange;

  @override
  State<WhenQuestion> createState() => WhenQuestionState();
}

/// Öffentlich, damit „Weiter“ nachfragen kann, ob der Termin noch gilt.
class WhenQuestionState extends State<WhenQuestion> {
  static const int _nextDays = 6;
  static const List<int> _hours = <int>[10, 11, 14, 16, 18];

  /// Weiter voraus plant niemand eine Rallye.
  static const int _farthest = 366;

  final GlobalKey _note = GlobalKey();
  Timer? _nextMinute;

  /// War die Uhrzeit aus der Eingabe schon vorbei? Sie gilt dann nicht.
  bool _isTypedPast = false;

  /// Diesen Termin hat der Server abgelehnt.
  RoundAppointment? _refused;

  RoundAppointment? get appointment => widget.appointment;
  DateTime get today => RoundAppointment(widget.cityTime()).day;

  @override
  void initState() {
    super.initState();
    _refused = widget.isRefused ? appointment : null;
    _tick();
  }

  @override
  void didUpdateWidget(WhenQuestion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRefused && !oldWidget.isRefused) {
      _refused = appointment;
    }
  }

  @override
  void dispose() {
    _nextMinute?.cancel();
    super.dispose();
  }

  /// Mit jeder Minute kann eine Uhrzeit wegfallen.
  void _tick() {
    _nextMinute = Timer(Duration(seconds: 60 - widget.cityTime().second), () {
      setState(_tick);
    });
  }

  /// Liegt der Termin noch vor uns? Sonst steht danach da, dass er vorbei ist.
  bool confirm() {
    if (!_isPast) {
      return true;
    }
    setState(() {});
    _showNote();
    return false;
  }

  /// Der Satz steht unter allem und wäre sonst hinter dem Knopf.
  void _showNote() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_note.currentContext case final BuildContext note) {
      reportDetached(
        Scrollable.ensureVisible(note, alignment: 1),
        origin: 'rally.meet.show_past',
      );
    }
  });

  bool get _isPast => appointment?.isPast(widget.cityTime()) ?? false;

  void _change(RoundAppointment? to) {
    setState(() => _isTypedPast = false);
    widget.onChange(to);
  }

  /// Der [day] mit der Uhrzeit von bisher, wenn es sie dort noch gibt.
  void _changeDay(DateTime day) {
    final RoundAppointment kept = RoundAppointment(
      day,
      minuteOfDay: appointment?.minuteOfDay,
    );
    _change(kept.isPast(widget.cityTime()) ? RoundAppointment(day) : kept);
  }

  Future<void> _pickDay(BuildContext context) async {
    final DateTime last = today.add(const Duration(days: _farthest));
    final DateTime wanted = appointment?.day ?? today;
    final DateTime? day = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: last,
      initialDate: wanted.isBefore(today) || wanted.isAfter(last)
          ? today
          : wanted,
      currentDate: today,
      builder: _calm,
    );
    if (day != null && mounted) {
      _changeDay(day);
    }
  }

  Future<void> _pickTime(BuildContext context, DateTime day) async {
    // Heute die nächste volle Stunde, sonst der Nachmittag.
    final int usual = day == today
        ? math.min(widget.cityTime().hour + 1, 23) * 60
        : 14 * 60;
    final int start = _isPast ? usual : appointment?.minuteOfDay ?? usual;
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start ~/ 60, minute: start % 60),
      initialEntryMode: TimePickerEntryMode.input,
      builder: _calmClock,
    );
    if (time == null || !mounted) {
      return;
    }
    final RoundAppointment picked = RoundAppointment(
      day,
      minuteOfDay: time.hour * 60 + time.minute,
    );
    if (picked.isPast(widget.cityTime())) {
      setState(() => _isTypedPast = true);
      _showNote();
    } else {
      _change(picked);
    }
  }

  /// Die Auswahl von Flutter läuft bei sehr großer Schrift über.
  static Widget _calm(BuildContext context, Widget? child) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!);

  /// Die Felder zeigen 24 Stunden, sobald die Sprache es so will, geprüft wird
  /// aber nach der Einstellung am Handy. Steht die auf zwölf, galt auf Deutsch
  /// keine Uhrzeit nach zwölf (P146).
  static Widget _calmClock(BuildContext context, Widget? child) {
    final bool isWanted = MediaQuery.alwaysUse24HourFormatOf(context);
    final TimeOfDayFormat shown = MaterialLocalizations.of(
      context,
    ).timeOfDayFormat(alwaysUse24HourFormat: isWanted);
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(alwaysUse24HourFormat: hourFormat(of: shown) != HourFormat.h),
      child: _calm(context, child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MaterialLocalizations words = MaterialLocalizations.of(context);
    final AppStrings strings = widget.strings;
    final DateTime today = this.today;
    final RoundAppointment? chosen = appointment;
    final int? away = chosen?.daysFrom(today);
    final List<int> times = <int>[
      if (chosen != null)
        for (final int hour in _hours)
          if (!RoundAppointment(
            chosen.day,
            minuteOfDay: hour * 60,
          ).isPast(widget.cityTime()))
            hour * 60,
    ];
    final bool isRefused = chosen != null && chosen == _refused;
    final String? problem = _isPast || _isTypedPast || isRefused
        ? strings.text('rally.meet.fail.past')
        : null;
    final bool isOther = away != null && (away < 0 || away > _nextDays);
    final int? time = chosen?.minuteOfDay;
    // Eine vergangene oder abgelehnte Uhrzeit sieht nicht gewählt aus (E-958).
    final int? valid = _isPast || isRefused ? null : time;
    final bool isOtherTime = valid != null && !times.contains(valid);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MeetChips(<Widget>[
          for (int days = 0; days <= _nextDays; days++)
            MeetChip(
              key: WhenQuestion.dayKey(days),
              label: days < 2
                  ? dayWord(strings, days)
                  : words.formatMediumDate(today.add(Duration(days: days))),
              isChosen: away == days,
              onTap: () => _changeDay(today.add(Duration(days: days))),
            ),
          MeetChip(
            label: isOther
                ? words.formatMediumDate(chosen!.day)
                : strings.text('rally.meet.when.otherDay'),
            icon: Icons.calendar_month_outlined,
            isChosen: isOther,
            onTap: () => reportDetached(
              _pickDay(context),
              origin: 'rally.meet.pick_day',
            ),
          ),
          MeetChip(
            key: WhenQuestion.openKey,
            label: strings.text('rally.meet.when.open'),
            isChosen: chosen == null,
            onTap: () => _change(null),
          ),
        ]),
        if (chosen != null) ...<Widget>[
          const SizedBox(height: 18),
          RoundQuestionBlock(
            question: strings.text('rally.meet.when.clock'),
            child: MeetChips(<Widget>[
              for (final int minute in times)
                MeetChip(
                  key: WhenQuestion.timeKey(minute),
                  label: clockText(context, minute),
                  isChosen: valid == minute,
                  onTap: () => _change(
                    RoundAppointment(chosen.day, minuteOfDay: minute),
                  ),
                ),
              MeetChip(
                key: WhenQuestion.otherTimeKey,
                label: isOtherTime
                    ? clockText(context, valid)
                    : strings.text('rally.meet.when.otherTime'),
                icon: Icons.schedule,
                isChosen: isOtherTime,
                onTap: () => reportDetached(
                  _pickTime(context, chosen.day),
                  origin: 'rally.meet.pick_time',
                ),
              ),
              MeetChip(
                label: strings.text('rally.meet.when.noTime'),
                isChosen: time == null,
                onTap: () => _change(RoundAppointment(chosen.day)),
              ),
            ]),
          ),
          if (problem != null ||
              times.isEmpty && away == 0 && time == null) ...<Widget>[
            const SizedBox(height: 10),
            QuestionNote(
              key: _note,
              problem ?? strings.text('rally.meet.when.late'),
              isProblem: problem != null,
            ),
          ],
        ],
      ],
    );
  }
}

/// Welcher Satz zur Gästeliste passt. Er sagt, wer sie sieht.
String guestsBodyKey(RoundNaming naming, {required bool hidesNames}) =>
    naming == RoundNaming.people
    ? 'rally.meet.guests.bodyOwn'
    : hidesNames
    ? 'rally.meet.guests.bodyLead'
    : 'rally.meet.guests.bodyTeams';

/// „Wer kommt?“ Namen lassen sich einzeln oder mit Komma getrennt eingeben.
class GuestsQuestion extends StatefulWidget {
  /// Erzeugt die Frage.
  const GuestsQuestion({
    required this.guests,
    required this.body,
    required this.strings,
    required this.onChange,
    this.onTyped,
    super.key,
  });

  /// Das Feld.
  static const Key fieldKey = Key('meet-guest-name');

  /// „Hinzufügen“.
  static const Key addKey = Key('meet-guest-add');

  /// Die Liste bisher.
  final List<String> guests;

  /// Wozu sie gut ist und wer sie sieht.
  final String body;

  /// Die Texte.
  final AppStrings strings;

  /// Meldet jede Änderung.
  final ValueChanged<List<String>> onChange;

  /// Ob im Feld noch etwas steht.
  final ValueChanged<bool>? onTyped;

  @override
  State<GuestsQuestion> createState() => GuestsQuestionState();
}

/// Öffentlich, damit „Weiter“ mitnimmt, was noch im Feld steht.
class GuestsQuestionState extends State<GuestsQuestion> {
  final TextEditingController _name = TextEditingController();
  final FocusNode _focus = FocusNode();
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Nimmt auf, was im Feld steht. `false`, wenn ein Name nicht geht. Er bleibt
  /// dann im Feld.
  bool addTyped() {
    final List<String> guests = <String>[...widget.guests];
    final List<String> refused = <String>[];
    String? problem;
    for (final String name in guestNamesIn(_name.text)) {
      final GuestProblem? found = guestProblemOf(name, guests);
      if (found == null) {
        guests.add(name);
      } else {
        refused.add(name);
        problem ??= _textOf(found, name);
      }
    }
    if (guests.length > widget.guests.length) {
      widget.onChange(guests);
    }
    setState(() {
      _name.text = refused.join(', ');
      _problem = problem;
    });
    widget.onTyped?.call(refused.isNotEmpty);
    return refused.isEmpty;
  }

  String _textOf(GuestProblem problem, String name) => switch (problem) {
    GuestProblem.unreadable => widget.strings.text('round.name.noLetter'),
    GuestProblem.tooLong => widget.strings.text(
      'round.name.tooLong',
      params: <String, String>{'n': '${RoundRules.maxNameLength}'},
    ),
    GuestProblem.twice => widget.strings.text(
      'rally.meet.guests.twice',
      params: <String, String>{'name': name},
    ),
    GuestProblem.full => widget.strings.text(
      'rally.meet.guests.full',
      params: <String, String>{'n': '${PlanRules.maxGuests}'},
    ),
  };

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = widget.strings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        QuestionNote(widget.body),
        LabelledField(
          label: strings.text('rally.meet.guests.field'),
          field: MeetTextField(
            key: GuestsQuestion.fieldKey,
            controller: _name,
            focusNode: _focus,
            hint: strings.text('rally.meet.guests.placeholder'),
            maxLines: 4,
            hasProblem: _problem != null,
            onChanged: (String typed) {
              widget.onTyped?.call(typed.trim().isNotEmpty);
              if (_problem != null) {
                setState(() => _problem = null);
              }
            },
            onSubmitted: () {
              addTyped();
              // Der nächste Name kommt gleich hinterher.
              _focus.requestFocus();
            },
          ),
        ),
        const SizedBox(height: 8),
        if (_problem case final String problem)
          QuestionNote(problem, isProblem: true),
        RoundQuietButton(
          key: GuestsQuestion.addKey,
          label: strings.text('rally.meet.guests.add'),
          onPressed: addTyped,
        ),
        const SizedBox(height: 14),
        if (widget.guests.isNotEmpty) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: RoundKicker(
              strings.plural('rally.meet.guests.count', widget.guests.length),
              color: context.factColors.ink2,
            ),
          ),
          const SizedBox(height: 8),
          MeetChips(<Widget>[
            for (final String guest in widget.guests)
              MeetChip(
                key: ValueKey<String>('meet-guest-$guest'),
                label: guest,
                icon: Icons.close,
                spoken: strings.text(
                  'rally.meet.guests.remove',
                  params: <String, String>{'name': guest},
                ),
                onTap: () => widget.onChange(<String>[
                  for (final String other in widget.guests)
                    if (other != guest) other,
                ]),
              ),
          ]),
        ],
      ],
    );
  }
}

/// „Wie viele Teams?“
class TeamsQuestion extends StatelessWidget {
  /// Erzeugt die Frage.
  const TeamsQuestion({
    required this.count,
    required this.strings,
    required this.onChoose,
    super.key,
  });

  /// So viele.
  static Key countKey(int count) => Key('meet-teams-$count');

  /// Wie viele es gerade sind.
  final int count;

  /// Die Texte.
  final AppStrings strings;

  /// Antwortet.
  final ValueChanged<int> onChoose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      QuestionNote(strings.text('rally.meet.teams.body')),
      MeetChips(<Widget>[
        for (int n = PlanRules.minTeams; n <= PlanRules.maxTeams; n++)
          MeetChip(
            key: countKey(n),
            label: '$n',
            spoken: strings.plural('rally.meet.teams.count', n),
            isChosen: n == count,
            onTap: () => onChoose(n),
          ),
      ]),
    ],
  );
}

/// Ein Textfeld auf diesen Seiten.
class MeetTextField extends StatelessWidget {
  /// Erzeugt das Feld.
  const MeetTextField({
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.hint,
    this.hasProblem = false,
    this.maxLines = 1,
    this.onSubmitted,
    this.isSentence = false,
    this.formatters,
    this.keyboardType,
    super.key,
  });

  /// Der Text.
  final TextEditingController controller;

  /// Meldet jede Änderung.
  final ValueChanged<String> onChanged;

  /// Der Fokus.
  final FocusNode? focusNode;

  /// Im leeren Feld.
  final String? hint;

  /// Roter Rand?
  final bool hasProblem;

  /// Mehr als eine Zeile, wenn man eine Liste hineinkopieren kann. In einem
  /// einzeiligen Feld fielen die Umbrüche weg, und aus zehn Namen würde einer.
  final int maxLines;

  /// „Fertig“ auf der Tastatur.
  final VoidCallback? onSubmitted;

  /// Ein Satz statt eines Namens: Dann hilft die Tastatur beim Schreiben.
  final bool isSentence;

  /// Was das Feld annimmt.
  final List<TextInputFormatter>? formatters;

  /// Die Tastatur, ohne Angabe die für Text.
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    OutlineInputBorder border(Color color, [double width = 1.5]) =>
        OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: color, width: width),
        );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 2,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        onSubmitted: (_) => onSubmitted?.call(),
        // Sonst klappt die Tastatur nach jedem Namen zu.
        onEditingComplete: onSubmitted == null ? null : () {},
        textCapitalization: isSentence
            ? TextCapitalization.sentences
            : TextCapitalization.words,
        inputFormatters: formatters,
        minLines: 1,
        maxLines: maxLines,
        keyboardType: keyboardType ?? TextInputType.text,
        textInputAction: TextInputAction.done,
        autocorrect: isSentence,
        style: FactTypography.heading.copyWith(fontSize: 17, color: colors.ink),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: FactTypography.heading.copyWith(
            fontSize: 17,
            color: colors.ink3Text,
          ),
          filled: true,
          fillColor: colors.surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          enabledBorder: border(hasProblem ? colors.red : colors.border2),
          focusedBorder: border(colors.red, 2),
        ),
      ),
    );
  }
}
