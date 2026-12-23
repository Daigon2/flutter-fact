/// Ob der eigene Server gerade zu erreichen ist (P117, E-336).
///
/// Kein Paket: `connectivity_plus` wäre eine Entscheidung der Stufe 3 und
/// sagte auch nur, ob ein Netz da ist, nicht ob der Server antwortet. Gefragt
/// wird nur, solange eine Oberfläche es wissen will.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Probe: `true`, wenn der Server zu erreichen ist. Wirft nicht.
typedef ServerProbe = Future<bool> Function();

/// Die Probe. Vorgabe ist „erreichbar“, damit ohne Komposition niemand vor
/// einem Funkloch warnt, das es nicht gibt.
final serverProbeProvider = Provider<ServerProbe>(
  (ref) =>
      () async => true,
);

/// Wie oft nachgefragt wird, solange jemand zuhört.
const Duration serverProbeInterval = Duration(seconds: 10);

/// Ob der Server zu erreichen ist; bis zur ersten Antwort `true`.
///
/// Hört niemand zu, ruht die Nachfrage und der letzte Stand bleibt stehen.
/// Beim nächsten Zuhörer wird sofort neu gefragt.
final serverReachableProvider =
    NotifierProvider<ServerReachabilityNotifier, bool>(
      ServerReachabilityNotifier.new,
    );

/// Fragt den Server in festen Abständen.
class ServerReachabilityNotifier extends Notifier<bool> {
  Timer? _timer;
  bool _asking = false;

  @override
  bool build() {
    ref
      ..onCancel(_pause)
      ..onResume(_run)
      ..onDispose(_pause);
    _run();
    return true;
  }

  void _run() {
    _pause();
    _timer = Timer.periodic(serverProbeInterval, (_) => unawaited(_ask()));
    // Nicht sofort: in `onCancel` und `onResume` ist `ref` gesperrt.
    scheduleMicrotask(_ask);
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _ask() async {
    if (_asking || !ref.mounted) {
      return;
    }
    _asking = true;
    final bool reachable = await ref.read(serverProbeProvider)();
    _asking = false;
    if (ref.mounted) {
      state = reachable;
    }
  }
}
