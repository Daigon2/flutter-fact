import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';

/// Die Ballons in der Nähe (E-616, P121): für Vorleser waren sie Knöpfe ohne
/// Namen, die Karte war für Blinde damit leer.
void main() {
  setUpAll(loadAppFonts);

  Iterable<Control> balloonsOf(WidgetTester tester) =>
      controlsWithin(tester, find.byType(FactBalloonOverlay));

  testWidgets('ein naher Ballon sagt Geschichte, Kategorie, Entfernung und ob '
      'sie gesammelt ist', (WidgetTester tester) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapNextPill,
    );
    final Control balloon = balloonsOf(tester).single;
    expect(
      balloon.data.label,
      'Geschichte: Geografie & Natur, 57 m, noch nicht gesammelt. '
      'Früher stand der Markt woanders',
    );
    expect(balloon.data.flagsCollection.isButton, isTrue);

    // Ein Doppeltipp mit Vorleser öffnet die Karte dazu wie ein Finger.
    expect(find.byType(FactTeaserCard), findsNothing);
    tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
      balloon.node.id,
      SemanticsAction.tap,
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(FactTeaserCard), findsOneWidget);
    await leaveMainScreen(tester, app);
  });

  testWidgets('auf Englisch ohne deutsches Wort', (WidgetTester tester) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapNextPill,
      language: AppLanguage.en,
    );
    expect(
      balloonsOf(tester).single.data.label,
      startsWith('Story: Geography & nature, 57 m, not collected yet'),
    );
    await leaveMainScreen(tester, app);
  });

  testWidgets('während einer Jagd verrät er das Ziel nicht', (
    WidgetTester tester,
  ) async {
    final ProviderContainer app = await showMainScreen(
      tester,
      MainScreen.mapHunt,
    );
    final List<String> names = <String>[
      for (final Control balloon in balloonsOf(tester)) balloon.data.label,
    ];
    expect(names, isNotEmpty);
    for (final String name in names) {
      expect(
        name,
        matches(
          RegExp(r'^Geschichte: \S+, \d+ m, (noch nicht|schon) gesammelt$'),
        ),
      );
    }
    await leaveMainScreen(tester, app);
  });
}
