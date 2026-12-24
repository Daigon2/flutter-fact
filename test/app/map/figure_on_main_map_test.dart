import 'package:fact_app/map/presentation/avatar/avatar_look.dart';
import 'package:fact_app/map/presentation/avatar/user_marker_overlay.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/main_screens.dart';

void main() {
  setUpAll(loadAppFonts);

  // E-610: Die Figur setzt ihre Lage mit `Positioned` und lag in einem Rahmen,
  // der kein Stapel ist. Hier meldet Flutter das nur, in der fertigen App
  // bricht der Aufbau der Figur ab.
  testWidgets('die Figur steht auf der echten Karte', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapNextPill,
    );
    expect(tester.takeException(), isNull);
    final Size marker = tester.getSize(find.byKey(UserMarkerOverlay.markerKey));
    expect(marker.width, closeTo(avatarMarkerWidth, 0.01));
    expect(marker.height, closeTo(avatarMarkerHeight, 0.01));
    await leaveMainScreen(tester, app);
  });

  // E-611: Startet eine Tour, fällt der Umschalter oben weg. Ohne Schlüssel
  // bekam die Zeile mit Stadt und Coins dann einen neuen Zustand.
  testWidgets('eine Tour baut Stadt und Coins oben nicht neu auf', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapTour,
    );
    expect(tester.takeException(), isNull);
    await leaveMainScreen(tester, app);
  });
}
