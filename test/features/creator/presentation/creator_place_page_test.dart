import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/notifiers/creator_position_provider.dart';
import 'package:fact_app/features/creator/presentation/pages/creator_place_page.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_location.dart';

/// Den Ort auf der Karte wählen (P99). Die Karte selbst ist hier ein
/// Stellvertreter; was sie tut, sagt der [MapSpotPicker].
void main() {
  setUpAll(loadAppFonts);

  late StreamingFakeLocationService gps;
  late FakeLocationPermissionService permission;
  late InMemoryCreatorDraftStore store;
  late MapSpotPicker picker;
  late List<bool> rides;
  late int closed;

  setUp(() {
    gps = StreamingFakeLocationService();
    permission = FakeLocationPermissionService();
    store = InMemoryCreatorDraftStore();
    rides = <bool>[];
    closed = 0;
  });

  const MapCameraView romeFromAfar = MapCameraView(
    center: MapPosition(latitude: 41.9, longitude: 12.5),
    zoom: 13,
    bearing: 0,
    pitch: 0,
  );

  DevicePosition at(double lat, double lng) => DevicePosition(
    latitude: lat,
    longitude: lng,
    accuracyInMeters: 12,
    measuredAtUtc: DateTime.utc(2026, 12, 22),
  );

  Future<void> pump(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool stillness = false,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          creatorAccountProvider.overrideWith((ref) => 'anna'),
          creatorDraftStoreProvider.overrideWithValue(store),
          locationServiceProvider.overrideWithValue(gps),
          locationPermissionServiceProvider.overrideWithValue(permission),
          creatorMapStartProvider.overrideWithValue(romeFromAfar),
          creatorCityAtProvider.overrideWithValue(
            (double lat, double lng) =>
                lat > 40 ? (cityId: 'x', name: 'Teststadt') : null,
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: stillness,
            ),
            child: child!,
          ),
          home: CreatorPlacePage(
            map: (MapSpotPicker p) {
              picker = p;
              return _FakeMap(picker: p, rides: rides);
            },
            attribution: const MapAttribution(),
            onClose: () => closed++,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  StoryPlace? stored() => StoryPlace.fromJson(store.read('anna')?['place']);

  testWidgets('beginnt am eigenen Standort und nimmt, was unter der Nadel '
      'ist', (tester) async {
    await pump(tester);
    gps.emit(at(48.13716, 11.57549));
    await tester.pumpAndSettle();
    expect(picker.view.center.latitude, 48.13716);
    expect(picker.view.zoom, creatorPlaceCloseZoom);
    expect(find.text('Teststadt'), findsOneWidget);
    expect(find.text('Dein Standort'), findsOneWidget);
    expect(
      find.textContaining('Schieb die Karte').hitTestable(),
      findsOneWidget,
    );
    expect(find.byType(MapAttribution).hitTestable(), findsOneWidget);
    expect(
      find.text('Nach der Freigabe sehen alle diesen Ort auf der Karte.'),
      findsOneWidget,
    );

    // Die Karte wird geschoben.
    picker
      ..handleMove(_view(48.2, 11.6, 17))
      ..handleIdle();
    await tester.pumpAndSettle();
    expect(find.text('48.2000° N · 11.6000° E'), findsOneWidget);
    expect(find.textContaining('Schieb die Karte'), findsNothing);
    await tester.tap(find.byKey(CreatorPlacePage.confirmKey));
    await tester.pump();
    expect(stored(), const StoryPlace(latitude: 48.2, longitude: 11.6));
    expect(closed, 1);
  });

  testWidgets('eine späte Ortung reißt niemanden von seiner Stelle weg', (
    tester,
  ) async {
    await pump(tester);
    picker
      ..handleMove(_view(39.5, 2.7, 17))
      ..handleIdle();
    await tester.pump();
    gps.emit(at(48.1, 11.5));
    await tester.pumpAndSettle();
    expect(picker.view.center.latitude, 39.5);
    // Außerhalb jeder Stadt: ein Satz, keine Sperre.
    expect(
      find.text(
        'Hier gibt es noch keine FACT-Stadt. Einreichen kannst du trotzdem, '
        'die Redaktion entscheidet.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(CreatorPlacePage.confirmKey));
    expect(stored(), const StoryPlace(latitude: 39.5, longitude: 2.7));
    await tester.pump();
  });

  testWidgets('ohne Standortzugriff: beginnt bei der Stadt, von weitem führt '
      'der Knopf heran, dann gilt der Ort', (tester) async {
    permission
      ..access = DeviceLocationAccess.denied
      ..answer = DeviceLocationAccess.denied;
    await pump(tester);
    await tester.pumpAndSettle();
    expect(picker.view, romeFromAfar);
    expect(find.text('Diesen Ort nehmen'), findsNothing);
    await tester.tap(find.text('Näher heran'));
    await tester.pumpAndSettle();
    expect(stored(), isNull);
    expect(closed, 0);
    expect(picker.view.zoom, 16);
    await tester.tap(find.text('Diesen Ort nehmen'));
    await tester.pump();
    expect(stored(), const StoryPlace(latitude: 41.9, longitude: 12.5));

    // „Mein Standort“ sagt, dass es gerade nicht geht, und fragt noch einmal.
    await tester.tap(find.byKey(CreatorPlacePage.ownKey));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Dein Standort ist gerade nicht zu finden. Such den Ort auf der '
        'Karte.',
      ),
      findsOneWidget,
    );
    permission.access = DeviceLocationAccess.granted;
    await tester.tap(find.byKey(CreatorPlacePage.ownKey));
    await tester.pump();
    gps.emit(at(48.1, 11.5));
    await tester.pumpAndSettle();
    expect(picker.view.center.latitude, 48.1);
  });

  testWidgets('nach zehn Sekunden ohne Ortung geht alles weiter', (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(creatorFixTimeout);
    await tester.pump();
    picker
      ..handleMove(_view(50, 8, 17))
      ..handleIdle();
    await tester.pump();
    await tester.tap(find.byKey(CreatorPlacePage.confirmKey));
    await tester.pump();
    expect(stored(), const StoryPlace(latitude: 50, longitude: 8));
  });

  testWidgets('ein schon gewählter Ort ist der Anfang, ohne nach dem Standort '
      'zu fragen', (tester) async {
    permission.access = DeviceLocationAccess.askable;
    await store.write('anna', <String, Object?>{
      'place': <String, Object?>{'latitude': 47.5, 'longitude': 9.7},
    });
    await pump(tester);
    expect(picker.view.center.latitude, 47.5);
    expect(permission.requests, 0);
    expect(find.textContaining('von deinem Standort'), findsNothing);
    await tester.tap(find.byKey(CreatorPlacePage.ownKey));
    await tester.pump();
    expect(find.text('Standort wird ermittelt …'), findsOneWidget);
    expect(permission.requests, 1);
    gps.emit(at(48.1, 11.5));
    await tester.pumpAndSettle();
    expect(picker.view.center.latitude, 48.1);
  });

  testWidgets('wer während der Suche weiterschiebt, wird nicht zurückgeholt', (
    tester,
  ) async {
    await store.write('anna', <String, Object?>{
      'place': <String, Object?>{'latitude': 47.5, 'longitude': 9.7},
    });
    await pump(tester);
    await tester.tap(find.byKey(CreatorPlacePage.ownKey));
    await tester.pump();
    picker
      ..handleMove(_view(47.6, 9.7, 17))
      ..handleIdle();
    await tester.pumpAndSettle();
    expect(find.text('Standort wird ermittelt …'), findsNothing);
    gps.emit(at(48.1, 11.5));
    await tester.pumpAndSettle();
    expect(picker.view.center.latitude, 47.6);
  });

  testWidgets('die Tasten sagen, wie weit sie führen, und führen so weit', (
    tester,
  ) async {
    await pump(tester);
    gps.emit(at(48, 11));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('20 m nach Norden'));
    await tester.tap(find.byTooltip('20 m nach Norden'));
    await tester.pumpAndSettle();
    expect(find.text('40 m von deinem Standort entfernt'), findsOneWidget);
    await tester.tap(find.byTooltip('20 m nach Süden'));
    await tester.tap(find.byTooltip('20 m nach Süden'));
    await tester.tap(find.byTooltip('20 m nach Osten'));
    await tester.pumpAndSettle();
    expect(find.text('20 m von deinem Standort entfernt'), findsOneWidget);
    expect(picker.view.center.longitude, greaterThan(11));
    await tester.tap(find.byTooltip('20 m nach Westen'));
    await tester.tap(find.byTooltip('Verkleinern'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('50 m nach Westen'), findsOneWidget);
    await tester.tap(find.byTooltip('Vergrößern'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('20 m nach Westen'), findsOneWidget);
    expect(rides, everyElement(isTrue));
  });

  testWidgets('die Karte behält ihre Größe, egal was darunter steht', (
    tester,
  ) async {
    await pump(tester);
    final Size before = tester.getSize(find.byType(_FakeMap));
    gps.emit(at(48, 11));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(_FakeMap)), before);
    picker
      ..handleMove(_view(39.5, 2.7, 17))
      ..handleIdle();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(_FakeMap)), before);
    // Was man wissen muss, steht ohne Rollen da.
    for (final String text in <String>['noch keine FACT-Stadt', 'sehen alle']) {
      expect(find.textContaining(text).hitTestable(), findsOneWidget);
    }
  });

  testWidgets('bei reduzierter Bewegung springt die Karte', (tester) async {
    await pump(tester, stillness: true);
    gps.emit(at(48, 11));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorPlacePage.zoomInKey));
    await tester.pumpAndSettle();
    expect(rides, <bool>[false, false]);
  });

  testWidgets('ein Vorleser hört die Karte als Satz und den Ort bei jeder '
      'Änderung', (tester) async {
    await pump(tester);
    gps.emit(at(48, 11));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('Karte mit einer festen Nadel')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Teststadt')),
      isSemantics(isLiveRegion: true),
    );
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('320 Punkte mit doppelter Schrift, $name, ${language.code}: '
          'nichts läuft über, alles bleibt erreichbar', (tester) async {
        await pump(
          tester,
          theme: theme,
          language: language,
          size: const Size(320, 568),
          textScale: 2,
        );
        gps.emit(at(39, 11));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final Key key in <Key>[
          CreatorPlacePage.confirmKey,
          CreatorPlacePage.ownKey,
          CreatorPlacePage.zoomInKey,
          CreatorPlacePage.zoomOutKey,
          for (final MapSpotDirection d in MapSpotDirection.values)
            CreatorPlacePage.moveKey(d),
        ]) {
          final Rect box = tester.getRect(find.byKey(key));
          expect(box.left, greaterThanOrEqualTo(0), reason: '$key');
          expect(box.right, lessThanOrEqualTo(320), reason: '$key');
          expect(box.bottom, lessThanOrEqualTo(568), reason: '$key');
          expect(find.byKey(key).hitTestable(), findsOneWidget, reason: '$key');
        }
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      });
    }

    testWidgets('Barrierefreiheit $name', (tester) async {
      await pump(tester, theme: theme);
      await tester.pump();
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      gps.emit(at(39, 11));
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  }

  test('Entfernungen: gerundet, mit Komma nur im Deutschen', () {
    expect(formatCreatorDistance(319.6, AppLanguage.de), '320 m');
    expect(formatCreatorDistance(999.6, AppLanguage.de), '1 km');
    expect(formatCreatorDistance(1000, AppLanguage.de), '1 km');
    expect(formatCreatorDistance(1440, AppLanguage.de), '1,4 km');
    expect(formatCreatorDistance(1440, AppLanguage.en), '1.4 km');
    expect(formatCreatorDistance(100500, AppLanguage.en), '101 km');
  });
}

MapCameraView _view(double latitude, double longitude, double zoom) =>
    MapCameraView(
      center: MapPosition(latitude: latitude, longitude: longitude),
      zoom: zoom,
      bearing: 0,
      pitch: 0,
    );

class _FakeMap extends StatefulWidget {
  const _FakeMap({required this.picker, required this.rides});

  final MapSpotPicker picker;
  final List<bool> rides;

  @override
  State<_FakeMap> createState() => _FakeMapState();
}

class _FakeMapState extends State<_FakeMap> {
  @override
  void initState() {
    super.initState();
    widget.picker.attach(_InstantDriver(widget.picker, widget.rides));
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.factColors.surface2,
    child: const SizedBox.expand(),
  );
}

/// Eine Karte, die sofort da ist, wo man sie hinschickt.
class _InstantDriver implements MapSpotDriver {
  _InstantDriver(this._picker, this._rides);

  final MapSpotPicker _picker;
  final List<bool> _rides;

  @override
  Future<void> show(MapCameraView view, {required bool animated}) async {
    _rides.add(animated);
    _picker.handleMove(view);
  }
}
