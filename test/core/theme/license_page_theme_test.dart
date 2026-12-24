import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flutters Lizenzseite ist die einzige Seite, die FACT nicht selbst baut
/// (P121, E-650).
void main() {
  for (final (String name, ThemeData theme, FactColors colors)
      in <(String, ThemeData, FactColors)>[
        ('hell', FactTheme.light(), FactColors.light),
        ('dunkel', FactTheme.dark(), FactColors.dark),
      ]) {
    testWidgets('die Lizenzseite liegt auf der Farbe von FACT, $name', (
      WidgetTester tester,
    ) async {
      LicenseRegistry.reset();
      addTearDown(LicenseRegistry.reset);
      LicenseRegistry.addLicense(
        () => Stream<LicenseEntry>.value(
          const LicenseEntryWithLineBreaks(<String>['Paket'], 'Text'),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const LicensePage(applicationName: 'FACT'),
        ),
      );
      await tester.pumpAndSettle();

      final Material behindList = tester.widget<Material>(
        find
            .ancestor(of: find.text('Paket'), matching: find.byType(Material))
            .first,
      );
      expect(behindList.color, colors.bg);
    });
  }
}
