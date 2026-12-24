import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/fact_detail_palette.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Kategoriefarbe als Schrift in der Akte (J34).
void main() {
  test('das Zeichen hebt sich vom Ballon ab, mindestens 3 zu 1 (P140)', () {
    for (final FactCategory category in FactCategory.values) {
      expect(
        contrastRatio(category.symbolColors.main, category.color),
        greaterThanOrEqualTo(3),
        reason: category.id,
      );
    }
  });

  test('das Kontrastverhältnis rechnet wie WCAG', () {
    const Color white = Color(0xFFFFFFFF);
    const Color black = Color(0xFF000000);
    expect(contrastRatio(white, black), closeTo(21, 0.001));
    expect(contrastRatio(black, white), closeTo(21, 0.001));
    expect(contrastRatio(white, white), 1);
    // #767676 ist das bekannte hellste Grau, das auf Weiß noch besteht.
    expect(contrastRatio(const Color(0xFF767676), white), closeTo(4.54, 0.01));
  });

  for (final (String name, FactDetailPalette palette)
      in <(String, FactDetailPalette)>[
        ('hell', FactDetailPalette.light),
        ('dunkel', FactDetailPalette.dark),
      ]) {
    test('jede Kategorie ist auf ihrer Pille lesbar, $name', () {
      for (final FactCategory category in FactCategory.values) {
        // Die Pille ist durchscheinend, gelesen wird auf dem Gemisch.
        final Color surface = Color.alphaBlend(
          category.color.withAlpha(factCategoryChipFillAlpha),
          palette.background,
        );
        final Color text = readableCategoryColor(
          category,
          surface: surface,
          ink: palette.ink,
        );
        expect(
          contrastRatio(text, surface),
          greaterThanOrEqualTo(4.5),
          reason: category.id,
        );
        // Nicht einfach schwarz: die Kategorie bleibt an der Farbe erkennbar.
        expect(text, isNot(palette.ink), reason: category.id);
      }
    });
  }

  test('eine schon lesbare Farbe bleibt unverändert', () {
    expect(
      readableCategoryColor(
        FactCategory.fun,
        surface: FactDetailPalette.dark.background,
        ink: FactDetailPalette.dark.ink,
      ),
      FactCategory.fun.color,
    );
  });

  test('ohne Korrektur wäre Gelb auf hellem Grund nicht zu lesen', () {
    // Der Grund für die Funktion. Wird dieser Test rot, hat jemand die Farben
    // geändert, und die Beimischung kann vielleicht weg.
    expect(
      contrastRatio(FactCategory.fun.color, FactDetailPalette.light.background),
      lessThan(2),
    );
  });
}
