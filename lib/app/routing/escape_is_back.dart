import 'package:fact_app/core/async/detached_work.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Esc auf einer Tastatur bedeutet „Zurück“ (J339).
///
/// Die Taste geht denselben Weg wie die Zurück-Geste, samt jeder Rückfrage. Nur
/// an der Hauptseite eines Tabs endet sie: Die Geste führt dort zur Karte und
/// von ihr aus der App, Esc tut nichts.
class EscapeIsBack extends StatefulWidget {
  /// Erzeugt es.
  const EscapeIsBack({required this.router, required this.child, super.key});

  /// Wer zurückgeht.
  final GoRouter router;

  /// Die App.
  final Widget child;

  @override
  State<EscapeIsBack> createState() => _EscapeIsBackState();
}

class _EscapeIsBackState extends State<EscapeIsBack> {
  static const SingleActivator _escape = SingleActivator(
    LogicalKeyboardKey.escape,
  );

  @override
  void initState() {
    super.initState();
    // Erst wenn sonst niemand die Taste nimmt. Blätter, Dialoge und Textfelder
    // kommen so vorher dran, und nichts geht doppelt zu.
    FocusManager.instance.addLateKeyEventHandler(_onKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeLateKeyEventHandler(_onKey);
    super.dispose();
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (!_escape.accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    // Wer sie gedrückt hält, geht nur einmal zurück.
    if (event is KeyDownEvent && !_isWriting) {
      reportDetached(_back(), origin: 'app.escape');
    }
    // Auch wo nichts passiert: Android machte sonst selbst ein Zurück daraus.
    return KeyEventResult.handled;
  }

  static bool get _isWriting =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  Future<void> _back() async {
    final GoRouterDelegate delegate = widget.router.routerDelegate;
    final RouteMatchBase? last =
        delegate.currentConfiguration.matches.lastOrNull;
    if (last is ShellRouteMatch) {
      final NavigatorState? tab = last.navigatorKey.currentState;
      if (tab != null && (ModalRoute.of(tab.context)?.isCurrent ?? false)) {
        await tab.maybePop();
        return;
      }
    }
    await delegate.popRoute();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
