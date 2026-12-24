import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';

/// Der Kartennachweis (E-612, P121): er muss immer zu lesen und anzutippen
/// sein, und er darf auf keinem Knopf liegen und unter keiner Karte.
void main() {
  setUpAll(loadAppFonts);

  const List<(double, double, TextSize)> sizes = <(double, double, TextSize)>[
    (390, 1, TextSize.normal),
    (320, 1, TextSize.normal),
    (320, 1.3, TextSize.normal),
    (320, 2, TextSize.large),
    (390, 2, TextSize.large),
    (320, 3, TextSize.large),
    (390, 3, TextSize.large),
  ];

  for (final MainScreen screen in MainScreen.values.where(
    (MainScreen screen) => screen.isMap,
  )) {
    for (final (double width, double scale, TextSize textSize) in sizes) {
      testWidgets('${screen.name}: der Nachweis liegt frei bei $width und '
          '$scale ${textSize.name}', (WidgetTester tester) async {
        final ProviderContainer app = await showMainScreen(
          tester,
          screen,
          size: Size(width, 700),
          textScale: scale,
          textSize: textSize,
          language: AppLanguage.en,
        );
        await _expectFree(tester, app);
        await leaveMainScreen(tester, app);
      });
    }
  }

  testWidgets('auch mit dem Dienst des Fußwegs', (WidgetTester tester) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapCollect,
      size: const Size(320, 700),
      textScale: 3,
      textSize: TextSize.large,
      wayRoute: const WayRoute(WayRouteKind.onFoot),
    );
    await _expectFree(tester, app);
    expect(find.textContaining('openrouteservice'), findsOneWidget);
    await leaveMainScreen(tester, app);
  });
}

/// Erst das „i“, dann der Text, den ein Tipp darauf aufklappt.
Future<void> _expectFree(WidgetTester tester, ProviderContainer app) async {
  final Finder info = find.descendant(
    of: find.byType(MapAttribution),
    matching: find.byType(Icon),
  );
  await tester.pump(MapAttribution.readingTime);
  _expectNothingOver(tester);
  await tester.tap(info);
  await tester.pump();
  expect(info, findsNothing);
  _expectNothingOver(tester);
}

void _expectNothingOver(WidgetTester tester) {
  final Finder nachweis = find.descendant(
    of: find.byType(MapAttribution),
    matching: find.byType(DecoratedBox),
  );
  final Rect attribution = tester.getRect(nachweis);

  final List<Control> controls = controlsOnScreen(tester);
  final Control itself = controls.singleWhere(
    (Control control) =>
        control.name.contains('OpenMapTiles') ||
        control.name == 'Show map sources' ||
        control.name == 'Kartenquellen anzeigen',
  );
  expect(isHitInTheMiddle(tester, itself), isTrue, reason: 'nicht zu treffen');
  expect(<Control>[
    for (final Control control in controls)
      if (control != itself && control.rect.overlaps(attribution)) control,
  ], isEmpty);

  // Keine Karte und keine Pille darüber oder darunter, auch nicht mit einem
  // Teil, der kein Knopf ist.
  for (final Rect card in bottomCardRects(tester)) {
    expect(card.bottom, lessThanOrEqualTo(attribution.top));
  }
}
