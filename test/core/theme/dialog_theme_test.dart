import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

    testWidgets('der gewählte Tag ist auf dem Rot lesbar, $name (P146)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: DatePickerDialog(
            initialDate: DateTime(2026, 12, 25),
            firstDate: DateTime(2026, 12, 25),
            lastDate: DateTime(2027, 12, 25),
          ),
        ),
      );
      final RenderParagraph day = tester.renderObject<RenderParagraph>(
        find.text('25'),
      );
      expect(day.text.style!.color, const Color(0xFFFFFFFF));
    });

    for (final (String kind, Widget picker) in <(String, Widget)>[
      (
        'Datum',
        DatePickerDialog(
          initialDate: DateTime(2026, 12, 25),
          firstDate: DateTime(2026, 12, 25),
          lastDate: DateTime(2027, 12, 25),
        ),
      ),
      (
        'Uhrzeit',
        const TimePickerDialog(
          initialTime: TimeOfDay(hour: 14, minute: 0),
          initialEntryMode: TimePickerEntryMode.input,
        ),
      ),
    ]) {
      testWidgets('auch die Auswahl für $kind, $name (P146)', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(MaterialApp(theme: theme, home: picker));

        final Material card = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(Dialog),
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
}
