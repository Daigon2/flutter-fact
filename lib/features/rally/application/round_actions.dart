/// Was die Person in der Runde tut, auch ohne Netz.
///
/// An einer Station wartet eine Reihe: Ankunft, Antwort, Auslassen. Sie geht
/// der Reihe nach hinaus, jede Aktion mit ihrer Vorgangskennung, und übersteht
/// das Ende der App. Zwei Dinge gelten immer:
///
/// * Nichts zählt doppelt. Solange der Server nicht geantwortet hat, geht
///   dieselbe Aktion mit derselben Kennung noch einmal hinaus.
/// * Nichts verschwindet still. Eine Antwort, die nicht zählt, hinterlässt
///   einen [ActionNotice].
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_queue_store.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/station_step.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung der Sitzung, auch die eines Gastes, `null` ohne Sitzung. Die
/// App-Komposition verbindet sie mit der Anmeldung.
final Provider<String?> rallyAccountProvider = Provider<String?>(
  (Ref ref) => null,
);

/// Der Speicher der Reihe je Konto. `bootstrap()` setzt den am Gerät ein.
final roundQueueStoreProvider = Provider.family<RoundQueueStore, String?>(
  (Ref ref, String? account) => InMemoryRoundQueueStore(),
);

/// Die Reihe. Einmal gelesen, sendet sie auch weiter, wenn die Seite zu ist. Nach
/// einem Start der App fängt sie erst damit an, dass jemand sie liest.
final NotifierProvider<RoundActionsNotifier, RoundActions>
roundActionsProvider = NotifierProvider<RoundActionsNotifier, RoundActions>(
  RoundActionsNotifier.new,
);

/// Was die Seite der Person noch sagen muss.
sealed class ActionNotice {
  const ActionNotice();
}

/// An [station] hat eine Antwort von [by] zuerst gezählt. [by] kann die Person
/// selbst sein, von ihrem anderen Handy.
final class MateWasFaster extends ActionNotice {
  /// Erzeugt den Hinweis.
  const MateWasFaster(this.station, this.by);

  /// Die Station.
  final int station;

  /// Wer schneller war.
  final MemberId by;

  @override
  bool operator ==(Object other) =>
      other is MateWasFaster && other.station == station && other.by == by;

  @override
  int get hashCode => Object.hash(station, by);

  @override
  String toString() => 'MateWasFaster($station, $by)';
}

/// An [station] zählt die Antwort nicht, das Team war schon weiter.
final class TeamHadMovedOn extends ActionNotice {
  /// Erzeugt den Hinweis.
  const TeamHadMovedOn(this.station);

  /// Die Station.
  final int station;

  @override
  bool operator ==(Object other) =>
      other is TeamHadMovedOn && other.station == station;

  @override
  int get hashCode => station.hashCode;
}

/// Die Antwort an [station] sollte eine Zahl sein. Sie hat keinen Versuch
/// gekostet.
final class AnswerNotReadable extends ActionNotice {
  /// Erzeugt den Hinweis.
  const AnswerNotReadable(this.station);

  /// Die Station.
  final int station;

  @override
  bool operator ==(Object other) =>
      other is AnswerNotReadable && other.station == station;

  @override
  int get hashCode => station.hashCode;
}

/// Die Leitung hat [station] geschlossen, bevor die Antwort ankam.
final class StationWasShut extends ActionNotice {
  /// Erzeugt den Hinweis.
  const StationWasShut(this.station);

  /// Die Station.
  final int station;

  @override
  bool operator ==(Object other) =>
      other is StationWasShut && other.station == station;

  @override
  int get hashCode => station.hashCode;
}

/// Eine Antwort kam nach dem Ende.
final class AnswerTooLate extends ActionNotice {
  /// Erzeugt den Hinweis.
  const AnswerTooLate();
}

/// Etwas hat der Server nicht mehr genommen, etwa weil es die Runde für diese
/// Person nicht mehr gibt. Steht höchstens einmal da.
final class ActionsLost extends ActionNotice {
  /// Erzeugt den Hinweis.
  const ActionsLost();
}

/// Die Reihe und was über sie zu sagen ist.
final class RoundActions {
  /// Erzeugt den Zustand.
  const RoundActions({
    this.waiting = const <WaitingAction>[],
    this.isHeld = false,
    this.notices = const <ActionNotice>[],
  });

  /// Was noch nicht gesendet ist, das Älteste zuerst.
  final List<WaitingAction> waiting;

  /// Der letzte Versuch blieb ohne Antwort. Dann darf das Team weitergehen,
  /// das Ergebnis kommt nach.
  final bool isHeld;

  /// Was die Person noch nicht gelesen hat.
  final List<ActionNotice> notices;

  /// Der Teil der Reihe, der zu [round] gehört.
  Iterable<StationAction> of(RoundId round) => waiting
      .where((WaitingAction each) => each.round == round)
      .map((WaitingAction each) => each.action);

  RoundActions _with({
    List<WaitingAction>? waiting,
    bool? isHeld,
    List<ActionNotice>? notices,
  }) => RoundActions(
    waiting: waiting ?? this.waiting,
    isHeld: isHeld ?? this.isHeld,
    notices: notices ?? this.notices,
  );
}

/// Hält [roundActionsProvider].
class RoundActionsNotifier extends Notifier<RoundActions> {
  /// Danach gilt eine Anfrage als verloren und geht noch einmal hinaus.
  static const Duration replyTimeout = Duration(seconds: 10);

  /// So heißt die Meldung über eine Aktion, die der Server für falsch hält.
  static const String refusedEvent = 'rally.action_refused';

  String? _account;
  late RoundQueueStore _store;
  Timer? _retry;
  Future<void>? _sending;

  /// Steigt mit jedem Wechsel des Kontos. Was davor lief, rührt danach nichts
  /// mehr an.
  int _generation = 0;

  /// Kennungen von [perform], auf die noch keine Antwort kam.
  final Map<(RoundId, RoundAction), String> _unanswered =
      <(RoundId, RoundAction), String>{};

  @override
  RoundActions build() {
    _account = ref.watch(rallyAccountProvider);
    _store = ref.watch(roundQueueStoreProvider(_account));
    _reset();
    ref
      ..onDispose(_reset)
      ..listen(currentRoundProvider, (_, CurrentRound next) {
        if (next.sync == RoundSync.live) {
          _kick();
        }
      })
      ..listen(appForegroundProvider, (_, bool isForeground) {
        isForeground ? _kick() : _retry?.cancel();
      });
    _kick();
    return RoundActions(waiting: _store.read());
  }

  /// Das Team ist an [station].
  void arrive(int station, ArrivalKind kind) => _add(
    ReportArrival(station, kind),
    when: const <StationStep>{StationStep.ahead, StationStep.read},
  );

  /// Das Team antwortet an [station]. Die Bedeutung der Werte steht bei
  /// [AnswerStation].
  void answer(
    int station, {
    required int attempt,
    required String languageCode,
    required String answer,
  }) => _add(
    AnswerStation(
      station,
      attempt: attempt,
      languageCode: languageCode,
      answer: answer,
    ),
    when: <StationStep>{
      attempt == 1 ? StationStep.open : StationStep.secondTry,
    },
  );

  /// Das Team lässt [station] aus oder verzichtet auf den zweiten Versuch.
  void skip(int station) => _add(
    SkipStation(station),
    when: const <StationStep>{
      StationStep.ahead,
      StationStep.read,
      StationStep.open,
      StationStep.secondTry,
    },
  );

  /// Führt aus, was Netz braucht: Hinweis, Gehen, Beenden, Coins abrufen.
  ///
  /// Zuerst geht hinaus, was noch wartet, sonst nähme jemand beim Gehen die
  /// Antworten seines Teams mit. Wirft nur [RallyFailure]. Nach einem Abbruch
  /// nimmt derselbe Druck dieselbe Kennung.
  Future<RoundReply> perform(RoundAction action) async {
    await sendWaiting();
    final RoundId? round = ref.read(currentRoundProvider).snapshot?.id;
    if (round == null) {
      throw const RoundNotFound();
    }
    if (state.waiting.isNotEmpty) {
      throw const RallyOffline();
    }
    final (RoundId, RoundAction) key = (round, action);
    // Seit etwas anderes hinausging, meint derselbe Druck etwas Neues: aus der
    // Wertung, zurück, wieder heraus. Nur was sich summiert, bleibt.
    _unanswered.removeWhere(
      ((RoundId, RoundAction) each, _) => each != key && !each.$2.addsUp,
    );
    try {
      final RoundReply reply = await _send(
        action,
        _unanswered.putIfAbsent(key, newOperationId),
      );
      _unanswered.remove(key);
      return reply;
    } on RallyFailure catch (failure) {
      if (!_isUnknown(failure)) {
        _unanswered.remove(key);
      }
      rethrow;
    }
  }

  /// Schließt das Ergebnis, auf allen Handys dieser Person. Coins, die noch
  /// warten, gehen vorher hinaus: Ein geschlossenes Ergebnis zeigt niemand
  /// mehr. Klappt es nicht, kommt das Ergebnis wieder.
  Future<void> closeResult() async {
    final RoundReward? reward = ref.read(currentRoundProvider).snapshot?.reward;
    try {
      if (reward is RewardWaiting) {
        await perform(const ClaimReward());
      }
      await perform(const DismissResult());
    } on RallyFailure {
      // Nichts ist verloren, der Server hat das Ergebnis noch.
    }
  }

  /// Sendet jetzt, was wartet. Fertig, sobald alles beantwortet ist oder keine
  /// Verbindung besteht.
  Future<void> sendWaiting() => _sending ??= _sendAll(_generation);

  /// Die Seite hat [notice] gezeigt.
  void acknowledge(ActionNotice notice) => state = state._with(
    notices: <ActionNotice>[
      for (final ActionNotice each in state.notices)
        if (each != notice) each,
    ],
  );

  /// Vergisst die Reihe von [account], im Zustand und am Gerät. Für das
  /// Abmelden und das Löschen eines Kontos.
  Future<void> forgetAccount(String account) {
    if (_account == account) {
      _reset();
      state = const RoundActions();
    }
    return ref
        .read(roundQueueStoreProvider(account))
        .write(const <WaitingAction>[]);
  }

  void _reset() {
    _generation++;
    _retry?.cancel();
    _sending = null;
    _unanswered.clear();
  }

  void _add(StationAction action, {required Set<StationStep> when}) {
    final CurrentRound current = ref.read(currentRoundProvider);
    final RoundSnapshot? round = current.snapshot;
    final RoundStation? station = round?.stations
        .where((RoundStation each) => each.no == action.station)
        .firstOrNull;
    if (round == null ||
        round.state != RoundState.running ||
        station == null ||
        !when.contains(stepOf(round, station, state.of(round.id)))) {
      // Schon getan, oder die Seite zeigt einen überholten Stand.
      return;
    }
    final DateTime? endsAt = round.endsAt;
    if (endsAt != null && current.clock!.inOvertime(endsAt)) {
      _notice(action is AnswerStation ? const AnswerTooLate() : null);
      return;
    }
    _setWaiting(<WaitingAction>[
      ...state.waiting,
      WaitingAction(
        round: round.id,
        action: action,
        operationId: newOperationId(),
      ),
    ]);
    _kick();
  }

  void _kick() => reportDetached(sendWaiting(), origin: 'rally.round_actions');

  Future<void> _sendAll(int generation) async {
    // Erst danach, damit niemand während `build` den Zustand ändert.
    await null;
    bool isMine() => ref.mounted && generation == _generation;
    try {
      while (isMine() && state.waiting.isNotEmpty) {
        final WaitingAction next = state.waiting.first;
        final CurrentRound current = ref.read(currentRoundProvider);
        final RoundId? round = current.snapshot?.id;
        if (round == null && current.sync != RoundSync.live) {
          // Noch weiß niemand, welche Runde läuft. Der erste Stand weckt uns.
          return;
        }
        if (round != next.round) {
          _settle(next, _lost(next));
          continue;
        }
        ActionNotice? notice;
        try {
          final RoundReply reply = await _send(next.action, next.operationId);
          notice = _noticeOf(next.action, reply);
        } on RallyFailure catch (failure) {
          if (!isMine()) {
            return;
          }
          if (_isUnknown(failure)) {
            _hold(failure);
            return;
          }
          notice = _refused(next, failure);
        }
        if (isMine()) {
          _settle(next, notice);
        }
      }
    } finally {
      if (generation == _generation) {
        _sending = null;
      }
    }
  }

  Future<RoundReply> _send(RoundAction action, String operationId) => ref
      .read(currentRoundProvider.notifier)
      .act(action, operationId)
      .timeout(replyTimeout, onTimeout: () => throw const RallyOffline());

  /// Hat der Server vielleicht doch gebucht?
  static bool _isUnknown(RallyFailure failure) =>
      failure is RallyOffline ||
      failure is RallyUnavailable ||
      failure is RallyUpdateRequired;

  void _hold(RallyFailure failure) {
    state = state._with(isHeld: true);
    _retry?.cancel();
    // Eine zu alte App bekommt auch in 15 Sekunden keine andere Antwort, eine
    // ausgeschaltete Rallye ebenso wenig. Ihr nächster Stand weckt uns.
    if (failure is! RallyUpdateRequired &&
        failure is! RallySwitchedOff &&
        ref.read(appForegroundProvider)) {
      _retry = Timer(RoundRules.retryOffline, _kick);
    }
  }

  void _settle(WaitingAction done, ActionNotice? notice) {
    _setWaiting(<WaitingAction>[
      for (final WaitingAction each in state.waiting)
        if (each.operationId != done.operationId) each,
    ]);
    state = state._with(isHeld: false);
    _notice(notice);
  }

  void _setWaiting(List<WaitingAction> waiting) {
    state = state._with(waiting: waiting);
    reportDetached(_store.write(waiting), origin: 'rally.round_queue_store');
  }

  void _notice(ActionNotice? notice) {
    if (notice != null && !state.notices.contains(notice)) {
      state = state._with(notices: <ActionNotice>[...state.notices, notice]);
    }
  }

  static ActionNotice? _noticeOf(StationAction action, RoundReply reply) {
    if (action is! AnswerStation) {
      return null;
    }
    switch (reply.outcome) {
      case Applied():
        return null;
      case TooLate():
        return const AnswerTooLate();
      case StationClosed():
        return StationWasShut(action.station);
      case Superseded(:final MemberId? by):
        final bool wasAnswered =
            by != null &&
            (reply.snapshot?.stations.any(
                  (RoundStation station) =>
                      station.no == action.station &&
                      station.answers.any(
                        (TeamAnswer answer) => answer.by == by,
                      ),
                ) ??
                false);
        return wasAnswered
            ? MateWasFaster(action.station, by)
            : TeamHadMovedOn(action.station);
    }
  }

  ActionNotice? _refused(WaitingAction action, RallyFailure failure) {
    if (failure is RoundRequestRejected || failure is OperationConflict) {
      // Das bietet die Oberfläche nicht an, also ist es ein Fehler von uns.
      ref
          .read(diagnosticSinkProvider)
          .report(
            DiagnosticEvent(refusedEvent, <String, String>{
              'failure': '${failure.runtimeType}',
            }),
          );
    }
    return failure is AnswerDoesNotFit
        ? AnswerNotReadable(action.action.station)
        : _lost(action);
  }

  /// Eine verlorene Ankunft sieht man, der Weg steht wieder da. Eine verlorene
  /// Antwort nicht.
  static ActionNotice? _lost(WaitingAction entry) =>
      entry.action is AnswerStation ? const ActionsLost() : null;
}
