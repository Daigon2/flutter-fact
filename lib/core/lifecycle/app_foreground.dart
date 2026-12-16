/// Ob die App im Vordergrund ist, als Zustand für alle (P36).
///
/// Die PWA hört dafür an `visibilitychange` (`screen-map.jsx:4139`,
/// `:4228`): GPS aus, Avatar und Münz-Animation pausiert, solange die Seite
/// verborgen ist. Hier sagt es `AppLifecycleListener`, und weil mehr als ein
/// Feature davon abhängt (Ortung der Karte, Startpunkt-Picker der Jagd), steht
/// es als Provider in `core` und nicht als Frage an
/// `WidgetsBinding.instance` an jeder Stelle.
///
/// Kein Fachbegriff, also Regel 11 gewahrt.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob [state] als Vordergrund zählt.
///
/// `inactive` zählt dazu (unter iOS etwa die heruntergezogene
/// Mitteilungszentrale, unter Android ein Systemdialog wie die
/// Standortabfrage selbst), `null` auch: vor der ersten Meldung ist nichts
/// bekannt, und ein `false` hielte beim Start alles an. Dieselbe Regel wie
/// P29 in `fact_collect_overlay.dart`.
bool isForegroundLifecycle(AppLifecycleState? state) =>
    state == null ||
    state == AppLifecycleState.resumed ||
    state == AppLifecycleState.inactive;

/// `true`, solange die App im Vordergrund ist.
final appForegroundProvider = NotifierProvider<AppForegroundNotifier, bool>(
  AppForegroundNotifier.new,
);

/// Besitzer des Vordergrund-Zustands. Geschrieben nur von
/// [AppForegroundBinding].
class AppForegroundNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  /// Übernimmt einen Lebenszyklus-Zustand des Systems.
  void apply(AppLifecycleState? lifecycle) {
    final bool next = isForegroundLifecycle(lifecycle);
    if (state != next) {
      state = next;
    }
  }
}

/// Hängt den Lebenszyklus des Systems an [appForegroundProvider].
///
/// Einmal ganz oben in der App (`app.dart`). Ein Widget und kein Zugriff im
/// Provider selbst: ein Provider, der `WidgetsBinding.instance` anfasst,
/// wirft in jedem reinen Provider-Test ohne Bindung.
class AppForegroundBinding extends ConsumerStatefulWidget {
  /// [child] ist die App.
  const AppForegroundBinding({required this.child, super.key});

  /// Die App darunter.
  final Widget child;

  @override
  ConsumerState<AppForegroundBinding> createState() =>
      _AppForegroundBindingState();
}

class _AppForegroundBindingState extends ConsumerState<AppForegroundBinding> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onStateChange: _apply);
    final AppLifecycleState? initial = WidgetsBinding.instance.lifecycleState;
    if (!isForegroundLifecycle(initial)) {
      // Nach dem Bild: im `initState` darf sich kein Provider ändern, den
      // ein Vorfahr schon gelesen haben könnte.
      WidgetsBinding.instance.addPostFrameCallback((_) => _apply(initial));
    }
  }

  void _apply(AppLifecycleState? lifecycle) {
    if (!mounted) {
      return;
    }
    ref.read(appForegroundProvider.notifier).apply(lifecycle);
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
