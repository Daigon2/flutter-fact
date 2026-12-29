/// Die Nummern und die Startfahne, die der Rundgang in die Karte zeichnet.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/presentation/tour_marker_images.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung der Marken.
const String tourStopsOverlayId = 'tours.stops';

/// Die Kennung der Linie beim Einrichten.
const String tourRouteLineId = 'tours.route';

/// Die Kennung der Linie unterwegs. Eine eigene, weil sie schon liegt, während
/// die vom Einrichten noch weggeräumt wird.
const String tourWalkLineId = 'tours.walk';

/// Eine Linie des Rundgangs.
MapRouteLine tourLine(String id, List<MapPosition> path) => MapRouteLine.styled(
  id: id,
  segments: <List<MapPosition>>[path],
  strokes: <MapLineStroke>[
    const MapLineStroke(name: 'edge', color: 0xFFFFFFFF, width: 9),
    MapLineStroke(
      name: 'line',
      color: FactColors.light.red.toARGB32(),
      width: 5,
      dash: const <double>[1.4, 1.1],
    ),
  ],
);

/// Der echte Weg über alle Stopps, solange jemand unterwegs ist (P142).
class TourWalkLine extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourWalkLine({required this.walk, super.key});

  /// Welcher.
  final TourWalk walk;

  @override
  ConsumerState<TourWalkLine> createState() => _TourWalkLineState();
}

class _TourWalkLineState extends ConsumerState<TourWalkLine> {
  /// In [dispose] ist `ref` nicht mehr da.
  late final MapHost _host = ref.read(mapHostProvider);

  void _draw() =>
      _host.setRouteLine(tourLine(tourWalkLineId, widget.walk.path));

  @override
  void initState() {
    super.initState();
    _draw();
  }

  @override
  void didUpdateWidget(TourWalkLine old) {
    super.didUpdateWidget(old);
    if (!identical(old.walk, widget.walk)) {
      _draw();
    }
  }

  @override
  void dispose() {
    _host.removeRouteLine(tourWalkLineId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Eine Marke mit ihrem Ort. [id] ist die Nummer des Fakts, `start` ist die
/// Fahne.
typedef TourMapPoint = ({String id, MapPosition at, TourMarker marker});

/// So nah am Start stehen Fahne und Nummer nebeneinander (K3).
const double _besideMeters = 40;

/// Die Fahne auf einem Startpunkt, zu dem es noch keine Route gibt.
TourMapPoint tourStartPoint(
  MapPosition at, {
  TourMarkerPlace place = TourMarkerPlace.onSpot,
}) => (
  id: 'start',
  at: at,
  marker: (number: null, look: TourMarkerLook.open, place: place),
);

/// Die Marken der Vorschau.
List<TourMapPoint> tourPlanPoints(TourPlan plan, {FactId? focus}) {
  final MapPosition start = plan.start.position;
  bool isBeside(Fact stop) =>
      tourStopPosition(stop).distanceInMetersTo(start) <= _besideMeters;
  return <TourMapPoint>[
    tourStartPoint(
      start,
      place: plan.stops.any(isBeside)
          ? TourMarkerPlace.left
          : TourMarkerPlace.onSpot,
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
    tourStartPoint(run.start.position),
    ?_goalPoint(run),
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

/// Die rote Fahne am Ziel einer fertigen Tour (P170), `null`, wenn sie dort
/// endet, wo sie beginnt.
TourMapPoint? _goalPoint(TourRun run) {
  final TourGoal? goal = run.goal;
  if (goal == null) {
    return null;
  }
  final MapPosition at = MapPosition(
    latitude: goal.latitude,
    longitude: goal.longitude,
  );
  return at.distanceInMetersTo(run.start.position) <= _besideMeters
      ? null
      : (
          id: 'goal',
          at: at,
          marker: (
            number: null,
            look: TourMarkerLook.chosen,
            place: TourMarkerPlace.onSpot,
          ),
        );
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
