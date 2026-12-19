/// Die gekaufte Spur hinter der Figur (P44d), `mapTrailSync`,
/// `screen-map.jsx:2790-2843`.
///
/// Zeichnet selbst nichts: die Spur ist eine Linie in der Karte, und die legt
/// der Karten-Host unter die Ballons und damit unter alles, was Flutter auf
/// die Karte setzt, also auch unter die eigene Figur. Dieses Widget hält nur
/// die Linie mit dem gelaufenen Weg, dem angezogenen Teil und dem Theme in
/// Gleichschritt.
///
/// Die Spur bewegt sich nicht; „Bewegung reduzieren“ ändert an ihr deshalb
/// nichts.
library;

import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/application/walk_trail.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/walk_trail_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung der Spur unter den Linien der Karte.
const String mapWalkTrailLineId = 'discovery.walk-trail';

int _argb(Color color) => color.toARGB32();

double _opacity(Color color) => (color.a * 100).round() / 100;

/// Die Striche der Spur [style] in der Fassung [colors], in Zeichenfolge.
List<MapLineStroke> mapWalkTrailStrokes(
  MapWalkTrailStyle style,
  FactTrailColors colors,
) => switch (style) {
  MapWalkTrailStyle.footprints => <MapLineStroke>[
    MapLineStroke(
      name: 'glow',
      color: _argb(colors.footprintHalo),
      width: 8,
      opacity: _opacity(colors.footprintHalo),
      dash: const <double>[0, 1.25],
    ),
    MapLineStroke(
      name: 'line',
      color: _argb(colors.footprint),
      width: 5,
      opacity: _opacity(colors.footprint),
      dash: const <double>[0, 2],
    ),
  ],
  MapWalkTrailStyle.gold => <MapLineStroke>[
    MapLineStroke(
      name: 'glow',
      color: _argb(colors.goldGlow),
      width: 14,
      blur: 7,
      opacity: _opacity(colors.goldGlow),
    ),
    MapLineStroke(
      name: 'line',
      color: _argb(colors.gold),
      width: 5,
      opacity: _opacity(colors.gold),
    ),
    MapLineStroke(
      name: 'core',
      color: _argb(colors.goldCore),
      width: 1.6,
      opacity: _opacity(colors.goldCore),
    ),
  ],
};

/// Hält die Spur auf der Karte, siehe Bibliothekskopf.
class MapWalkTrailLine extends ConsumerStatefulWidget {
  /// Erzeugt den Halter.
  const MapWalkTrailLine({super.key});

  @override
  ConsumerState<MapWalkTrailLine> createState() => _MapWalkTrailLineState();
}

class _MapWalkTrailLineState extends ConsumerState<MapWalkTrailLine> {
  late final MapHost _host;

  /// Was zuletzt an den Host ging, `null` heißt: keine Linie liegt.
  MapRouteLine? _shown;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
  }

  @override
  void dispose() {
    if (_shown != null) {
      _host.removeRouteLine(mapWalkTrailLineId);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MapWalkTrailStyle? style = ref.watch(mapWalkTrailStyleProvider);
    MapRouteLine? wanted;
    if (style != null) {
      // Nur mit Spur zuhören, sonst entsteht kein Verlauf (siehe
      // `walkTrailProvider`).
      final WalkTrail trail = ref.watch(walkTrailProvider);
      final List<List<MapPosition>> segments = trail.drawable;
      if (segments.isNotEmpty) {
        wanted = MapRouteLine.styled(
          id: mapWalkTrailLineId,
          segments: segments,
          strokes: mapWalkTrailStrokes(
            style,
            FactMapColors.trailOf(Theme.of(context).brightness),
          ),
        );
      }
    }
    _sync(wanted);
    return const SizedBox.shrink();
  }

  /// Gibt [wanted] an den Host, nur bei einer Änderung. Der Host ist kein
  /// Provider; ihn im Aufbau zu rufen schreibt keinen Zustand, sondern reiht
  /// Arbeit für das Karten-SDK ein.
  void _sync(MapRouteLine? wanted) {
    if (wanted == _shown) {
      return;
    }
    if (wanted == null) {
      _host.removeRouteLine(mapWalkTrailLineId);
    } else {
      _host.setRouteLine(wanted);
    }
    _shown = wanted;
  }
}
