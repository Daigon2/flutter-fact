/// Die Hauptbildschirme der echten App, je Bildschirm ein Griff (P121).
///
/// Für Prüfungen, die auf **jedem** Bildschirm gelten sollen: große Schrift,
/// verdeckte Knöpfe, Namen für die Vorlesehilfe. Die Verdrahtung ist die von
/// `store_fixture.dart`, die Karte ist eine Attrappe.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/kiosk/kiosk_nudge_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/city/presentation/widgets/city_overview_sheet.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_card.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_section.dart';
import 'package:fact_app/features/progression/data/bundled_kiosk_catalog.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:fact_app/features/progression/presentation/widgets/kiosk_nudge_card.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_path_sheet.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/presentation/widgets/own_round_card.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/features/settings/presentation/widgets/audio_activation_dialog.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/presentation/avatar/avatar_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../features/creator/fake_submission_repository.dart';
import '../features/rally/support/in_memory_rally_world.dart';
import '../features/rally/support/rally_game.dart';
import '../store_screenshots/store_fixture.dart';
import '../store_screenshots/store_stories.dart';
import 'accessibility.dart';
import 'fake_location.dart';
import 'fake_notifiers.dart';
import 'recording_map_host.dart';

/// Ein Bildschirm der App in einem bestimmten Zustand.
enum MainScreen {
  splash,
  login,
  signup,
  audioDialog,
  tutorial,
  cityIntro,
  cities,
  mapCollect,
  mapShowWay,
  mapNextPill,
  mapDaily,
  mapNudge,
  mapHunt,
  mapHuntHint,
  mapHuntDone,
  mapTour,
  mapRound,
  mapLocationQuestion,
  mapLocationSearching,
  story,
  puzzle,
  travelBook,
  bookCover,
  bookChapters,
  bookReader,
  huntSetup,
  huntPause,
  daily,
  dailyAnswered,
  kiosk,
  kioskGuest,
  kioskBuy,
  profile,
  medals,
  ranking,
  levels,
  imprint,
  creatorGuest,
  creatorAsking,
  creatorPlace,
  creatorWrite,
  creatorTitle,
  creatorPreview,
  creatorSent,
  myStories,
  myStory;

  bool get _isGuest =>
      this == splash ||
      this == login ||
      this == signup ||
      this == kioskGuest ||
      this == creatorGuest;

  bool get _hasHunt =>
      this == mapHunt ||
      this == mapHuntHint ||
      this == mapHuntDone ||
      this == huntPause;

  /// Wie weit der Entwurf im Creator ist.
  StoryStep? get _storyStep => switch (this) {
    creatorPlace => StoryStep.place,
    creatorWrite || creatorAsking => StoryStep.write,
    creatorTitle => StoryStep.title,
    creatorPreview || creatorSent => StoryStep.preview,
    _ => null,
  };

  /// Ob die Karte zu sehen ist, ohne etwas darüber.
  bool get isMap => name.startsWith('map');
}

/// Baut die App mit [screen] und lässt sie zur Ruhe kommen.
///
/// Bewegungen sind aus: es geht um den Zustand, nicht um den Weg dorthin. Wer
/// fertig ist, ruft [leaveMainScreen].
///
/// Mit [restored] startet die App so, wie Android sie nach dem Abräumen aus dem
/// Speicher wieder öffnet, und niemand geht irgendwohin (P121, E-697).
Future<ProviderContainer> showMainScreen(
  WidgetTester tester,
  MainScreen screen, {
  Size size = const Size(390, 844),
  double textScale = 1,
  TextSize textSize = TextSize.normal,
  AppLanguage language = AppLanguage.de,
  ThemeChoice theme = ThemeChoice.light,
  WayRoute? wayRoute,
  MapDailyInvite? Function(Ref ref)? dailyInvite,
  LocationService? location,
  TestRestorationData? restored,
  double systemBottom = 24,
}) async {
  holdPlatformViews(tester);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(top: 24, bottom: systemBottom)
    ..viewPadding = FakeViewPadding(top: 24, bottom: systemBottom);
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
      reduceMotion: true,
    );
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final ProjectingMapHost map = ProjectingMapHost(
    size,
    _placeOf(screen) ?? StoreStandpoint.oldTown,
  );
  final ProviderContainer container = ProviderContainer(
    retry: (_, _) => null,
    overrides: <Override>[
      ...storeOverrides(
        language: language,
        standpoint: StoreStandpoint.oldTown,
        location: location ?? _Standing(_placeOf(screen)),
        isGuest: screen._isGuest,
        kiosk: const _Kiosk(),
        hasLaunched: screen != MainScreen.splash,
      ),
      // P157: die Bildschirme von „Spielen“ werden weiter mitgeprüft.
      newFeaturesProvider.overrideWithValue(<NewFeature>{
        NewFeature.play,
        if (screen == MainScreen.mapTour) NewFeature.walkingTour,
      }),
      if (screen == MainScreen.mapTour) ...<Override>[
        ...toursOverrides(),
        tourClockProvider.overrideWithValue(() => storeNow),
      ],
      mapHostProvider.overrideWithValue(map),
      if (wayRoute != null)
        wayRouteProvider.overrideWithBuild((_, _) => wayRoute),
      // Die Figur ist sonst ein WebView.
      avatarFigureBuilderProvider.overrideWithValue(
        (_) => const Icon(Icons.person, size: 60),
      ),
      locationPermissionServiceProvider.overrideWithValue(
        FakeLocationPermissionService()
          ..access = screen == MainScreen.mapLocationQuestion
              ? DeviceLocationAccess.askable
              : DeviceLocationAccess.granted,
      ),
      textSizeStoreProvider.overrideWithValue(
        InMemoryTextSizeStore(size: textSize),
      ),
      themeChoiceStoreProvider.overrideWithValue(
        InMemoryThemeChoiceStore(choice: theme),
      ),
      huntRunProvider.overrideWith(
        () => SeededHuntRunNotifier(
          !screen._hasHunt
              ? null
              : screen == MainScreen.mapHuntDone
              ? _finishedHunt()
              : _hunt(),
        ),
      ),
      if (screen == MainScreen.mapRound) ...<Override>[
        ownRoundProvider.overrideWithValue(await _openRound()),
        groupRoundRunningProvider.overrideWithValue(true),
      ],
      creatorAccountProvider.overrideWithValue(
        screen._isGuest ? null : storeAccount,
      ),
      creatorUsernameProvider.overrideWithValue(
        const AsyncData<String?>('anna_9'),
      ),
      submissionRepositoryProvider.overrideWithValue(_submissions()),
      creatorDraftStoreProvider.overrideWithValue(_drafts(screen)),
      kioskNudgeOnMapProvider.overrideWithValue(screen == MainScreen.mapNudge),
      mapDailyInviteProvider.overrideWith(
        dailyInvite ??
            (Ref ref) =>
                screen == MainScreen.mapDaily ||
                    screen == MainScreen.mapLocationSearching
                ? _dailyInvite
                : null,
      ),
    ],
  );

  if (restored != null) {
    await tester.restoreFrom(restored);
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const FactApp()),
  );
  await _settle(tester);
  if (restored != null) {
    return container;
  }
  // Die Karte lebt, sobald sie ihre Kamera meldet.
  map.look(map.camera!);
  await _settle(tester);
  await _open(tester, container, screen, AppStrings.of(language));
  await _settle(tester);
  return container;
}

/// Räumt auf, damit kein Zeitgeber über das Ende des Tests lebt.
Future<void> leaveMainScreen(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  container.dispose();
  await tester.pump(const Duration(seconds: 11));
}

/// Was unten auf der Karte steht: Karte zum Ballon, Pille, Tour, Hinweis.
List<Rect> bottomCardRects(WidgetTester tester) => <Rect>[
  for (final Element element
      in find
          .byWidgetPredicate(
            (Widget widget) =>
                widget is FactTeaserCard ||
                widget is FactNextPill ||
                widget is MapDailyCard ||
                widget is KioskNudgeCard ||
                widget is HuntPill ||
                widget is OwnRoundPill ||
                widget is LocationPrimeCard,
          )
          .evaluate()
          .followedBy(
            // Der Rahmen dieser Karte ist so hoch wie der Bildschirm.
            find
                .descendant(
                  of: find.byType(TourWalkCard),
                  matching: find.byType(DecoratedBox),
                )
                .evaluate()
                .take(1),
          ))
    if (element.renderObject case final RenderBox box when !box.size.isEmpty)
      box.localToGlobal(Offset.zero) & box.size,
];

/// Die Schritte bis zum Zustand, den [screen] meint.
Future<void> _open(
  WidgetTester tester,
  ProviderContainer container,
  MainScreen screen,
  AppStrings strings,
) async {
  final router = container.read(appRouterProvider);
  BuildContext root() => router.routerDelegate.navigatorKey.currentContext!;
  Future<void> go(String location) async {
    router.go(location);
    await _settle(tester);
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.pump();
    // Oben links: was höher ist als seine Liste, hat keine sichtbare Mitte.
    final Rect rect = tester.getRect(finder.first);
    await tester.tapAt(
      rect.topLeft +
          Offset(math.min(24, rect.width / 2), math.min(24, rect.height / 2)),
    );
    await _settle(tester);
  }

  Future<void> openSection(AppSymbol icon) async {
    await go(const ProfileRoute().location);
    final Finder section = find.byWidgetPredicate(
      (Widget widget) => widget is ProfileSection && widget.icon == icon,
    );
    await Scrollable.ensureVisible(tester.element(section));
    await tester.pump();
    await tester.tap(
      find
          .descendant(of: section, matching: find.byType(GestureDetector))
          .first,
      warnIfMissed: false,
    );
    await _settle(tester);
    await Scrollable.ensureVisible(tester.element(section));
  }

  switch (screen) {
    case MainScreen.splash:
      return;
    case MainScreen.login:
      await go(const LoginRoute().location);
    case MainScreen.signup:
      await go(const SignupRoute().location);
    case MainScreen.audioDialog:
      unawaited(showAudioActivationDialog(root()));
    case MainScreen.tutorial:
      container.read(tutorialReplayProvider.notifier).request();
      await tester.pump(const Duration(seconds: 9));
    case MainScreen.cityIntro:
      unawaited(showCityIntro(root(), storeCity));
    case MainScreen.cities:
      unawaited(showCityOverviewSheet(root()));
    case MainScreen.mapCollect ||
        MainScreen.mapNextPill ||
        MainScreen.mapDaily ||
        MainScreen.mapNudge ||
        MainScreen.mapHunt ||
        MainScreen.mapHuntDone ||
        MainScreen.mapRound ||
        MainScreen.mapLocationQuestion ||
        MainScreen.mapLocationSearching:
      await tester.pump(const Duration(seconds: 5));
    case MainScreen.mapShowWay:
      await tester.pump(const Duration(seconds: 5));
      await tap(find.byType(FactNextPill));
    case MainScreen.mapHuntHint:
      await tap(find.byKey(HuntPill.rowKey));
    case MainScreen.mapTour:
      container.read(activeTourProvider.notifier)
        ..propose(
          TourPlan(
            start: TourStart(
              latitude: StoreStandpoint.oldTown.latitude,
              longitude: StoreStandpoint.oldTown.longitude,
              kind: TourStartKind.own,
            ),
            minutes: 90,
            stops: storeStories.take(4).toList(),
          ),
        )
        ..setOff();
    case MainScreen.story:
      await go(FactRoute(factId: puzzleFactId.value).location);
    case MainScreen.puzzle:
      await go(
        FactPuzzleRoute(
          factId: puzzleFactId.value,
          puzzleId: storePuzzleId,
        ).location,
      );
    case MainScreen.travelBook:
      await go(const CollectionRoute().location);
    case MainScreen.bookCover:
      await go(const CollectionRoute().location);
      await tap(find.byType(LibraryBookSpine));
    case MainScreen.bookChapters:
      await go(const CollectionRoute().location);
      await tap(find.byType(LibraryBookSpine));
      await tap(find.byKey(LibraryCoverView.chaptersKey));
    case MainScreen.bookReader:
      await go(const CollectionRoute().location);
      await tap(find.byType(LibraryBookSpine));
      await tap(find.byKey(LibraryCoverView.chaptersKey));
      await tap(
        find.byWidgetPredicate(
          (Widget widget) => widget.key.toString().contains('library-chapter-'),
        ),
      );
    case MainScreen.huntSetup || MainScreen.huntPause:
      await go(const ChallengesRoute().location);
    case MainScreen.daily:
      await go(const DailyRoute().location);
    case MainScreen.dailyAnswered:
      await go(const DailyRoute().location);
      await tap(find.byKey(DailyPage.choiceKey('yes')));
    case MainScreen.kiosk || MainScreen.kioskGuest:
      await go(const KioskRoute().location);
    case MainScreen.kioskBuy:
      await go(const KioskRoute().location);
      for (final Finder target in <Finder>[
        find.text(strings.text('kiosk.slot.head')),
        find.byKey(KioskPage.rowButtonKey('head', 'head_beanie')),
      ]) {
        await tester.scrollUntilVisible(
          target,
          120,
          scrollable: find
              .descendant(
                of: find.byType(KioskPage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tap(target);
      }
    case MainScreen.profile:
      await go(const ProfileRoute().location);
    case MainScreen.medals:
      await openSection(AppSymbols.medal);
    case MainScreen.ranking:
      await openSection(AppSymbols.trophy);
    case MainScreen.levels:
      unawaited(showLevelPathSheet(root()));
    case MainScreen.imprint:
      await go(const ImprintRoute().location);
    case MainScreen.creatorAsking:
      container
          .read(creatorEntryProvider.notifier)
          .set(const CreatorRevisionEntry('s2'));
      await go(const CreatorRoute().location);
    case MainScreen.creatorGuest ||
        MainScreen.creatorPlace ||
        MainScreen.creatorWrite ||
        MainScreen.creatorTitle ||
        MainScreen.creatorPreview:
      await go(const CreatorRoute().location);
    case MainScreen.creatorSent:
      await go(const CreatorRoute().location);
      await tap(find.byKey(CreatorPreview.sendKey));
      await tester.pump(const Duration(seconds: 3));
    case MainScreen.myStories:
      await go(const CollectionRoute().location);
      await tester.scrollUntilVisible(
        find.byType(MyStoriesSection),
        200,
        scrollable: find.byType(Scrollable).first,
      );
    case MainScreen.myStory:
      await go(const MyStoryRoute(submissionId: 's2').location);
  }
}

/// Lässt Abrufe zu Ende laufen, ohne auf Stillstand zu warten: auf der Karte
/// bewegt sich immer etwas.
Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Wo man steht, oder `null` ohne Ortung.
StoreStandpoint? _placeOf(MainScreen screen) => switch (screen) {
  MainScreen.mapLocationQuestion || MainScreen.mapLocationSearching => null,
  // Neben der Alten Pinakothek: nah genug zum Sammeln, zu weit, als dass die
  // App es von selbst täte.
  MainScreen.mapCollect ||
  MainScreen.mapHunt ||
  MainScreen.mapHuntHint => StoreStandpoint.pinakothek,
  _ => StoreStandpoint.oldTown,
};

final class _Standing implements LocationService {
  const _Standing(this.at);

  final StoreStandpoint? at;

  @override
  Stream<DevicePosition> positionUpdates() => switch (at) {
    null => const Stream<DevicePosition>.empty(),
    final StoreStandpoint at => Stream<DevicePosition>.value(
      DevicePosition(
        latitude: at.latitude,
        longitude: at.longitude,
        accuracyInMeters: 6,
        measuredAtUtc: storeNow,
      ),
    ),
  };
}

/// Eine Karte, die Orte auf den Bildschirm legt: Norden oben, die Kamera in der
/// Mitte.
class ProjectingMapHost extends RecordingMapHost {
  /// Erzeugt sie für einen Bildschirm von [size], mit [at] in der Mitte.
  ProjectingMapHost(this.size, StoreStandpoint at) {
    camera = MapCameraView(
      center: MapPosition(latitude: at.latitude, longitude: at.longitude),
      zoom: 17,
      bearing: 0,
      pitch: 0,
    );
  }

  /// Der Bildschirm.
  final Size size;

  MapPosition get _center => camera!.center;

  @override
  Future<List<MapScreenPoint?>> projectToScreen(
    List<MapPosition> positions,
  ) => Future<List<MapScreenPoint?>>.value(<MapScreenPoint?>[
    for (final MapPosition at in positions)
      MapScreenPoint(
        isInFrontOfCamera: true,
        xInScreenPixels:
            size.width / 2 + (at.longitude - _center.longitude) * 74000 / 0.6,
        yInScreenPixels:
            size.height / 2 - (at.latitude - _center.latitude) * 111000 / 0.6,
      ),
  ]);
}

const String _storyBody =
    'Im Hof hinter der Nummer 9 stand jahrelang ein Klavier. Jeden Abend hat '
    'jemand darauf gespielt, immer dasselbe Lied.';

InMemoryCreatorDraftStore _drafts(MainScreen screen) {
  final InMemoryCreatorDraftStore store = InMemoryCreatorDraftStore();
  if (screen._storyStep case final StoryStep step) {
    unawaited(
      store.write(
        storeAccount,
        StoryDraft(
          step: step,
          title: 'Das Klavier im Hof',
          body: _storyBody,
          categoryId: 'myth',
          source: 'Erzählt von meiner Nachbarin',
          place: StoryPlace(
            latitude: StoreStandpoint.oldTown.latitude,
            longitude: StoreStandpoint.oldTown.longitude,
            name: 'Klenzestraße',
          ),
        ).toJson(),
      ),
    );
  }
  return store;
}

FakeSubmissionRepository _submissions() {
  final FakeSubmissionRepository server = FakeSubmissionRepository()
    ..termsAnswer = const StoryTerms(canShowName: true, approvalCoins: 37)
    ..list = <MySubmission>[
      for (final (String id, SubmissionState state)
          in const <(String, SubmissionState)>[
            ('s1', SubmissionState.submitted),
            ('s2', SubmissionState.rejected),
            ('s3', SubmissionState.approved),
          ])
        MySubmission(
          id: id,
          state: state,
          title: 'Das Klavier im Hof',
          categoryId: 'myth',
          isReadable: true,
          createdAt: storeNow,
        ),
    ];
  server.stories['s2'] = const MyStory(
    id: 's2',
    state: SubmissionState.rejected,
    title: 'Das Klavier im Hof',
    body: _storyBody,
    languageCode: 'de',
    categoryId: 'myth',
    reviewNote: 'Wann war das ungefähr? Ein Jahrzehnt genügt.',
  );
  return server;
}

const String _hint =
    'Such den Platz, an dem früher die Händler ihre Waren verkauften. Dort '
    'steht ein Brunnen mit einer Figur.';

HuntRun _hunt() {
  final List<Fact> places = <Fact>[
    // Vor dem ersten steht man schon.
    storeStories.first,
    ...storeStories.skip(3).take(2),
  ];
  return HuntRun.start(
    HuntPlan(
      stops: <HuntStop>[
        for (final Fact place in places)
          HuntStop(
            fact: place.copyWith(
              stationHints: const <String>[_hint],
              stationHintByLanguage: const <String, String>{
                'en':
                    'Look for the square where traders used to sell their '
                    'goods. There is a fountain with a figure on it.',
              },
            ),
            puzzle: const FactPuzzle(
              id: 'p',
              question: 'Wie viele Löwen bewachen das Tor?',
              type: 'inschrift',
              difficulty: PuzzleDifficulty.leicht,
              confidence: 'curated',
            ),
          ),
      ],
      difficulty: PuzzleDifficulty.leicht,
      duration: HuntDuration.thirty,
    ),
    startedAt: storeNow,
  );
}

HuntRun _finishedHunt() {
  HuntRun run = _hunt();
  for (int stop = 0; stop < 3; stop++) {
    run = run.solveStop(stop, coins: 10, at: storeNow);
  }
  return run;
}

Future<CurrentRound> _openRound() async {
  final RallyGame game = RallyGame(InMemoryRallyWorld());
  final RallyPlayer host = (await game.running(2)).first;
  return CurrentRound(sync: RoundSync.live, snapshot: await host.look());
}

const MapDailyInvite _dailyInvite = MapDailyInvite(
  headline: 'Warum steht mitten in einem Park ein Turm aus China?',
  cityName: 'München',
);

/// Ein Kiosk mit allen Teilen; ein paar gehören dem Konto schon.
final class _Kiosk implements KioskRepository {
  const _Kiosk();

  static const int _coins = 2000;

  @override
  Future<KioskCatalog> catalog(String? account) async => account == null
      ? bundledGuestKioskCatalog
      : KioskCatalog(
          items: <KioskItem>[
            for (final KioskItem item in bundledGuestKioskCatalog.items)
              KioskItem(
                id: 'id-${item.key}',
                key: item.key,
                slot: item.slot,
                price: item.price,
                minLevel: item.minLevel,
                requiredCity: item.requiredCity,
                requiredStories: item.requiredStories,
                owned: item.key == 'shirt_forest' || item.key == 'shirt_navy',
              ),
          ],
          level: 3,
          coinBalance: _coins,
        );

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) async => throw const KioskUnreachable('main_screens');

  @override
  Future<KioskEquipment> equipment(String account) async =>
      const KioskEquipment(
        version: 1,
        itemsBySlot: <String, String>{'shirt': 'shirt_forest'},
        ownedKeys: <String>{'shirt_forest', 'shirt_navy'},
      );

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async => throw const KioskUnreachable('main_screens');

  @override
  Future<LevelRewards> levelRewards(String account) async =>
      const LevelRewards(xp: 60, level: 2, steps: <LevelReward>[]);
}
