/// Die Bilder-App für die Store-Bilder mit Text (P100).
///
/// Dieselben Szenen wie `test/store_screenshots/store_main.dart`, aber mit mehr
/// Ballons auf der Karte und mehreren Städten im Regal. Der Spielstand der
/// textlosen Bilder (P87) bleibt dadurch unverändert.
///
/// Nur `tool/store_screenshots.dart --rows` startet sie.
library;

import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/kiosk/kiosk_nudge_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../test/store_screenshots/store_fixture.dart';
import '../test/store_screenshots/store_main.dart' show storeSceneReadyLine;
import '../test/store_screenshots/store_scenes.dart';
import '../test/store_screenshots/store_stories.dart';

const FactCity _munich = FactCity(
  'München',
  id: storeCityId,
  serverSlug: 'muenchen',
);

/// Wo die Figur auf der Karte steht: 61 m vor dem Ballon am Viktualienmarkt.
///
/// Der ist damit der nächste. Näher dran legte die App schon die Karte zum
/// Einsammeln über das Bild.
final DevicePosition phoneMapStandpoint = DevicePosition(
  latitude: 48.134774,
  longitude: 11.575788,
  accuracyInMeters: 6,
  measuredAtUtc: storeNow,
);

/// Wo die Figur auf dem Kartenbild des Tablets steht: auf dem Marienplatz, das
/// Rathaus mit dem Glockenspiel ist der nächste Ballon.
final DevicePosition tabletMapStandpoint = DevicePosition(
  latitude: 48.13715,
  longitude: 11.57515,
  accuracyInMeters: 6,
  measuredAtUtc: storeNow,
);

/// Weitere Orte rund um den Viktualienmarkt, damit die Karte voll aussieht.
///
/// Ort und Kategorie stehen so in den Beispieldaten des Projekts. Ihr Text ist
/// auf keinem Bild zu sehen, deshalb trägt der Titel nur den Ortsnamen.
final List<Fact> _moreMunich = <Fact>[
  _place(102, 'hist', 48.1357, 11.5772, 'Schrannenhalle', _munich),
  _place(103, 'arch', 48.13694, 11.577035, 'Altes Rathaus', _munich),
  _place(104, 'myth', 48.135, 11.575, 'Weißwurstäquator', _munich),
];

/// Die anderen Bände im Regal: Städte, für die die App Farben und Einführung
/// mitbringt. Wie viele Geschichten es dort gibt, ist auf den Bildern erfunden,
/// so wie der ganze Spielstand.
const List<
  ({String slug, String name, double lat, double lng, int all, int got})
>
_otherCities =
    <({String slug, String name, double lat, double lng, int all, int got})>[
      (
        slug: 'regensburg',
        name: 'Regensburg',
        lat: 49.0195,
        lng: 12.0975,
        all: 8,
        got: 5,
      ),
      (
        slug: 'passau',
        name: 'Passau',
        lat: 48.5744,
        lng: 13.4648,
        all: 7,
        got: 3,
      ),
      (
        slug: 'weimar',
        name: 'Weimar',
        lat: 50.9795,
        lng: 11.3297,
        all: 6,
        got: 2,
      ),
      (
        slug: 'goettingen',
        name: 'Göttingen',
        lat: 51.5328,
        lng: 9.9352,
        all: 10,
        got: 4,
      ),
    ];

/// Alles, was es in dieser App gibt.
final List<Fact> _facts = <Fact>[
  ...storeStories,
  ..._moreMunich,
  for (final (int index, city) in _otherCities.indexed)
    for (int i = 0; i < city.all; i++)
      _place(
        1000 + index * 100 + i,
        'hist',
        city.lat + i * 0.001,
        city.lng,
        '${city.name} ${i + 1}',
        FactCity(
          city.name,
          id: CityId('store-${city.slug}'),
          serverSlug: city.slug,
        ),
      ),
];

/// Was gesammelt ist.
///
/// Das Kartenbild liegt zeitlich vor dem Regal: Frauenkirche und Alter Peter
/// sind dort noch offen und deshalb farbig.
List<int> _collectedOn(StoreScene scene) => <int>[
  for (final int id in storeCollectedIds)
    if (scene != StoreScene.map || (id != puzzleFactId.value && id != 9)) id,
  for (final (int index, city) in _otherCities.indexed)
    for (int i = 0; i < city.got; i++) 1000 + index * 100 + i,
];

Fact _place(
  int id,
  String category,
  double latitude,
  double longitude,
  String title,
  FactCity city,
) => Fact(
  id: FactId(id),
  number: '$id',
  categoryId: category,
  city: city,
  coordinates: FactCoordinates(latitude: latitude, longitude: longitude),
  content: FactText(title: title, body: title, place: title),
  translations: <String, FactText>{
    'en': FactText(title: title, body: title, place: title),
  },
  isApproved: true,
);

/// Der Spielstand aus P87, einzelne Quellen davon ersetzt.
///
/// Riverpod nimmt je Provider nur eine Ersetzung an. Die alte fällt deshalb
/// heraus, erkannt an ihrem Namen in `toString`.
///
/// [mapStandpoint] ist der Ort der Figur auf der Karte, sonst
/// [phoneMapStandpoint].
List<Override> mockupOverrides(
  StoreScene scene,
  AppLanguage language, {
  DevicePosition? mapStandpoint,
}) {
  final List<int> collected = _collectedOn(scene);
  final Map<Object, Override> replaced = <Object, Override>{
    factRepositoryProvider: factRepositoryProvider.overrideWithValue(
      _MockupFacts(),
    ),
    collectedFactsStoreForAccountProvider: collectedFactsStoreForAccountProvider
        .overrideWith(
          (ref, String? account) => InMemoryCollectedFactsStore(
            account == storeAccount
                ? collected.map(FactId.new).toList()
                : const <FactId>[],
          ),
        ),
    collectionRepositoryProvider: collectionRepositoryProvider
        .overrideWithValue(_MockupCollection(collected)),
    progressRepositoryProvider: progressRepositoryProvider.overrideWithValue(
      _MockupProgress(collected.length),
    ),
    if (scene == StoreScene.map)
      locationServiceProvider: locationServiceProvider.overrideWithValue(
        _MapLocation(mapStandpoint ?? phoneMapStandpoint),
      ),
  };
  final List<Override> all = storeOverrides(
    language: language,
    standpoint: scene.standpoint,
  );
  final List<Override> kept = <Override>[
    for (final Override override in all)
      if (!replaced.keys.any(
        (Object provider) => '$override'.startsWith('$provider.'),
      ))
        override,
  ];
  if (kept.length != all.length - replaced.length) {
    throw StateError(
      '${all.length - kept.length} statt ${replaced.length} ersetzt',
    );
  }
  return <Override>[
    ...kept,
    ...replaced.values,
    // Der Hinweis auf den Kiosk ist schon weggetippt, sonst läge er über der
    // Entfernung zum nächsten Ballon.
    if (scene == StoreScene.map)
      kioskNudgeOnMapProvider.overrideWithValue(false),
  ];
}

final class _MapLocation implements LocationService {
  const _MapLocation(this.standpoint);

  final DevicePosition standpoint;

  @override
  Stream<DevicePosition> positionUpdates() =>
      Stream<DevicePosition>.value(standpoint);
}

final class _MockupFacts implements FactRepository {
  FactBatch _batch(Iterable<Fact> facts) =>
      FactBatch(facts: facts.toList(), report: FactImportReport.clean);

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async =>
      _batch(_facts);

  @override
  Future<FactBatch> fetchFactById(FactId id) async =>
      _batch(_facts.where((Fact fact) => fact.id == id));

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      Stream<FactBatch>.value(_batch(_facts));
}

final class _MockupCollection implements CollectionRepository {
  const _MockupCollection(this.collected);

  final List<int> collected;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async =>
      throw const CollectUnavailable(code: 'store_mockups');

  @override
  Future<List<int>> collectedFactIds(String userId) async => collected;

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

/// 50 Münzen und 10 XP je Geschichte, 40 Münzen sind ausgegeben.
final class _MockupProgress implements ProgressRepository {
  const _MockupProgress(this.stories);

  final int stories;

  @override
  Future<ProgressSnapshot> read(String userId) async => ProgressSnapshot(
    coinBalance: stories * 50 - 40,
    xp: stories * 10,
    score: stories * 10,
  );
}

void main() {
  final WidgetsBinding binding = WidgetsFlutterBinding.ensureInitialized();
  final Map<String, String> request = Uri.parse(
    binding.platformDispatcher.defaultRouteName,
  ).queryParameters;
  final StoreScene scene = StoreScene.values.firstWhere(
    (StoreScene scene) => scene.fileName == request['scene'],
  );
  final AppLanguage language = request['lang'] == 'en'
      ? AppLanguage.en
      : AppLanguage.de;
  final EdgeInsets safeArea = EdgeInsets.only(
    top: double.parse(request['top']!),
    bottom: double.parse(request['bottom']!),
  );
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
  runApp(
    Builder(
      builder: (BuildContext context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(padding: safeArea, viewPadding: safeArea),
        child: ProviderScope(
          overrides: mockupOverrides(scene, language),
          child: const FactApp(),
        ),
      ),
    ),
  );
  unawaited(_open(binding, scene, language, request['id']!));
}

Future<void> _open(
  WidgetsBinding binding,
  StoreScene scene,
  AppLanguage language,
  String id,
) async {
  await Future<void>.delayed(const Duration(seconds: 3));
  await openStoreScene(binding.rootElement!, scene);
  await Future<void>.delayed(const Duration(seconds: 3));
  await settleMockupScene(binding, scene, language);
  if (scene == StoreScene.map) {
    await _holdBalloonsFacingFront(binding);
  }
  debugPrint('$storeSceneReadyLine $id');
}

/// Wie [settleStoreScene], mit der ganzen Geschichte statt des Anfangs.
///
/// Auf dem hohen Bildschirm ist der Text sonst zu kurz zum Scrollen, und über
/// der Akte bleibt ein angeschnittener Streifen Titelbild stehen.
Future<void> settleMockupScene(
  WidgetsBinding binding,
  StoreScene scene,
  AppLanguage language,
) async {
  await settleStoreScene(binding.rootElement!, scene, language);
  if (scene != StoreScene.story) {
    return;
  }
  _tap(
    elementWhere(
      binding.rootElement!,
      (Widget widget) =>
          widget is Text &&
          (widget.data == 'Mehr anzeigen' || widget.data == 'Show more'),
    )!,
  );
  await Future<void>.delayed(const Duration(seconds: 1));
  await Scrollable.ensureVisible(
    elementWhere(
      binding.rootElement!,
      (Widget widget) =>
          widget is Text &&
          widget.data == storeStories.first.contentFor(language.code).title,
    )!,
    alignment: 0.1,
  );
}

/// Tippt auf die Mitte von [target], wie ein Finger.
void _tap(Element target) {
  final RenderBox box = target.renderObject! as RenderBox;
  final Offset position = box.localToGlobal(box.size.center(Offset.zero));
  final int viewId = View.of(target).viewId;
  GestureBinding.instance
    ..handlePointerEvent(
      PointerDownEvent(pointer: 1, position: position, viewId: viewId),
    )
    ..handlePointerEvent(
      PointerUpEvent(pointer: 1, position: position, viewId: viewId),
    );
}

/// Hält die Zeit an, wenn der nahe Ballon nach vorn zeigt, wie in P87.
Future<void> _holdBalloonsFacingFront(WidgetsBinding binding) async {
  await Future<void>.delayed(const Duration(seconds: 8));
  final DateTime deadline = DateTime.now().add(const Duration(seconds: 30));
  while (DateTime.now().isBefore(deadline)) {
    await binding.endOfFrame;
    final Element? balloon = elementWhere(
      binding.rootElement!,
      (Widget widget) =>
          widget is CustomPaint && widget.painter is FactBalloonPainter,
    );
    final CustomPaint? paint = balloon?.widget as CustomPaint?;
    final double angle =
        ((paint?.painter as FactBalloonPainter?)?.spinDegrees ?? 90) % 360;
    if (angle < 12 || angle > 348) {
      timeDilation = 1000000;
      return;
    }
  }
}
