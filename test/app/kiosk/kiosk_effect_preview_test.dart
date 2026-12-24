import 'package:fact_app/app/kiosk/kiosk_effect_preview.dart';
import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/presentation/map_sparkle_burst.dart';
import 'package:fact_app/features/discovery/presentation/map_walk_trail_sample.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/rendered_pixels.dart';

/// Was das Kaufblatt zu Spur und Funkeln zeigt (P121, E-639): dasselbe wie
/// die Karte, nicht ihr Emoji.
void main() {
  test('jede Spur und jedes Funkeln aus dem Bundle hat eine Vorschau', () {
    for (final String key in kioskLooks.keys) {
      expect(
        kioskEffectPreviewOf(key) != null,
        key.startsWith('trail_') || key.startsWith('sparkle_'),
        reason: key,
      );
    }
    expect(kioskEffectPreviewOf('trail_neu'), isNull);
  });

  test('die Spur ist die des Teils', () {
    MapWalkTrailStyle style(String key) =>
        (kioskEffectPreviewOf(key)! as MapWalkTrailSample).style;
    expect(style('trail_dots'), MapWalkTrailStyle.footprints);
    expect(style('trail_gold'), MapWalkTrailStyle.gold);
  });

  Future<void> pump(
    WidgetTester tester,
    String key, {
    Brightness brightness = Brightness.light,
    bool still = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(
          child: RepaintBoundary(
            key: const Key('bild'),
            child: SizedBox(
              width: 340,
              height: 170,
              child: ColoredBox(
                color: const Color(0xFF808080),
                child: kioskEffectPreviewOf(key),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  for (final Brightness brightness in Brightness.values) {
    testWidgets('${brightness.name}: die Spuren tragen die Farben der Karte', (
      tester,
    ) async {
      final FactTrailColors colors = FactMapColors.trailOf(brightness);
      await pump(tester, 'trail_dots', brightness: brightness);
      expect(
        await countPixels(tester, const Key('bild'), colors.footprint),
        greaterThan(100),
      );
      await pump(tester, 'trail_gold', brightness: brightness);
      expect(
        await countPixels(tester, const Key('bild'), colors.gold),
        greaterThan(100),
      );
    });
  }

  testWidgets('das Funkeln fliegt los und bleibt stehen, statt zu '
      'verschwinden', (tester) async {
    await pump(tester, 'sparkle_collect');
    final int before = await countPixels(
      tester,
      const Key('bild'),
      FactMapColors.sparkle.first,
    );
    await tester.pumpAndSettle();
    final int after = await countPixels(
      tester,
      const Key('bild'),
      FactMapColors.sparkle.first,
    );
    expect(before, lessThan(after));
    expect(after, greaterThan(20));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('bei „Bewegung reduzieren“ steht es gleich da', (tester) async {
    await pump(tester, 'sparkle_collect', still: true);
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      await countPixels(tester, const Key('bild'), FactMapColors.sparkle.first),
      greaterThan(20),
    );
  });

  test('am Ruhepunkt ist jedes Teilchen ganz da und im Feld', () {
    for (final double r in <double>[0, 0.5, 1]) {
      for (final MapSparkleParticle p in mapSparkleParticles(() => r)) {
        final frame = mapSparkleFrame(p, mapSparkleDuration * mapSparkleRest);
        expect(frame.opacity, greaterThan(0.85));
        expect(frame.scale, greaterThan(0.9));
        // 170 hoch, der Ursprung in der Mitte.
        expect(frame.offset.dy.abs(), lessThan(85));
      }
    }
  });
}
