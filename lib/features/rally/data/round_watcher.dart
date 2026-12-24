part of 'supabase_rally_rounds.dart';

/// Ein `watch`. Das Signal ist nur ein Weckruf: Gelesen wird danach, und auch
/// ohne ihn. Ein verpasstes kostet höchstens [RoundRules.retryOffline], solange
/// die Leitung weg ist, und [RoundRules.heartbeat], wenn sie steht.
final class _RoundWatcher {
  _RoundWatcher({required this._signals, required this._read}) {
    _updates = StreamController<RoundUpdate>(onListen: _start, onCancel: _stop);
  }

  final Stream<bool> _signals;

  /// Der Stand, oder `null`, wenn die Runde für diese Person vorbei ist.
  final Future<RoundSnapshot?> Function() _read;

  late final StreamController<RoundUpdate> _updates;
  StreamSubscription<bool>? _line;
  Timer? _next;
  RoundUpdate? _last;
  bool _isLineUp = false;
  bool _isReading = false;
  bool _isStale = false;
  bool _isOver = false;

  Stream<RoundUpdate> get stream => _updates.stream;

  void _start() {
    _line = _signals.listen((bool isUp) {
      final bool wasUp = _isLineUp;
      _isLineUp = isUp;
      if (isUp || wasUp) {
        unawaited(_refresh());
      }
    });
    unawaited(_refresh());
  }

  /// Wartet nicht auf das Schließen der Leitung: In einem Widget-Test käme es
  /// nie zurück.
  void _stop() {
    _isOver = true;
    _next?.cancel();
    unawaited(_line?.cancel());
  }

  void _finish([RallyFailure? failure]) {
    if (failure != null) {
      _updates.addError(failure);
    }
    _stop();
    unawaited(_updates.close());
  }

  /// Liest nacheinander. Kommt währenddessen ein Weckruf, liest er danach noch
  /// einmal, sonst ginge die Änderung dazwischen verloren.
  Future<void> _refresh() async {
    if (_isReading) {
      _isStale = true;
      return;
    }
    _isReading = true;
    _next?.cancel();
    Duration wait;
    do {
      _isStale = false;
      wait = await _readOnce();
    } while (_isStale && !_isOver);
    _isReading = false;
    if (!_isOver) {
      _next = Timer(wait, () => unawaited(_refresh()));
    }
  }

  /// Liest einmal und sagt, wann es spätestens wieder so weit ist.
  Future<Duration> _readOnce() async {
    try {
      final RoundSnapshot? snapshot = await _read();
      if (_isOver) {
        return RoundRules.heartbeat;
      }
      if (snapshot == null) {
        _finish(_last?.snapshot == null ? const RoundNotFound() : null);
        return RoundRules.heartbeat;
      }
      _emit(RoundUpdate(RoundConnection.connected, snapshot));
      final Duration quiet = _isLineUp
          ? RoundRules.heartbeat
          : RoundRules.retryOffline;
      final DateTime? due = snapshot.dueAt;
      if (due == null) {
        return quiet;
      }
      final Duration untilDue =
          due.difference(snapshot.serverNow) + const Duration(seconds: 1);
      return untilDue < quiet ? untilDue : quiet;
    } on RallyFailure catch (failure) {
      if (_isOver) {
        return RoundRules.heartbeat;
      }
      final bool isPassing =
          failure is RallyOffline ||
          failure is RallyUnavailable && failure is! RallySwitchedOff;
      if (!isPassing) {
        _finish(failure);
        return RoundRules.heartbeat;
      }
      _emit(RoundUpdate(RoundConnection.offline, _last?.snapshot));
      return RoundRules.retryOffline;
    }
  }

  void _emit(RoundUpdate update) {
    final RoundUpdate? last = _last;
    if (last != null &&
        last.connection == update.connection &&
        !isRoundNews(last.snapshot, update.snapshot)) {
      return;
    }
    _last = update;
    _updates.add(update);
  }
}
