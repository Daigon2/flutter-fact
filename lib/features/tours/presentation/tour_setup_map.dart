/// Die Karte beim Einrichten: Farbpunkte, wachsende Route, Fahne, Nummern und
/// die Fahrten von Frage zu Frage.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_city.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/presentation/tour_camera.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const double _cityMaxZoom = 15;
const double _routeMaxZoom = 16.5;
const double _stopZoom = 17;

/// So viel ist bei der Startfrage ringsum zu sehen.
const double _aroundMeters = 700;

/// Wird das Blatt nur um so viel höher, bleibt die Karte stehen.
const double _sheetSlack = 24;

/// Siehe Bibliothek.
class TourSetupMap extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourSetupMap({
    required this.wish,
    required this.plan,
    required this.walk,
    required this.top,
    required this.sheetHeight,
    super.key,
  });

  /// Die Antworten und das offene Blatt.
  final TourPlanning wish;

  /// Die Route, die zu sehen ist.
  final TourPlan? plan;

  /// Ihr echter Weg, wenn er bekannt ist und hier gilt.
  final TourWalk? walk;

  /// Bis hierhin liegt oben etwas über der Karte.
  final double top;

  /// Wie hoch das Blatt wird, `null`, bis es das von diesem Schritt weiß.
  final double? sheetHeight;

  @override
  ConsumerState<TourSetupMap> createState() => _TourSetupMapState();
}

class _TourSetupMapState extends ConsumerState<TourSetupMap>
    with SingleTickerProviderStateMixin {
  late final MapHost _host;
  late final TourWalks _walks;
  late final StreamSubscription<MapOverlayPointTap> _taps;
  late final AnimationController _growth = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..addListener(_paint);

  /// Wo jemand steht. In [dispose] ist `ref` nicht mehr da.
  MapPosition? _home;
  bool _isCalm = false;

  /// Der Weg, den die Linie am Ende zeigt, und ab welchem Punkt er wächst.
  List<MapPosition>? _path;
  int _from = 1;

  /// Worauf die Karte zuletzt gefahren ist.
  ({List<MapPosition> points, double sheet})? _aimed;

  /// Der Ort, um den es bei der Startfrage geht. Er bleibt, auch wenn jemand
  /// dabei läuft.
  MapPosition? _around;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
    _walks = ref.read(tourWalksProvider.notifier)..begin();
    _askForWalk();
    ref.listenManual<TourFix?>(tourFixProvider, (_, TourFix? fix) {
      _home = fix?.position ?? _home;
      _aimSoon();
    }, fireImmediately: true);
    ref.listenManual<List<Fact>>(tourCityStoriesProvider, (_, _) => _aimSoon());
    _taps = _host.pointTaps.listen((MapOverlayPointTap tap) {
      if (tap.overlayId == tourStopsOverlayId &&
          widget.wish.step == TourStep.stops) {
        if (int.tryParse(tap.pointId) case final int id) {
          ref.read(tourPlanningProvider.notifier).focus(FactId(id));
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isCalm = MediaQuery.disableAnimationsOf(context);
    if (_path == null) {
      _follow(grows: true);
    }
  }

  @override
  void didUpdateWidget(TourSetupMap old) {
    super.didUpdateWidget(old);
    _askForWalk();
    final bool isOtherPlan = !identical(old.plan, widget.plan);
    if (isOtherPlan || !identical(old.walk, widget.walk)) {
      _follow(grows: isOtherPlan);
    }
    if (old.wish.step != widget.wish.step) {
      _around = null;
      _aimed = null;
    }
    _aimSoon();
  }

  @override
  void dispose() {
    unawaited(_taps.cancel());
    _walks.follow(null);
    _growth.dispose();
    if (_path != null) {
      _host.removeRouteLine(tourRouteLineId);
    }
    _host.submitIntent(switch (_home) {
      final MapPosition home => tourHomeIntent(home, isCalm: _isCalm),
      null => tourLeaveIntent(),
    });
    super.dispose();
  }

  /// Nur zum fertigen Vorschlag. Am Zeitregler genügt die Schätzung (P142).
  void _askForWalk() => _walks.follow(switch (widget.wish.step) {
    TourStep.overview ||
    TourStep.stops when widget.wish.draft == null => widget.plan,
    _ => null,
  });

  /// Die Linie zeigt die Route. Was gleich bleibt, bleibt liegen, ab der ersten
  /// anderen Stelle wächst sie neu, wenn sie das soll ([grows]). Kommt nur der
  /// echte Weg nach, liegt er gleich ganz da.
  void _follow({required bool grows}) {
    final List<MapPosition>? before = _path;
    final List<MapPosition>? next = widget.walk?.path ?? widget.plan?.ring;
    if (next == null) {
      _growth.stop();
      _path = null;
      if (before != null) {
        _host.removeRouteLine(tourRouteLineId);
      }
      return;
    }
    int same = 0;
    if (before != null) {
      final int drawn = _growth.isAnimating ? _tip().$1 : before.length;
      while (same < drawn &&
          same < next.length &&
          same < before.length &&
          before[same] == next[same]) {
        same++;
      }
    }
    _path = next;
    _from = math.max(1, same);
    if (!grows || _isCalm || _from == next.length) {
      _growth.value = 1;
      _paint();
    } else {
      unawaited(
        _growth.forward(from: 0).orCancel.onError<TickerCanceled>((_, _) {}),
      );
    }
  }

  /// So viele Punkte des Wegs sind ganz gezeichnet, und wo die Linie endet.
  (int, MapPosition) _tip() {
    final List<MapPosition> path = _path!;
    double left = 0;
    for (int i = _from; i < path.length; i++) {
      left += path[i - 1].distanceInMetersTo(path[i]);
    }
    left *= Curves.easeOutCubic.transform(_growth.value);
    for (int i = _from; i < path.length; i++) {
      final double leg = path[i - 1].distanceInMetersTo(path[i]);
      if (left < leg) {
        final double share = left / leg;
        return (
          i,
          MapPosition(
            latitude:
                path[i - 1].latitude +
                (path[i].latitude - path[i - 1].latitude) * share,
            longitude:
                path[i - 1].longitude +
                (path[i].longitude - path[i - 1].longitude) * share,
          ),
        );
      }
      left -= leg;
    }
    return (path.length, path.last);
  }

  void _paint() {
    final List<MapPosition>? path = _path;
    if (path == null) {
      return;
    }
    final (int whole, MapPosition tip) = _growth.value >= 1
        ? (path.length, path.last)
        : _tip();
    _host.setRouteLine(
      tourLine(tourRouteLineId, <MapPosition>[
        ...path.take(whole),
        if (whole < path.length) tip,
      ]),
    );
  }

  /// Nach dem Bild: Das Blatt meldet seine Höhe erst dann.
  void _aimSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) {
      _aim();
    }
  });

  void _aim() {
    final double? sheet = widget.sheetHeight;
    final MapViewport? viewport = _host.viewport;
    if (sheet == null || viewport == null) {
      return;
    }
    final TourMapStage stage = (
      viewport: viewport,
      top: widget.top,
      sheet: sheet,
      isCalm: _isCalm,
    );
    switch (widget.wish.step) {
      case TourStep.wish:
        _fit(_cityFrame(), stage, maxZoom: _cityMaxZoom);
      case TourStep.start:
        final MapPosition? at = _around ??=
            widget.wish.start?.position ??
            tourHomeAmong(
              ref.read(tourCityStoriesProvider),
              ref.read(tourFixProvider),
            );
        _fit(
          at == null ? _cityFrame() : tourAround(at, _aroundMeters),
          stage,
          maxZoom: _routeMaxZoom,
        );
      case TourStep.minutes || TourStep.overview || TourStep.stops:
        _aimAtRoute(stage);
      case TourStep.search || TourStep.pin:
        // Bei der Suche schaut niemand hin, und die Nadel fährt selbst.
        break;
    }
  }

  void _aimAtRoute(TourMapStage stage) {
    final TourPlan? plan = widget.plan;
    final Fact? focus = plan?.stops
        .where((Fact stop) => stop.id == widget.wish.focus)
        .firstOrNull;
    if (focus != null) {
      final MapPosition at = tourStopPosition(focus);
      if (_isNew(<MapPosition>[at], stage)) {
        _host.submitIntent(
          tourSpotIntent(at: at, zoom: _stopZoom, stage: stage),
        );
      }
    } else if (plan != null) {
      final TourWalk? walk = widget.walk;
      final List<MapPosition> points = <MapPosition>[
        ...plan.ring,
        ...?walk?.path,
      ];
      // Unter dem Finger, und wenn nur der echte Weg nachkommt, bleibt die
      // Karte stehen, solange alles passt.
      final bool mayStay =
          widget.wish.isDragging || (walk != null && _isSameSheet(stage));
      if (!mayStay || !_isInFrame(points)) {
        _fit(points, stage, maxZoom: _routeMaxZoom);
      }
    } else if (widget.wish.start?.position case final MapPosition start) {
      _fit(tourAround(start, _aroundMeters), stage, maxZoom: _routeMaxZoom);
    }
  }

  void _fit(
    List<MapPosition> points,
    TourMapStage stage, {
    required double maxZoom,
  }) {
    if (points.isNotEmpty && _isNew(points, stage)) {
      _host.submitIntent(
        tourFitIntent(points: points, stage: stage, maxZoom: maxZoom),
      );
    }
  }

  /// Ob die Karte dorthin noch fahren muss. Wer sie selbst verschoben hat,
  /// behält seinen Ausschnitt, bis es etwas anderes zu zeigen gibt.
  bool _isNew(List<MapPosition> points, TourMapStage stage) {
    final ({List<MapPosition> points, double sheet})? last = _aimed;
    if (last != null &&
        _isSameSheet(stage) &&
        last.points.length == points.length &&
        !Iterable<int>.generate(
          points.length,
        ).any((int i) => last.points[i] != points[i])) {
      return false;
    }
    _aimed = (points: points, sheet: stage.sheet);
    return true;
  }

  bool _isSameSheet(TourMapStage stage) => switch (_aimed) {
    final aimed? => (aimed.sheet - stage.sheet).abs() < _sheetSlack,
    null => false,
  };

  bool _isInFrame(List<MapPosition> points) {
    final MapPositionRect? frame = MapPositionRect.enclosingOrNull(
      _aimed?.points ?? const <MapPosition>[],
    );
    return frame != null &&
        points.every(
          (MapPosition at) =>
              at.latitude >= frame.southWest.latitude &&
              at.latitude <= frame.northEast.latitude &&
              at.longitude >= frame.southWest.longitude &&
              at.longitude <= frame.northEast.longitude,
        );
  }

  List<MapPosition> _cityFrame() => tourCityFrame(<MapPosition>[
    for (final Fact story in ref.read(tourCityStoriesProvider))
      tourStopPosition(story),
  ]);

  @override
  Widget build(BuildContext context) {
    final TourPlanning wish = widget.wish;
    final TourPlan? plan = widget.plan;
    final AppStrings strings = ref.watch(appStringsProvider);
    final TourFix? fix = ref.watch(tourFixProvider);
    final bool showsStories = switch (wish.step) {
      TourStep.wish ||
      TourStep.start ||
      TourStep.search ||
      TourStep.pin => true,
      TourStep.minutes || TourStep.overview || TourStep.stops => false,
    };
    final List<TourMapPoint> marks = <TourMapPoint>[
      if (!showsStories && plan != null)
        ...tourPlanPoints(plan, focus: wish.focus)
      else if (wish.start != null &&
          wish.step != TourStep.wish &&
          wish.step != TourStep.pin)
        tourStartPoint(wish.start!.position),
    ];
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        TourDots(
          stories: showsStories
              ? ref.watch(tourCityStoriesProvider)
              : const <Fact>[],
          topics: wish.topics,
          highlights: wish.wantsHighlights
              ? ref.watch(tourHighlightIdsProvider)
              : const <FactId>{},
          here: fix != null && fix.isPrecise ? fix.position : null,
        ),
        if (marks.isNotEmpty) TourMapMarkers(points: marks),
        // Ein Satz statt hunderter Punkte. Er fängt keine Finger ab und liegt
        // nur auf der freien Karte: Eine Vorlesehilfe fände darunter sonst
        // weder Umschalter noch Blatt. Die Nadel hat ihren eigenen.
        if (wish.step != TourStep.pin)
          Positioned(
            top: widget.top,
            left: 0,
            right: 0,
            bottom: widget.sheetHeight ?? 0,
            child: Semantics(
              container: true,
              label: strings.text(switch (wish.step) {
                TourStep.wish => 'walk.map.city',
                TourStep.start ||
                TourStep.search ||
                TourStep.pin => 'walk.map.start',
                TourStep.minutes ||
                TourStep.overview ||
                TourStep.stops => 'walk.map.route',
              }),
              child: const SizedBox.expand(),
            ),
          ),
      ],
    );
  }
}
