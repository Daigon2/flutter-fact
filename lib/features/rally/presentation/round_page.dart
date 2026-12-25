/// Die eigene Runde von ihrem Stand her: Warteraum, Weg, Frage, Ergebnis.
///
/// Was andere Features beisteuern (Eingabe, Karte, Sammeln, Ortung), kommt als
/// Baustein von außen. Diese Seite öffnet keine Route.
library;

import 'dart:async';
import 'dart:math';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/arrival_rule.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/domain/round_view.dart';
import 'package:fact_app/features/rally/domain/station_step.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/round_walk.dart';
import 'package:fact_app/features/rally/presentation/widgets/guess_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_result.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_status_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/score_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_result_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:fact_app/features/rally/presentation/widgets/tap_pause.dart';
import 'package:fact_app/features/rally/presentation/widgets/way_card.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:fact_app/features/rally/presentation/widgets/question_card.dart'
    show AnswerField;
export 'package:fact_app/features/rally/presentation/widgets/way_card.dart'
    show PlayerLocation, PlayerLocationAccess;

/// Die Seite der eigenen Runde.
class RoundPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const RoundPage({
    required this.location,
    required this.onClose,
    required this.onTurnLocationOn,
    required this.onOpenMaps,
    required this.map,
    required this.answerInput,
    required this.fact,
    required this.waitingRoom,
    required this.onCreateAccount,
    this.onPickTeam,
    this.onReport,
    this.onReportStation,
    this.onOpenPlan,
    super.key,
  });

  /// Wo das Handy ist.
  final PlayerLocation location;

  /// Schließt die Seite. Die Runde läuft weiter.
  final VoidCallback onClose;

  /// Führt zur Freigabe des Standorts.
  final VoidCallback onTurnLocationOn;

  /// Zeigt einen Ort in der Karten-App.
  final ValueChanged<RoundPoint> onOpenMaps;

  /// Die kleine Karte zu einem Ort.
  final Widget Function(RoundPoint point) map;

  /// Das Eingabefeld zu einer Frage.
  final Widget Function(AnswerField field) answerInput;

  /// Der Fakt einer erledigten Station: Überschrift, sammeln, lesen.
  final Widget Function(RoundStation station) fact;

  /// Der Warteraum, eine ganze Seite. Er zeigt auch, was aus einer Runde wurde,
  /// die nicht gestartet ist.
  final WidgetBuilder waitingRoom;

  /// Führt ein Teamhandy, das ein anderes abgelöst hat, zur Auswahl des Teams.
  final ValueChanged<RoundId>? onPickTeam;

  /// Meldet eine Person. `null`: Es gibt keinen Weg dorthin.
  final ValueChanged<RoundMember>? onReport;

  /// Meldet, was die Leitung an einer Station geschrieben hat.
  final ValueChanged<RoundStation>? onReportStation;

  /// Öffnet den Plan, der aus einer schnellen Runde entstand (T143).
  final ValueChanged<PlanId>? onOpenPlan;

  /// Führt zum Anlegen eines Kontos.
  final VoidCallback onCreateAccount;

  @override
  ConsumerState<RoundPage> createState() => _RoundPageState();
}

class _RoundPageState extends ConsumerState<RoundPage> {
  RoundId? _round;
  RoundWalk _walk = RoundWalk();
  String _draft = '';
  (int, int)? _draftOf;

  /// Hier hat die Ortung schon einmal gemeldet. Lehnt der Server ab, meldet
  /// sie nicht in einer Schleife weiter.
  final Set<int> _located = <int>{};
  bool _isAsking = false;
  bool _isBusy = false;
  bool _hintNeedsNet = false;
  Timer? _timeUp;
  RoundClock? _timeUpBy;

  /// Die Leitung spielt mit und hat gerade ihre eigene Ansicht offen.
  bool _isLeading = false;

  /// Bis zu dieser Neuigkeit hat die Seite sich schon gemeldet.
  int? _heard;

  /// Zuletzt stand der Warteraum da. Dann erklärt er auch, warum es ihn nicht
  /// mehr gibt.
  bool _wasWaiting = false;

  RoundActionsNotifier get _actions => ref.read(roundActionsProvider.notifier);
  AppStrings get _strings => ref.read(appStringsProvider);

  @override
  void dispose() {
    _timeUp?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CurrentRound current = ref.watch(currentRoundProvider);
    final RoundActions queue = ref.watch(roundActionsProvider);
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundSnapshot? round = current.snapshot;
    if (round?.id != _round) {
      _round = round?.id;
      _walk = RoundWalk();
      _located.clear();
      _draftOf = null;
      _isLeading = false;
      _heard = null;
    }
    _wasWaiting = switch (round?.state) {
      RoundState.open => true,
      RoundState.cancelled || null => _wasWaiting,
      RoundState.running ||
      RoundState.revealing ||
      RoundState.finished => false,
    };
    if (_wasWaiting) {
      return widget.waitingRoom(context);
    }
    if (round != null && _isInFinale(round, queue)) {
      // Danach steht das Ergebnis da, nicht die letzte Station.
      _walk = RoundWalk();
      return RevealPage(
        round: round,
        clock: current.clock!,
        notices: <Widget>[
          ..._notices(round, strings),
          ..._syncNotices(current, strings, offline: 'rally.reveal.offline'),
        ],
        onRun: _perform,
        onRefresh: ref.read(currentRoundProvider.notifier).refresh,
        onClose: widget.onClose,
        onLeave: () => reportDetached(
          _leave(round),
          origin: 'rally.round_page.leave_finale',
        ),
      );
    }
    if (_isLeading &&
        round != null &&
        round.state == RoundState.running &&
        round.me.isLead) {
      return LeadRunView(
        round: round,
        clock: current.clock!,
        isLive: current.sync == RoundSync.live,
        notices: _syncNotices(current, strings),
        backLabel: strings.text('rally.lead.back'),
        invite: round.code == null ? null : RoundInvite(round.code!),
        onRun: _perform,
        onClose: () => setState(() => _isLeading = false),
      );
    }
    final List<Widget> content = round == null
        ? _withoutRound(current, strings)
        : _content(current, round, queue, strings);
    return Scaffold(
      backgroundColor: context.factColors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(
              title: strings.text('rally.play.kicker'),
              backLabel: strings.text('rally.play.back'),
              onClose: widget.onClose,
            ),
            Expanded(
              child: TapPause(
                child: SingleChildScrollView(
                  // Jeder Schritt beginnt oben.
                  key: ValueKey<String>(_place),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 14,
                        children: content,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Löst die Leitung gerade auf? Wer noch das Ergebnis seiner letzten Station
  /// liest, darf das zu Ende tun, solange noch nichts aufgedeckt ist.
  bool _isInFinale(RoundSnapshot round, RoundActions queue) =>
      round.state == RoundState.revealing &&
      (round.planned!.reveal!.step > 0 ||
          _walk.follow(round, queue.of(round.id).toList()) is! ReadingResult);

  String _place = '';

  /// Ein Satz, warum der Stand fehlt oder alt ist, und der Knopf, der neu
  /// fragt.
  Widget _retryNotice(AppStrings strings, String key) => PlayNotice(
    strings.text(key),
    action: strings.text('rally.round.retry'),
    onAction: () => reportDetached(
      ref.read(currentRoundProvider.notifier).refresh(),
      origin: 'rally.round_page.retry',
    ),
  );

  List<Widget> _withoutRound(CurrentRound current, AppStrings strings) {
    _place = 'none';
    if (current.wasRemoved) {
      return <Widget>[
        PlayCard(
          children: <Widget>[
            PlayTitle(strings.text('rally.play.removed.title')),
            const SizedBox(height: 8),
            PlayText(strings.text('rally.play.removed.body')),
            const SizedBox(height: 16),
            PlayMainButton(
              strings.text('common.close'),
              onPressed: () {
                ref.read(currentRoundProvider.notifier).acknowledgeRemoval();
                widget.onClose();
              },
            ),
          ],
        ),
      ];
    }
    return <Widget>[
      ..._notices(null, strings),
      switch (current.sync) {
        RoundSync.asking ||
        RoundSync.refreshing => PlayNotice(strings.text('rally.round.loading')),
        RoundSync.offline => _retryNotice(strings, 'rally.round.needsNet'),
        RoundSync.switchedOff => _retryNotice(strings, 'rally.sync.off'),
        RoundSync.updateRequired => PlayNotice(
          strings.text('rally.sync.update'),
        ),
        RoundSync.live => PlayNotice(
          strings.text('rally.round.none'),
          action: strings.text('common.close'),
          onAction: widget.onClose,
        ),
      },
    ];
  }

  List<Widget> _content(
    CurrentRound current,
    RoundSnapshot round,
    RoundActions queue,
    AppStrings strings,
  ) {
    final RoundClock clock = current.clock!;
    final RoundView view = RoundView.of(round, clock.now);
    _watchTheClock(round, clock);
    final List<StationAction> waiting = queue.of(round.id).toList();
    final WalkStep step = _walk.follow(round, waiting);
    if (_walk.takeTeamMovedOn()) {
      _say(strings.text('rally.play.toast.mateMoved'));
    }
    _arriveIfNear(round, view, step);
    _hearNews(round, strings);
    final List<Widget> notices = _notices(round, strings);

    if (step is! ReadingResult &&
        (view is ResultView || view is CancelledView)) {
      _place = 'result';
      return <Widget>[
        ...notices,
        RoundResult(
          round: round,
          onShowStation: (int station) => setState(() => _walk.show(station)),
          onCreateAccount: widget.onCreateAccount,
          onReport: widget.onReport,
          onOpenPlan: widget.onOpenPlan,
          onErase: round.planned != null && round.me.isLead && !_isBusy
              ? _erase
              : null,
          onDone: () {
            reportDetached(
              _actions.closeResult(),
              origin: 'rally.round_page.close_result',
            );
            widget.onClose();
          },
        ),
      ];
    }
    _place = switch (step) {
      ReadingResult(:final RoundStation station) => 'read ${station.no}',
      AtStation(:final RoundStation station, step: StationStep.ahead) =>
        'way ${station.no}',
      AtStation(:final RoundStation station) => 'ask ${station.no}',
      AllDone() => 'done',
    };
    final bool isOver = view is! OnTheWayView && view is! QuestionView;
    return <Widget>[
      ...RoundNewsCard.of(ref, round),
      RoundStatusCard(
        round: round,
        clock: clock,
        isOld: current.sync == RoundSync.refreshing,
        onShowScore: _showScore,
      ),
      ...notices,
      ..._syncNotices(current, strings, isOver: isOver),
      if (view is! LastAnswersView &&
          view is! RevealingView &&
          view is! ResultView)
        for (final AtStation late in _walk.late(round, waiting))
          _lateNotice(round, late, strings),
      switch (step) {
        ReadingResult(:final RoundStation station)
            when station.state == StationState.guessed =>
          GuessCard(
            round: round,
            station: station,
            strings: strings,
            nextLabel: nextLabelOf(strings, round),
            onNext: () => setState(_walk.next),
            onReport: _reportOf(round),
          ),
        ReadingResult(:final RoundStation station)
            when station.question == null &&
                station.state != StationState.skipped =>
          _visit(round, station, () => setState(_walk.next)),
        ReadingResult(:final RoundStation station) => StationResultCard(
          round: round,
          station: station,
          fact: _factOf(station),
          onNext: () => setState(_walk.next),
          onReport: _reportOf(round),
        ),
        _ when view is LastAnswersView => PlayCard(
          accent: context.factColors.red,
          children: <Widget>[
            PlayTitle(strings.text('rally.play.timeup.title')),
            // Ausgeschaltet kommt gleich nichts, das sagt der Hinweis darüber.
            if (current.sync != RoundSync.switchedOff) ...<Widget>[
              const SizedBox(height: 8),
              PlayText(
                strings.text(
                  current.sync == RoundSync.offline
                      ? 'rally.last.offline'
                      : 'rally.last.body',
                ),
              ),
            ],
          ],
        ),
        _ when view is NoTeamView && (round.planned?.isTeamPhones ?? false) =>
          PlayCard(
            children: <Widget>[
              PlayTitle(strings.text('rally.meet.late.replaced')),
              const SizedBox(height: 8),
              PlayText(strings.text('rally.meet.late.replacedBody')),
              if (widget.onPickTeam case final ValueChanged<RoundId> pick)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: PlayMainButton(
                    strings.text('rally.meet.late.pick'),
                    onPressed: () => pick(round.id),
                  ),
                ),
            ],
          ),
        _ when view is NoTeamView => PlayCard(
          children: <Widget>[
            PlayTitle(strings.text('rally.play.noTeam.title')),
            const SizedBox(height: 8),
            PlayText(strings.text('rally.play.noTeam.body')),
          ],
        ),
        AtStation(:final RoundStation station, step: StationStep.ahead) =>
          WayCard(
            round: round,
            station: station,
            location: widget.location,
            map: widget.map(station.point),
            onTurnLocationOn: widget.onTurnLocationOn,
            onOpenMaps: () => widget.onOpenMaps(station.point),
            onCannotReach: () => _cannotReach(station),
          ),
        AtStation(:final RoundStation station, step: StationStep.read) =>
          _visit(round, station, () {
            setState(() => _walk.walkOnFrom(station.no));
            _actions.arrive(station.no, ArrivalKind.reported);
          }),
        AtStation(:final RoundStation station, :final StationStep step)
            when step == StationStep.sent && queue.isHeld =>
          SentCard(
            round: round,
            station: station,
            onNext: () => setState(() => _walk.walkOnFrom(station.no)),
          ),
        AtStation(:final RoundStation station, :final StationStep step) =>
          _question(round, station, step, waiting, strings),
        AllDone() => TeamDoneCard(
          round: round,
          isWaiting: waiting.isNotEmpty,
          onShowStart: () => widget.onOpenMaps(round.startPoint),
        ),
      },
      if (round.state == RoundState.running &&
          round.me.isLead &&
          round.planned != null)
        PlayOutlineButton(
          strings.text('rally.lead.open'),
          key: RoundPageKeys.lead,
          onPressed: () => setState(() => _isLeading = true),
        ),
      if (round.state == RoundState.running)
        Wrap(
          alignment: WrapAlignment.center,
          children: <Widget>[
            PlayLink(
              strings.text('rally.play.leave'),
              key: RoundPageKeys.leave,
              onPressed: _isBusy ? null : () => _leave(round),
            ),
            // Geplant steht das in der Ansicht der Leitung.
            if (round.me.isLead && round.planned == null)
              PlayLink(
                strings.text('rally.end.button'),
                key: RoundPageKeys.end,
                onPressed: _isBusy ? null : _end,
              ),
          ],
        ),
    ];
  }

  /// Was mit der Verbindung nicht stimmt.
  List<Widget> _syncNotices(
    CurrentRound current,
    AppStrings strings, {
    bool isOver = false,
    String offline = 'rally.sync.offline',
  }) => <Widget>[
    if (current.sync == RoundSync.updateRequired)
      PlayNotice(strings.text('rally.sync.update'))
    else if (current.sync == RoundSync.switchedOff)
      _retryNotice(strings, 'rally.sync.off')
    else if (current.sync == RoundSync.offline && !isOver)
      PlayNotice(strings.text(offline)),
  ];

  /// Eine Station ohne Frage, bis die Person weitergeht.
  Widget _visit(
    RoundSnapshot round,
    RoundStation station,
    VoidCallback onNext,
  ) => VisitCard(
    round: round,
    station: station,
    nextLabel: nextLabelOf(_strings, round),
    fact: _factOf(station),
    onNext: onNext,
    onReport: _reportOf(round),
  );

  /// Der Fakt, den es an einem selbst gesetzten Ort nicht gibt.
  Widget? _factOf(RoundStation station) =>
      station.factId == null ? null : widget.fact(station);

  /// Wer die Texte geschrieben hat, meldet sie nicht.
  ValueChanged<RoundStation>? _reportOf(RoundSnapshot round) =>
      round.me.isHost ? null : widget.onReportStation;

  Widget _question(
    RoundSnapshot round,
    RoundStation station,
    StationStep step,
    List<StationAction> waiting,
    AppStrings strings,
  ) {
    final int attempt = step == StationStep.secondTry ? 2 : 1;
    final (int, int) at = (station.no, attempt);
    if (_draftOf != at && step != StationStep.sent) {
      // Der eigene Entwurf bleibt, wenn jemand anderes schneller falsch lag.
      final String? wrong = station.answers.lastOrNull?.value;
      if (_draftOf?.$1 != station.no || _draft.trim() == wrong) {
        _draft = '';
      }
      _draftOf = at;
      _hintNeedsNet = false;
    }
    final bool isSending = step == StationStep.sent || _isAsking;
    final RoundQuestion? question = station.question;
    final bool isNumber =
        question != null && (question.isEstimate || question.isNumber);
    final AnswerField field = AnswerField(
      station: station,
      draft: _draft,
      enabled: !isSending,
      onChanged: (String draft) => setState(() => _draft = draft),
      onSubmitted: () => _answer(round, station, attempt),
    );
    return QuestionCard(
      round: round,
      station: station,
      isSecondTry: attempt == 2,
      isSending: step == StationStep.sent,
      hintNeedsNet: _hintNeedsNet,
      canSend: !isSending && _isSendable(station),
      // Je Versuch ein frisches Feld.
      input: KeyedSubtree(
        key: ValueKey<(int, int)>(_draftOf ?? at),
        child: isNumber
            ? GuessField(field: field, strings: strings)
            : widget.answerInput(field),
      ),
      onSend: () => _answer(round, station, attempt),
      onHint: _isBusy || waiting.isNotEmpty ? null : () => _hint(station.no),
      onSkip: isSending
          ? null
          : attempt == 2
          ? () => _actions.skip(station.no)
          : () => _skip(station.no),
      onShowPlace: round.planned?.opensOnSite ?? true
          ? null
          : () => widget.onOpenMaps(station.point),
      onReport: _reportOf(round),
    );
  }

  /// Was keine Zahl ist, wo eine hingehört, geht gar nicht erst hinaus.
  bool _isSendable(RoundStation station) {
    final RoundQuestion? question = station.question;
    return _draft.trim().isNotEmpty &&
        (question == null ||
            !question.isEstimate && !question.isNumber ||
            GuessField.isReadable(_draft, _strings));
  }

  Widget _lateNotice(RoundSnapshot round, AtStation late, AppStrings strings) {
    final RoundStation station = late.station;
    final Map<String, String> params = <String, String>{
      'n': '${placeInRoute(round, station)}',
    };
    return switch (station.state) {
      StationState.right => PlayNotice(
        strings.text('rally.late.right', params: params),
        action: strings.text('rally.late.show'),
        onAction: () => setState(() => _walk.show(station.no)),
      ),
      StationState.wrong => PlayNotice(
        strings.text('rally.late.wrong', params: params),
        action: strings.text('rally.late.show'),
        onAction: () => setState(() => _walk.show(station.no)),
      ),
      StationState.guessed => PlayNotice(
        strings.text('rally.late.guessed', params: params),
        action: strings.text('rally.late.show'),
        onAction: () => setState(() => _walk.show(station.no)),
      ),
      StationState.visited || StationState.skipped => PlayNotice(
        strings.text('rally.late.note', params: params),
        action: strings.text('rally.late.read'),
        onAction: () => setState(() => _walk.show(station.no)),
      ),
      _ => PlayNotice(
        strings.text('rally.late.open', params: params),
        action: strings.text('rally.late.back'),
        onAction: () => setState(() => _walk.goBackTo(station.no)),
      ),
    };
  }

  List<Widget> _notices(RoundSnapshot? round, AppStrings strings) => <Widget>[
    for (final ActionNotice notice in ref.watch(
      roundActionsProvider.select((RoundActions queue) => queue.notices),
    ))
      PlayNotice(
        _noticeText(round, notice, strings),
        action: strings.text('rally.notice.ok'),
        onAction: () => _actions.acknowledge(notice),
      ),
  ];

  String _noticeText(
    RoundSnapshot? round,
    ActionNotice notice,
    AppStrings strings,
  ) {
    Map<String, String> number(int no) => <String, String>{
      'n':
          '${round == null ? no : 1 + round.countingStations.indexWhere((RoundStation each) => each.no == no)}',
    };
    return switch (notice) {
      MateWasFaster(:final MemberId by) when by == round?.me.id => strings.text(
        'rally.notice.ownPhone',
      ),
      MateWasFaster(:final MemberId by) => strings.text(
        'rally.notice.faster',
        params: <String, String>{
          'name': round == null
              ? strings.text('common.coPlayer')
              : memberName(strings, round, by),
        },
      ),
      TeamHadMovedOn(:final int station) => strings.text(
        'rally.notice.movedOn',
        params: number(station),
      ),
      AnswerNotReadable(:final int station) => strings.text(
        'rally.notice.notReadable',
        params: number(station),
      ),
      StationWasShut(:final int station) => strings.text(
        'rally.notice.closed',
        params: <String, String>{
          'place':
              round?.stations
                  .where((RoundStation each) => each.no == station)
                  .firstOrNull
                  ?.place ??
              '',
        },
      ),
      AnswerTooLate() => strings.text('rally.notice.tooLate'),
      ActionsLost() => strings.text('rally.notice.lost'),
    };
  }

  /// Wer weiter unten liest, erfährt so, dass oben etwas Neues steht. Beim
  /// Öffnen der Seite sieht man es ohnehin.
  void _hearNews(RoundSnapshot round, AppStrings strings) {
    final int newest = round.planned?.news.lastOrNull?.no ?? 0;
    if (_heard case final int heard when newest > heard) {
      _say(strings.text('rally.news.arrived'));
    }
    _heard = max(newest, _heard ?? 0);
  }

  /// Zeichnet neu, sobald die Zeit um ist. Der Stand allein sagt es nicht. Mit
  /// jeder neuen Uhr von vorn: Im Tiefschlaf kann ein Zeitgeber stehen.
  void _watchTheClock(RoundSnapshot round, RoundClock clock) {
    if (identical(clock, _timeUpBy)) {
      return;
    }
    _timeUpBy = clock;
    _timeUp?.cancel();
    final DateTime? endsAt = round.endsAt;
    if (round.state == RoundState.running &&
        endsAt != null &&
        !clock.inOvertime(endsAt)) {
      _timeUp = Timer(
        clock.remaining(endsAt) + const Duration(milliseconds: 50),
        () => setState(() {}),
      );
    }
  }

  /// Die Ortung öffnet die Frage, je Station einmal.
  void _arriveIfNear(RoundSnapshot round, RoundView view, WalkStep step) {
    final MapPosition? here = widget.location.position;
    if (here == null ||
        widget.location.isOff ||
        view is LastAnswersView ||
        round.state != RoundState.running) {
      return;
    }
    if (step
        case AtStation(:final RoundStation station, step: StationStep.ahead)
        when !_located.contains(station.no) &&
            hasArrived(
              distanceMeters: here.distanceInMetersTo(
                positionOf(station.point),
              ),
              accuracyMeters: widget.location.accuracyMeters,
            )) {
      _located.add(station.no);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _actions.arrive(station.no, ArrivalKind.located);
        }
      });
    }
  }

  void _say(String text) =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _sayNow(text));

  void _sayNow(String text) {
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _cannotReach(RoundStation station) async {
    final CannotReachChoice? choice = await showCannotReachSheet(
      context,
      _strings,
      hasQuestion: station.question != null,
    );
    if (!mounted) {
      return;
    }
    switch (choice) {
      case CannotReachChoice.arrived:
        _actions.arrive(station.no, ArrivalKind.reported);
      case CannotReachChoice.skip:
        await _skip(station.no);
      case null:
    }
  }

  Future<void> _skip(int station) async {
    final AppStrings strings = _strings;
    if (await askToConfirm(
          context,
          title: strings.text('rally.way.skip'),
          body: strings.text('rally.way.skipBody'),
          confirm: strings.text('hunt.pill.skipYes'),
          cancel: strings.text('common.cancel'),
        ) &&
        mounted) {
      _walk.skip(station);
      _actions.skip(station);
    }
  }

  Future<void> _answer(
    RoundSnapshot asked,
    RoundStation station,
    int attempt,
  ) async {
    final AppStrings strings = _strings;
    final String answer = _draft.trim();
    if (!_isSendable(station) || _isAsking) {
      return;
    }
    final int mates = asked.present
        .where((RoundMember member) => member.team == asked.myTeam)
        .length;
    if (mates > 1) {
      setState(() => _isAsking = true);
      final bool confirmed = await askToConfirm(
        context,
        title: strings.text('rally.play.q.confirmTitle'),
        body: strings.text(
          'rally.play.q.confirmBody',
          params: <String, String>{
            'answer': answerText(strings, station.question, answer),
          },
        ),
        confirm: strings.text('rally.play.q.confirmSend'),
        cancel: strings.text('common.cancel'),
      );
      if (!mounted) {
        return;
      }
      setState(() => _isAsking = false);
      if (!confirmed) {
        return;
      }
    }
    // Der Versuch, den die Person vor sich sah. Hat inzwischen jemand
    // geantwortet, sagt die Reihe es ihr.
    _actions.answer(
      station.no,
      attempt: attempt,
      languageCode: strings.language.code,
      answer: answer,
    );
  }

  Future<void> _hint(int station) async {
    final RallyFailure? failure = await _perform(TakeHint(station));
    if (mounted) {
      setState(
        () => _hintNeedsNet =
            failure is RallyOffline || failure is RallyUnavailable,
      );
      if (failure != null && !_hintNeedsNet) {
        _sayNow(failureText(_strings, failure));
      }
    }
  }

  Future<void> _leave(RoundSnapshot round) async {
    final AppStrings strings = _strings;
    final List<RoundMember> others = <RoundMember>[
      for (final RoundMember member in round.present)
        if (!member.isMe) member,
    ];
    final bool isLastOfTeam = !others.any(
      (RoundMember member) => member.team == round.myTeam,
    );
    if (!await askToConfirm(
          context,
          title: strings.text('rally.play.leave.title'),
          body: strings.text(
            round.state == RoundState.revealing
                ? 'rally.reveal.leaveBody'
                : others.isEmpty
                ? 'rally.leave.last'
                : isLastOfTeam
                ? 'rally.leave.lastOfTeam'
                : 'rally.leave.body',
          ),
          confirm: strings.text('rally.play.leave.confirm'),
          cancel: strings.text('rally.play.leave.stay'),
        ) ||
        !mounted) {
      return;
    }
    final RallyFailure? failure = await _perform(const LeaveRound());
    if (!mounted) {
      return;
    }
    failure == null ? widget.onClose() : _sayNow(failureText(strings, failure));
  }

  Future<void> _end() async {
    final AppStrings strings = _strings;
    if (await askToConfirm(
          context,
          title: strings.text('rally.end.title'),
          body: strings.text('rally.end.body'),
          confirm: strings.text('rally.end.confirm'),
          cancel: strings.text('rally.end.cancel'),
        ) &&
        mounted) {
      final RallyFailure? failure = await _perform(const EndRound());
      if (failure != null) {
        _sayNow(failureText(strings, failure));
      }
    }
  }

  /// Löscht die geplante Rallye auf allen Handys.
  Future<void> _erase() async {
    final AppStrings strings = _strings;
    if (await askToConfirm(
          context,
          title: strings.text('rally.lead.erase.title'),
          body: strings.text('rally.lead.erase.body'),
          confirm: strings.text('rally.lead.erase.yes'),
          cancel: strings.text('rally.ui.cancel'),
        ) &&
        mounted) {
      final RallyFailure? failure = await _perform(const EraseRound());
      if (mounted) {
        failure == null
            ? widget.onClose()
            : _sayNow(failureText(strings, failure));
      }
    }
  }

  Future<RallyFailure?> _perform(RoundAction action) async {
    setState(() => _isBusy = true);
    try {
      await _actions.perform(action);
      return null;
    } on RallyFailure catch (failure) {
      return failure;
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _showScore() async {
    final int? station = await showScoreSheet(
      context,
      onReport: widget.onReport,
    );
    if (station != null && mounted) {
      setState(() => _walk.show(station));
    }
  }
}
