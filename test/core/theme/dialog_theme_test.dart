import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (String name, ThemeData theme, FactColors colors)
      in <(String, ThemeData, FactColors)>[
        ('hell', FactTheme.light(), FactColors.light),
        ('dunkel', FactTheme.dark(), FactColors.dark),
      ]) {
    testWidgets('ein AlertDialog ohne eigene Farbe trägt die Farben von FACT, '
        '$name', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const AlertDialog(content: Text('Hinweis')),
        ),
      );

      final Material card = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(card.color, colors.surface2);
      expect(
        card.shape,
        RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: colors.border2),
        ),
      );
    });
  }
}
