import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/pages/tour_start_page.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/recording_map_host.dart';

/// Den Startpunkt auf der Karte zeigen (RG5).
void main() {
  setUpAll(loadAppFonts);

  late MapSpotPicker picker;
  final List<TourPickedStart?> done = <TourPickedStart?>[];

  setUp(done.clear);

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          mapHostProvider.overrideWithValue(RecordingMapHost()),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: TourStartPage(
            map: (MapSpotPicker p) {
              picker = p;
              return const ColoredBox(color: Color(0xFFE9E3D6));
            },
            attribution: const SizedBox.shrink(),
            onDone: done.add,
          ),
        ),
      ),
    );
  }

  testWidgets('beginnt, wo die Karte steht, und nimmt die Mitte', (
    tester,
  ) async {
    await pump(tester);
    expect(picker.initialView.center.latitude, 48.1374);
    picker
      ..handleMove(
        const MapCameraView(
          center: MapPosition(latitude: 48.15, longitude: 11.6),
          zoom: 17,
          bearing: 0,
          pitch: 0,
        ),
      )
      ..handleIdle();
    await tester.tap(find.text('Hier starten'));
    await tester.tap(find.text('Hier starten'));
    await tester.pump(const Duration(seconds: 1));
    expect(done, hasLength(1));
    expect(
      done.single!.start,
      const TourStart(
        latitude: 48.15,
        longitude: 11.6,
        kind: TourStartKind.mapPoint,
      ),
    );
  });

  testWidgets('Zurück nimmt nichts', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Zurück'));
    expect(done, <TourPickedStart?>[null]);
  });

  testWidgets('lesbar, treffbar und auch mit Schrift 3,0 bedienbar', (
    tester,
  ) async {
    await pump(tester);
    await expectMeetsGuidelines(tester);
    await pump(tester, size: const Size(320, 640), textScale: 3);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Hier starten'));
    await tester.tap(find.text('Hier starten'));
    await tester.pump(const Duration(seconds: 1));
    expect(done, hasLength(1));
  });
}
