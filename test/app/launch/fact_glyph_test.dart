import 'dart:io';

import 'package:fact_app/app/launch/fact_glyph.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das „!“ der Startbild-Marke ist derselbe Pfad wie in den nativen Bildern
/// (P34). Beide kommen aus `tool/brand/fact_icon.svg`, der Kopie von
/// `02_Frontend/app/icon.svg`; diese Prüfungen halten Dart und SVG zusammen.
void main() {
  final String svg = File('tool/brand/fact_icon.svg').readAsStringSync();

  test('der Pfad ist wortgleich mit der SVG', () {
    final match = RegExp(r'\bd="([^"]+)"').firstMatch(svg);
    expect(match, isNotNull);
    expect(factGlyphPathData, match!.group(1));
  });

  test('Transformation und Eckradius sind die der SVG', () {
    final transform = RegExp(
      r'transform="translate\(([-\d.]+) ([-\d.]+)\) '
      r'scale\(([-\d.]+) ([-\d.]+)\)"',
    ).firstMatch(svg)!;
    expect(double.parse(transform.group(1)!), factGlyphTransform.translateX);
    expect(double.parse(transform.group(2)!), factGlyphTransform.translateY);
    expect(double.parse(transform.group(3)!), factGlyphTransform.scale);
    expect(double.parse(transform.group(4)!), -factGlyphTransform.scale);

    final rx = RegExp(r'<rect[^>]*\brx="([\d.]+)"').firstMatch(svg)!;
    expect(double.parse(rx.group(1)!), factGlyphTileRadius);
    expect(svg, contains('viewBox="0 0 512 512"'));
  });

  test('die Tinte steht mittig und ein Vierundsechzigstel über der Mitte', () {
    // `make_brand_images.py:107`: `ty = 256 - 8 + cy * k`, die Tinte sitzt
    // also auf 248 von 512. Auf der 64er-Kachel heißt das 31.
    final bounds = factGlyphPath(tileExtent: 64).getBounds();
    expect(bounds.center.dx, closeTo(32, 0.05));
    expect(bounds.center.dy, closeTo(31, 0.05));
    // Schriftgröße gleich halbe Kachel: das „!“ ist etwa 0,36 Kacheln hoch.
    expect(bounds.height / 64, closeTo(0.36, 0.005));
  });

  test('der Pfad hat zwei Teile, Strich und Punkt', () {
    final path = factGlyphPath(tileExtent: 512);
    final metrics = path.computeMetrics().toList();
    expect(metrics, hasLength(2));
    expect(metrics.every((m) => m.isClosed), isTrue);
  });
}
