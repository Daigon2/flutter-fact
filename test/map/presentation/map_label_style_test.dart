import 'dart:convert';
import 'dart:io';

import 'package:fact_app/map/presentation/map_label_style.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Kartenstil mit Namen, für die Auswahl eines Orts (P99). Geprüft an den
/// ausgelieferten Stilen, nicht an einem Ausschnitt.
void main() {
  Map<String, Map<String, Object?>> layersOf(String style) => {
    for (final Object? layer
        in (jsonDecode(style) as Map<String, Object?>)['layers']! as List)
      (layer! as Map<String, Object?>)['id']! as String:
          layer as Map<String, Object?>,
  };
  Object? visibility(Map<String, Object?>? layer) =>
      (layer!['layout'] as Map<String, Object?>?)?['visibility'];

  for (final Brightness brightness in Brightness.values) {
    final String asset = factMapStyleAssetFor(brightness);
    final String baked = File(asset).readAsStringSync();
    final Map<String, Map<String, Object?>> before = layersOf(baked);
    final Map<String, Map<String, Object?>> after = layersOf(
      mapStyleWithNames(baked, brightness: brightness, languageCode: 'de'),
    );

    test('$asset: Orte und Straßen haben Namen', () {
      for (final String id in <String>[
        'label_city',
        'label_town',
        'label_village',
        'highway-name-major',
        'highway-name-minor',
        'highway-name-path',
      ]) {
        expect(visibility(before[id]), 'none', reason: 'Hauptkarte: $id');
        expect(visibility(after[id]), 'visible', reason: id);
        // In der Sprache der App, nicht zuerst auf Englisch.
        expect(
          (after[id]!['layout']! as Map<String, Object?>)['text-field'],
          <Object>[
            'coalesce',
            <String>['get', 'name:de'],
            <String>['get', 'name:latin'],
            <String>['get', 'name'],
          ],
          reason: id,
        );
      }
    });

    test('$asset: alles andere bleibt, wie es gebacken ist', () {
      expect(after.keys, before.keys);
      for (final String id in before.keys) {
        final Object? source = before[id]!['source-layer'];
        if (source == 'place' || source == 'transportation_name') continue;
        expect(after[id], before[id], reason: id);
      }
      expect(visibility(after['highway-shield-non-us']), 'none');
    });
  }

  test('nachts ist die Schrift hell mit dunklem Rand', () {
    final Map<String, Object?> paint =
        layersOf(
              mapStyleWithNames(
                File(factMapNightStyleAsset).readAsStringSync(),
                brightness: Brightness.dark,
                languageCode: 'de',
              ),
            )['highway-name-minor']!['paint']!
            as Map<String, Object?>;
    expect(paint['text-color'], '#F5F0E8');
    expect(paint['text-halo-color'], '#0E1116');
  });
}
