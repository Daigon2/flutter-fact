/// Was der Rundgang in die Karte zeichnet: Nummern, Startfahne und die Linie
/// der Vorschau, dazu die Kamerafahrten. Selbst zeichnet er nichts.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/tour_camera.dart';
import 'package:fact_app/features/tours/presentation/tour_marker_images.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung der Marken.
const String tourStopsOverlayId = 'tours.stops';

/// Die Kennung der Linie.
const String tourRouteLineId = 'tours.route';

/// Eine Marke mit ihrem Ort. [id] ist die Nummer des Fakts, `start` ist die
/// Fahne.
typedef TourMapPoint = ({String id, MapPosition at, TourMarker marker});

/// So nah am Start stehen Fahne und Nummer nebeneinander (K3).
const double _besideMeters = 40;

/// Die Marken der Vorschau.
List<TourMapPoint> tourPlanPoints(TourPlan plan, {FactId? focus}) {
  final MapPosition start = plan.start.position;
  bool isBeside(Fact stop) =>
      tourStopPosition(stop).distanceInMetersTo(start) <= _besideMeters;
  return <TourMapPoint>[
    (
      id: 'start',
      at: start,
      marker: (
        number: null,
        look: TourMarkerLook.open,
        place: plan.stops.any(isBeside)
            ? TourMarkerPlace.left
            : TourMarkerPlace.onSpot,
      ),
    ),
    for (final (int index, Fact stop) in plan.stops.indexed)
      (
        id: '${stop.id.value}',
        at: tourStopPosition(stop),
        marker: (
          number: index + 1,
          look: stop.id == focus ? TourMarkerLook.chosen : TourMarkerLook.open,
          place: isBeside(stop)
              ? TourMarkerPlace.right
              : TourMarkerPlace.onSpot,
        ),
      ),
  ];
}

/// Die Marken unterwegs: je Stopp eine Nummer neben dem Ballon, dazu die
/// Fahne. Stopps ohne Fakt in [facts] fehlen.
List<TourMapPoint> tourRunPoints(TourRun run, Map<int, Fact> facts) {
  final int? due = run.nextStopIndex;
  return <TourMapPoint>[
    (
      id: 'start',
      at: run.start.position,
      marker: (
        number: null,
        look: TourMarkerLook.open,
        place: TourMarkerPlace.onSpot,
      ),
    ),
    for (final (int index, TourRunStop stop) in run.stops.indexed)
      if (facts[stop.factId] case final Fact fact)
        (
          id: '${stop.factId}',
          at: tourStopPosition(fact),
          marker: (
            number: index + 1,
            look: switch (stop.state) {
              TourStopState.reached => TourMarkerLook.done,
              TourStopState.skipped => TourMarkerLook.skipped,
              TourStopState.open when index == due => TourMarkerLook.chosen,
              TourStopState.open => TourMarkerLook.open,
            },
            place: TourMarkerPlace.besideBalloon,
          ),
        ),
  ];
}

/// Die Nummern und die Fahne auf der Karte.
class TourMapMarkers extends ConsumerStatefulWidget {
  /// Erzeugt sie. Leer räumt die Karte auf.
  const TourMapMarkers({
    required this.points,
    this.hasFixedSize = true,
    super.key,
  });

  /// Welche.
  final List<TourMapPoint> points;

  /// Ob sie beim Zoomen gleich groß bleiben.
  final bool hasFixedSize;

  @override
  ConsumerState<TourMapMarkers> createState() => _TourMapMarkersState();
}

class _TourMapMarkersState extends ConsumerState<TourMapMarkers> {
  late final MapHost _host;
  final Set<String> _drawn = <String>{};
  MapOverlay? _wanted;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TourMapMarkers oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    if (_wanted != null) {
      _host.removeOverlay(tourStopsOverlayId);
    }
    super.dispose();
  }

  void _sync() {
    final TourMarkerImages images = TourMarkerImages(
      textScale: MediaQuery.textScalerOf(context).scale(10) / 10,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    final MapOverlay wanted = MapOverlay(
      id: tourStopsOverlayId,
      hasFixedSize: widget.hasFixedSize,
      points: <MapOverlayPoint>[
        for (final TourMapPoint point in widget.points)
          MapOverlayPoint(
            id: point.id,
            position: point.at,
            styleId: images.idOf(point.marker),
            state: point.marker.look.name,
          ),
      ],
    );
    if (wanted == _wanted) {
      return;
    }
    _wanted = wanted;
    reportDetached(_put(wanted, images, ++_turn), origin: 'tours.map_markers');
  }

  Future<void> _put(
    MapOverlay overlay,
    TourMarkerImages images,
    int turn,
  ) async {
    final Set<TourMarker> missing = <TourMarker>{
      for (final TourMapPoint point in widget.points)
        if (!_drawn.contains(images.idOf(point.marker))) point.marker,
    };
    final List<MapOverlayImage> fresh = <MapOverlayImage>[
      for (final TourMarker marker in missing) await images.draw(marker),
    ];
    // Eine neuere Fassung hat inzwischen gewonnen, oder die Ebene ist weg.
    if (!mounted || turn != _turn) {
      return;
    }
    if (fresh.isNotEmpty) {
      _host.registerOverlayImages(fresh);
      _drawn.addAll(fresh.map((MapOverlayImage image) => image.styleId));
    }
    _host.setOverlay(overlay);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Die Route der Vorschau: Linie, Marken und eine Kamera, die alles zeigt.
class TourPreviewOnMap extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourPreviewOnMap({
    required this.plan,
    required this.sheetHeight,
    super.key,
  });

  /// Die Route.
  final TourPlan plan;

  /// So viel deckt das Blatt unten zu.
  final double sheetHeight;

  @override
  ConsumerState<TourPreviewOnMap> createState() => _TourPreviewOnMapState();
}

class _TourPreviewOnMapState extends ConsumerState<TourPreviewOnMap> {
  late final MapHost _host;

  /// Wo jemand steht. In [dispose] ist `ref` nicht mehr da.
  MapPosition? _home;
  bool _isCalm = false;
  late final StreamSubscription<MapOverlayPointTap> _taps;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isCalm = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
    ref.listenManual<TourFix?>(
      tourFixProvider,
      (_, TourFix? fix) => _home = fix?.position ?? _home,
      fireImmediately: true,
    );
    _taps = _host.pointTaps.listen((MapOverlayPointTap tap) {
      if (tap.overlayId == tourStopsOverlayId) {
        if (int.tryParse(tap.pointId) case final int id) {
          ref.read(tourPlanningProvider.notifier).focus(FactId(id));
        }
      }
    });
    _drawLine();
    // `MediaQuery` gibt es in `initState` noch nicht.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _showRoute();
      }
    });
  }

  @override
  void didUpdateWidget(TourPreviewOnMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool isOther = !identical(oldWidget.plan, widget.plan);
    if (isOther) {
      _drawLine();
    }
    if (isOther || oldWidget.sheetHeight != widget.sheetHeight) {
      _showRoute();
    }
  }

  @override
  void dispose() {
    unawaited(_taps.cancel());
    _host.removeRouteLine(tourRouteLineId);
    if (_home case final MapPosition home) {
      _host.submitIntent(tourHomeIntent(home, isCalm: _isCalm));
    }
    super.dispose();
  }

  List<MapPosition> get _ring => <MapPosition>[
    widget.plan.start.position,
    for (final Fact stop in widget.plan.stops) tourStopPosition(stop),
    widget.plan.start.position,
  ];

  void _drawLine() => _host.setRouteLine(
    MapRouteLine.styled(
      id: tourRouteLineId,
      segments: <List<MapPosition>>[_ring],
      strokes: <MapLineStroke>[
        const MapLineStroke(name: 'edge', color: 0xFFFFFFFF, width: 9),
        MapLineStroke(
          name: 'line',
          color: FactColors.light.red.toARGB32(),
          width: 5,
          dash: const <double>[1.4, 1.1],
        ),
      ],
    ),
  );

  void _showRoute() {
    final MapViewport? viewport = _host.viewport;
    if (viewport != null) {
      _host.submitIntent(
        tourRouteIntent(
          points: _ring,
          viewport: viewport,
          sheetHeight: widget.sheetHeight,
          isCalm: _isCalm,
        ),
      );
    }
  }

  void _showStop(FactId id) {
    final MapViewport? viewport = _host.viewport;
    final Fact? stop = widget.plan.stops
        .where((Fact stop) => stop.id == id)
        .firstOrNull;
    if (viewport != null && stop != null) {
      _host.submitIntent(
        tourStopIntent(
          stop: tourStopPosition(stop),
          viewport: viewport,
          sheetHeight: widget.sheetHeight,
          isCalm: _isCalm,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final FactId? focus = ref.watch(
      tourPlanningProvider.select((TourPlanning wish) => wish.focus),
    );
    ref.listen(tourPlanningProvider.select((TourPlanning wish) => wish.focus), (
      _,
      FactId? next,
    ) {
      if (next != null) {
        _showStop(next);
      }
    });
    return TourMapMarkers(points: tourPlanPoints(widget.plan, focus: focus));
  }
}
