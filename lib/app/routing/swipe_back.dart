/// Zurück geht überall auch per Wischen vom linken Rand (P169, E-1024).
///
/// go_router 18 sucht das `MaterialApp` aus `package:material_ui`, die App
/// nutzt das aus `flutter/material.dart`. Eine Route, die nur `build`
/// überschreibt, bekäme deshalb eine Seite ohne Übergang und auf iOS kein
/// Zurückwischen. Jede Unterseite nimmt darum [SwipeBackRoute] oder baut ihre
/// Seite selbst, wie `sheetTransitionPage`. Ein Test hält das über alle Routen
/// fest.
///
/// Zwei Gesten teilen sich den Rand. Die von Apple läuft mit, gibt es aber nur
/// bei [NormalPage] und nur, solange die Seite ohne Rückfrage zugehen darf.
/// Überall sonst erkennt [SwipeBack] das Wischen und geht den Weg der
/// Zurück-Geste von Android, samt `PopScope`.
library;

import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Eine Route mit dem normalen Seitenwechsel von Material.
mixin SwipeBackRoute on GoRouteData {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) => NormalPage(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{
      ...state.pathParameters,
      ...state.uri.queryParameters,
    },
    restorationId: state.pageKey.value,
    isStill: MediaQuery.disableAnimationsOf(context),
    child: build(context, state),
  );
}

/// Eine [MaterialPage] mit eigenem Hintergrund, damit während des Wechsels
/// nichts durchscheint.
///
/// Bei „Bewegung reduzieren“ ([isStill]) ist sie sofort da und sofort weg.
class NormalPage extends MaterialPage<void> {
  /// Erzeugt die Seite.
  const NormalPage({
    required super.child,
    required this.isStill,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  /// Ohne Bewegung.
  final bool isStill;

  @override
  Route<void> createRoute(BuildContext context) => _NormalRoute(this);
}

class _NormalRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void> {
  _NormalRoute(NormalPage page) : super(settings: page);

  NormalPage get _page => settings as NormalPage;

  @override
  Widget buildContent(BuildContext context) => SwipeBack(
    hasSystemSwipe: true,
    child: Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: _page.child,
    ),
  );

  @override
  bool get maintainState => _page.maintainState;

  @override
  Duration get transitionDuration =>
      _page.isStill ? Duration.zero : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      _page.isStill ? Duration.zero : super.reverseTransitionDuration;

  /// Ohne Bewegung zieht auch der Finger keine Seite mit.
  @override
  bool get popGestureEnabled => !_page.isStill && super.popGestureEnabled;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';
}

/// Ein schmaler Streifen am Rand, auf iOS. Er schließt die Seite über
/// `maybePop`, Tipps und senkrechtes Rollen lässt er durch.
class SwipeBack extends StatelessWidget {
  /// Legt den Streifen über [child].
  const SwipeBack({
    required this.child,
    this.hasSystemSwipe = false,
    this.worksOnFirstPage = false,
    super.key,
  });

  /// So breit ist der Streifen mindestens, wie bei Apple.
  static const double edgeWidth = 20;

  /// Ab diesem Anteil der Breite geht die Seite zu.
  static const double _closingShare = 0.3;

  /// Oder ab diesem Schwung, in Pixeln je Sekunde.
  static const double _closingSpeed = 500;

  /// Ob die Seite auch die mitlaufende Geste von Apple hat. Dann hilft der
  /// Streifen nur aus, wo die abgeschaltet ist.
  final bool hasSystemSwipe;

  /// Ob er auch auf der untersten Seite eines Navigators greift. Nur solange
  /// dort ein `PopScope` etwas zurücknimmt, wie beim vollen Blatt (P173).
  final bool worksOnFirstPage;

  /// Die Seite.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool isApple = Theme.of(context).platform == TargetPlatform.iOS;
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        child,
        if (isApple)
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: math.max(edgeWidth, isRtl ? safe.right : safe.left),
            child: _Edge(
              isRtl: isRtl,
              width: MediaQuery.sizeOf(context).width,
              hasSystemSwipe: hasSystemSwipe,
              worksOnFirstPage: worksOnFirstPage,
            ),
          ),
      ],
    );
  }
}

class _Edge extends StatefulWidget {
  const _Edge({
    required this.isRtl,
    required this.width,
    required this.hasSystemSwipe,
    required this.worksOnFirstPage,
  });

  final bool isRtl;
  final double width;
  final bool hasSystemSwipe;
  final bool worksOnFirstPage;

  @override
  State<_Edge> createState() => _EdgeState();
}

class _EdgeState extends State<_Edge> {
  double _way = 0;

  /// Gefragt wird beim Aufsetzen des Fingers, weil sich die Antwort ohne neuen
  /// Aufbau ändern kann.
  bool get _isWanted {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    return route != null &&
        (widget.worksOnFirstPage || !route.isFirst) &&
        (route.animation?.isCompleted ?? true) &&
        !(widget.hasSystemSwipe && route.popGestureEnabled);
  }

  double get _inward => widget.isRtl ? -1 : 1;

  void _end(DragEndDetails details) {
    final double speed = details.velocity.pixelsPerSecond.dx * _inward;
    if (speed >= SwipeBack._closingSpeed ||
        (speed > -SwipeBack._closingSpeed &&
            _way >= widget.width * SwipeBack._closingShare)) {
      reportDetached(
        Navigator.of(context).maybePop(),
        origin: 'app.swipe_back',
      );
    }
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.translucent,
    excludeFromSemantics: true,
    gestures: <Type, GestureRecognizerFactory>{
      _EdgeDrag: GestureRecognizerFactoryWithHandlers<_EdgeDrag>(
        _EdgeDrag.new,
        (_EdgeDrag drag) => drag
          ..isWanted = (() => _isWanted)
          ..onStart = ((_) => _way = 0)
          ..onUpdate = ((DragUpdateDetails details) =>
              _way += details.delta.dx * _inward)
          ..onEnd = _end,
      ),
    },
  );
}

class _EdgeDrag extends HorizontalDragGestureRecognizer {
  bool Function() isWanted = () => false;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      isWanted() && super.isPointerAllowed(event);
}
