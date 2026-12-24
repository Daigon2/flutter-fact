/// Die eigene Runde auf diesem Handy, für jede Seite der Rallye.
///
/// Der Server hält die Wahrheit, hier liegt nur der zuletzt gelesene Stand
/// (ADR-009). Wer die Runde zeigt, liest [currentRoundProvider] und sonst
/// nichts: kein `current()`, kein `watch`.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie frisch [CurrentRound.snapshot] ist.
enum RoundSync {
  /// Die erste Frage läuft. Ob es eine Runde gibt, weiß noch niemand.
  asking,

  /// Verbunden. Ist kein Stand da, gibt es keine Runde.
  live,

  /// Die App war im Hintergrund, der Stand ist der von vorher.
  refreshing,

  /// Keine Verbindung, der Stand kann alt sein. Es wird nachgefragt.
  offline,

  /// Der Betreiber hat die Rallye ausgeschaltet, der Stand kann alt sein. Neu
  /// gefragt wird erst beim nächsten Öffnen der App oder auf einen Tipp.
  switchedOff,

  /// Diese App versteht den Server nicht mehr.
  updateRequired,
}

/// Die eigene Runde und was man über sie weiß.
final class CurrentRound {
  /// Erzeugt einen Wert.
  const CurrentRound({
    required this.sync,
    this.snapshot,
    this.clock,
    this.wasRemoved = false,
  });

  /// Wie frisch das ist.
  final RoundSync sync;

  /// Der Stand, oder `null` ohne Runde. Vor [RoundSync.live] heißt `null` nur:
  /// noch nicht bekannt.
  final RoundSnapshot? snapshot;

  /// Die Uhr des Servers, gestellt beim Empfang von [snapshot].
  final RoundClock? clock;

  /// Der Gastgeber hat diese Person entfernt. Steht da, bis die Seite es
  /// gesagt hat: [CurrentRoundNotifier.acknowledgeRemoval].
  final bool wasRemoved;

  CurrentRound _synced(RoundSync sync) => CurrentRound(
    sync: sync,
    snapshot: snapshot,
    clock: clock,
    wasRemoved: wasRemoved,
  );
}

/// Baut die Uhr zu einer Serverzeit. Tests setzen eine gestellte ein.
final Provider<RoundClock Function(DateTime serverNow)> roundClockProvider =
    Provider<RoundClock Function(DateTime serverNow)>((_) => RoundClock.new);

/// Die eigene Runde. Wechselt das Konto, baut die Komposition
/// `rallyRoundsProvider` neu, und hier beginnt alles von vorn.
final NotifierProvider<CurrentRoundNotifier, CurrentRound>
currentRoundProvider = NotifierProvider<CurrentRoundNotifier, CurrentRound>(
  CurrentRoundNotifier.new,
);

/// Hält [currentRoundProvider].
///
/// Zugehört wird nur einer offenen oder laufenden Runde und nur im
/// Vordergrund: Das Zuhören ist das Lebenszeichen, und jede Verbindung zählt
/// gegen die Grenze des Servers.
class CurrentRoundNotifier extends Notifier<CurrentRound> {
  late RallyRounds _rounds;
  StreamSubscription<RoundUpdate>? _watching;
  RoundId? _watched;
  Timer? _retry;

  /// Steigt mit allem, was eine laufende Frage überholt.
  int _generation = 0;

  @override
  CurrentRound build() {
    _rounds = ref.watch(rallyRoundsProvider);
    ref.onDispose(_stop);
    ref.listen(appForegroundProvider, (_, bool isForeground) {
      if (isForeground) {
        reportDetached(refresh(), origin: 'rally.current_round.foreground');
      } else {
        _stop();
        state = state._synced(RoundSync.refreshing);
      }
    });
    if (ref.read(appForegroundProvider)) {
      reportDetached(_ask(), origin: 'rally.current_round.ask');
    }
    return const CurrentRound(sync: RoundSync.asking);
  }

  /// Liest neu: beim Öffnen der App und auf „Noch mal versuchen“.
  Future<void> refresh() async {
    _stop();
    if (state.wasRemoved) {
      state = state._synced(RoundSync.live);
      return;
    }
    await _ask();
  }

  /// Übernimmt, was `open` oder `join` geliefert hat.
  void enter(RoundSnapshot snapshot) => _show(snapshot);

  /// Führt [action] in der eigenen Runde aus und übernimmt den neuen Stand.
  ///
  /// Wirft nur [RallyFailure]. Bei einer Wiederholung dieselbe [operationId].
  Future<RoundReply> act(RoundAction action, String operationId) async {
    final RoundId? id = state.snapshot?.id;
    if (id == null) {
      throw const RoundNotFound();
    }
    final RallyRounds rounds = _rounds;
    // Nach einem Wechsel von Konto oder Runde gehört die Antwort niemandem.
    bool stillHere() =>
        ref.mounted && identical(rounds, _rounds) && state.snapshot?.id == id;
    try {
      final RoundReply reply = await rounds.act(id, action, operationId);
      if (stillHere()) {
        final RoundSnapshot? snapshot = reply.snapshot;
        snapshot == null ? _forget() : _show(snapshot);
      }
      return reply;
    } on RallyFailure catch (failure) {
      if (stillHere()) {
        _afterRefusal(failure);
      }
      rethrow;
    }
  }

  /// Die Seite hat gesagt, dass man nicht mehr dabei ist.
  void acknowledgeRemoval() {
    if (state.wasRemoved) {
      _forget();
    }
  }

  void _afterRefusal(RallyFailure failure) {
    switch (failure) {
      case RemovedFromRound():
        _forget(wasRemoved: true);
      case RoundNotFound():
        _forget();
      case LeadRequired() ||
          NotTheCurrentStation() ||
          NotStarted() ||
          AlreadyRunning() ||
          RoundOver():
        // Der gezeigte Stand ist überholt, sonst wäre die Aktion gegangen.
        _stop();
        reportDetached(_ask(), origin: 'rally.current_round.outdated');
      case RallySwitchedOff():
        _lostContact(failure);
      default:
    }
  }

  void _stop() {
    _generation++;
    _retry?.cancel();
    _retry = null;
    // Nicht warten: In einem Widget-Test käme es nie zurück.
    unawaited(_watching?.cancel());
    _watching = null;
    _watched = null;
  }

  Future<void> _ask() async {
    final int asked = ++_generation;
    try {
      final RoundSnapshot? snapshot = await _rounds.current();
      if (asked == _generation) {
        snapshot == null ? _forget() : _show(snapshot);
      }
    } on RallyFailure catch (failure) {
      if (asked == _generation) {
        _lostContact(failure);
      }
    }
  }

  void _forget({bool wasRemoved = false}) {
    _stop();
    state = CurrentRound(sync: RoundSync.live, wasRemoved: wasRemoved);
  }

  void _show(RoundSnapshot snapshot) {
    final RoundSnapshot? shown = state.snapshot;
    state = snapshot.replaces(shown)
        ? CurrentRound(
            sync: RoundSync.live,
            snapshot: snapshot,
            clock: ref.read(roundClockProvider)(snapshot.serverNow),
          )
        : state._synced(RoundSync.live);

    final RoundSnapshot now = state.snapshot!;
    final bool isActive =
        now.state == RoundState.open || now.state == RoundState.running;
    if (!isActive || !ref.read(appForegroundProvider)) {
      _stop();
    } else if (_watched != now.id) {
      _stop();
      _watched = now.id;
      _watching = _rounds
          .watch(now.id)
          .listen(_onUpdate, onError: _onError, onDone: _onDone);
    }
  }

  void _onUpdate(RoundUpdate update) {
    final RoundSnapshot? snapshot = update.snapshot;
    if (update.connection == RoundConnection.offline) {
      state = state._synced(RoundSync.offline);
    } else if (snapshot != null) {
      _show(snapshot);
    }
  }

  void _onError(Object error, StackTrace stackTrace) {
    if (error is! RallyFailure) {
      Error.throwWithStackTrace(error, stackTrace);
    }
    switch (error) {
      case RemovedFromRound():
        _forget(wasRemoved: true);
      case RoundNotFound():
        _forget();
      default:
        _lostContact(error);
    }
  }

  /// Der Stream ist zu Ende: am anderen Handy gegangen oder geschlossen.
  void _onDone() {
    if (_retry == null && !state.wasRemoved) {
      _forget();
    }
  }

  void _lostContact(RallyFailure failure) {
    _stop();
    switch (failure) {
      case RallyUpdateRequired():
        state = state._synced(RoundSync.updateRequired);
      case RallySwitchedOff():
        state = state._synced(RoundSync.switchedOff);
      default:
        state = state._synced(RoundSync.offline);
        _retry = Timer(
          RoundRules.retryOffline,
          () => reportDetached(_ask(), origin: 'rally.current_round.retry'),
        );
    }
  }
}
