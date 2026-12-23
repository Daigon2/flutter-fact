import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_saved_section.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vom Reisebuch über die Akte zur Karte, durch die ganze App (E-138, J40).
///
/// Ganz durch, weil die Karte dabei verdeckt ist: erst liegt ein anderer Tab
/// darüber, dann die Akte. Ein Test, der den Wunsch nur ablegt, sähe nicht, ob
/// die Karte ihn je ausführt.
void main() {
  const MapPosition there = MapPosition(latitude: 48.19, longitude: 11.65);

  Fact factWith({FactCoordinates? coordinates}) => Fact(
    id: const FactId(7),
    content: const FactText(title: 'Alter Peter'),
    coordinates: coordinates,
  );

  late _Host host;
  late _Location location;

  Future<void> openSaved(WidgetTester tester, Fact fact) async {
    tester.view
      ..physicalSize = const Size(390, 1600) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    host = _Host();
    addTearDown(host.close);
    location = _Location();
    addTearDown(location.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          factRepositoryProvider.overrideWithValue(_OfflineAfterList(fact)),
          savedFactsStoreForAccountProvider.overrideWith(
            (ref, String? account) =>
                InMemoryCollectedFactsStore(<FactId>[fact.id]),
          ),
          mapHostProvider.overrideWithValue(host),
          locationServiceProvider.overrideWithValue(location),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    host.bind();
    location.emitHome();
    await tester.pumpAndSettle();
    host.submitted.clear();

    await tester.tap(
      find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text('Reisebuch'),
      ),
    );
    await tester.pumpAndSettle();
    final Finder row = find.byKey(LibrarySavedSection.rowKey(7));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(FactPage), findsOneWidget);
    expect(find.text('Alter Peter'), findsWidgets);
  }

  Future<void> closeRecord(WidgetTester tester) async {
    await tester.tap(find.byKey(FactPage.backButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(FactPage), findsNothing);
  }

  testWidgets('nach dem Schließen steht die Karte beim Fakt und bleibt dort', (
    tester,
  ) async {
    await openSaved(
      tester,
      factWith(
        coordinates: const FactCoordinates(latitude: 48.19, longitude: 11.65),
      ),
    );
    await closeRecord(tester);

    final MapCameraIntent flight = host.submitted.singleWhere(
      (MapCameraIntent intent) => intent.change.center == there,
    );
    expect(flight.freesCamera, isTrue);
    expect(flight.change.zoom, factFlightZoom);
    expect(find.byType(FactTeaserCard), findsOneWidget);

    // Wer weiterläuft, zieht die Karte nicht zu sich zurück.
    location.emitHome();
    await tester.pumpAndSettle();
    expect(host.followsUser, isFalse);
    expect(
      host.submitted.where((MapCameraIntent intent) => intent.resumesFollow),
      isEmpty,
    );
  });

  testWidgets('ein Fakt ohne Ort öffnet seine Akte, die Karte bleibt stehen', (
    tester,
  ) async {
    await openSaved(tester, factWith());
    await closeRecord(tester);

    expect(host.followsUser, isTrue);
  });
}

/// Die Liste ist geladen, danach ist das Netz weg.
class _OfflineAfterList implements FactRepository {
  _OfflineAfterList(this.fact);

  final Fact fact;

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async =>
      FactBatch(facts: <Fact>[fact], report: FactImportReport.clean);

  @override
  Future<FactBatch> fetchFactById(FactId id) async =>
      throw const FactBackendUnreachable(code: 'offline');

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnsupportedError('nicht gebraucht');
}

class _Location implements LocationService {
  final StreamController<DevicePosition> _fixes =
      StreamController<DevicePosition>.broadcast();

  void emitHome() => _fixes.add(
    DevicePosition(
      latitude: 48.1374,
      longitude: 11.5755,
      accuracyInMeters: 8,
      measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
    ),
  );

  Future<void> close() => _fixes.close();

  @override
  Stream<DevicePosition> positionUpdates() => _fixes.stream;
}

/// Schreibt die Kameraabsichten mit. Der echte Host bekommt seine Kamera erst
/// über den Plattformkanal, den es im Test nicht gibt.
class _Host implements MapHost {
  @override
  Stream<MapPosition> get longPresses => const Stream<MapPosition>.empty();

  final List<MapCameraIntent> submitted = <MapCameraIntent>[];
  final StreamController<MapCameraView> _cameras =
      StreamController<MapCameraView>.broadcast();

  @override
  bool followsUser = true;

  @override
  MapCameraView? camera;

  void bind() {
    camera = const MapCameraView(
      center: MapPosition(latitude: 48.1374, longitude: 11.5755),
      zoom: 16,
      pitch: 0,
      bearing: 0,
    );
    _cameras.add(camera!);
  }

  Future<void> close() => _cameras.close();

  @override
  MapViewport? get viewport => null;

  @override
  Stream<MapCameraView> get cameraChanges => _cameras.stream;

  @override
  Stream<void> get cameraFreedByUser => const Stream<void>.empty();

  @override
  Stream<MapOverlayGroupTap> get groupTaps => const Stream.empty();

  @override
  Stream<MapOverlayPointTap> get pointTaps => const Stream.empty();

  @override
  void submitIntent(MapCameraIntent intent) {
    submitted.add(intent);
    if (intent.resumesFollow) {
      followsUser = true;
    }
    if (intent.freesCamera) {
      followsUser = false;
    }
  }

  @override
  void registerOverlayImages(List<MapOverlayImage> images) {}

  @override
  void setOverlay(MapOverlay overlay) {}

  @override
  void removeOverlay(String overlayId) {}

  @override
  void setRouteLine(MapRouteLine line) {}

  @override
  void removeRouteLine(String lineId) {}

  @override
  Future<List<MapScreenPoint?>> projectToScreen(
    List<MapPosition> positions,
  ) async => List<MapScreenPoint?>.filled(positions.length, null);
}
