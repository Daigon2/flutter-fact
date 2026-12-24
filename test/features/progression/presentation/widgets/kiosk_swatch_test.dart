import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/features/progression/presentation/widgets/kiosk_swatch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die kleinen Bücher im Kiosk.
void main() {
  Future<Color?> edgeOf(
    WidgetTester tester,
    String key,
    ThemeData theme,
  ) async {
    final KioskLook look = kioskLooks[key]!;
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Center(
          child: KioskBookCover(from: look.from!, to: look.to!, height: 44),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Container book = tester.widget(
      find
          .descendant(
            of: find.byType(KioskBookCover),
            matching: find.byType(Container),
          )
          .first,
    );
    final BoxBorder? border =
        (book.foregroundDecoration as BoxDecoration?)?.border;
    return border == null
        ? null
        : Color.alphaBlend((border as Border).top.color, look.from!);
  }

  testWidgets('E-877: „Tinte“ hebt sich im Dunkeln mit einer Kante ab', (
    tester,
  ) async {
    final Color? edge = await edgeOf(tester, 'cover_ink', FactTheme.dark());
    expect(edge, isNotNull);
    expect(
      contrastBetween(edge!, FactColors.dark.surface),
      greaterThanOrEqualTo(3),
    );
  });

  testWidgets('E-877: sonst bleibt der Einband ohne Kante', (tester) async {
    expect(await edgeOf(tester, 'cover_ink', FactTheme.light()), isNull);
    expect(await edgeOf(tester, 'cover_leather', FactTheme.dark()), isNull);
  });
}
