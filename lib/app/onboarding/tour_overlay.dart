import 'dart:async';

import 'package:fact_app/app/onboarding/tour_steps.dart';
import 'package:fact_app/app/onboarding/widgets/tour_bubble.dart';
import 'package:fact_app/app/onboarding/widgets/tour_geometry.dart';
import 'package:fact_app/app/onboarding/widgets/tour_spotlight.dart';
import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_registry.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie oft die Ziele nachgemessen werden, `setInterval(measure, 120)`
/// (`screen-tour.jsx:262`).
const Duration tourMeasureInterval = Duration(milliseconds: 120);

/// Wie lange die Tour bei bekanntem Standort auf die Figur wartet (E-117).
///
/// Die Quelle wartet bis zu 8 Sekunden, bis die Karte steht
/// (`useTourMapSettled`). Das leistet hier `mapSettledProvider`, nur bleibt er
/// nach dem ersten Mal wahr: kommt die Tour aus dem Profil, steht die Figur
/// im ersten Bild noch nicht.
const Duration tourUserMarkerWait = Duration(seconds: 2);

/// Das Tutorial-Overlay, `02_Frontend/app/screen-tour.jsx` am Stand
/// `35d734b`. Spezifikation: `docs/rebuild/p33-tutorial.md`.
///
/// Ein Verdunkler mit Loch wandert von Ziel zu Ziel, die Blase dockt mit
/// einer Spitze daneben an. Tipp neben die Blase oder „Weiter“ schaltet
/// weiter, „Überspringen“ und „Los geht’s“ beenden. Beide Enden melden über
/// [onFinished] dasselbe.
///
/// ## Der Tipp-Bereich ist der Elternteil
///
/// `RenderStack` hört beim ersten getroffenen Kind auf; ein Tipp auf die
/// Maske erreicht ein darunterliegendes Geschwisterkind nicht. Deshalb sitzt
/// der `GestureDetector` für „weiter“ um den ganzen `Stack`, und die Blase
/// fängt ihre eigenen Tipps mit einem inneren ab.
///
/// ## Gemessen wird laufend
///
/// Figur und Ballon bewegen sich mit der Kamera. Die Quelle misst deshalb
/// alle 120 ms nach (`:257-262`), und das tut dieses Widget auch; ein
/// `setState` gibt es nur, wenn sich das Loch wirklich verschoben hat.
///
/// ## Die Schrittliste steht beim ersten Messen fest
///
/// Steht die Figur dann nicht im Bild, fällt Schritt 1 weg
/// (`:165-173`). Später wird die Liste nicht mehr geändert, sonst
/// verschöbe sich die Anzeige „2 von 4“ unter dem Finger.
class TourOverlay extends ConsumerStatefulWidget {
  /// [onFinished] wird genau einmal gerufen, wenn der Nutzer durch ist oder
  /// überspringt.
  const TourOverlay({required this.onFinished, this.steps, super.key});

  /// Das Tutorial ist erledigt.
  final VoidCallback onFinished;

  /// Die Schrittliste; ohne Angabe [TourSteps.all]. Für Tests des
  /// sichtbaren Umschalters.
  final List<TourStep>? steps;

  @override
  ConsumerState<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends ConsumerState<TourOverlay> {
  AnchorRegistry? _registry;

  /// Die Schritte dieser Tour, `null` bis zum ersten Messen.
  List<TourStep>? _steps;

  int _index = 0;
  TourSpot? _spot;
  bool _demo = false;
  Size? _frame;
  Timer? _ticker;

  /// Wie oft schon vergeblich auf die Figur gewartet wurde.
  int _userWaits = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(tourMeasureInterval, (_) => _measure());
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _registry = AnchorScope.maybeOf(context);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }

  /// Das Rechteck aller Ziele von [step], oder `null`.
  Rect? _targetOf(AnchorRegistry registry, TourStep step, Size frame) {
    Rect? union;
    for (final AnchorId id in step.anchors) {
      if (step.optionalAnchors && !registry.isRegistered(id)) {
        return null;
      }
      final Rect? rect = registry.rectOf(id);
      if (rect == null) {
        return null;
      }
      union = union == null ? rect : union.expandToInclude(rect);
    }
    if (union == null || !tourRectUsable(union, frame)) {
      return null;
    }
    return union;
  }

  void _measure() {
    if (!mounted || _finished) {
      return;
    }
    final AnchorRegistry? registry = _registry;
    final Size? frame = registry?.frameSize;
    if (registry == null || frame == null) {
      return;
    }

    List<TourStep>? steps = _steps;
    if (steps == null) {
      final List<TourStep> all = widget.steps ?? TourSteps.all;
      final bool hasUser = _targetOf(registry, TourSteps.you, frame) != null;
      if (!hasUser &&
          ref.read(userLocationProvider).fix != null &&
          tourMeasureInterval * _userWaits < tourUserMarkerWait) {
        _userWaits += 1;
        return;
      }
      steps = List<TourStep>.unmodifiable(<TourStep>[
        for (final TourStep step in all)
          if (step.id != TourSteps.you.id || hasUser) step,
      ]);
    }

    final TourStep step = steps[_index];
    TourSpot? spot;
    bool demo = false;
    final Rect? target = _targetOf(registry, step, frame);
    if (target != null) {
      spot = tourSpotFor(target, step.shape, step.padding);
    } else if (step.id == TourSteps.balloon.id &&
        registry.isRegistered(DiscoveryAnchors.balloonPlaceholder)) {
      // Kein echter Ballon im Bild: der Muster-Ballon (`7ec853f`).
      final Rect? placeholder = registry.rectOf(
        DiscoveryAnchors.balloonPlaceholder,
      );
      if (placeholder != null) {
        spot = tourDemoSpotFor(placeholder);
        demo = true;
      }
    }

    if (identical(steps, _steps) &&
        spot == _spot &&
        demo == _demo &&
        frame == _frame) {
      return;
    }
    setState(() {
      _steps = steps;
      _spot = spot;
      _demo = demo;
      _frame = frame;
    });
  }

  void _finish() {
    if (_finished) {
      return;
    }
    _finished = true;
    _ticker?.cancel();
    widget.onFinished();
  }

  void _next() {
    final List<TourStep>? steps = _steps;
    if (steps == null) {
      return;
    }
    if (_index >= steps.length - 1) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      // Das Loch des vorigen Schritts gilt nicht mehr; der nächste Messlauf
      // setzt das neue.
      _spot = null;
      _demo = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  Map<String, String> _params(AppStrings strings) => <String, String>{
    'm': CollectAttempt.collectRadiusMeters.round().toString(),
    'tabTour': strings.text('map.mode.tour'),
    'tabFacts': strings.text('tab.facts'),
    'tabHunt': strings.text('tab.challenge'),
  };

  @override
  Widget build(BuildContext context) {
    final List<TourStep>? steps = _steps;
    if (steps == null) {
      // Noch nicht gemessen. Bewusst nichts, auch keine Maske: ein
      // Verdunkler ohne Blase für einen Frame wäre ein Flackern.
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final Size frame = _frame ?? MediaQuery.sizeOf(context);
    final TourStep step = steps[_index];
    final bool isLast = _index == steps.length - 1;
    final Map<String, String> params = _params(strings);
    final String title = strings.text(step.titleKey, params: params);

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            TourSpotlight(
              spot: _spot,
              demoBalloon: _demo,
              reduceMotion: reduceMotion,
            ),
            TourBubble(
              layout: TourBubbleLayout.compute(
                frame: frame,
                spot: _spot,
                safeTop: padding.top + 8,
                safeBottom: padding.bottom + 8,
              ),
              stepId: step.id,
              stepLabel: strings.text(
                'tour.v3.stepOf',
                params: <String, String>{
                  'n': '${_index + 1}',
                  'total': '${steps.length}',
                },
              ),
              title: title,
              body: strings.text(step.bodyKey, params: params),
              stepCount: steps.length,
              stepIndex: _index,
              isLast: isLast,
              skipLabel: strings.text('tour.skip'),
              nextLabel: strings.text(isLast ? 'tour.v3.done' : 'tour.v3.next'),
              onSkip: _finish,
              onNext: _next,
              reduceMotion: reduceMotion,
            ),
          ],
        ),
      ),
    );
  }
}
