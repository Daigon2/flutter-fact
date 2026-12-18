import 'dart:async' show unawaited;

import 'package:flutter/widgets.dart';

/// Der Behälter der vier Tab-Zweige, mit Überblenden beim Wechsel (P32).
///
/// Ersetzt den `IndexedStack` von `StatefulShellRoute.indexedStack`. Die Zweige
/// bleiben wie dort alle aufgebaut, inaktive liegen offstage und ohne Ticker.
///
/// ## Was die Quelle tut
///
/// `app.jsx:106-156` wechselt den Tab in einer View Transition, die
/// `index.html:139-150` auf 240 ms mit `cubic-bezier(0.2, 0, 0, 1)` setzt. Die
/// Leiste bekommt eine eigene Ebene und animiert nicht mit. Überblenden hat
/// gegen Nacheinander, Gleiten und Sofort gewonnen (Entscheidung des
/// Eigentümers, `app.jsx:110`). Hier liegt die Leiste ohnehin außerhalb
/// dieses Behälters, in der `bottomNavigationBar` von `AppShell`.
///
/// ## Der alte Zweig bleibt voll deckend darunter
///
/// Der Browser blendet alt und neu mit `plus-lighter` gegeneinander: die
/// Summe der Deckkraft bleibt bei 1. Zwei halb durchsichtige Ebenen in
/// Flutter hätten in der Mitte nur 75 Prozent Deckung, und der Hintergrund
/// schiene durch, genau das Aufblitzen, das `38a5ae3` in der PWA beseitigt
/// hat. Deshalb blendet nur der neue Zweig von 0 auf 1 ein, über dem alten,
/// der dabei unverändert stehen bleibt und erst danach offstage geht. Für
/// deckende Seiten ist das dasselbe Bild.
///
/// ## Reihenfolge im Stack
///
/// Der neue Zweig muss oben liegen, auch wenn sein Index kleiner ist. Die
/// Ebenen tragen deshalb einen Schlüssel ([layerKey]) und werden umsortiert.
/// Flutter verschiebt geschlüsselte Kinder eines `Stack`, statt sie neu
/// aufzubauen, und der Zustand der Zweig-Navigatoren bleibt erhalten.
///
/// ## Reduzierte Bewegung
///
/// `MediaQuery.disableAnimationsOf` wechselt sofort, wie
/// `prefers-reduced-motion` in `app.jsx:124-129`.
class BranchCrossFade extends StatefulWidget {
  /// [children] sind die Navigatoren der Zweige in der Reihenfolge von
  /// `ShellTab`, [currentIndex] der aktive.
  const BranchCrossFade({
    required this.currentIndex,
    required this.children,
    super.key,
  });

  /// `animation-duration: 240ms`, `index.html:149`.
  static const Duration duration = Duration(milliseconds: 240);

  /// `animation-timing-function: cubic-bezier(0.2, 0, 0, 1)`, `index.html:149`.
  static const Curve curve = Cubic(0.2, 0, 0, 1);

  /// Schlüssel der Ebene, in der der Zweig [index] liegt.
  static Key layerKey(int index) => ValueKey<String>('shell-branch-$index');

  /// Der aktive Zweig.
  final int currentIndex;

  /// Die Zweige.
  final List<Widget> children;

  @override
  State<BranchCrossFade> createState() => _BranchCrossFadeState();
}

class _BranchCrossFadeState extends State<BranchCrossFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: BranchCrossFade.duration,
    value: 1,
  )..addStatusListener(_onStatus);

  late final Animation<double> _fadeIn = CurvedAnimation(
    parent: _controller,
    curve: BranchCrossFade.curve,
  );

  /// Der Zweig, der gerade unter dem neuen liegt, oder `null`.
  int? _previous;

  @override
  void didUpdateWidget(BranchCrossFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex == widget.currentIndex) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _previous = null;
      _controller.value = 1;
      return;
    }
    // Schnelles Nachtippen: der zuletzt sichtbare Zweig wird der untere, und
    // der zuletzt getippte gewinnt (`app.jsx:117-123`).
    _previous = oldWidget.currentIndex;
    unawaited(_controller.forward(from: 0));
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _previous != null && mounted) {
      setState(() => _previous = null);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int current = widget.currentIndex;
    final int? previous = _previous;
    final List<int> order = <int>[
      for (int i = 0; i < widget.children.length; i++)
        if (i != current && i != previous) i,
      ?previous,
      current,
    ];

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        for (final int i in order)
          _BranchLayer(
            key: BranchCrossFade.layerKey(i),
            visible: i == current || i == previous,
            interactive: i == current,
            opacity: i == current ? _fadeIn : kAlwaysCompleteAnimation,
            child: widget.children[i],
          ),
      ],
    );
  }
}

/// Eine Ebene. Immer derselbe Aufbau, damit ein Zweig beim Wechsel zwischen
/// aktiv, unterliegend und offstage nur Parameter ändert und nie neu entsteht.
class _BranchLayer extends StatelessWidget {
  const _BranchLayer({
    required this.visible,
    required this.interactive,
    required this.opacity,
    required this.child,
    super.key,
  });

  final bool visible;
  final bool interactive;
  final Animation<double> opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !visible,
    child: TickerMode(
      enabled: visible,
      child: IgnorePointer(
        ignoring: !interactive,
        child: ExcludeSemantics(
          excluding: !interactive,
          child: FadeTransition(opacity: opacity, child: child),
        ),
      ),
    ),
  );
}
