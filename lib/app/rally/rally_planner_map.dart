/// Die Karte hinter dem Planer der Rallye (R14): Punkte der Stadt, der wachsende
/// Weg, Fahne und Nummern, und die Fahrten von Frage zu Frage. Gezeichnet wird
/// alles wie im Rundgang.
library;

import 'dart:async';

import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_stations.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/tours/presentation/tour_camera.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/tour_growing_line.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_marker_images.dart';
import 'package:fact_app/features/tours/presentation/tour_pin.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

const double _cityMaxZoom = 15;
const double _routeMaxZoom = 16.5;
const double _stopZoom = 17;

/// So viel ist um den Treffpunkt zu sehen.
const double _aroundMeters = 700;

/// Liegt eine Station so nah am Treffpunkt, stehen Fahne und Nummer
/// nebeneinander.
const double _besideMeters = 40;

/// Wird das Blatt nur um so viel höher, bleibt die Karte stehen.
const double _sheetSlack = 24;

/// Eine eigene Karte mit eigener Anmeldung.
///
/// In der `MapHostRegistry` ist Platz für genau eine. Meldete sich diese bei
/// der gemeinsamen an, verlöre die Hauptkarte unter ihr Kamera und Marken und
/// bekäme sie beim Schließen nicht zurück.
class RallyPlannerMap extends StatelessWidget {
  /// Erzeugt sie.
  const RallyPlannerMap({
    required this.top,
    required this.sheetHeight,
    required this.picker,
    this.surface,
    super.key,
  });

  /// Bis hierhin liegt oben etwas über der Karte.
  final double top;

  /// Wie hoch das Blatt wird, `null`, bis es das weiß.
  final double? sheetHeight;

  /// Lenkt die Fahne, solange jemand auf der Karte zeigt.
  final MapSpotPicker? picker;

  /// Die Kartenfläche, für Tests.
  final Widget Function(MapCameraView start)? surface;

  static final List<Override> _ownMap = <Override>[
    mapHostRegistryProvider.overrideWith((Ref ref) {
      final MapHostRegistry registry = MapHostRegistry(
        diagnostics: ref.watch(diagnosticSinkProvider),
      );
      ref.onDispose(registry.dispose);
      return registry;
    }),
    mapHostProvider.overrideWith(
      (Ref ref) => ref.watch(mapHostRegistryProvider),
    ),
  ];

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: _ownMap,
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Die Fläche hört nicht auf den Vorleser, der Satz darüber genügt.
        ExcludeSemantics(
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, _) {
              final MapCameraView start = ref.read(creatorMapStartProvider);
              return surface?.call(start) ?? MapSurface(initialCamera: start);
            },
          ),
        ),
        RallyPlannerLayers(top: top, sheetHeight: sheetHeight, picker: picker),
      ],
    ),
  );
}

/// Was auf der Karte liegt.
class RallyPlannerLayers extends ConsumerStatefulWidget {
  /// Erzeugt die Ebenen.
  const RallyPlannerLayers({
    required this.top,
    required this.sheetHeight,
    required this.picker,
    super.key,
  });

  /// Siehe [RallyPlannerMap.top].
  final double top;

  /// Siehe [RallyPlannerMap.sheetHeight].
  final double? sheetHeight;

  /// Siehe [RallyPlannerMap.picker].
  final MapSpotPicker? picker;

  @override
  ConsumerState<RallyPlannerLayers> createState() => _RallyPlannerLayersState();
}

class _RallyPlannerLayersState extends ConsumerState<RallyPlannerLayers> {
  late final MapHost _host;
  late final StreamSubscription<MapOverlayPointTap> _taps;

  /// Wartet auf die Karte, `null`, sobald sie steht.
  StreamSubscription<MapCameraView>? _arriving;
  bool _isCalm = false;

  /// Worauf die Karte zuletzt gefahren ist.
  ({PlannerStep step, List<MapPosition> points, double sheet})? _aimed;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
    _taps = _host.pointTaps.listen(_tapped);
    if (_host.camera == null) {
      _arriving = _host.cameraChanges.listen((_) {
        unawaited(_arriving?.cancel());
        setState(() => _arriving = null);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isCalm = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    unawaited(_taps.cancel());
    unawaited(_arriving?.cancel());
    super.dispose();
  }

  /// Eine Nummer führt zu ihrer Station, solange es gerade um den Weg geht.
  void _tapped(MapOverlayPointTap tap) {
    final int? no = int.tryParse(tap.pointId);
    if (tap.overlayId == tourStopsOverlayId && no != null) {
      switch (ref.read(rallyPlannerProvider).step) {
        case PlannerStep.overview ||
            PlannerStep.stations ||
            PlannerStep.station:
          ref.read(rallyPlannerProvider.notifier).showStation(no);
        default:
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final RallyPlanner planner = ref.watch(rallyPlannerProvider);
    final PlanDraft? draft = ref.watch(planDraftProvider(planner.key))?.draft;
    if (draft == null) {
      return const SizedBox.shrink();
    }
    final RallyPlan plan = draft.plan;
    final PlanFacts? all = ref.watch(planFactsProvider).value;
    final StationFacts facts = factsFor(draft, all);
    final PlannerStep step = planner.step;
    final bool showsRoute = _showsRoute(step);
    final List<_Stop> stops = <_Stop>[
      if (showsRoute)
        for (final (int i, PlanStation station) in plan.stations.indexed)
          if (pointOfPlace(station.place, facts) case final point?)
            (no: i + 1, at: positionOf(point)),
    ];
    final List<Fact> dots = _dots(step, plan, facts, all, planner.station);
    // Nach dem Bild: Das Blatt meldet seine Höhe erst dann.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _aim(planner, draft, stops, all, dots);
      }
    });
    final MapPosition start = positionOf(plan.start.point);
    final MapPosition finish = positionOf((plan.finish ?? plan.start).point);
    final double? sheet = widget.sheetHeight;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        TourDots(
          stories: dots,
          topics: const <FactTopic>{},
          highlights: const <FactId>{},
          here: null,
        ),
        TourGrowingLine(
          path: stops.isEmpty
              ? null
              : <MapPosition>[start, for (final _Stop s in stops) s.at, finish],
          route: stops.isEmpty
              ? null
              : <Object>[
                  start,
                  for (final _Stop stop in stops) stop.at,
                ].join('|'),
        ),
        TourMapMarkers(
          points: _marks(
            start: showsRoute || (draft.hasStart && _isAboutPlace(step))
                ? start
                : null,
            stops: stops,
            focus: step == PlannerStep.station || step == PlannerStep.swap
                ? planner.station
                : null,
          ),
        ),
        if (widget.picker case final MapSpotPicker picker when sheet != null)
          TourPin(
            picker: picker,
            map: (MapSpotPicker picker) => MapSpotSurface(picker: picker),
            top: widget.top,
            sheetHeight: sheet,
            label: step == PlannerStep.spot
                ? 'rally.plan.mapSpot'
                : 'rally.plan.mapPlace',
          ),
        // Ein Satz statt hunderter Punkte, und nur auf der freien Karte: Eine
        // Vorlesehilfe fände darunter sonst das Blatt nicht. Die Fahne hat
        // ihren eigenen.
        if (step != PlannerStep.pin && step != PlannerStep.spot)
          Positioned(
            top: widget.top,
            left: 0,
            right: 0,
            bottom: sheet ?? 0,
            child: Semantics(
              container: true,
              label: ref
                  .watch(appStringsProvider)
                  .text(
                    showsRoute
                        ? 'rally.plan.mapRoute'
                        : draft.hasStart && _isAboutPlace(step)
                        ? 'rally.plan.mapPlace'
                        : 'walk.map.city',
                  ),
              child: const SizedBox.expand(),
            ),
          ),
      ],
    );
  }

  static bool _showsRoute(PlannerStep step) => switch (step) {
    PlannerStep.occasion ||
    PlannerStep.people ||
    PlannerStep.place ||
    PlannerStep.search ||
    PlannerStep.pin ||
    PlannerStep.when => false,
    _ => true,
  };

  static bool _isAboutPlace(PlannerStep step) => switch (step) {
    PlannerStep.place || PlannerStep.search || PlannerStep.when => true,
    _ => false,
  };

  /// Vor dem Vorschlag alle Geschichten der Stadt, beim Aussuchen die, die
  /// gerade zur Wahl stehen.
  List<Fact> _dots(
    PlannerStep step,
    RallyPlan plan,
    StationFacts facts,
    PlanFacts? all,
    int? station,
  ) {
    if (all == null) {
      return const <Fact>[];
    }
    final Iterable<StationFact> shown = switch (step) {
      PlannerStep.add => plannerAdditions(plan, facts, all),
      PlannerStep.swap => plannerSwaps(station!, plan, facts, all),
      _ when _showsRoute(step) => const <StationFact>[],
      _ =>
        all
            .inCity(_cityOf(plan, all))
            .where((StationFact fact) => fact.choosable.isNotEmpty),
    };
    final Set<int> ids = <int>{for (final StationFact f in shown) f.factId};
    final (Object?, Object?) wanted = (ids.length, ids.join(','));
    if (_dotsFor != wanted) {
      _dotsFor = wanted;
      _shown = <Fact>[
        for (final Fact fact
            in ref.read(allFactsProvider).value ?? const <Fact>[])
          if (ids.contains(fact.id.value)) fact,
      ];
    }
    return _shown;
  }

  /// Damit bei gleicher Auswahl dieselbe Liste zur Karte geht.
  (Object?, Object?)? _dotsFor;
  List<Fact> _shown = const <Fact>[];

  static CityId _cityOf(RallyPlan plan, PlanFacts all) =>
      plan.cityId.value.isEmpty
      ? all.cityAt(plan.start.point) ?? plan.cityId
      : plan.cityId;

  static List<TourMapPoint> _marks({
    required MapPosition? start,
    required List<_Stop> stops,
    required int? focus,
  }) {
    bool isBeside(_Stop stop) =>
        start != null && stop.at.distanceInMetersTo(start) <= _besideMeters;
    return <TourMapPoint>[
      if (start != null)
        tourStartPoint(
          start,
          place: stops.any(isBeside)
              ? TourMarkerPlace.left
              : TourMarkerPlace.onSpot,
        ),
      for (final _Stop stop in stops)
        (
          id: '${stop.no}',
          at: stop.at,
          marker: (
            number: stop.no,
            look: stop.no == focus
                ? TourMarkerLook.chosen
                : TourMarkerLook.open,
            place: isBeside(stop)
                ? TourMarkerPlace.right
                : TourMarkerPlace.onSpot,
          ),
        ),
    ];
  }

  void _aim(
    RallyPlanner planner,
    PlanDraft draft,
    List<_Stop> stops,
    PlanFacts? all,
    List<Fact> dots,
  ) {
    final double? sheet = widget.sheetHeight;
    final MapViewport? viewport = _host.viewport;
    // Die Fläche ist gemessen, bevor die Karte steht. Eine Fahrt dazwischen
    // verfiele, und die Karte bliebe am Standort stehen (P146).
    if (sheet == null || viewport == null || _host.camera == null) {
      return;
    }
    final TourMapStage stage = (
      viewport: viewport,
      top: widget.top,
      sheet: sheet,
      isCalm: _isCalm,
    );
    final MapPosition start = positionOf(draft.plan.start.point);
    List<MapPosition> city() => tourCityFrame(<MapPosition>[
      for (final StationFact fact
          in all?.inCity(_cityOf(draft.plan, all)) ?? const <StationFact>[])
        positionOf(fact.point),
    ]);
    switch (planner.step) {
      case PlannerStep.occasion || PlannerStep.people:
        _fit(planner.step, city(), stage, maxZoom: _cityMaxZoom);
      case PlannerStep.place || PlannerStep.when:
        final OwnPlace? refused = planner.refused?.place;
        _fit(
          planner.step,
          refused != null
              ? tourAround(positionOf(refused.point), _aroundMeters)
              : draft.hasStart
              ? tourAround(start, _aroundMeters)
              : city(),
          stage,
          maxZoom: _routeMaxZoom,
        );
      case PlannerStep.search || PlannerStep.pin:
        // Bei der Suche schaut niemand hin, und die Fahne hat ihre Karte.
        break;
      case PlannerStep.station || PlannerStep.swap:
        final MapPosition? at = stops
            .where((_Stop stop) => stop.no == planner.station)
            .firstOrNull
            ?.at;
        if (at != null && planner.step == PlannerStep.station) {
          if (_isNew(planner.step, <MapPosition>[at], stage)) {
            _host.submitIntent(
              tourSpotIntent(at: at, zoom: _stopZoom, stage: stage),
            );
          }
        } else {
          // Beim Tauschen zählt, was zur Wahl steht.
          _fit(
            planner.step,
            <MapPosition>[?at, ..._positionsOf(dots)],
            stage,
            maxZoom: _routeMaxZoom,
          );
        }
      default:
        _fit(
          planner.step,
          <MapPosition>[
            start,
            for (final _Stop stop in stops) stop.at,
            if (planner.step == PlannerStep.add) ..._positionsOf(dots),
          ],
          stage,
          maxZoom: _routeMaxZoom,
        );
    }
  }

  static Iterable<MapPosition> _positionsOf(List<Fact> facts) sync* {
    for (final Fact fact in facts) {
      if (fact.coordinates case final at?) {
        yield MapPosition(latitude: at.latitude, longitude: at.longitude);
      }
    }
  }

  void _fit(
    PlannerStep step,
    List<MapPosition> points,
    TourMapStage stage, {
    required double maxZoom,
  }) {
    if (points.isNotEmpty && _isNew(step, points, stage)) {
      _host.submitIntent(
        tourFitIntent(points: points, stage: stage, maxZoom: maxZoom),
      );
    }
  }

  /// Ob die Karte dorthin noch fahren muss. Wer sie selbst verschoben hat,
  /// behält seinen Ausschnitt, bis es etwas anderes zu zeigen gibt.
  bool _isNew(PlannerStep step, List<MapPosition> points, TourMapStage stage) {
    final ({PlannerStep step, List<MapPosition> points, double sheet})? last =
        _aimed;
    if (last != null &&
        last.step == step &&
        (last.sheet - stage.sheet).abs() < _sheetSlack &&
        last.points.length == points.length &&
        !Iterable<int>.generate(
          points.length,
        ).any((int i) => last.points[i] != points[i])) {
      return false;
    }
    _aimed = (step: step, points: points, sheet: stage.sheet);
    return true;
  }
}

/// Eine Station mit bekanntem Ort. Eine verschwundene fehlt auf der Karte,
/// ihre Nummer bleibt in der Liste.
typedef _Stop = ({int no, MapPosition at});
