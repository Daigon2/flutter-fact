import 'dart:math';

import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_credit_button.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_calm_style.dart';
import 'package:fact_app/map/presentation/map_label_style.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Die Karte zum Wählen eines Orts (P99).
///
/// Wie in `map_surface_test.dart` entsteht hier kein Controller. Geprüft wird,
/// womit die Karte gebaut wird und dass ihre Meldungen beim Picker ankommen.
void main() {
  const MapCameraView rome = MapCameraView(
    center: MapPosition(latitude: 41.9028, longitude: 12.4964),
    zoom: 13,
    bearing: 0,
    pitch: 0,
  );
  late MapSpotPicker picker;

  setUp(() {
    rootBundle.clear();
    picker = MapSpotPicker(rome);
    addTearDown(picker.dispose);
  });

  Future<MapLibreMap> pump(WidgetTester tester, ThemeData theme) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(body: MapSpotSurface(picker: picker)),
      ),
    );
    await tester.pumpAndSettle();
    return tester.widget<MapLibreMap>(find.byType(MapLibreMap));
  }

  testWidgets(
    'ruhiger Stil der Hauptkarte mit Namen, Start vom Picker, Norden bleibt oben',
    (tester) async {
      final MapLibreMap map = await pump(tester, FactTheme.light());
      expect(
        map.styleString,
        calmMapStyle(
          mapStyleWithNames(
            await rootBundle.loadString(factMapStyleAsset),
            brightness: Brightness.light,
            languageCode: 'en',
          ),
          brightness: Brightness.light,
        ),
      );
      expect(map.initialCameraPosition!.target.latitude, 41.9028);
      expect(map.initialCameraPosition!.zoom, 13);
      // Ohne das meldet das Paket gar keine Kamera, und der Ort bliebe immer
      // der erste.
      expect(map.trackCameraPosition, isTrue);
      expect(map.rotateGesturesEnabled, isFalse);
      expect(map.tiltGesturesEnabled, isFalse);
    },
  );

  testWidgets(
    'E-248: das „i“ der Kartenbibliothek liegt außerhalb des Bildes',
    (tester) async {
      final MapLibreMap map = await pump(tester, FactTheme.light());
      expect(map.attributionButtonMargins, mapCreditButtonAway);
    },
  );

  testWidgets('nachts die Nachtkarte', (tester) async {
    final MapLibreMap map = await pump(tester, FactTheme.dark());
    expect(
      map.styleString,
      calmMapStyle(
        mapStyleWithNames(
          await rootBundle.loadString(factMapNightStyleAsset),
          brightness: Brightness.dark,
          languageCode: 'en',
        ),
        brightness: Brightness.dark,
      ),
    );
  });

  testWidgets('fertig ist die Karte, wenn sie gezeichnet hat, nicht schon, '
      'wenn die Kamera steht (P146)', (tester) async {
    final MapLibreMap map = await pump(tester, FactTheme.light());
    int drawn = 0;
    picker.drawn.listen((_) => drawn++);
    map.onCameraIdle!();
    await tester.pump();
    expect(drawn, 0);
    map.onMapIdle!();
    await tester.pump();
    expect(drawn, 1);
  });

  testWidgets('die Tab-Taste lässt die Fläche aus (P146)', (tester) async {
    await pump(tester, FactTheme.light());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<MapLibreMap>(),
      isNull,
    );
  });

  testWidgets('Schieben und Tippen kommen beim Picker an', (tester) async {
    final MapLibreMap map = await pump(tester, FactTheme.light());
    final Future<MapCameraView> settled = picker.settled.first;
    map.onCameraMove!(
      const CameraPosition(target: LatLng(41.95, 12.5), zoom: 17),
    );
    map.onCameraIdle!();
    expect((await settled).center.latitude, 41.95);
    expect(picker.view.zoom, 17);

    final _Driver driver = _Driver();
    picker.attach(driver);
    map.onMapClick!(const Point<double>(1, 2), const LatLng(41.96, 12.51));
    expect(driver.shown.last.center.latitude, 41.96);
    expect(driver.shown.last.zoom, 17);
  });
}

class _Driver implements MapSpotDriver {
  final List<MapCameraView> shown = <MapCameraView>[];

  @override
  Future<void> show(MapCameraView view, {required bool animated}) async =>
      shown.add(view);

  @override
  Future<MapSpotName?> nameAt(
    MapPosition at, {
    required String languageCode,
    required bool Function() isCurrent,
  }) async => null;
}
