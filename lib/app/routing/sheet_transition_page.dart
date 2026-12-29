/// Wie Fakt-Seite, Rätsel und Geschichte des Tages hereinkommen (P123).
///
/// In der PWA sind alle drei Blätter über der Karte und haben je eine eigene
/// Bewegung. Hier sind es Routen, also sitzt die Bewegung am Seitenwechsel.
///
/// Die mitlaufende Zurück-Geste von Apple hängt am Seitenwechsel von Apple und
/// fehlt hier deshalb. Auf iOS schließt stattdessen der Streifen aus
/// [SwipeBack] die Seite (P169), ohne dass sie mitläuft. Android zeigt beim
/// Zurückwischen keine Vorschau.
library;

import 'package:fact_app/app/routing/swipe_back.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Die drei Bewegungen der Quelle.
enum SheetEntrance {
  /// `factFlyUp 0.55s cubic-bezier(.2,1.05,.4,1)`, `styles.css:356`,
  /// `screen-fact.jsx:946`.
  fact(Duration(milliseconds: 550), Cubic(0.2, 1.05, 0.4, 1)),

  /// `factRevealSlideUp 0.32s ease`, `index.html:77`, `puzzle-sheet.jsx:210`.
  puzzle(Duration(milliseconds: 320), Curves.ease),

  /// `cityInviteIn 0.34s cubic-bezier(.2,.8,.2,1)`, `index.html:91-95`.
  daily(Duration(milliseconds: 340), Cubic(0.2, 0.8, 0.2, 1));

  const SheetEntrance(this.duration, this.curve);

  /// Wie lange das Hereinkommen dauert.
  final Duration duration;

  /// Die Kurve dazu.
  final Curve curve;
}

/// Wie lange das Schließen dauert. Die Quelle nimmt das Blatt ohne Bewegung
/// weg; ein kurzer Weg zurück ist auf dem Handy leichter zu verstehen.
const Duration sheetExitDuration = Duration(milliseconds: 220);

/// Eine Seite, die mit [entrance] hereinkommt.
///
/// Bei „Bewegung reduzieren“ ist sie sofort da und sofort weg.
CustomTransitionPage<void> sheetTransitionPage({
  required BuildContext context,
  required GoRouterState state,
  required SheetEntrance entrance,
  required Widget child,
}) {
  final bool still = MediaQuery.disableAnimationsOf(context);
  return CustomTransitionPage<void>(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{
      ...state.pathParameters,
      ...state.uri.queryParameters,
    },
    restorationId: state.pageKey.value,
    transitionDuration: still ? Duration.zero : entrance.duration,
    reverseTransitionDuration: still ? Duration.zero : sheetExitDuration,
    transitionsBuilder:
        (
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) => _SheetTransition(
          animation: animation,
          entrance: entrance,
          child: child,
        ),
    // Im Kartenreiter liegt das `Scaffold` der Shell darunter, über der Jagd
    // nichts: dann unterstreicht Flutter jeden Text gelb (E-723).
    child: SwipeBack(
      child: Material(
        type: MaterialType.transparency,
        child: PageColumn(child: child),
      ),
    ),
  );
}

class _SheetTransition extends AnimatedWidget {
  const _SheetTransition({
    required Animation<double> animation,
    required this.entrance,
    required this.child,
  }) : super(listenable: animation);

  final SheetEntrance entrance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = listenable as Animation<double>;
    final bool leaves = animation.status == AnimationStatus.reverse;
    final double at = animation.value.clamp(0.0, 1.0);
    final double t = leaves
        ? Curves.easeOut.transform(at)
        : entrance.curve.transform(at);
    final double height = MediaQuery.heightOf(context);
    return switch (entrance) {
      SheetEntrance.puzzle => Transform.translate(
        offset: Offset(0, 1.05 * height * (1 - t)),
        child: child,
      ),
      SheetEntrance.fact => Transform.translate(
        offset: Offset(0, 1.05 * height * (1 - t)),
        child: Transform.scale(
          scale: 0.92 + 0.08 * t,
          child: Opacity(
            // Deckend ab 55 % der Zeit, die Kurve gilt je Abschnitt.
            opacity: leaves
                ? t
                : entrance.curve
                      .transform((at / 0.55).clamp(0.0, 1.0))
                      .clamp(0.0, 1.0),
            child: child,
          ),
        ),
      ),
      SheetEntrance.daily => Transform.translate(
        offset: Offset(0, 16 * (1 - t)),
        child: Transform.scale(
          scale: 0.97 + 0.03 * t,
          child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
        ),
      ),
    };
  }
}
