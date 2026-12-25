/// Die Blätter der Spielleitung unterwegs (R17). Was die Teams trifft, steht
/// vorher in einem Satz da.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:flutter/material.dart';

/// Worum es auf einem Blatt geht.
enum LeadQuestion {
  /// Eine Nachricht an alle.
  message,

  /// Eine Station schließen.
  stations,

  /// Was gegen zu wenig Zeit hilft.
  time,

  /// Ein Team.
  team,

  /// Seine Punkte.
  points,

  /// Um welches Team es geht, im Finale.
  scores,

  /// Alles Seltene.
  more,

  /// Der Code für ein weiteres Handy.
  spare,

  /// Wer mitleitet.
  leads,
}

/// Ein Blatt, samt Team und Eintrag, um den es geht.
typedef LeadTask = ({LeadQuestion ask, int team, PointsAdjustment? undo});

/// Das Blatt zu [ask].
LeadTask leadTask(LeadQuestion ask, {int team = 0, PointsAdjustment? undo}) =>
    (ask: ask, team: team, undo: undo);

/// Das Blatt.
class LeadRunSheet extends StatefulWidget {
  /// Erzeugt es.
  const LeadRunSheet({
    required this.task,
    required this.round,
    required this.lead,
    required this.now,
    required this.left,
    required this.short,
    required this.invite,
    required this.strings,
    required this.failure,
    required this.isBusy,
    required this.onRun,
    required this.onAsk,
    required this.onBack,
    required this.onDone,
    required this.onClose,
    super.key,
  });

  /// „Abschicken“ oder „Eintragen“.
  static const Key sendKey = Key('lead-send');

  /// Ein fertiger Satz.
  static Key phraseKey(LeadPhrase phrase) => Key('lead-phrase-${phrase.name}');

  /// Eine Station.
  static Key stationKey(int no) => Key('lead-station-$no');

  /// Ein Team.
  static Key teamKey(int no) => Key('lead-pick-$no');

  /// „15 Minuten dazu“.
  static const Key extendKey = Key('lead-extend');

  /// „Station schließen“.
  static const Key closeKey = Key('lead-close');

  /// „Alle zum Ziel rufen“.
  static const Key callKey = Key('lead-call');

  /// „Zum Finale“.
  static const Key endKey = Key('lead-end');

  /// „Punkte ändern“.
  static const Key pointsKey = Key('lead-points');

  /// Aus der Wertung und zurück.
  static const Key excludeKey = Key('lead-exclude');

  /// „Handy trennen“.
  static const Key freeKey = Key('lead-free');

  /// „Spielleitung“.
  static const Key leadsKey = Key('lead-leads');

  /// Zum Code.
  static const Key spareKey = Key('lead-spare');

  /// Welches.
  final LeadTask task;

  /// Die laufende Runde.
  final RoundSnapshot round;

  /// Der Blick der Leitung.
  final LeadSight lead;

  /// Serverzeit, ohne Netz die des letzten Stands.
  final DateTime now;

  /// Wie viel Zeit bleibt, `null` ohne Zeitlimit.
  final Duration? left;

  /// Die Teams, denen sie nach Plan nicht reicht.
  final List<int> short;

  /// Der Code für ein weiteres Handy.
  final RoundInvite? invite;

  /// Die Texte.
  final AppStrings strings;

  /// Warum das Letzte nicht ging.
  final RallyFailure? failure;

  /// Ist etwas unterwegs?
  final bool isBusy;

  /// Führt etwas aus und sagt danach `said`.
  final Future<bool> Function(RoundAction action, {String? said}) onRun;

  /// Öffnet ein weiteres Blatt darüber.
  final ValueChanged<LeadTask> onAsk;

  /// Zum Blatt darunter.
  final VoidCallback? onBack;

  /// Erledigt: ein Blatt zurück, oder zu.
  final VoidCallback onDone;

  /// Alles zu.
  final VoidCallback onClose;

  @override
  State<LeadRunSheet> createState() => _LeadRunSheetState();
}

class _LeadRunSheetState extends State<LeadRunSheet> {
  /// Eigene Worte, bei einer Nachricht oder als Grund.
  final TextEditingController _words = TextEditingController();
  late int _points = -(widget.task.undo?.points ?? 0);
  late String? _reason = widget.task.undo == null
      ? null
      : _strings.text('rally.lead.reason.undo');

  AppStrings get _strings => widget.strings;
  RoundSnapshot get _round => widget.round;
  PlannedRound get _planned => widget.round.planned!;
  LeadSight get _lead => widget.lead;
  int get _team => widget.task.team;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String _text(String key, [Map<String, String> params = const {}]) =>
      _strings.text(key, params: params);

  void _do(Future<void> work, String what) =>
      reportDetached(work, origin: 'rally.lead.$what');

  /// Sendet [action]. Klappt es, ist das Blatt erledigt.
  Future<void> _finish(RoundAction action, String said) async {
    if (await widget.onRun(action, said: said) && mounted) {
      widget.onDone();
    }
  }

  void _send(RoundAction action, String said) =>
      _do(_finish(action, said), 'send');

  /// Erst fragen, dann senden.
  Future<void> _confirm(
    RoundAction action, {
    required String title,
    required String body,
    required String yes,
    String? said,
    String? no,
  }) async {
    if (await confirmRound(
          context,
          title: title,
          body: body,
          confirm: yes,
          cancel: no ?? _text('rally.ui.cancel'),
        ) &&
        mounted &&
        await widget.onRun(action, said: said) &&
        mounted) {
      widget.onDone();
    }
  }

  String _names(Iterable<int> teams) => joinedNames(_strings, <String>[
    for (final int no in teams) teamName(_strings, no),
  ]);

  @override
  Widget build(BuildContext context) {
    final LeadQuestion ask = widget.task.ask;
    final Duration? left = widget.left;
    return StepSheet(
      page: 0,
      step: 1,
      stepCount: 1,
      kind: ask == LeadQuestion.stations
          ? StepSheetKind.list
          : StepSheetKind.question,
      title: switch (ask) {
        LeadQuestion.message => _text('rally.lead.message.title'),
        LeadQuestion.stations => _text('rally.lead.close.title'),
        LeadQuestion.time when left == null => _text('rally.lead.noLimit'),
        LeadQuestion.time when left == Duration.zero => _text(
          'rally.lead.timeUp',
        ),
        LeadQuestion.time => _strings.plural(
          'rally.lead.minutesLeft',
          (left!.inSeconds / 60).ceil(),
        ),
        LeadQuestion.team => teamName(_strings, _team),
        LeadQuestion.scores => _text('rally.reveal.changePoints'),
        LeadQuestion.points => _text(
          'rally.lead.points.title',
          <String, String>{'team': teamName(_strings, _team)},
        ),
        LeadQuestion.more => _text('rally.lead.more'),
        LeadQuestion.spare => _text(
          _planned.isTeamPhones ? 'rally.lead.spare' : 'rally.lead.join',
        ),
        LeadQuestion.leads => _text('rally.lead.leads'),
      },
      onClose: widget.onClose,
      onBack: widget.onBack,
      action: switch (ask) {
        LeadQuestion.message => _withWords(
          _button(
            'rally.lead.message.send',
            _typed.isEmpty
                ? null
                : () => _sendMessage(SendMessage.text(_typed)),
          ),
        ),
        LeadQuestion.points => _withWords(
          _button(
            'rally.lead.points.save',
            _points == 0 || _why.isEmpty
                ? null
                : () => _send(
                    AdjustPoints(_team, PointsAdjustment(_points, _why)),
                    _text('rally.lead.points.saved'),
                  ),
          ),
        ),
        _ => null,
      },
      children: <Widget>[
        if (widget.failure case final RallyFailure failure)
          QuestionNote(
            roundFailureText(context, failure, _strings),
            isProblem: true,
          ),
        ...switch (ask) {
          LeadQuestion.message => _message(),
          LeadQuestion.stations => _stations(),
          LeadQuestion.time => _time(),
          LeadQuestion.team => _teamSheet(),
          LeadQuestion.points => _pointsSheet(),
          LeadQuestion.scores => _scores(),
          LeadQuestion.more => _more(),
          LeadQuestion.spare => _spare(),
          LeadQuestion.leads => <Widget>[
            LeadsQuestion(
              round: _round,
              strings: _strings,
              isBusy: widget.isBusy,
              onRun: widget.onRun,
            ),
          ],
        },
      ],
    );
  }

  Widget _button(String key, VoidCallback? onPressed) => PrimaryButton(
    key: LeadRunSheet.sendKey,
    label: _text(widget.isBusy ? 'round.sending' : key),
    onPressed: widget.isBusy ? null : onPressed,
  );

  /// Das eigene Textfeld steht fest über seinem Knopf, sonst läge es anfangs
  /// dahinter (E-957). Bei großer Schrift rollt es mit, da bliebe für den Rest
  /// kein Platz.
  bool get _areWordsFixed => MediaQuery.textScalerOf(context).scale(10) <= 13;

  Widget _withWords(Widget button) => _areWordsFixed
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: <Widget>[_ownWords(), button],
        )
      : button;

  Widget _ownWords() {
    final bool isMessage = widget.task.ask == LeadQuestion.message;
    return OwnWordsField(
      label: _text(
        isMessage ? 'rally.lead.message.own' : 'rally.lead.points.own',
      ),
      controller: _words,
      maxLength: isMessage ? PlanRules.maxMessage : PlanRules.maxReason,
      onChanged: () => setState(() {}),
    );
  }

  Widget _row(
    Key? key,
    AppSymbol symbol,
    String title,
    String? detail,
    VoidCallback? onTap,
  ) => StepChoice(
    key: key,
    title: title,
    detail: detail,
    leading: InkSymbol(symbol),
    onTap: widget.isBusy ? null : onTap,
  );

  // Nachricht -----------------------------------------------------------------

  /// Umbrüche aus einem eingefügten Text werden Leerzeichen.
  String get _typed => _words.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  void _sendMessage(SendMessage message) =>
      _send(message, _text('rally.lead.message.sent'));

  List<Widget> _message() => <Widget>[
    QuestionNote(_text('rally.lead.message.body')),
    for (final LeadPhrase phrase in LeadPhrase.values)
      StepChoice(
        key: LeadRunSheet.phraseKey(phrase),
        title: leadPhraseText(_strings, phrase),
        onTap: widget.isBusy
            ? null
            : () => _sendMessage(SendMessage.phrase(phrase)),
      ),
    if (!_areWordsFixed) ...<Widget>[const SizedBox(height: 8), _ownWords()],
  ];

  // Station schließen ---------------------------------------------------------

  List<Widget> _stations() => <Widget>[
    QuestionNote(_text('rally.lead.close.body')),
    for (final LeadStation station in _lead.stations)
      () {
        final List<int> been = _beenAt(station.no);
        return _row(
          LeadRunSheet.stationKey(station.no),
          BookSymbols.lock,
          station.place,
          station.isClosed
              ? _text('rally.lead.close.closed')
              : been.isEmpty
              ? _text('rally.lead.close.none')
              : been.length == _lead.teams.length
              ? _text('rally.lead.close.all')
              : _strings.plural('rally.lead.close', been.length),
          station.isClosed ? null : () => _do(_close(station, been), 'close'),
        );
      }(),
  ];

  /// Welche Teams [station] schon hinter sich haben.
  List<int> _beenAt(int station) => <int>[
    for (final LeadTeam team in _lead.teams)
      if (!team.open.contains(station)) team.no,
  ];

  Future<void> _close(LeadStation station, List<int> been) {
    final Map<String, String> place = <String, String>{'place': station.place};
    return _confirm(
      CloseStation(station.no),
      title: _text('rally.lead.close.ask', place),
      body: <String>[
        if (been.isNotEmpty)
          _text('rally.lead.close.askPoints', <String, String>{
            'teams': _names(been),
          }),
        if (_lead.wouldEnd(station.no)) _text('rally.lead.close.askEnd'),
        _text('rally.lead.close.askFinal'),
      ].join(' '),
      yes: _text('rally.lead.close.yes'),
      said: _text('rally.lead.close.done', place),
    );
  }

  // Zeit ----------------------------------------------------------------------

  List<Widget> _time() {
    final Duration? left = widget.left;
    final int minutes = PlanRules.extension.inMinutes;
    final String? later = left == null
        ? null
        : cityClockText(
            context,
            _round,
            _round.endsAt!.add(PlanRules.extension),
          );
    return <Widget>[
      QuestionNote(
        left == null
            ? _text('rally.lead.noLimitBody')
            : left == Duration.zero
            ? _text('rally.last.body')
            : <String>[
                widget.short.isEmpty
                    ? _text('rally.lead.time.fine')
                    : _text('rally.lead.shortBody', <String, String>{
                        'teams': _names(widget.short),
                      }),
                _text('rally.lead.time.auto'),
              ].join(' '),
      ),
      if (later != null && _lead.extensions < PlanRules.maxExtensions)
        _row(
          LeadRunSheet.extendKey,
          OutingSymbols.clock,
          _text('rally.lead.time.add', <String, String>{'n': '$minutes'}),
          _text('rally.lead.time.addBody', <String, String>{'time': later}),
          () => _send(
            ExtendTime(_lead.extensions + 1),
            _text('rally.lead.time.added', <String, String>{'time': later}),
          ),
        )
      else if (later != null)
        QuestionNote(_text('rally.lead.time.max')),
      _row(
        LeadRunSheet.closeKey,
        BookSymbols.lock,
        _text('rally.lead.close'),
        _text('rally.lead.time.closeBody'),
        () => widget.onAsk(leadTask(LeadQuestion.stations)),
      ),
      _row(
        LeadRunSheet.callKey,
        AppSymbols.speechBubble,
        _text('rally.lead.time.call'),
        _text('rally.lead.time.callBody'),
        () => _sendMessage(const SendMessage.phrase(LeadPhrase.toFinish)),
      ),
      _end(),
    ];
  }

  Widget _end() => _row(
    LeadRunSheet.endKey,
    PlaySymbols.finishFlag,
    _text('rally.lead.end'),
    _text('rally.lead.endBody'),
    () => _do(
      _confirm(
        const StartReveal(),
        title: _text('rally.lead.endTitle'),
        body: _endBody(),
        yes: _text('rally.lead.end'),
        no: _text('rally.end.cancel'),
      ),
      'end',
    ),
  );

  /// Was es kostet: wer noch unterwegs ist und wessen Antworten vielleicht auf
  /// Netz warten.
  String _endBody() {
    final List<LeadTeam> onWay = <LeadTeam>[
      for (final LeadTeam team in _lead.teams)
        if (team.open.isNotEmpty) team,
    ];
    Map<String, String> teams(Iterable<LeadTeam> which) => <String, String>{
      'teams': _names(<int>[for (final LeadTeam team in which) team.no]),
    };
    final Iterable<LeadTeam> silent = onWay.where(
      (LeadTeam team) => team.isSilentAt(widget.now),
    );
    return <String>[
      _text('rally.lead.endAsk.body'),
      if (onWay.isNotEmpty) _text('rally.lead.endAsk.onWay', teams(onWay)),
      if (silent.isNotEmpty) _text('rally.lead.endAsk.silent', teams(silent)),
    ].join(' ');
  }

  // Ein Team ------------------------------------------------------------------

  static String? _oneOrNone(List<String> lines) =>
      lines.isEmpty ? null : lines.join('\n');

  bool get _isRevealing => _round.state == RoundState.revealing;

  List<Widget> _scores() => <Widget>[
    for (final LeadTeam team in _lead.teams)
      StepChoice(
        key: LeadRunSheet.teamKey(team.no),
        title: teamName(_strings, team.no),
        detail: _oneOrNone(<String>[
          if (team.isExcluded) _text('rally.lead.excluded'),
          for (final PointsAdjustment entry in team.adjustments)
            '${pointsText(_strings, entry.points)}: ${entry.reason}',
        ]),
        leading: TeamFlag(team.no, strings: _strings),
        onTap: () => widget.onAsk(leadTask(LeadQuestion.team, team: team.no)),
      ),
  ];

  List<Widget> _teamSheet() {
    final LeadTeam seen = _lead.team(_team)!;
    final RoundMember? phone = _planned.isTeamPhones
        ? _round.phoneOf(_team)
        : null;
    final List<String> names = <String>[
      if (_planned.isTeamPhones)
        for (final RoundGuest guest in _planned.guestsOf(_team))
          if (guest.isThere)
            guest.name
          else
            for (final RoundMember member in _round.present)
              if (member.team == _team) roundNameOf(member, _strings),
    ];
    return <Widget>[
      if (names.isNotEmpty) QuestionNote(joinedNames(_strings, names)),
      // Im Finale wartet niemand mehr auf Antworten.
      if (!_isRevealing && seen.isSilentAt(widget.now))
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: RallyNote(
            symbol: OutingSymbols.phone,
            isGold: true,
            title: _text('rally.lead.silent', _silence(seen)),
            text: _text('rally.lead.silentBody'),
          ),
        ),
      _row(
        LeadRunSheet.pointsKey,
        BookSymbols.pencil,
        _text('rally.lead.points'),
        _text('rally.lead.pointsBody'),
        () => widget.onAsk(leadTask(LeadQuestion.points, team: _team)),
      ),
      _row(
        LeadRunSheet.excludeKey,
        AppSymbols.medal,
        _text(seen.isExcluded ? 'rally.lead.readmit' : 'rally.lead.exclude'),
        _text(
          seen.isExcluded ? 'rally.lead.readmitBody' : 'rally.lead.excludeBody',
        ),
        () => _do(
          widget.onRun(
            SetExcluded(_team, isExcluded: !seen.isExcluded),
            said: _text(
              seen.isExcluded ? 'rally.news.back' : 'rally.lead.excluded',
            ),
          ),
          'exclude',
        ),
      ),
      if (phone != null && !_isRevealing)
        _row(
          LeadRunSheet.freeKey,
          OutingSymbols.phone,
          _text('rally.lead.free'),
          _text('rally.lead.freeBody'),
          () => _do(
            _confirm(
              MoveMember(phone.id, null),
              title: _text('rally.meet.connect.free', <String, String>{
                'team': teamName(_strings, _team),
              }),
              body: _text('rally.meet.connect.freeBody'),
              yes: _text('rally.meet.connect.freeYes'),
            ),
            'free',
          ),
        ),
      if (seen.adjustments.isNotEmpty)
        AdjustmentList(
          entries: seen.adjustments,
          strings: _strings,
          onUndo: (PointsAdjustment entry) => widget.onAsk(
            leadTask(LeadQuestion.points, team: _team, undo: entry),
          ),
        ),
    ];
  }

  Map<String, String> _silence(LeadTeam seen) => <String, String>{
    'n': '${widget.now.difference(seen.lastSeen!).inMinutes}',
  };

  // Punkte --------------------------------------------------------------------

  /// Eigene Worte gehen vor.
  String get _why => _typed.isEmpty ? _reason ?? '' : _typed;

  List<Widget> _pointsSheet() => <Widget>[
    PointsStepper(
      points: _points,
      strings: _strings,
      onChange: (int points) => setState(() => _points = points),
    ),
    const SizedBox(height: 14),
    QuestionNote(_text('rally.lead.points.why')),
    MeetChips(<Widget>[
      for (final String reason in <String>[
        if (widget.task.undo != null) 'undo',
        'closed',
        'taxi',
        'costume',
        'question',
      ])
        if (_text('rally.lead.reason.$reason') case final String words)
          MeetChip(
            key: ValueKey<String>('lead-reason-$reason'),
            label: words,
            isChosen: _why == words,
            onTap: () => setState(() {
              _reason = words;
              _words.clear();
            }),
          ),
    ]),
    if (!_areWordsFixed) ...<Widget>[const SizedBox(height: 14), _ownWords()],
  ];

  // Mehr ----------------------------------------------------------------------

  List<Widget> _more() => <Widget>[
    if (widget.invite != null)
      _row(
        LeadRunSheet.spareKey,
        OutingSymbols.phone,
        _text(_planned.isTeamPhones ? 'rally.lead.spare' : 'rally.lead.join'),
        _text(
          _planned.isTeamPhones
              ? 'rally.lead.spareBody'
              : 'rally.lead.joinBody',
        ),
        () => widget.onAsk(leadTask(LeadQuestion.spare)),
      ),
    _row(
      LeadRunSheet.leadsKey,
      AppSymbols.team,
      _text('rally.lead.leads.row'),
      leadsText(_strings, _round),
      () => widget.onAsk(leadTask(LeadQuestion.leads)),
    ),
    _end(),
  ];

  List<Widget> _spare() => <Widget>[
    if (widget.invite case final RoundInvite invite)
      RoundCodeCard(
        invite: invite,
        title: _text(
          _planned.isTeamPhones
              ? 'rally.meet.connect.title'
              : 'rally.meet.invite.title',
        ),
        text: _planned.isTeamPhones ? _text('rally.meet.run.spare') : null,
      ),
  ];
}
