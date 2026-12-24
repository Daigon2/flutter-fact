/// Die Linie beim Einrichten. Sie wächst, wenn eine andere Route kommt.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Zeichnet [path], solange es sie gibt.
class TourGrowingLine extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourGrowingLine({required this.path, required this.route, super.key});

  /// Der Weg, `null` ohne einen.
  final List<MapPosition>? path;

  /// Welche Route das ist. Dieselbe mit genauerem Weg liegt gleich ganz da, nur
  /// eine andere wächst.
  final Object? route;

  @override
  ConsumerState<TourGrowingLine> createState() => _TourGrowingLineState();
}

class _TourGrowingLineState extends ConsumerState<TourGrowingLine>
    with SingleTickerProviderStateMixin {
  late final MapHost _host;
  late final AnimationController _growth = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..addListener(_paint);

  /// Der Weg, den die Linie am Ende zeigt, und ab welchem Punkt er wächst.
  List<MapPosition>? _path;
  int _from = 1;
  bool _isCalm = false;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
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
  void didUpdateWidget(TourGrowingLine old) {
    super.didUpdateWidget(old);
    final bool isOtherRoute = !identical(old.route, widget.route);
    if (isOtherRoute || !identical(old.path, widget.path)) {
      _follow(grows: isOtherRoute);
    }
  }

  @override
  void dispose() {
    _growth.dispose();
    if (_path != null) {
      _host.removeRouteLine(tourRouteLineId);
    }
    super.dispose();
  }

  /// Was gleich bleibt, bleibt liegen, ab der ersten anderen Stelle wächst die
  /// Linie neu, wenn sie das soll ([grows]).
  void _follow({required bool grows}) {
    final List<MapPosition>? before = _path;
    final List<MapPosition>? next = widget.path;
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

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
