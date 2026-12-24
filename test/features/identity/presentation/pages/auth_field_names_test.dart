import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';

/// Ein Vorleser nennt jedes Feld beim Namen, auch wenn schon etwas darin
/// steht (P121, E-621).
void main() {
  setUpAll(loadAppFonts);

  testWidgets('das Feld trägt seine Überschrift, einmal und ohne das Zeichen', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final TextEditingController controller = TextEditingController(
      text: 'anna@example.org',
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: FactTheme.light(),
        home: Scaffold(
          body: AuthField(
            label: 'E-Mail-Adresse',
            placeholder: 'name@example.org',
            controller: controller,
            icon: BookSymbols.envelope,
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(EditableText)),
      isSemantics(
        isTextField: true,
        label: 'E-Mail-Adresse',
        value: 'anna@example.org',
      ),
    );
    expect(
      find.semantics.byLabel(RegExp('E-Mail-Adresse', caseSensitive: false)),
      findsOne,
    );
    handle.dispose();
  });

  testWidgets('bei großer Schrift steht das Beispiel ganz da (E-620)', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 711)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final TextEditingController controller = TextEditingController();
    addTearDown(controller.dispose);
    const String rule = 'Mindestens 8 Zeichen, eine Ziffer';
    await tester.pumpWidget(
      MaterialApp(
        theme: FactTheme.light(),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.3)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AuthField(
              label: 'Passwort',
              placeholder: rule,
              controller: controller,
              icon: BookSymbols.lock,
              obscureText: true,
            ),
          ),
        ),
      ),
    );
    expect(
      tester.renderObject<RenderParagraph>(find.text(rule)).didExceedMaxLines,
      isFalse,
    );
  });
}
