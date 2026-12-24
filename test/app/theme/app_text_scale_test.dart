import 'package:fact_app/app/theme/app_text_scale.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Drei Faktoren, die sich vertragen: Telefon, Profil und Tablet (P40, P143).
void main() {
  Future<double> scaleOf(
    WidgetTester tester,
    Size window, {
    TextSize size = TextSize.normal,
    double system = 1,
  }) async {
    late double scale;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: window,
          textScaler: TextScaler.linear(system),
        ),
        child: AppTextScale(
          size: size,
          child: Builder(
            builder: (BuildContext context) {
              scale = MediaQuery.textScalerOf(context).scale(1);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return scale;
  }

  for (final Size phone in const <Size>[
    Size(320, 568),
    Size(360, 800),
    Size(390, 844),
    Size(430, 932),
    // Quer, und ein Tablet mit geteiltem Bildschirm.
    Size(932, 430),
    Size(400, 800),
    Size(507, 1024),
  ]) {
    testWidgets('$phone bleibt, wie es war', (WidgetTester tester) async {
      expect(await scaleOf(tester, phone), 1);
      expect(await scaleOf(tester, phone, size: TextSize.large), 1.15);
      expect(await scaleOf(tester, phone, system: 2), 2);
    });
  }

  for (final Size tablet in const <Size>[
    Size(600, 960),
    Size(800, 1280),
    Size(1280, 800),
    Size(1366, 1024),
  ]) {
    testWidgets('$tablet: die eigene Einstellung zählt weiter', (
      WidgetTester tester,
    ) async {
      expect(await scaleOf(tester, tablet), 1.2);
      expect(
        await scaleOf(tester, tablet, size: TextSize.large, system: 2),
        moreOrLessEquals(2 * 1.15 * 1.2),
      );
    });
  }
}
