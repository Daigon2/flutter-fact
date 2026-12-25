/// Eine kurze Pause für Finger, wenn sich die Seite unter ihnen verschiebt.
library;

import 'package:flutter/widgets.dart';

/// Nimmt nach [TapPauseState.start] kurz keinen Tipp an.
///
/// Schließt sich ein Blatt oder verschwindet eine Karte, liegt unter dem Finger
/// plötzlich etwas anderes, und ein zweiter Tipp träfe es (E-957).
class TapPause extends StatefulWidget {
  /// Erzeugt sie um [child].
  const TapPause({required this.child, super.key});

  /// Die Seite.
  final Widget child;

  /// Beginnt die Pause der Seite, in der [context] steckt.
  static void startAround(BuildContext context) =>
      context.findAncestorStateOfType<TapPauseState>()?.start();

  @override
  State<TapPause> createState() => TapPauseState();
}

/// Der Zustand von [TapPause].
class TapPauseState extends State<TapPause>
    with SingleTickerProviderStateMixin {
  /// Ohne Animationen am Handy dauert die Pause genauso lang.
  late final AnimationController _pause = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener((_) => setState(() {}));

  /// Beginnt eine Pause, auch mitten in einer.
  void start() => _pause.forward(from: 0);

  @override
  void dispose() {
    _pause.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _pause.isAnimating, child: widget.child);
}
