import 'package:fact_app/core/theme/colors.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rechnet die Kontraste der Textfarben aus J45 nach (P57).
///
/// WCAG 2.1, 1.4.3: normale Schrift braucht 4,5 : 1. Geprüft wird gegen jede
/// Fläche, auf der Schrift steht (`bg`, `surface`, `surface2`), in beiden
/// Themes. Die Werte stehen als Literal da, damit eine Verschiebung auffällt;
/// die Begründung je Farbe steht in `docs/rebuild/p57-kontrast.md`.
void main() {
  double ratio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  const white = Color(0xFFFFFFFF);

  test('Rechnung stimmt mit WCAG überein', () {
    expect(ratio(white, const Color(0xFF000000)), closeTo(21, 0.001));
    expect(ratio(const Color(0xFF767676), white), closeTo(4.54, 0.01));
  });

  for (final (name, t) in <(String, FactColors)>[
    ('hell', FactColors.light),
    ('dunkel', FactColors.dark),
  ]) {
    group('Textfarben $name', () {
      final grounds = <String, Color>{
        'bg': t.bg,
        'surface': t.surface,
        'surface2': t.surface2,
      };
      final texts = <String, Color>{
        'ink': t.ink,
        'ink2': t.ink2,
        'ink3Text': t.ink3Text,
        'redText': t.redText,
        'goldText': t.goldText,
      };
      for (final MapEntry(key: textName, value: text) in texts.entries) {
        for (final MapEntry(key: groundName, value: ground)
            in grounds.entries) {
          test('$textName auf $groundName mindestens 4,5 : 1', () {
            expect(ratio(text, ground), greaterThanOrEqualTo(4.5));
          });
        }
      }

      test('Weiß auf redFill mindestens 4,5 : 1', () {
        expect(ratio(white, t.redFill), greaterThanOrEqualTo(4.5));
      });
    });
  }

  test('die Ausgangsfarben der PWA lagen darunter (Beleg für J45)', () {
    const l = FactColors.light;
    expect(ratio(l.ink3, l.bg), lessThan(4.5));
    expect(ratio(l.red, l.bg), lessThan(4.5));
    expect(ratio(l.goldDark, l.bg), lessThan(4.5));
    expect(ratio(white, l.red), lessThan(4.5));
    expect(ratio(FactColors.dark.ink3, FactColors.dark.bg), lessThan(4.5));
  });

  test('die Textfarben stehen fest', () {
    expect(FactColors.light.ink3Text, const Color(0xFF745E3E));
    expect(FactColors.light.redText, const Color(0xFFC02E0A));
    expect(FactColors.light.goldText, const Color(0xFF846500));
    expect(FactColors.light.redFill, const Color(0xFFDC360D));
    expect(FactColors.dark.ink3Text, const Color(0xFF958C82));
    expect(FactColors.dark.redText, const Color(0xFFF2522A));
    expect(FactColors.dark.goldText, const Color(0xFFC49A0A));
    expect(FactColors.dark.redFill, const Color(0xFFDC360D));
  });
}
