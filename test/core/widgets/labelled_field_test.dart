import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Name steht über dem Feld, gehört für den Vorleser aber dazu (E-770).
void main() {
  testWidgets('ein Vorleser nennt den Namen am Feld selbst', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FactTheme.light(),
        home: const Scaffold(
          body: LabelledField(label: 'Notiz', field: TextField()),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byType(TextField)),
      isSemantics(label: 'Notiz', isTextField: true),
    );
  });
}
