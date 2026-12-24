/// Der gebackene Kartenstil zum Wählen eines Orts (P107): dieselben Farben wie
/// auf der Hauptkarte, aber schmalere Straßen und lesbare Namen.
///
/// Bis zum 24.12.2026 waren auch die Farben gedämpft. Janek sah darin eine
/// fremde Karte, also bleibt es überall beim Grün von FACT.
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
    required this.name,
    required this.street,
    required this.halo,
  });

  static const _Tones light = _Tones(
    land: '#97D26E',
    town: '#97D26E',
    meadow: '#6CB845',
    wood: '#6CB845',
    water: '#46A8E2',
    road: '#FFFDF7',
    casing: '#E3CD93',
    name: '#1A1208',
    street: '#3D2F1B',
    halo: '#FFFDF7',
  );

  static const _Tones dark = _Tones(
    land: '#22402C',
    town: '#22402C',
    meadow: '#1A5233',
    wood: '#1A5233',
    water: '#1E4A7A',
    road: '#626A74',
    casing: '#18211C',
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

/// [style], ein gebackener Stil von FACT, mit schmaleren Straßen und Namen.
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
      break;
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
