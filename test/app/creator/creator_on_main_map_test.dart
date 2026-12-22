import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/app/creator/creator_on_main_map.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_on_map.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/presentation/map_overlay_driver.dart';
import 'package:fact_app/map/presentation/map_overlay_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../features/creator/fake_submission_repository.dart';

/// Wann der Creator auf der Hauptkarte etwas zeigt (P107).
void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    bool isHunting = false,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        huntRunningProvider.overrideWithValue(isHunting),
        creatorAccountProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Stack(
            children: <Widget>[
              OwnStoriesOnMainMap(onOpen: (_) {}),
              StoryPromptOnMainMap(onOpen: (_) {}),
            ],
          ),
        ),
      ),
    );
    return container;
  }

  bool asks(WidgetTester tester) =>
      tester.widget<CreatorMapPrompt>(find.byType(CreatorMapPrompt)).isEnabled;
  bool shows(WidgetTester tester) =>
      tester.widget<CreatorMapStories>(find.byType(CreatorMapStories)).isShown;

  testWidgets('kein langer Druck im Rundgang und auf dem Weg zu einem Fakt', (
    tester,
  ) async {
    final ProviderContainer container = await pump(tester);
    expect(asks(tester), isTrue);
    expect(shows(tester), isTrue);

    container.read(mapModeProvider.notifier).select(MapMode.tour);
    await tester.pump();
    expect(asks(tester), isFalse);
    container.read(mapModeProvider.notifier).select(MapMode.factFinder);
    await tester.pump();
    expect(asks(tester), isTrue);

    container
        .read(factWayProvider.notifier)
        .show(
          FactWay(
            factId: '7',
            target: const MapPosition(latitude: 48.1, longitude: 11.5),
            style: factCategoryStyles.first,
          ),
        );
    await tester.pump();
    expect(asks(tester), isFalse);
    expect(shows(tester), isTrue);
  });

  testWidgets('während einer Jagd gar nichts', (tester) async {
    await pump(tester, isHunting: true);
    expect(asks(tester), isFalse);
    expect(shows(tester), isFalse);
  });

  group('ein Fakt und eine blasse Geschichte an derselben Stelle', () {
    const MapPosition here = MapPosition(latitude: 48.1, longitude: 11.5);
    const MapOverlay facts = MapOverlay(
      id: factOverlayId,
      points: <MapOverlayPoint>[
        MapOverlayPoint(id: '7', position: here, styleId: 'f', state: ''),
      ],
      grouping: factOverlayGrouping,
      minZoom: factOverlayMinZoom,
    );
    late MapOverlayHost overlays;
    late _StackedMap style;
    late List<String> read;
    late List<String> met;

    Future<void> pumpStories(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            huntRunningProvider.overrideWithValue(false),
            creatorAccountProvider.overrideWithValue('anna'),
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
            mapHostProvider.overrideWithValue(_OverlayOnlyHost(overlays)),
            submissionRepositoryProvider.overrideWithValue(
              FakeSubmissionRepository()
                ..list = <MySubmission>[
                  MySubmission(
                    id: 'a',
                    state: SubmissionState.submitted,
                    createdAt: DateTime.utc(2026, 12, 22),
                    title: 'Klavier',
                    place: const StoryPlace(latitude: 48.1, longitude: 11.5),
                    isReadable: true,
                  ),
                ],
            ),
          ],
          child: MaterialApp(home: OwnStoriesOnMainMap(onOpen: read.add)),
        ),
      );
      // Die Bilder zeichnet die Engine außerhalb der Testuhr.
      for (int i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump();
      }
    }

    /// Tippt die Stelle an, wie das Karten-SDK es meldet: nur die oberste
    /// Ebene, die dort etwas zeichnet.
    Future<void> tapAt(WidgetTester tester, double zoom) async {
      final (String layer, String feature)? hit = style.topAt(zoom);
      if (hit != null) {
        overlays.handleFeatureTapped(
          layerId: hit.$1,
          featureId: hit.$2,
          at: const LatLng(48.1, 11.5),
        );
      }
      await tester.pump();
      await tester.pump();
    }

    setUp(() {
      read = <String>[];
      met = <String>[];
      style = _StackedMap();
      overlays = MapOverlayHost()..bindSurface(style);
      overlays.pointTaps.listen((MapOverlayPointTap t) => met.add(t.pointId));
      overlays.groupTaps.listen((MapOverlayGroupTap _) => met.add('Gruppe'));
    });
    tearDown(() => overlays.dispose());

    for (final bool factsFirst in <bool>[true, false]) {
      testWidgets('der Tipp gilt dem Fakt und der Gruppe, Fakten '
          '${factsFirst ? 'zuerst' : 'zuletzt'}', (tester) async {
        if (factsFirst) {
          overlays.setOverlay(facts);
        }
        await pumpStories(tester);
        if (!factsFirst) {
          overlays.setOverlay(facts);
          await tester.pump();
        }

        await tapAt(tester, 17);
        await tapAt(tester, 14.5);
        await tapAt(tester, 12);
        expect(met, <String>['7', 'Gruppe', 'Gruppe']);
        expect(read, isEmpty);

        // Auch auf einer neuen Kartenfläche.
        style = _StackedMap();
        overlays.bindSurface(style);
        await tester.pump();
        await tapAt(tester, 17);
        await tapAt(tester, 12);
        expect(met, <String>['7', 'Gruppe', 'Gruppe', '7', 'Gruppe']);
        expect(read, isEmpty);

        // Liegt dort kein Fakt, öffnet er die Geschichte.
        overlays.removeOverlay(factOverlayId);
        await tester.pump();
        await tapAt(tester, 17);
        await tapAt(tester, 12);
        expect(read, <String>['a', 'a']);
        await tapAt(tester, 10);
        expect(read, hasLength(2));
      });
    }
  });

  test('eine Stelle gilt, bis der Creator wieder zu ist', () async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    final Completer<void> closed = Completer<void>();
    const CreatorEntry entry = CreatorSpotEntry(
      StoryPlace(latitude: 48.1, longitude: 11.5),
      isExact: true,
    );
    final Future<void> done = openCreatorWith(
      entry,
      entries: container.read(creatorEntryProvider.notifier),
      push: () => closed.future,
    );
    expect(container.read(creatorEntryProvider), entry);
    closed.complete();
    await done;
    expect(container.read(creatorEntryProvider), isNull);
  });
}

/// Nur die Überlagerungen, mit dem echten Führer dahinter.
class _OverlayOnlyHost implements MapHost {
  _OverlayOnlyHost(this.overlays);

  final MapOverlayHost overlays;

  @override
  Stream<MapOverlayPointTap> get pointTaps => overlays.pointTaps;

  @override
  void registerOverlayImages(List<MapOverlayImage> images) =>
      overlays.registerImages(images);

  @override
  void setOverlay(MapOverlay overlay) => overlays.setOverlay(overlay);

  @override
  void removeOverlay(String overlayId) => overlays.removeOverlay(overlayId);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

typedef _Layer = ({
  String id,
  String source,
  double? minZoom,
  double? maxZoom,
  bool isGroup,
});

/// Ein Kartenstil, der seine Ebenen in der Reihenfolge des SDK hält: neue oben
/// auf, mit `belowLayerId` unter die genannte.
class _StackedMap implements MapOverlayDriver {
  final List<_Layer> _layers = <_Layer>[];
  final Map<String, GeojsonSourceProperties> _sources =
      <String, GeojsonSourceProperties>{};

  /// Die oberste Ebene, die bei [zoom] an der Stelle etwas zeichnet, und was.
  (String, String)? topAt(double zoom) {
    for (final _Layer layer in _layers.reversed) {
      final GeojsonSourceProperties source = _sources[layer.source]!;
      final List<Object?> features =
          (source.data! as Map<String, Object?>)['features']! as List<Object?>;
      final bool isGrouped =
          source.cluster == true && zoom < source.clusterMaxZoom!;
      if (features.isNotEmpty &&
          layer.isGroup == isGrouped &&
          zoom >= (layer.minZoom ?? 0) &&
          zoom < (layer.maxZoom ?? 24)) {
        final Map<String, Object?> first =
            features.first! as Map<String, Object?>;
        return (layer.id, first['id']! as String);
      }
    }
    return null;
  }

  void _add(_Layer layer, String? below) {
    final int at = below == null
        ? _layers.length
        : _layers.indexWhere((_Layer l) => l.id == below);
    if (at < 0) {
      throw StateError('Ebene $below gibt es nicht');
    }
    _layers.insert(at, layer);
  }

  @override
  Future<void> addImage(String name, Uint8List bytes) async {}

  @override
  Future<void> addSource(String sourceId, SourceProperties properties) async =>
      _sources[sourceId] = properties as GeojsonSourceProperties;

  @override
  Future<void> addCircleLayer(
    String sourceId,
    String layerId,
    CircleLayerProperties properties, {
    double? minzoom,
    double? maxzoom,
    Object? filter,
    String? belowLayerId,
  }) async => _add((
    id: layerId,
    source: sourceId,
    minZoom: minzoom,
    maxZoom: maxzoom,
    isGroup: filter == groupFilter,
  ), belowLayerId);

  @override
  Future<void> addSymbolLayer(
    String sourceId,
    String layerId,
    SymbolLayerProperties properties, {
    double? minzoom,
    double? maxzoom,
    Object? filter,
    String? belowLayerId,
  }) async => _add((
    id: layerId,
    source: sourceId,
    minZoom: minzoom,
    maxZoom: maxzoom,
    isGroup: filter == groupFilter,
  ), belowLayerId);

  @override
  Future<void> removeLayer(String layerId) async =>
      _layers.removeWhere((_Layer l) => l.id == layerId);

  @override
  Future<void> removeSource(String sourceId) async => _sources.remove(sourceId);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
