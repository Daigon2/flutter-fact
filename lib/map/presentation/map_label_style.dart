/// Der gebackene Kartenstil mit Orts- und Straßennamen.
///
/// Auf der Hauptkarte sind die Namen aus, wie in der Quelle
/// (`screen-map.jsx:428-440`): dort führen die Ballons. Wer einen Ort sucht
/// (P99), braucht sie, denn eine Adresssuche gibt es nicht. Schriften und
/// Kacheln kommen vom selben Dienst wie sonst.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show Brightness;

/// [style] mit sichtbaren Namen in [languageCode], nachts in heller Schrift.
///
/// Der gebackene Stil nimmt zuerst den englischen Namen; in der deutschen App
/// stünde dann „Munich“ da.
String mapStyleWithNames(
  String style, {
  required Brightness brightness,
  required String languageCode,
}) {
  final Map<String, Object?> json = jsonDecode(style) as Map<String, Object?>;
  for (final Object? entry in json['layers']! as List<Object?>) {
    final Map<String, Object?> layer = entry! as Map<String, Object?>;
    final bool names = switch (layer['source-layer']) {
      'place' => true,
      // Ohne die Nummernschilder der Straßen.
      'transportation_name' => '${layer['id']}'.startsWith('highway-name'),
      _ => false,
    };
    if (!names) {
      continue;
    }
    layer['layout'] = <String, Object?>{
      ...?layer['layout'] as Map<String, Object?>?,
      'visibility': 'visible',
      'text-field': <Object>[
        'coalesce',
        <String>['get', 'name:$languageCode'],
        <String>['get', 'name:latin'],
        <String>['get', 'name'],
      ],
    };
    if (brightness == Brightness.dark) {
      layer['paint'] = <String, Object?>{
        ...?layer['paint'] as Map<String, Object?>?,
        'text-color': '#F5F0E8',
        'text-halo-color': '#0E1116',
        'text-halo-width': 1.4,
      };
    }
  }
  return jsonEncode(json);
}
