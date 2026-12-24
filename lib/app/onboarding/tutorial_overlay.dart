import 'dart:async';

import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_bubble.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_geometry.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_spotlight.dart';
import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_registry.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/focus_trap.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie oft die Ziele nachgemessen werden, `setInterval(measure, 120)`
/// (`screen-tour.jsx:262`).
const Duration tutorialMeasureInterval = Duration(milliseconds: 120);

/// Wie lange die Tour bei bekanntem Standort auf die Figur wartet (E-117).
///
/// Die Quelle wartet bis zu 8 Sekunden, bis die Karte steht
/// (`useTourMapSettled`). Das leistet hier `mapSettledProvider`, nur bleibt er
/// nach dem ersten Mal wahr: kommt die Tour aus dem Profil, steht die Figur
/// im ersten Bild noch nicht.
const Duration tutorialUserMarkerWait = Duration(seconds: 2);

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
class TutorialOverlay extends ConsumerStatefulWidget {
  /// [onFinished] wird genau einmal gerufen, wenn der Nutzer durch ist oder
  /// überspringt.
  const TutorialOverlay({required this.onFinished, this.steps, super.key});

  /// Das Tutorial ist erledigt.
  final VoidCallback onFinished;

  /// Die Schrittliste; ohne Angabe [TutorialSteps.all]. Für Tests des
  /// sichtbaren Umschalters.
  final List<TutorialStep>? steps;

  @override
  ConsumerState<TutorialOverlay> createState() => _TutorialOverlayState();
}

class _TutorialOverlayState extends ConsumerState<TutorialOverlay> {
  AnchorRegistry? _registry;

  /// Die Schritte dieser Tour, `null` bis zum ersten Messen.
  List<TutorialStep>? _steps;

  int _index = 0;
  TutorialSpot? _spot;
  bool _demo = false;
  Size? _frame;
  Timer? _ticker;

  /// Wie oft schon vergeblich auf die Figur gewartet wurde.
  int _userWaits = 0;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(tutorialMeasureInterval, (_) => _measure());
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
  Rect? _targetOf(AnchorRegistry registry, TutorialStep step, Size frame) {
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
    if (union == null || !tutorialRectUsable(union, frame)) {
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

    List<TutorialStep>? steps = _steps;
    if (steps == null) {
      final List<TutorialStep> all = widget.steps ?? TutorialSteps.all;
      final bool hasUser =
          _targetOf(registry, TutorialSteps.you, frame) != null;
      if (!hasUser &&
          ref.read(userLocationProvider).fix != null &&
          tutorialMeasureInterval * _userWaits < tutorialUserMarkerWait) {
        _userWaits += 1;
        return;
      }
      steps = List<TutorialStep>.unmodifiable(<TutorialStep>[
        for (final TutorialStep step in all)
          if (step.id != TutorialSteps.you.id || hasUser) step,
      ]);
    }

    final TutorialStep step = steps[_index];
    TutorialSpot? spot;
    bool demo = false;
    final Rect? target = _targetOf(registry, step, frame);
    if (target != null) {
      spot = tutorialSpotFor(target, step.shape, step.padding);
    } else if (step.id == TutorialSteps.balloon.id &&
        registry.isRegistered(DiscoveryAnchors.balloonPlaceholder)) {
      // Kein echter Ballon im Bild: der Muster-Ballon (`7ec853f`).
      final Rect? placeholder = registry.rectOf(
        DiscoveryAnchors.balloonPlaceholder,
      );
      if (placeholder != null) {
        spot = tutorialDemoSpotFor(placeholder);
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
    final List<TutorialStep>? steps = _steps;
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
    final List<TutorialStep>? steps = _steps;
    if (steps == null) {
      // Noch nicht gemessen. Bewusst nichts, auch keine Maske: ein
      // Verdunkler ohne Blase für einen Frame wäre ein Flackern.
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final Size frame = _frame ?? MediaQuery.sizeOf(context);
    final TutorialStep step = steps[_index];
    final bool isLast = _index == steps.length - 1;
    final Map<String, String> params = _params(strings);
    final String title = strings.text(step.titleKey, params: params);

    // Was dahinter liegt, ist verdunkelt und nicht zu treffen. Für Vorleser
    // gilt dasselbe.
    return BlockSemantics(
      child: FocusTrap(
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Für Vorleser gibt es „Weiter“; der ganze Schirm wäre ein Knopf ohne
            // Namen.
            excludeFromSemantics: true,
            onTap: _next,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                TutorialSpotlight(
                  spot: _spot,
                  demoBalloon: _demo,
                  reduceMotion: reduceMotion,
                ),
                TutorialBubble(
                  layout: TutorialBubbleLayout.compute(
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
                  nextLabel: strings.text(
                    isLast ? 'tour.v3.done' : 'tour.v3.next',
                  ),
                  onSkip: _finish,
                  onNext: _next,
                  reduceMotion: reduceMotion,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
