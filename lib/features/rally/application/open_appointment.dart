/// Die Verabredungen auf diesem Handy (R16).
///
/// Sie stehen neben `currentRoundProvider`: Wer für Samstag verabredet ist,
/// spielt am Donnerstag trotzdem etwas anderes. Erst wenn die geplante Runde
/// läuft und man ein Team hat, geht sie dorthin über.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alle Verabredungen, die nächste zuerst.
///
/// Liest neu, wenn die App nach vorn kommt und wenn sich an der geöffneten
/// etwas ändert. Ohne Netz bleibt die alte Liste stehen.
final FutureProvider<List<RoundSnapshot>> appointmentsProvider =
    FutureProvider<List<RoundSnapshot>>((Ref ref) async {
      ref.listen(appForegroundProvider, (_, bool isForeground) {
        if (isForeground) {
          ref.invalidateSelf();
        }
      });
      return ref.watch(rallyRoundsProvider).appointments();
    }, retry: (_, _) => null);

/// Die geöffnete Verabredung und was damit gerade unterwegs ist.
final class OpenAppointment {
  /// Erzeugt einen Stand.
  const OpenAppointment({
    this.sync = RoundSync.live,
    this.snapshot,
    this.clock,
    this.wasRemoved = false,
    this.phase = SendingPhase.idle,
    this.action,
    this.failure,
  });

  /// Wie frisch der Stand ist.
  final RoundSync sync;

  /// Der Stand, `null` ohne geöffnete.
  final RoundSnapshot? snapshot;

  /// Die Uhr des Servers dazu.
  final RoundClock? clock;

  /// Die Leitung hat diese Person entfernt.
  final bool wasRemoved;

  /// Wie weit [action] ist.
  final SendingPhase phase;

  /// Die letzte Aktion.
  final RoundAction? action;

  /// Warum sie nicht ging.
  final RallyFailure? failure;

  /// Ist gerade etwas unterwegs?
  bool get isBusy => phase != SendingPhase.idle;

  OpenAppointment _synced(RoundSync sync) => OpenAppointment(
    sync: sync,
    snapshot: snapshot,
    clock: clock,
    wasRemoved: wasRemoved,
    phase: phase,
    action: action,
    failure: failure,
  );

  OpenAppointment _acting(
    SendingPhase phase,
    RoundAction? action, [
    RallyFailure? failure,
  ]) => OpenAppointment(
    sync: sync,
    snapshot: snapshot,
    clock: clock,
    wasRemoved: wasRemoved,
    phase: phase,
    action: action,
    failure: failure,
  );
}

/// Die geöffnete Verabredung. Sie überlebt ihre Seite: Startet die Leitung,
/// während man auf der Karte ist, kommt das an.
final NotifierProvider<OpenAppointmentNotifier, OpenAppointment>
openAppointmentProvider =
    NotifierProvider<OpenAppointmentNotifier, OpenAppointment>(
      OpenAppointmentNotifier.new,
    );

/// Hält [openAppointmentProvider].
class OpenAppointmentNotifier extends Notifier<OpenAppointment> {
  late RallyRounds _rounds;
  late RoundSending _sending;
  StreamSubscription<RoundUpdate>? _watching;
  RoundId? _watched;
  RoundId? _wanted;
  Timer? _retry;

  /// Steigt mit allem, was eine laufende Frage überholt.
  int _generation = 0;

  @override
  OpenAppointment build() {
    _rounds = ref.watch(rallyRoundsProvider);
    _sending = RoundSending(
      () => state = state._acting(_sending.phase, state.action, state.failure),
    );
    _wanted = null;
    ref
      ..onDispose(_stop)
      ..onDispose(_sending.dispose)
      ..listen(appForegroundProvider, (_, bool isForeground) {
        if (_wanted == null) {
          return;
        }
        if (isForeground) {
          reportDetached(refresh(), origin: 'rally.appointment.foreground');
        } else {
          _stop();
          state = state._synced(RoundSync.refreshing);
        }
      });
    return const OpenAppointment();
  }

  /// Die Seite zu [id] geht auf. Das ist zugleich „Ich bin da“, und wer zu
  /// spät kommt, bekommt damit sein Team.
  Future<void> open(RoundId id) async {
    if (_wanted != id || state.snapshot == null) {
      _wanted = id;
      _stop();
      state = const OpenAppointment(sync: RoundSync.asking);
      await _ask();
    }
    if (ref.mounted && state.snapshot?.id == id) {
      await run(const EnterRound());
    }
  }

  /// Übernimmt, was Anlegen oder Beitreten geliefert hat.
  void enter(RoundSnapshot snapshot) {
    _wanted = snapshot.id;
    _show(snapshot);
  }

  /// Liest neu, etwa auf „Noch mal versuchen“.
  Future<void> refresh() async {
    _stop();
    if (_wanted != null) {
      await _ask();
    }
  }

  /// `true`, wenn der Server [action] ausgeführt hat oder sie schon galt.
  Future<bool> run(RoundAction action) async {
    final RoundId? id = state.snapshot?.id;
    if (id == null) {
      return false;
    }
    final RallyRounds rounds = _rounds;
    bool stillHere() =>
        ref.mounted && identical(rounds, _rounds) && _wanted == id;
    state = state._acting(_sending.phase, action);
    try {
      final RoundReply? reply = await _sending.run(
        (id, action),
        (String operationId) => rounds.act(id, action, operationId),
        addsUp: action.addsUp,
      );
      if (reply != null && stillHere()) {
        reply.snapshot == null ? _forget() : _show(reply.snapshot!);
      }
      return reply != null;
    } on RallyFailure catch (failure) {
      if (stillHere()) {
        state = state._acting(_sending.phase, action, failure);
        switch (failure) {
          case RemovedFromRound():
            _forget(wasRemoved: true);
          case RoundNotFound():
            _forget();
          case LeadRequired() ||
              NotStarted() ||
              AlreadyRunning() ||
              RoundOver() ||
              ResultIsFinal() ||
              TeamTaken():
            // Der gezeigte Stand ist überholt.
            reportDetached(refresh(), origin: 'rally.appointment.outdated');
          default:
        }
      }
      return false;
    }
  }

  /// Der Satz zur letzten Aktion ist gelesen.
  void acknowledge() => state = state._acting(_sending.phase, null);

  void _stop() {
    _generation++;
    _retry?.cancel();
    _retry = null;
    unawaited(_watching?.cancel());
    _watching = null;
    _watched = null;
  }

  Future<void> _ask() async {
    final int asked = ++_generation;
    try {
      final List<RoundSnapshot> all = await _rounds.appointments();
      if (asked != _generation) {
        return;
      }
      for (final RoundSnapshot round in all) {
        if (round.id == _wanted) {
          _show(round);
          return;
        }
      }
      // Inzwischen die eigene Runde oder vorbei. Beides weiß `current()`.
      reportDetached(
        ref.read(currentRoundProvider.notifier).refresh(),
        origin: 'rally.appointment.gone',
      );
      _forget();
    } on RallyFailure catch (failure) {
      if (asked == _generation) {
        _lostContact(failure);
      }
    }
  }

  void _show(RoundSnapshot snapshot) {
    final RoundSnapshot? shown = state.snapshot;
    if (snapshot.replaces(shown)) {
      if (shown?.id != snapshot.id || shown?.version != snapshot.version) {
        ref.invalidate(appointmentsProvider);
      }
      state = OpenAppointment(
        snapshot: snapshot,
        clock: ref.read(roundClockProvider)(snapshot.serverNow),
        phase: _sending.phase,
        action: state.action,
        failure: state.failure,
      );
    } else {
      state = state._synced(RoundSync.live);
    }
    final RoundSnapshot now = state.snapshot!;
    if (!now.isAppointment) {
      _stop();
      _wanted = null;
      // Wer gerade etwas anderes spielt, wird von einer Absage nicht gestört.
      final RoundSnapshot? other = ref.read(currentRoundProvider).snapshot;
      if (now.isActive || !(other?.isActive ?? false)) {
        ref.read(currentRoundProvider.notifier).enter(now);
      }
    } else if (!ref.read(appForegroundProvider)) {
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

  void _onDone() {
    if (_retry == null && _wanted != null) {
      _forget();
    }
  }

  void _forget({bool wasRemoved = false}) {
    _stop();
    _wanted = null;
    ref.invalidate(appointmentsProvider);
    state = OpenAppointment(wasRemoved: wasRemoved);
  }

  void _lostContact(RallyFailure failure) {
    _stop();
    state = state._synced(switch (failure) {
      RallyUpdateRequired() => RoundSync.updateRequired,
      RallySwitchedOff() => RoundSync.switchedOff,
      _ => RoundSync.offline,
    });
    if (state.sync == RoundSync.offline) {
      _retry = Timer(
        RoundRules.retryOffline,
        () => reportDetached(_ask(), origin: 'rally.appointment.retry'),
      );
    }
  }
}
