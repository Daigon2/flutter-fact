import 'package:fact_app/app/rally/rally_spot_map.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';
import '../../support/unbroken_words.dart';

/// Die Karten der Rallye ohne Netz (E-876).
void main() {
  setUpAll(loadAppFonts);

  Future<void> pump(
    WidgetTester tester, {
    required bool isReachable,
    AppLanguage language = AppLanguage.de,
    double textScale = 1,
  }) async {
    holdPlatformViews(tester);
    tester.view
      ..physicalSize = const Size(320, 250)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final MapSpotPicker picker = MapSpotPicker(
      const MapCameraView(
        center: MapPosition(latitude: 48.137, longitude: 11.575),
        zoom: 16,
        bearing: 0,
        pitch: 0,
      ),
    );
    addTearDown(picker.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          serverProbeProvider.overrideWithValue(() async => isReachable),
        ],
        child: MaterialApp(
          theme: FactTheme.dark(),
          home: RallySpotMap(picker: picker),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  testWidgets('mit Netz steht nur die Karte da', (tester) async {
    await pump(tester, isReachable: true);
    expect(find.byType(MapSpotSurface), findsOneWidget);
    expect(find.byType(Text), findsNothing);
    await leave(tester);
  });

  testWidgets('ohne Netz steht da, warum sie leer ist', (tester) async {
    await pump(tester, isReachable: false);
    expect(find.text('Ohne Netz bleibt die Karte oft leer.'), findsOneWidget);
    await leave(tester);
  });

  testWidgets('auch groß und auf Englisch passt es', (tester) async {
    await pump(
      tester,
      isReachable: false,
      language: AppLanguage.en,
      textScale: 3,
    );
    expect(find.textContaining('the map often stays empty'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expectNoBrokenWords(tester);
    await leave(tester);
  });
}
