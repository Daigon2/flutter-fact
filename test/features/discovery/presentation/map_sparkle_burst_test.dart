import 'dart:math' as math;

import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/features/discovery/presentation/map_sparkle_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('18 Teilchen, jedes dritte ein Stern, Farben reihum', () {
    final List<MapSparkleParticle> particles = mapSparkleParticles(() => 0.5);
    expect(particles, hasLength(18));
    expect(particles.where((p) => p.isStar), hasLength(6));
    expect(particles[2].color, FactMapColors.sparkle[2]);
    expect(particles[7].color, FactMapColors.sparkle[2]);
  });

  test('Weite 40 bis 100, Größe 4 bis 10, Dauer 900 bis 1150 ms', () {
    for (final double r in <double>[0, 1]) {
      for (final MapSparkleParticle p in mapSparkleParticles(() => r)) {
        final double reach = math.sqrt(p.dx * p.dx + (p.dy + 20) * (p.dy + 20));
        expect(reach, closeTo(40 + r * 60, 1e-9));
        expect(p.size, 4 + r * 6);
        expect(p.duration.inMilliseconds, 900 + (r * 250).round());
      }
    }
  });

  test('erst wachsen bis 1,1, dann schrumpfen, sinken und verblassen', () {
    final MapSparkleParticle p = mapSparkleParticles(() => 0)[0];
    final start = mapSparkleFrame(p, Duration.zero);
    expect(start.offset, Offset.zero);
    expect(start.scale, closeTo(0.3, 1e-9));
    expect(start.opacity, 1);

    final end = mapSparkleFrame(p, p.duration);
    expect(end.offset.dx, closeTo(p.dx, 1e-9));
    expect(end.offset.dy, closeTo(p.dy + 18, 1e-9));
    expect(end.scale, closeTo(0.4, 1e-9));
    expect(end.opacity, closeTo(0, 1e-9));
  });

  testWidgets('fängt keinen Tipp ab und ist für Hilfstechnik stumm', (
    tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            GestureDetector(onTap: () => taps++),
            MapSparkleBurst(
              origin: const Offset(100, 100),
              nextDouble: () => 0.5,
            ),
          ],
        ),
      ),
    );
    await tester.tapAt(const Offset(100, 100));
    expect(taps, 1);
    await tester.pump(mapSparkleDuration);
    expect(tester.takeException(), isNull);
  });
}
