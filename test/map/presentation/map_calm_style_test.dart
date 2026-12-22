import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:fact_app/map/presentation/map_calm_style.dart';
import 'package:fact_app/map/presentation/map_label_style.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/services.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';

/// Der leise Kartenstil (P107), geprüft an den ausgelieferten Stilen.
void main() {
  Map<String, Map<String, Object?>> layersOf(String style) => {
    for (final Object? layer
        in (jsonDecode(style) as Map<String, Object?>)['layers']! as List)
      (layer! as Map<String, Object?>)['id']! as String:
          layer as Map<String, Object?>,
  };
  Object? paint(Map<String, Object?> layer, String key) =>
      (layer['paint'] as Map<String, Object?>?)?[key];
  Color colorOf(Object? hex) =>
      Color(0xFF000000 | int.parse('$hex'.substring(1), radix: 16));
  double contrast(Color a, Color b) {
    final double x = a.computeLuminance() + 0.05;
    final double y = b.computeLuminance() + 0.05;
    return x > y ? x / y : y / x;
  }

  for (final Brightness brightness in Brightness.values) {
    final String asset = factMapStyleAssetFor(brightness);
    final String baked = mapStyleWithNames(
      File(asset).readAsStringSync(),
      brightness: brightness,
      languageCode: 'de',
    );
    final Map<String, Map<String, Object?>> before = layersOf(baked);
    final Map<String, Map<String, Object?>> after = layersOf(
      calmMapStyle(baked, brightness: brightness),
    );

    test('$asset: dieselben Ebenen, Namen bleiben sichtbar', () {
      expect(after.keys, before.keys);
      for (final String id in <String>['label_city', 'highway-name-minor']) {
        expect(
          (after[id]!['layout']! as Map<String, Object?>)['visibility'],
          'visible',
        );
      }
    });

    test('$asset: Straßen sind schmaler', () {
      double at20(Map<String, Object?> layer) =>
          ((paint(layer, 'line-width')! as List<Object?>).last! as num)
              .toDouble();
      for (final String id in <String>[
        'road_motorway',
        'road_secondary_tertiary',
        'road_minor',
      ]) {
        expect(at20(after[id]!), lessThan(at20(before[id]!)), reason: id);
      }
      // Der Rand bleibt breiter als die Straße, sonst wäre er weg.
      expect(
        at20(after['road_minor_casing']!),
        greaterThan(at20(after['road_minor']!)),
      );
    });

    test('$asset: Namen sind auf jeder Fläche lesbar', () {
      for (final String name in <String>['label_city', 'highway-name-minor']) {
        final Color text = colorOf(paint(after[name]!, 'text-color'));
        for (final (String id, String key) in <(String, String)>[
          ('background', 'background-color'),
          ('landcover_wood', 'fill-color'),
          ('landuse_residential', 'fill-color'),
          ('water', 'fill-color'),
          ('building', 'fill-color'),
        ]) {
          expect(
            contrast(text, colorOf(paint(after[id]!, key))),
            greaterThanOrEqualTo(4.5),
            reason: '$name auf $id',
          );
        }
      }
    });
  }
}
