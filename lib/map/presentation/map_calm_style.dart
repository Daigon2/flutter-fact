/// Der gebackene Kartenstil in leisen Farben, zum Wählen eines Orts (P107).
///
/// Die Hauptkarte ist kräftig, damit die Ballons darauf wirken. Wer eine Stelle
/// sucht, liest Straßen und Namen, und dafür waren das Grün zu laut und die
/// Straßen zu breit. Es bleibt das FACT-Grün, nur gedämpft; Bilder dreier
/// Fassungen stehen in `docs/rebuild/p107-ort-suche.md`.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show Brightness;

final class _Tones {
  const _Tones({
    required this.land,
    required this.town,
    required this.meadow,
    required this.wood,
    required this.water,
    required this.road,
    required this.casing,
    required this.building,
    required this.buildingEdge,
    required this.name,
    required this.street,
    required this.halo,
  });

  static const _Tones light = _Tones(
    land: '#CFE3AE',
    town: '#E7EACB',
    meadow: '#BCD997',
    wood: '#A6CB82',
    water: '#8CC8E6',
    road: '#FFFDF7',
    casing: '#D9CFA6',
    building: '#F3EBD8',
    buildingEdge: '#D8CBAA',
    name: '#1A1208',
    street: '#5C4A30',
    halo: '#FFFDF7',
  );

  static const _Tones dark = _Tones(
    land: '#22372A',
    town: '#1E2B24',
    meadow: '#1F4430',
    wood: '#1B4A31',
    water: '#1D4566',
    road: '#626A74',
    casing: '#18211C',
    building: '#262D2A',
    buildingEdge: '#3D4642',
    name: '#F5F0E8',
    street: '#CFC6B6',
    halo: '#13100E',
  );

  final String land;
  final String town;
  final String meadow;
  final String wood;
  final String water;
  final String road;
  final String casing;
  final String building;
  final String buildingEdge;
  final String name;
  final String street;
  final String halo;
}

/// Um so viel schmaler sind die Straßen als auf der Hauptkarte.
const double calmRoadScale = 0.6;

const Set<String> _meadows = <String>{
  'park',
  'landcover_grass',
  'landuse_pitch',
  'landuse_cemetery',
};

const Set<String> _towns = <String>{
  'label_city',
  'label_city_capital',
  'label_town',
};

/// [style], ein gebackener Stil von FACT, in leisen Farben.
String calmMapStyle(String style, {required Brightness brightness}) {
  final _Tones tones = brightness == Brightness.dark
      ? _Tones.dark
      : _Tones.light;
  final Map<String, Object?> json = jsonDecode(style) as Map<String, Object?>;
  for (final Object? entry in json['layers']! as List<Object?>) {
    _calm(entry! as Map<String, Object?>, tones);
  }
  return jsonEncode(json);
}

void _calm(Map<String, Object?> layer, _Tones tones) {
  final String id = '${layer['id']}';
  final Map<String, Object?> paint = <String, Object?>{
    ...?layer['paint'] as Map<String, Object?>?,
  };
  switch (layer['type']) {
    case 'background':
      paint['background-color'] = tones.land;
    case 'raster':
      paint['raster-opacity'] = 0;
    case 'fill' when id == 'building':
      paint['fill-color'] = tones.building;
      paint['fill-opacity'] = 1;
    case 'fill' when id == 'water':
      paint['fill-color'] = tones.water;
    case 'fill' when id == 'road_area_pattern':
      paint['fill-color'] = tones.road;
    case 'fill':
      final String color = id == 'landcover_wood'
          ? tones.wood
          : _meadows.contains(id)
          ? tones.meadow
          : tones.town;
      paint['fill-color'] = color;
      paint['fill-outline-color'] = color;
      paint.remove('fill-pattern');
      if (id == 'landuse_residential') {
        // Im gebackenen Stil endet die Siedlungsfläche bei Zoom 12.
        layer.remove('maxzoom');
      }
    case 'fill-extrusion':
      paint['fill-extrusion-color'] = tones.building;
      paint['fill-extrusion-opacity'] = 1;
    case 'line' when id == 'building-outline':
      paint['line-color'] = tones.buildingEdge;
      paint['line-opacity'] = 0.8;
    case 'line' when id == 'park_outline':
      paint['line-opacity'] = 0;
    case 'line' when id.startsWith('waterway'):
      paint['line-color'] = tones.water;
    case 'line' when layer['source-layer'] == 'transportation':
      _calmRoad(id, paint, tones);
    case 'symbol':
      _calmName(id, layer, paint, tones);
  }
  layer['paint'] = paint;
}

void _calmRoad(String id, Map<String, Object?> paint, _Tones tones) {
  if (id.contains('rail')) {
    paint['line-color'] = tones.casing;
    return;
  }
  paint['line-color'] = id.endsWith('_casing') ? tones.casing : tones.road;
  if (id == 'road_minor' || id == 'road_minor_casing') {
    // Der gebackene Stil zeichnet kleine Straßen unter Zoom 13,5 nur als Rand.
    // In leisen Farben stünde dort ein Netz aus Beige.
    paint['line-width'] = <Object>[
      'interpolate',
      <Object>['exponential', 1.2],
      <String>['zoom'],
      if (id == 'road_minor') ...<Object>[
        12, 0.6, 13, 1.4, 14, 3.6, 20, 30, //
      ] else ...<Object>[
        12, 0.6, 13, 2.2, 14, 5, 20, 34, //
      ],
    ];
    return;
  }
  // `['interpolate', Kurve, ['zoom'], Zoom, Breite, Zoom, Breite, …]`
  final Object? width = paint['line-width'];
  if (width is List<Object?>) {
    paint['line-width'] = <Object?>[
      for (int i = 0; i < width.length; i++)
        i >= 4 && i.isEven ? (width[i]! as num) * calmRoadScale : width[i],
    ];
  }
}

void _calmName(
  String id,
  Map<String, Object?> layer,
  Map<String, Object?> paint,
  _Tones tones,
) {
  final bool isStreet = layer['source-layer'] == 'transportation_name';
  paint['text-color'] = isStreet ? tones.street : tones.name;
  paint['text-halo-color'] = tones.halo;
  paint['text-halo-width'] = 1.6;
  paint['text-halo-blur'] = 0;
  final Map<String, Object?> layout = <String, Object?>{
    ...?layer['layout'] as Map<String, Object?>?,
  };
  if (_towns.contains(id)) {
    layout['text-font'] = <String>['Noto Sans Bold'];
    layout.remove('icon-image');
  }
  if (isStreet) {
    layout['text-size'] = <Object>[
      'interpolate',
      <String>['linear'],
      <String>['zoom'],
      13,
      12,
      17,
      15,
    ];
  }
  layer['layout'] = layout;
}
