/// Holt nach, was beim Laden an der Verbindung scheiterte (P121, E-553).
///
/// ## Was vorher geschah
///
/// Riverpod wiederholt einen gescheiterten Provider zehnmal in rund 38
/// Sekunden und gibt dann für immer auf. Mit den eigenen Versuchen des
/// Supabase-Clients waren das rund zwei Minuten. Wer die App in der U-Bahn
/// öffnete, stand danach mit vollem Netz vor einer leeren Karte. Andere
/// Provider versuchten es genau einmal.
///
/// ## Wie es jetzt geht
///
/// Wer etwas lädt, tut es über [loadWithRecovery]. Scheitert es, meldet es sich
/// hier an, und alles Angemeldete lädt gemeinsam neu:
///
/// * sobald der Server wieder zu erreichen ist,
/// * sobald die App wieder vorn ist,
/// * sobald irgendetwas anderes durchkommt,
/// * oder wenn jemand auf „Nochmal versuchen“ tippt ([LoadRecovery.retryNow]).
///
/// Es gibt keine Liste der Provider an einer Stelle: ein vergessener fiele
/// nicht auf. Jeder meldet sich selbst an und mit seinem Ende wieder ab, auch
/// bei einem Kontowechsel.
///
/// ## Akku und Server
///
/// Gefragt wird nur, solange etwas fehlt **und** die App vorn ist. Vor jeder
/// Runde steht eine Probe (Verbindung auf, Verbindung zu); ohne Netz geht also
/// keine einzige Anfrage hinaus. Die Pausen verdoppeln sich, auch wenn das Netz
/// flackert.
///
/// ## Was veraltet
///
/// Manches kam an und stimmt später trotzdem nicht mehr: der Stand, weil
/// jemand am Tablet weitergesammelt hat, und die Geschichte des Tages, weil ein
/// neuer Tag da ist. Auch das meldet sich selbst an, mit [refreshAfterAbsence]
/// oder [refreshAt], und lädt dann auf demselben Weg wie alles andere. Bis das
/// Neue da ist, steht das Alte da, ohne Netz so lange wie nötig.
library;

import 'dart:async';

import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show ProviderException, ProviderOrFamily;

/// Ob der Server zu erreichen ist. Wirft nicht.
typedef ConnectionProbe = Future<bool> Function();

/// Die Probe vor jeder Runde. Vorgabe ist „erreichbar“; `lib/app/bootstrap.dart`
/// setzt die echte ein.
final loadRecoveryProbeProvider = Provider<ConnectionProbe>(
  (ref) =>
      () async => true,
);

/// Die Uhr dafür, was veraltet ist. Ein Test stellt sie.
///
/// Die Uhr des Geräts und keine [Stopwatch]: die steht still, solange das Handy
/// schläft, und gerade dann vergeht die Zeit.
final loadRecoveryClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Wer auf die Verbindung wartet. Er arbeitet nur, solange ihm jemand zuhört:
/// die App-Wurzel tut das (`lib/app/app.dart`).
final loadRecoveryProvider = Provider<LoadRecovery>((ref) {
  final LoadRecovery recovery = LoadRecovery._(ref);
  ref
    ..listen<bool>(appForegroundProvider, (_, bool isForeground) {
      isForeground ? recovery._onForeground() : recovery._onBackground();
    })
    ..onAddListener(recovery._onListener)
    ..onCancel(recovery._onNobody)
    ..onDispose(recovery._restAll);
  return recovery;
});

/// Siehe [loadRecoveryProvider].
class LoadRecovery {
  LoadRecovery._(this._ref);

  /// Die Pause vor der ersten Runde.
  static const Duration firstPause = Duration(seconds: 2);

  /// So selten wird höchstens geprüft, ob der Server wieder da ist. Zugleich
  /// die längste Wartezeit, nachdem das Netz zurück ist.
  static const Duration longestPauseOffline = Duration(seconds: 20);

  /// So selten wird höchstens geladen, wenn der Server zwar da ist, aber nicht
  /// antwortet, wie er soll.
  static const Duration longestPauseOnline = Duration(minutes: 1);

  /// Ab dieser Zeit im Hintergrund gilt ein Stand als veraltet. Wer kurz eine
  /// Nachricht liest oder auf die Karte schaut, ist schneller zurück und fragt
  /// den Server nicht. Wer am zweiten Gerät weitergesammelt hat, braucht länger.
  static const Duration longAbsence = Duration(minutes: 5);

  final Ref _ref;
  final Map<Object, void Function()> _waiting = <Object, void Function()>{};

  /// Was davon nur aufgefrischt wird, also schon einen Stand hat.
  final Set<Object> _refreshing = <Object>{};

  /// Was veralten kann, und wann. `null`: nach einer längeren Pause.
  final Map<Ref, DateTime?> _aging = <Ref, DateTime?>{};
  DateTime? _leftAt;
  int _bookings = 0;
  Timer? _timer;
  Timer? _agingTimer;
  bool _isHeard = false;

  /// Wie viele Runden schon vergeblich waren.
  int _round = 0;
  bool _wasReachable = true;
  bool _isProbing = false;

  /// Ob gerade etwas fehlt.
  bool get isWaiting => _waiting.isNotEmpty;

  /// Merkt [load] unter [token], bis es wieder geht. Dasselbe [token] ersetzt.
  ///
  /// Für Providers ist [loadWithRecovery] da; das hier braucht nur, wer ohne
  /// Provider etwas nachzuholen hat, etwa einen Fund ohne Netz.
  void waitFor(Object token, void Function() load) {
    _refreshing.remove(token);
    _waiting[token] = load;
    if (_timer == null) {
      _schedule(_pause);
    }
  }

  /// [token] braucht nichts mehr.
  void forget(Object token) {
    _refreshing.remove(token);
    _waiting.remove(token);
    if (_waiting.isEmpty) {
      _rest();
    }
  }

  /// Solange [booking] läuft, wird nichts aufgefrischt, danach gleich. Sonst
  /// läse die App womöglich den Stand von vor der Buchung. Was fehlt, lädt
  /// trotzdem. Den Fehler von [booking] behandelt, wer gebucht hat.
  void holdDuring(Future<void> booking) {
    _bookings++;
    booking.whenComplete(() => _bookings--).ignore();
  }

  /// Ob gerade eine Buchung läuft, siehe [holdDuring].
  @visibleForTesting
  bool get isHolding => _bookings > 0;

  void _age(Ref ref, DateTime? due) {
    _aging[ref] = due;
    ref.onDispose(() => _aging.remove(ref));
    _scheduleAging();
  }

  /// Stellt an, was inzwischen veraltet ist.
  void _refreshAged({required bool wasLongAway}) {
    final DateTime now = _ref.read(loadRecoveryClockProvider)();
    final List<Ref> aged = <Ref>[
      for (final MapEntry<Ref, DateTime?>(key: Ref ref, value: DateTime? due)
          in _aging.entries)
        if (due == null ? wasLongAway : !now.isBefore(due)) ref,
    ];
    for (final Ref ref in aged) {
      _aging.remove(ref);
      if (!_waiting.containsKey(ref)) {
        _waiting[ref] = ref.invalidateSelf;
        _refreshing.add(ref);
      }
    }
  }

  /// Wartet auf die nächste Uhrzeit. Nur, solange die App vorn ist: beim
  /// Zurückkommen wird ohnehin nachgesehen.
  void _scheduleAging() {
    _agingTimer?.cancel();
    _agingTimer = null;
    final Iterable<DateTime> dues = _aging.values.nonNulls;
    if (!_isHeard || dues.isEmpty || !_ref.read(appForegroundProvider)) {
      return;
    }
    final DateTime next = dues.reduce(
      (DateTime a, DateTime b) => a.isBefore(b) ? a : b,
    );
    final Duration left = next.difference(
      _ref.read(loadRecoveryClockProvider)(),
    );
    _agingTimer = Timer(left.isNegative ? Duration.zero : left, () {
      _refreshAged(wasLongAway: false);
      _scheduleAging();
      unawaited(_runRound());
    });
  }

  /// Lädt sofort alles, was fehlt, ohne Probe: wer tippt, will eine Antwort.
  /// [also] lädt in jedem Fall, auch wenn sein Fehler nicht an der Verbindung
  /// lag und er deshalb nicht wartet.
  void retryNow({ProviderOrFamily? also}) {
    _round = 0;
    if (also != null) {
      _ref.invalidate(also);
    }
    _loadAll();
  }

  /// Was zu [token] gehört, kam durch. Dann geht vermutlich auch der Rest. Ließ
  /// es selbst einen Rest liegen, ist das kein Zeichen, sonst liefe es im Kreis.
  void _onArrival(Object token) {
    if (_waiting.isEmpty) {
      _round = 0;
    } else if (!_waiting.containsKey(token)) {
      _schedule(firstPause);
    }
  }

  void _onListener() {
    if (!_isHeard) {
      _isHeard = true;
      // Nicht sofort: hier ist `ref` gesperrt.
      scheduleMicrotask(() {
        if (_ref.mounted) {
          if (_timer == null) {
            _schedule(_pause);
          }
          _scheduleAging();
        }
      });
    }
  }

  void _onNobody() {
    _isHeard = false;
    _restAll();
  }

  void _onBackground() {
    _leftAt = _ref.read(loadRecoveryClockProvider)();
    _restAll();
  }

  void _onForeground() {
    _round = 0;
    final DateTime? leftAt = _leftAt;
    _leftAt = null;
    _refreshAged(
      wasLongAway:
          leftAt != null &&
          // Ohne Vorzeichen: die Uhr kann inzwischen zurückgestellt sein.
          _ref.read(loadRecoveryClockProvider)().difference(leftAt).abs() >=
              longAbsence,
    );
    _scheduleAging();
    unawaited(_runRound());
  }

  void _restAll() {
    _rest();
    _agingTimer?.cancel();
    _agingTimer = null;
  }

  void _rest() {
    _timer?.cancel();
    _timer = null;
  }

  Duration get _pause {
    final Duration longest = _wasReachable
        ? longestPauseOnline
        : longestPauseOffline;
    // Ab der sechsten Runde ist jede Obergrenze erreicht.
    final Duration next = firstPause * (1 << _round.clamp(0, 5));
    return next < longest ? next : longest;
  }

  void _schedule(Duration pause) {
    _rest();
    if (_isHeard && _waiting.isNotEmpty && _ref.read(appForegroundProvider)) {
      _timer = Timer(pause, () => unawaited(_runRound()));
    }
  }

  Future<void> _runRound() async {
    _rest();
    if (_isProbing || _waiting.isEmpty) {
      return;
    }
    if (_waiting.keys.every(_isHeld)) {
      _schedule(firstPause);
      return;
    }
    _isProbing = true;
    final bool isReachable = await _ref.read(loadRecoveryProbeProvider)();
    _isProbing = false;
    // Im Hintergrund lädt niemand; das Zurückkommen fängt neu an.
    if (!_ref.mounted || !_isHeard || !_ref.read(appForegroundProvider)) {
      return;
    }
    _round++;
    _wasReachable = isReachable;
    if (isReachable) {
      _loadAll();
    } else {
      _schedule(_pause);
    }
  }

  /// Ob [token] auf eine Buchung wartet, siehe [holdDuring].
  bool _isHeld(Object token) => _bookings > 0 && _refreshing.contains(token);

  void _loadAll() {
    _rest();
    final List<void Function()> loads = <void Function()>[
      for (final Object token in _waiting.keys.toList())
        if (!_isHeld(token)) _waiting.remove(token)!,
    ];
    _refreshing.removeWhere((Object token) => !_waiting.containsKey(token));
    if (_waiting.isNotEmpty) {
      _schedule(firstPause);
    }
    for (final void Function() load in loads) {
      load();
    }
  }
}

/// Lädt den Provider hinter [ref] neu, wenn die App nach
/// [LoadRecovery.longAbsence] wieder vorn ist. In `build` aufrufen, und nur für
/// ein Konto: ein Gast hat am Server nichts, was sich geändert haben könnte.
void refreshAfterAbsence(Ref ref) =>
    ref.read(loadRecoveryProvider)._age(ref, null);

/// Lädt den Provider hinter [ref] neu, sobald es [due] ist, oder beim nächsten
/// Zurückkommen danach. Einmal je Aufbau. Liegt [due] schon zurück, sofort: wer
/// das nicht ausschließen kann, muss für einen Abstand sorgen, sonst lädt es im
/// Kreis.
void refreshAt(Ref ref, DateTime due) =>
    ref.read(loadRecoveryProvider)._age(ref, due);

/// Für einen Provider, der fertig wird, obwohl ein Rest liegen blieb: das
/// Ergebnis aufgerufen, lädt er später noch einmal. Vor dem ersten `await`
/// holen.
void Function() reloadLater(Ref ref) {
  final LoadRecovery recovery = ref.read(loadRecoveryProvider);
  ref.onDispose(() => recovery.forget(ref));
  return () {
    if (ref.mounted) {
      recovery.waitFor(ref, ref.invalidateSelf);
    }
  };
}

/// Lädt mit [load] und meldet einen Fehlschlag bei [LoadRecovery] an, die den
/// Provider hinter [ref] später noch einmal laden lässt.
///
/// Der Provider bekommt dazu `retry: leaveToLoadRecovery`, sonst wiederholt
/// Riverpod daneben noch einmal selbst. [load] läuft bis zu seinem ersten
/// `await` sofort, ein `ref.watch` davor ist also in Ordnung.
///
/// Was kein Verbindungsfehler sein kann, bleibt liegen: ein `Error` ist ein
/// Programmfehler, und der Fehler eines anderen Providers gehört dem.
Future<T> loadWithRecovery<T>(Ref ref, Future<T> Function() load) async {
  final LoadRecovery recovery = ref.read(loadRecoveryProvider);
  final void Function() tryAgainLater = reloadLater(ref);
  try {
    final T value = await load();
    if (ref.mounted) {
      recovery._onArrival(ref);
    }
    return value;
  } on Exception catch (error) {
    if (error is! ProviderException) {
      tryAgainLater();
    }
    rethrow;
  }
}

/// Riverpods eigene Wiederholung ist aus, siehe [loadWithRecovery]. Auch für
/// Providers, die nur auf einen solchen warten: sie entstehen mit ihm neu.
Duration? leaveToLoadRecovery(int retryCount, Object error) => null;
