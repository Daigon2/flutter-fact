import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die lesbare Schrift auf einem gegebenen Grund (P67).
void main() {
  const Color white = Color(0xFFFFFFFF);
  const Color black = Color(0xFF000000);

  test('Kontrast nach WCAG', () {
    expect(contrastBetween(white, black), closeTo(21, 0.001));
    expect(
      contrastBetween(const Color(0xFF767676), white),
      closeTo(4.54, 0.01),
    );
  });

  test('eine Farbe, die schon reicht, bleibt unverändert', () {
    const Color ink = Color(0xFF1A1208);
    expect(readableInkOn(ink, grounds: const <Color>[Color(0xFFF7F1E6)]), ink);
  });

  test('auf hellem Grund wird abgedunkelt, auf dunklem aufgehellt', () {
    // E-186: Gold `#846500` auf dem Gold-Schleier über `surface2`.
    const Color lightGround = Color(0xFFEFE2BC);
    const Color gold = Color(0xFF846500);
    expect(contrastBetween(gold, lightGround), lessThan(4.5));
    final Color darker = readableInkOn(
      gold,
      grounds: const <Color>[lightGround],
    );
    expect(contrastBetween(darker, lightGround), greaterThanOrEqualTo(4.5));
    expect(darker.computeLuminance(), lessThan(gold.computeLuminance()));

    // E-190: Münchens Blau auf dunklem Papier.
    const Color darkGround = Color(0xFF1C1712);
    const Color blue = Color(0xFF0D3A6B);
    final Color lighter = readableInkOn(
      blue,
      grounds: const <Color>[darkGround],
    );
    expect(contrastBetween(lighter, darkGround), greaterThanOrEqualTo(4.5));
    expect(lighter.computeLuminance(), greaterThan(blue.computeLuminance()));
  });

  test('alle Gründe zählen, der schlechteste entscheidet', () {
    const Color ink = Color(0xFF846500);
    final Color result = readableInkOn(
      ink,
      grounds: const <Color>[Color(0xFFFDF5E8), Color(0xFFEFE2BC)],
    );
    expect(
      contrastBetween(result, const Color(0xFFEFE2BC)),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('große Schrift braucht 3 : 1', () {
    const Color ground = Color(0xFF1C1712);
    const Color blue = Color(0xFF1E5FAD);
    final Color large = readableInkOn(
      blue,
      grounds: const <Color>[ground],
      minimum: 3,
    );
    expect(contrastBetween(large, ground), greaterThanOrEqualTo(3));
    expect(contrastBetween(large, ground), lessThan(4.5));
  });
}
