/// Der Routenbaum als typisierte Routen (ADR-004).
///
/// Diese Datei ist die einzige Stelle im Projekt, an der ein Pfad als
/// Zeichenkette steht. `tool/check_architecture.dart` prüft das maschinell für
/// alles außerhalb von `lib/app/routing/`. Aufrufer navigieren über die
/// erzeugten Klassen, also `const ProfileRoute().go(context)`, nie über einen
/// Pfad.
///
/// ## Warum die Zweige so heißen
///
/// `/discover` (E20, hinter dem Schalter `discover`) kommt nicht aus der PWA
/// und liegt am Ende der Zweige, in der Leiste aber vorn.
///
/// Die Tabs stammen aus `02_Frontend/app/chrome.jsx:55-60`. Die PWA kennt
/// keine URLs, sie schaltet mit `setRoute(...)` (`app.jsx:476-490`) zwischen
/// Bildschirmen um. Die Pfade hier sind also neu und folgen den Domänennamen
/// aus `docs/architecture/domain-map.md`, nicht den internen PWA-Bezeichnern:
///
/// | Tab (chrome.jsx) | PWA-Bildschirm | Pfad hier | Besitzende Domäne |
/// |---|---|---|---|
/// | `modus` | `map` | `/map` | Discovery |
/// | `wallet` | `wallet` | `/collection` | Collection |
/// | `challenge` | `challenge` | `/challenges` | Challenges |
/// | `profil` | `profil` | `/profile` | Profile |
///
/// ## Reihenfolge
///
/// Die Reihenfolge der Zweige **muss** der Reihenfolge von `ShellTab` folgen.
/// `AppShell` bildet `StatefulNavigationShell.currentIndex` direkt auf
/// `ShellTab.values` ab und prüft die Länge per `assert`. Wer hier einen Zweig
/// einschiebt, muss `ShellTab` mitziehen.
///
/// ## Warum Splash, Anmeldung und Registrierung eigene Routen sind
///
/// Sie stehen **außerhalb** der [AppShellRoute]. Wären sie ein Zweig der Shell,
/// erschiene die Tab-Leiste darüber, und ein Tabwechsel wäre aus dem
/// Startbildschirm heraus möglich. Die PWA kennt in diesem Zustand keine Leiste
/// (`app.jsx:1040-1060` rendert sie erst für die vier Tab-Bildschirme).
///
/// Wer zwischen ihnen und der Karte umleitet, ist nicht die Seite, sondern die
/// Weiche in `route_guards.dart`.
///
/// ## Übergänge
///
/// Jede Unterseite nimmt [SwipeBackRoute] oder `sheetTransitionPage`, sonst
/// hat sie keinen Übergang und auf iOS kein Zurückwischen (`swipe_back.dart`).
/// Die Wurzeln der Reiter und der Startbildschirm bleiben ohne.
///
/// `/` bleibt frei.
library;

import 'dart:async';

import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/app/account/account_sign_out.dart';
import 'package:fact_app/app/account/sign_out_note.dart';
import 'package:fact_app/app/app_version.dart';
import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/app/city/city_intro_host.dart';
import 'package:fact_app/app/collection/library_links.dart';
import 'package:fact_app/app/comments/comments_composition.dart';
import 'package:fact_app/app/creator/creator_on_main_map.dart';
import 'package:fact_app/app/daily/daily_city_links.dart';
import 'package:fact_app/app/daily/map_daily_composition.dart';
import 'package:fact_app/app/discover/discover_composition.dart';
import 'package:fact_app/app/discover/discover_sheet_on_map.dart';
import 'package:fact_app/app/editorial/editorial_composition.dart';
import 'package:fact_app/app/kiosk/avatar_outfit_composition.dart';
import 'package:fact_app/app/kiosk/kiosk_nudge_composition.dart';
import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/app/moderation/story_photos.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_host.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/place_questions/place_questions_composition.dart';
import 'package:fact_app/app/profile/passport_values.dart';
import 'package:fact_app/app/puzzles/fact_puzzle_page.dart';
import 'package:fact_app/app/puzzles/hunt_puzzle_page.dart';
import 'package:fact_app/app/puzzles/hunt_stories.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/rally/rally_planner_screens.dart';
import 'package:fact_app/app/rally/rally_play_tab.dart';
import 'package:fact_app/app/rally/rally_screens.dart';
import 'package:fact_app/app/rally/round_pill_or.dart';
import 'package:fact_app/app/routing/fact_detail_composition.dart';
import 'package:fact_app/app/routing/new_feature_route.dart';
import 'package:fact_app/app/routing/sheet_transition_page.dart';
import 'package:fact_app/app/routing/swipe_back.dart';
import 'package:fact_app/app/shell/app_shell.dart';
import 'package:fact_app/app/shell/branch_cross_fade.dart';
import 'package:fact_app/app/shell/planning_mode.dart';
import 'package:fact_app/app/shell/reading_mode.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/app/shell/tab_overview_requests.dart';
import 'package:fact_app/app/tours/curated_tour.dart';
import 'package:fact_app/app/tours/hunt_or_tour.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/app/tours/tours_on_main_map.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/features/challenges/presentation/pages/challenges_page.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/presentation/pages/city_picture_credits_page.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/presentation/pages/comment_review_screen.dart';
import 'package:fact_app/features/comments/presentation/pages/my_comments_screen.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_reactions.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/pages/creator_page.dart';
import 'package:fact_app/features/creator/presentation/pages/my_story_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_photo.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_profile_hint.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/features/daily/presentation/daily_map_switch.dart';
import 'package:fact_app/features/daily/presentation/daily_page.dart';
import 'package:fact_app/features/daily/presentation/daily_today_row.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_page.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_topic_page.dart';
import 'package:fact_app/features/discover_home/presentation/pages/discover_tour_page.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_story_next.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/discovery/presentation/user_marker_cues.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/editorial/domain/open_story.dart';
import 'package:fact_app/features/editorial/presentation/pages/editorial_page.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_profile_card.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/pages/then_and_now_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_preview.dart';
import 'package:fact_app/features/facts/presentation/widgets/then_and_now_button.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/new_password_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/moderation/presentation/pages/blocked_people_page.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/profile/presentation/pages/imprint_page.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_passport.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:fact_app/features/progression/presentation/widgets/kiosk_nudge_card.dart';
import 'package:fact_app/features/progression/presentation/widgets/leaderboard_section.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_path_sheet.dart';
import 'package:fact_app/features/progression/presentation/widgets/medal_section.dart';
import 'package:fact_app/features/progression/presentation/widgets/ranking_visibility_switch.dart';
import 'package:fact_app/features/progression/presentation/widgets/showcase_card.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/fact_puzzle_section.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/features/settings/presentation/widgets/audio_activation_dialog.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_providers.dart';
import 'package:fact_app/map/presentation/avatar/user_marker_overlay.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/map/presentation/map_surface.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:flutter/material.dart' show MaterialPage, ScaffoldMessenger;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'app_routes.g.dart';

/// Der Rahmen um die vier Tabs.
///
/// `StatefulShellRoute` gibt jedem Zweig einen eigenen `Navigator`
/// (`architecture-overview.md` §11: "Bottom-navigation branches use
/// independent navigation stacks"). Ein Tabwechsel legt den Stapel des vorigen
/// Tabs nicht ab, sondern stellt ihn beim Zurückwechseln wieder her.
@TypedStatefulShellRoute<AppShellRoute>(
  branches: <TypedStatefulShellBranch<StatefulShellBranchData>>[
    TypedStatefulShellBranch<MapBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<MapRoute>(
          path: '/map',
          routes: <TypedRoute<RouteData>>[
            TypedGoRoute<FactRoute>(path: 'fact/:factId'),
          ],
        ),
      ],
    ),
    TypedStatefulShellBranch<CollectionBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<CollectionRoute>(path: '/collection'),
      ],
    ),
    TypedStatefulShellBranch<ChallengesBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<ChallengesRoute>(path: '/challenges'),
      ],
    ),
    TypedStatefulShellBranch<ProfileBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<ProfileRoute>(
          path: '/profile',
          routes: <TypedRoute<RouteData>>[
            TypedGoRoute<ImprintRoute>(path: 'imprint'),
            TypedGoRoute<CityPictureCreditsRoute>(path: 'image-credits'),
            TypedGoRoute<BlockedPeopleRoute>(path: 'blocked'),
            TypedGoRoute<MyCommentsRoute>(path: 'comments'),
            TypedGoRoute<CommentReviewRoute>(path: 'review'),
          ],
        ),
      ],
    ),
    TypedStatefulShellBranch<DiscoverBranch>(
      routes: <TypedRoute<RouteData>>[
        TypedGoRoute<DiscoverRoute>(
          path: '/discover',
          routes: <TypedRoute<RouteData>>[
            TypedGoRoute<DiscoverTourRoute>(path: 'tour/:id'),
            TypedGoRoute<DiscoverTopicRoute>(path: 'topic/:id'),
            TypedGoRoute<DiscoverDistrictRoute>(path: 'district/:id'),
            TypedGoRoute<DiscoverStoryRoute>(path: 'story/:factId'),
          ],
        ),
      ],
    ),
  ],
)
class AppShellRoute extends StatefulShellRouteData {
  /// Erzeugt den Shell-Zweig des Routenbaums.
  const AppShellRoute();

  /// P121, E-697: ohne ihn hat kein Tab einen Platz für seinen Stand.
  static const String $restorationScopeId = 'tabs';

  /// Baut die Shell und legt bei Bedarf das Tutorial darüber.
  ///
  /// Das Overlay gehört **über** die Shell und nicht in eine eigene Route: es
  /// zeigt in Schritt 5 und 7 auf Knöpfe der Tab-Leiste, und außerhalb der
  /// Shell wäre die Leiste nicht im Baum, ihre Anker also nicht angemeldet
  /// (E-25, E-26). Das ist dieselbe Kompositionsstelle, an der weiter unten
  /// schon `identity` und `settings` über [SplashRoute] zusammenfinden.
  ///
  /// [OnboardingHost] entscheidet selbst, ob überhaupt etwas entsteht; ist die
  /// Tour erledigt, gibt er die Shell unverändert zurück.
  @override
  Widget builder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) {
    return OnboardingHost(
      // P43: die Einladung zum Stadt-Intro liegt über der Karte und unter der
      // Tour. Die Akte ist eine Unterroute von `/map` und zählt nicht.
      child: CityIntroHost(
        mapIsShown: state.uri.path == const MapRoute().location,
        child: AppShell(navigationShell: navigationShell),
      ),
    );
  }

  /// Dieselbe Seite, die go_router um [builder] baut, mit einer festen Kennung.
  /// Seine eigene hängt am Objekt und ist nach jedem Start eine andere, dann
  /// fände kein Tab seinen Stand wieder (P121, E-697).
  @override
  Page<void> pageBuilder(
    BuildContext context,
    GoRouterState state,
    StatefulNavigationShell navigationShell,
  ) => MaterialPage<void>(
    key: state.pageKey,
    name: state.name ?? state.path,
    restorationId: 'shell',
    child: builder(context, state, navigationShell),
  );

  /// Der Behälter der Zweige: Überblenden statt `IndexedStack` (P32).
  ///
  /// `go_router_builder` liest diesen statischen Namen und reicht ihn an
  /// `StatefulShellRoute` weiter. Was der Behälter tut und warum, steht an
  /// [BranchCrossFade].
  static Widget $navigatorContainerBuilder(
    BuildContext context,
    StatefulNavigationShell navigationShell,
    List<Widget> children,
  ) => BranchCrossFade(
    currentIndex: navigationShell.currentIndex,
    children: children,
  );
}

/// Zweig "Karte", Wurzel `/map`.
class MapBranch extends StatefulShellBranchData {
  /// Erzeugt den Zweig.
  const MapBranch();
}

/// Zweig "Fakten", Wurzel `/collection`.
class CollectionBranch extends StatefulShellBranchData {
  /// Erzeugt den Zweig.
  const CollectionBranch();

  /// P121, E-697: hier merkt sich das Reisebuch die offene Seite. Die anderen
  /// Tabs haben nichts, was sie wieder aufschlagen müssten.
  static const String $restorationScopeId = 'book';
}

/// Zweig "Challenge", Wurzel `/challenges`.
class ChallengesBranch extends StatefulShellBranchData {
  /// Erzeugt den Zweig.
  const ChallengesBranch();
}

/// Zweig "Profil", Wurzel `/profile`.
class ProfileBranch extends StatefulShellBranchData {
  /// Erzeugt den Zweig.
  const ProfileBranch();
}

/// Zweig "Entdecken", Wurzel `/discover` (E20).
class DiscoverBranch extends StatefulShellBranchData {
  /// Erzeugt den Zweig.
  const DiscoverBranch();
}

/// „Entdecken“, hinter dem Schalter `discover`. Ohne ihn geht es zur Karte.
class DiscoverRoute extends GoRouteData with $DiscoverRoute {
  /// Erzeugt die Route.
  const DiscoverRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.discover);

  @override
  Widget build(BuildContext context, GoRouterState state) => _OverviewAware(
    tab: ShellTab.discover,
    builder: (int overviewRequests) => Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) {
        final City? city = ref.watch(currentCityProvider);
        final String language = ref.watch(appLanguageProvider).code;
        return DiscoverPage(
          overviewRequests: overviewRequests,
          citySlug: city?.slug,
          cityName: city?.nameIn(language),
          onOpenCities: () => unawaited(openCitiesFromDiscover(context, ref)),
          onOpen: (DiscoverTarget target) =>
              openDiscoverTarget(context, ref, target),
          pictureOf: discoverPictureOf,
          hasGames: ref.watch(playIsOnProvider),
          onRetry: () => retryDiscoverLive(ref),
          blockedNews: blockedDiscoverNews(ref.watch(newFeaturesProvider)),
        );
      },
    ),
  ).inColumn(maxWidth: PageColumn.tiles);
}

/// Zurück von einer Detailseite; ohne Stapel nach „Entdecken“.
void _closeDiscoverDetail(BuildContext context) =>
    context.canPop() ? context.pop() : const DiscoverRoute().go(context);

/// Eine Geschichte, `/discover/story/:factId` (P171). Dieselbe Seite wie
/// [FactRoute], aber im Zweig von „Entdecken“: so führt jedes Zurück dorthin,
/// wo man war, und nicht auf die Karte. Aus der Ferne steht auch hier nur der
/// erste Absatz, solange sie nicht gesammelt ist (`_canReadAll`).
class DiscoverStoryRoute extends GoRouteData with $DiscoverStoryRoute {
  /// Die Geschichte [factId].
  const DiscoverStoryRoute({required this.factId});

  /// `facts.id`, ein `int` aus demselben Grund wie bei [FactRoute].
  final int factId;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.discover);

  /// Kommt herein wie auf der Karte, siehe [SheetEntrance] (P123).
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      sheetTransitionPage(
        context: context,
        state: state,
        entrance: SheetEntrance.fact,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      _FactDetail(factId: factId, isFromDiscover: true);
}

/// Eine Tour, `/discover/tour/:id` (P168). Im Zweig von „Entdecken“, damit die
/// Leiste unten stehen bleibt.
class DiscoverTourRoute extends GoRouteData
    with $DiscoverTourRoute, SwipeBackRoute {
  /// Die Tour [id].
  const DiscoverTourRoute({required this.id});

  /// Die Kennung der Tour.
  final String id;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.discover);

  @override
  Widget build(BuildContext context, GoRouterState state) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) =>
        DiscoverTourPage(
          key: ValueKey<String>(id),
          id: id,
          onClose: () => _closeDiscoverDetail(context),
          onOpen: (DiscoverTarget target) =>
              openDiscoverTarget(context, ref, target),
          pictureOf: discoverPictureOf,
          hasGames: ref.watch(playIsOnProvider),
          startOf: curatedTourStartOf,
        ),
  ).inColumn(maxWidth: PageColumn.tiles);
}

/// Ein Thema, `/discover/topic/:id` (P168).
class DiscoverTopicRoute extends GoRouteData
    with $DiscoverTopicRoute, SwipeBackRoute {
  /// Das Thema [id].
  const DiscoverTopicRoute({required this.id});

  /// Die Kennung des Themas.
  final String id;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.discover);

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      _topicPage(id, isDistrict: false);
}

/// Ein Viertel, `/discover/district/:id` (P168).
class DiscoverDistrictRoute extends GoRouteData
    with $DiscoverDistrictRoute, SwipeBackRoute {
  /// Das Viertel [id].
  const DiscoverDistrictRoute({required this.id});

  /// Die Kennung des Viertels.
  final String id;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.discover);

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      _topicPage(id, isDistrict: true);
}

Widget _topicPage(String id, {required bool isDistrict}) => Consumer(
  builder: (BuildContext context, WidgetRef ref, Widget? child) =>
      DiscoverTopicPage(
        key: ValueKey<String>(id),
        id: id,
        isDistrict: isDistrict,
        onClose: () => _closeDiscoverDetail(context),
        onOpen: (DiscoverTarget target) =>
            openDiscoverTarget(context, ref, target),
        pictureOf: discoverPictureOf,
        hasGames: ref.watch(playIsOnProvider),
      ),
).inColumn(maxWidth: PageColumn.tiles);

/// Wurzelseite des Karten-Tabs.
class MapRoute extends GoRouteData with $MapRoute {
  /// Erzeugt die Route.
  const MapRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) {
        // `select` und nicht der ganze Zustand, aus demselben Grund wie bei
        // `FactRoute` weiter unten: ohne `select` baute dieser Adapter bei
        // jeder Ortung neu, obwohl nur `HuntPill` (über sein eigenes `watch`
        // auf `huntRunProvider`) überhaupt reagiert.
        final DevicePosition? fix = ref.watch(
          userLocationProvider.select((UserLocationState state) => state.fix),
        );
        final List<int> patchColors = ref.watch(avatarPatchColorsProvider);
        return MapPage(
          // Kompositions-Adapter auf App-Ebene, Regel 10 der
          // `dependency-rules.md`, dasselbe Muster wie `onAudioGuidePressed`
          // weiter unten.
          //
          // **Er ist hier nicht bequem, sondern notwendig:** Regel 18
          // verbietet jedem Feature den Import von `map/presentation/`, damit
          // die Kamera beim Karten-Host bleibt. `discovery` bekommt die
          // Kartenfläche deshalb hereingereicht und erfährt nicht, woraus sie
          // besteht. Ein Feature, das diese Zeile bei sich nachbaut, bricht
          // den Architektur-Check.
          mapSurface: MapSurface(initialCamera: MapPage.placeholderCamera),
          isPlanning: ref.watch(planningModeProvider),
          // Schritt 18, und derselbe Kompositions-Grund wie eine Zeile
          // darüber: die Figur liegt wegen Regel 19 in
          // `map/presentation/avatar/`, und Regel 18 lässt `discovery` von
          // dort nur `map/domain/` sehen. Die Ortung, die schon für
          // `HuntPill` gelesen wird, geht hier ein zweites Mal hinein.
          //
          // Ein Bauplan (P30): Blickrichtung, Jubel und Tipp kommen vom
          // Kartenbildschirm (`user_marker_cues.dart`), und nur dieser Adapter
          // kennt beide Seiten.
          userMarker: (UserMarkerCues cues) => UserMarkerOverlay(
            position: fix == null
                ? null
                : MapPosition(latitude: fix.latitude, longitude: fix.longitude),
            headingDegrees: cues.headingDegrees,
            cheers: cues.cheers,
            onTap: cues.onTap,
            tapLabel: cues.tapLabel,
            // P31: die Stadt-Aufnäher rechnet `collection` aus dem Regal, die
            // Figur bekommt nur die Farben. Dieselbe Kompositions-Regel wie
            // bei der Position: `map/presentation/` sieht kein Feature.
            patchColors: patchColors,
            // P33: die Figur ist Ziel von Tutorial-Schritt 1. Die Kennung
            // gehört `discovery`, die Figur `map`; nur hier sieht man beide.
            anchorId: DiscoveryAnchors.userMarker,
          ),
          // Derselbe Kompositions-Grund wie bei `mapSurface`, nur für Regel 8
          // statt Regel 18: `challenges/presentation` ist für `discovery`
          // unerreichbar. `HuntPill` bekommt die Nutzerposition hier
          // hereingereicht, siehe seinen Kopfkommentar.
          // P126: in einer Runde mit Freunden ruht die Jagd, und an ihrer
          // Stelle führt eine Pille zur Runde.
          // P157: ohne „Spielen“ steht hier nichts.
          huntOverlay: ref.watch(playIsOnProvider)
              ? RoundPillOr(
                  onOpen: () =>
                      unawaited(const RallyRoundRoute().push<void>(context)),
                  otherwise: HuntPill(
                    userPosition: fix == null
                        ? null
                        : MapPosition(
                            latitude: fix.latitude,
                            longitude: fix.longitude,
                          ),
                    // P21: das Rätsel der Station und das Ergebnis im Reiter.
                    onOpenPuzzle: (int stopIndex) => unawaited(
                      HuntPuzzleRoute(stopIndex: stopIndex).push<void>(context),
                    ),
                    onShowResult: () => const ChallengesRoute().go(context),
                  ),
                )
              : null,
          // P125: der Rundgang, derselbe Grund. Ohne Schalter gibt es ihn
          // nicht, siehe `tours_composition.dart`.
          tourPin: const TourPinOnMainMap(),
          tourOverlay: const ToursOnMainMap(),
          // P173: „Entdecken“ als Blatt, derselbe Grund.
          discoverSheet:
              ref.watch(newFeaturesProvider).isOn(NewFeature.discover)
              ? const DiscoverSheetOnMap()
              : null,
          // P107: der Creator auf der Karte, derselbe Grund.
          ownStories: OwnStoriesOnMainMap(
            onOpen: (String id) =>
                unawaited(MyStoryRoute(submissionId: id).push<void>(context)),
          ),
          storyPrompt: StoryPromptOnMainMap(
            onOpen: (CreatorSpotEntry entry) => unawaited(
              openCreatorWith(
                entry,
                entries: ref.read(creatorEntryProvider.notifier),
                push: () => const CreatorRoute().push<void>(context),
              ),
            ),
          ),
          // P131e: einmal der Hinweis auf den Kiosk, `app.jsx:1937`.
          nudge: ref.watch(kioskNudgeOnMapProvider)
              ? KioskNudgeCard(
                  onOpenKiosk: () =>
                      unawaited(const KioskRoute().push<void>(context)),
                )
              : null,
          // P35: „Alle Level ansehen“ in der Level-Blase. Das Blatt gehört
          // `progression`, die Blase `discovery`; Regel 8 lässt nur diesen
          // Adapter beide sehen.
          // P44b: „Zum Kiosk“ unten im Blatt, derselbe Grund.
          onShowLevelPath: () => unawaited(
            showLevelPathSheet(
              context,
              onOpenKiosk: () =>
                  unawaited(const KioskRoute().push<void>(context)),
            ),
          ),
          // P44b: „Zum Kiosk“ in der Münz-Blase.
          onOpenKiosk: () => unawaited(const KioskRoute().push<void>(context)),
          onCreateAccount: () => unawaited(
            const SignupRoute(returnToOrigin: true).push<void>(context),
          ),
          // P42: das Städte-Blatt an der Stadt-Pille, derselbe Grund.
          onShowCities: () => unawaited(openCityOverview(context, ref)),
          // P54: Kreis und Karte unten öffnen `/daily`, das Kreuz merkt den
          // Tag. Beides gehört `daily`, derselbe Kompositions-Grund.
          onOpenDaily: () => unawaited(const DailyRoute().push<void>(context)),
          // P18: die Fakt-Seite nach dem Sammeln. `discovery` kennt die
          // Routen der App nicht und reicht nur die Kennung heraus.
          onOpenFact: (int factId) {
            if (!openHuntStation(context, ref, factId)) {
              FactRoute(factId: factId).go(context);
            }
          },
          onHideDailyToday: () => hideDailyToday(ref),
        );
      },
    );
  }
}

/// Die Fakt-Akte, `/map/fact/:factId`.
///
/// ## Diese Route bekommt hier keinen Einstieg, und das ist Absicht
///
/// **Die Akte darf niemals ohne räumliche Nähe erreichbar sein.**
/// `screen-map.jsx:2137-2142` hält den Fix wörtlich fest: „ohne GPS NIE die
/// Fakt-Detail-Seite direkt öffnen. Sonst könnte man durch Antippen aus
/// 1000 km Entfernung einen Fakt lesen — was die Vor-Ort-Mechanik komplett
/// aushebelt. Vorher gab es einen `!dist || dist <= 50` Escape-Hatch, der
/// genau dieses Loch geoeffnet hat (Italien-User bekam Muenchen-Fakt voll
/// angezeigt)."
///
/// Ein Ballon-Tipp führt deshalb **nicht** unmittelbar hierher: innerhalb von
/// 150 Metern löst er das Sammeln aus, außerhalb zeigt er nur eine
/// Mini-Kachel (`:2129-2145`). Der Weg in die Akte führt über das Sammeln,
/// und ist der Fakt schon gesammelt, vor Ort direkt hierher (P101).
///
/// **Es gibt genau einen Einstieg, und er trägt die Bedingung.**
/// `_MapPageState._onOpenFact` in
/// `features/discovery/presentation/pages/map_page.dart` navigiert hierher,
/// und zwar 1400 Millisekunden nach einem Tipp, der `decideFactTap` passiert
/// hat, bei einem schon gesammelten Fakt sofort: also nur mit Ortung und nur
/// innerhalb des Sammelradius. Der Test
/// „genau ein Einstieg im Bestand, und er liegt hinter der
/// Näherungsbedingung" in `test/app/routing/app_routes_test.dart` nagelt
/// beides fest. Wer einen **zweiten** legt, muss die Bedingung mitbringen;
/// ohne sie ist die Vor-Ort-Mechanik der ganzen App umgangen.
///
/// ## Warum unterhalb von `/map` und nicht daneben
///
/// Damit `context.pop()` auf der Karte landet und go_router beim Direktaufruf
/// den Stapel darunter selbst aufbaut. Eine Route neben der Shell hätte weder
/// das eine noch das andere, und die Tab-Leiste fehlte: die Quelle zeigt sie
/// auf diesem Bildschirm (`screen-fact.jsx:686`).
///
/// ## Der Kompositions-Adapter
///
/// Die Nutzerposition gehört `discovery`, die Akte gehört `facts`, und Regel 8
/// der `dependency-rules.md` verbietet dem einen Feature das `presentation/`
/// des anderen. Regel 10 erlaubt dafür „an app-level composition adapter", und
/// das ist diese Zeile, genau wie `mapSurface` oben und `onAudioGuidePressed`
/// weiter unten. Er reicht auch (P38) die Lage zum Fakt (`decideFactTap`
/// der Karte), den Lohn und die Buchung hinein, siehe
/// `fact_detail_composition.dart`. Gesammelt wird dabei nur vor Ort; die
/// Bedingung des Einstiegs oben bleibt unberührt.
class FactRoute extends GoRouteData with $FactRoute {
  /// Erzeugt die Route zum Fakt [factId].
  const FactRoute({required this.factId});

  /// Der Pfadabschnitt `:factId`, also `facts.id`.
  ///
  /// Ein `int` und kein `FactId`: `go_router_builder` kann nur die Typen der
  /// Standardbibliothek aus einem Pfad lesen. Die Umwandlung passiert eine
  /// Zeile tiefer und nirgendwo sonst.
  final int factId;

  /// Kommt herein wie in der PWA, siehe [SheetEntrance] (P123).
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      sheetTransitionPage(
        context: context,
        state: state,
        entrance: SheetEntrance.fact,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      _FactDetail(factId: factId);
}

/// Setzt die Fakt-Akte zusammen, für [FactRoute], [DiscoverStoryRoute] und
/// [HuntStoryRoute].
class _FactDetail extends StatelessWidget {
  const _FactDetail({
    required this.factId,
    this.isOverHunt = false,
    this.isFromDiscover = false,
  });

  final int factId;

  /// Über der Schnitzeljagd geöffnet.
  final bool isOverHunt;

  /// Aus „Entdecken“: ohne Karte darunter, und am Ende steht „Weiter“.
  final bool isFromDiscover;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) {
        // `select` und nicht der ganze Zustand: `UserLocationState` hat
        // bewusst keine Wertgleichheit, damit zwei Ortungen an derselben
        // Stelle zwei Ereignisse bleiben. Ohne `select` baute diese Seite
        // bei jeder Ortung neu, auch wenn sich nichts bewegt hat.
        final DevicePosition? fix = ref.watch(
          userLocationProvider.select((UserLocationState state) => state.fix),
        );
        // P38: die Lage zum Fakt nach der Regel der Karte. Ohne Koordinate
        // gibt es nichts zu messen, das zählt wie ohne Ortung.
        final FactCoordinates? at = ref.watch(
          factByIdProvider(
            FactId(factId),
          ).select((AsyncValue<Fact?> fact) => fact.value?.coordinates),
        );
        final FactTapDecision decision = decideFactTap(
          user: fix == null || at == null ? null : mapPositionOf(fix),
          accuracyInMeters: fix?.accuracyInMeters,
          speedInMetersPerSecond: fix?.speedInMetersPerSecond,
          fact: MapPosition(
            latitude: at?.latitude ?? 0,
            longitude: at?.longitude ?? 0,
          ),
        );
        // P104: nach einem Wechsel ist die eigene Geschichte eine fremde.
        final String? account = ref.watch(collectedFactsAccountProvider);
        final bool hasComments = ref.watch(commentsAreOnProvider);
        final AppStrings strings = ref.watch(appStringsProvider);
        // P170: in einer fertigen Tour bleibt der Halt zu, bis man da ist.
        final TourSeal seal = tourSealOf(
          ref,
          factId: factId,
          isOnSite: factCollectGateOf(decision).onSite,
        );
        return FactPage(
          factId: FactId(factId),
          userPosition: fix,
          collectGate: factCollectGateOf(decision),
          // Der ganze Text aus jeder Entfernung, hinter dem Schalter
          // `read-anywhere`. Am Sammeln ändert er nichts.
          readableAnywhere:
              seal.isReadByChoice ||
              ref.watch(newFeaturesProvider).contains(NewFeature.readAnywhere),
          isSealed: seal.isSealed,
          onReadAnyway: seal.readAnyway,
          onWalkThere: isFromDiscover && at != null
              ? () => _walkToStory(context, ref, factId, at)
              : null,
          next: isFromDiscover
              ? DiscoverStoryNext(
                  factId: factId,
                  hasGames: ref.watch(playIsOnProvider),
                  onOpen: (DiscoverTarget target) =>
                      openDiscoverTarget(context, ref, target),
                )
              : null,
          collectReward: factDetailCollectReward,
          // P117, E-336: gefragt wird nur, wenn der Knopf dasteht und das
          // Konto überhaupt Coins bekäme.
          collectWithoutCoins:
              decision.collects &&
              account != null &&
              !ref.watch(collectedFactsProvider).contains(FactId(factId)) &&
              !ref.watch(serverReachableProvider),
          // Dieselbe Buchung wie auf der Karte, mit der Ortung, auf der die
          // Lage beruht. Nur bei `collectable` erreichbar.
          onCollect: () => bookFactCollect(
            ref,
            factId: factId,
            fix: fix,
            messenger: ScaffoldMessenger.maybeOf(context),
            // P129b, P130: jetzt darf man hier auch schreiben und fragen.
            onConfirmed: (_) {
              if (context.mounted) {
                ref.read(commentReloadsProvider.notifier).request();
                ref.read(placeQuestionReloadsProvider.notifier).request();
              }
            },
          ),
          // P21: die Rätsel zum Fakt. Die Akte zeigt sie erst, wenn er
          // gesammelt ist, der Zugang bleibt also hinter dem Besuch vor Ort.
          // Unterwegs auf einem Rundgang gibt es keine (R6-1), danach wieder.
          // Über der Jagd auch nicht, dort führt der Weg zur nächsten Station.
          // P157: ohne „Spielen“ gar keine.
          puzzles:
              !ref.watch(playIsOnProvider) ||
                  isOverHunt ||
                  ref.watch(tourIsWalkingProvider)
              ? null
              : FactPuzzleSection(
                  factId: factId,
                  onOpen: (Puzzle puzzle, {required int number}) => unawaited(
                    FactPuzzleRoute(
                      factId: factId,
                      puzzleId: puzzle.id,
                      number: number,
                    ).push<void>(context),
                  ),
                ),
          tourNote: tourNoteFor(ref, factId),
          // J172: der Kopf einer Geschichte ohne eigenes Bild.
          cityPicture: (Fact fact) => factCityPictureOf(fact, strings),
          // P127: auf einem Nutzerfoto das Fähnchen, auf dem eigenen „Foto
          // entfernen“.
          photoReport: (Fact fact, String photoId) => storyPhotoAction(
            fact,
            photoId,
            account: account,
            onSignIn: () => unawaited(
              const LoginRoute(returnToOrigin: true).push<void>(context),
            ),
          ),
          // F2: ohne den Schalter gibt es weder Knopf noch Frage.
          thenAndNow:
              ref.watch(newFeaturesProvider).contains(NewFeature.thenAndNow)
              ? ThenAndNowButton(
                  factId: FactId(factId),
                  onOpen: () => unawaited(
                    ThenAndNowRoute(factId: factId).push<void>(context),
                  ),
                )
              : null,
          // P130: Fragen an die KI, hinter dem Schalter `ai-guide`.
          placeQuestions: ref.watch(placeQuestionsAreOnProvider)
              ? (Fact fact) => placeQuestionsOf(
                  factId: factId,
                  accent: FactCategory.ofId(fact.categoryId).color,
                  onSignIn: () => unawaited(
                    const LoginRoute(returnToOrigin: true).push<void>(context),
                  ),
                  onOpenKiosk: () =>
                      unawaited(const KioskRoute().push<void>(context)),
                )
              : null,
          // P129: Herz und Kommentare, hinter dem Schalter `comments`.
          reactions: hasComments
              ? (Fact fact, VoidCallback onJump) =>
                    CommentReactions(factId: factId, onJump: onJump)
              : null,
          conversation: hasComments
              ? (Fact fact) => commentConversation(
                  context,
                  ref,
                  factId: factId,
                  categoryId: fact.categoryId,
                  onSignIn: () => unawaited(
                    const LoginRoute(returnToOrigin: true).push<void>(context),
                  ),
                )
              : null,
          // P84: Melden und Blockieren gehören `moderation`.
          moderation: (Fact fact) => storyModerationActions(
            context,
            ref,
            fact,
            account: account,
            onSignIn: () => unawaited(
              const LoginRoute(returnToOrigin: true).push<void>(context),
            ),
          ),
        );
      },
    );
  }
}

/// „Hinlaufen“ aus „Entdecken“: auf die Karte und zum Ort der Geschichte.
void _walkToStory(
  BuildContext context,
  WidgetRef ref,
  int factId,
  FactCoordinates at,
) {
  final MapFlightRequestNotifier flights = ref.read(
    mapFlightRequestProvider.notifier,
  );
  flights.toFact(
    factId: '$factId',
    position: MapPosition(latitude: at.latitude, longitude: at.longitude),
  );
  const MapRoute().go(context);
}

/// P24: die freigeschalteten Städte als Filter der Rangliste, mit Namen in
/// der Sprache der App. Solange die Liste lädt oder fehlt, gibt es nur
/// „Global“.
List<RankingCity> _rankingCities(WidgetRef ref) {
  final String language = ref.watch(appLanguageProvider).code;
  return <RankingCity>[
    for (final City city in ref.watch(citiesProvider).value ?? const <City>[])
      RankingCity(id: city.id, name: city.nameIn(language)),
  ];
}

/// Wurzelseite des Fakten-Tabs.
class CollectionRoute extends GoRouteData with $CollectionRoute {
  /// Erzeugt die Route.
  const CollectionRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      const _OverviewAware(
        tab: ShellTab.collection,
        builder: _collection,
      ).inColumn(maxWidth: PageColumn.tiles);

  /// P10: der eigene Platz gehört `progression`, der Weg ins Profil der App.
  static Widget _collection(int overviewRequests) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) {
      // P63: Städte für Lücke, Intro und „Schon gelesen“. Solange sie laden,
      // fehlen Intro und Liste, der Weg zur Karte bleibt.
      final List<City> cities =
          ref.watch(citiesProvider).value ?? const <City>[];
      void showMap() => const MapRoute().go(context);
      final String? account = ref.watch(collectedFactsAccountProvider);
      final AppStrings strings = ref.watch(appStringsProvider);
      final Map<String, int> news = ref.watch(storyNewsProvider);
      return CollectionPage(
        overviewRequests: overviewRequests,
        // P123: ihr Buch steht im Regal, solange nichts gesammelt ist.
        currentCityKey: switch (ref.watch(currentCityProvider)) {
          final City city => libraryCityKeyOfName(city.slug),
          null => null,
        },
        onReadingChanged: ref.read(readingModeProvider.notifier).report,
        ownRank: ref.watch(ownRankProvider),
        onOpenRanking: () => const ProfileRoute().go(context),
        onOpenUncollected: (Fact fact) => _openSaved(context, ref, fact),
        todaySlot: DailyTodayRow(
          onOpen: () => unawaited(const DailyRoute().push<void>(context)),
        ),
        // P23: die Medaillen gehören `progression` (Regel 8).
        medalsEarned: ref.watch(earnedMedalCountProvider),
        medalSlot: const MedalSection(),
        // P66: „Meine Geschichten“ gehört `creator` (Regel 8).
        myStoriesSlot: MyStoriesSection(
          newsOf: (String id) => switch (news[id]) {
            final int count => strings.plural('comments.news', count),
            null => null,
          },
          onOpen: (String id) =>
              unawaited(MyStoryRoute(submissionId: id).push<void>(context)),
          onRevise: (String id) => unawaited(
            openCreatorWith(
              CreatorRevisionEntry(id),
              entries: ref.read(creatorEntryProvider.notifier),
              push: () => const CreatorRoute().push<void>(context),
            ),
          ),
          onContinue: (String id) => unawaited(
            openCreatorWith(
              CreatorContinueEntry(id),
              entries: ref.read(creatorEntryProvider.notifier),
              push: () => const CreatorRoute().push<void>(context),
            ),
          ),
        ),
        // P62: der Stempel am Buchdeckel, Kennungen wie die Bände.
        sealedCities: <String>{
          for (final String slug
              in ref.watch(ownMedalFlairProvider).sealedCitySlugs)
            libraryCityKeyOfName(slug),
        },
        onFindOnMap: (String key) =>
            findVolumeOnMap(ref, cities, key, showMap: showMap),
        introCities: libraryIntroKeys(cities),
        onReplayIntro: (String key) =>
            replayVolumeIntro(context, ref, cities, key, showMap: showMap),
        readSlotFor: (String key) => libraryReadSlot(cities, key),
        // P130: dieselben Ortsfragen wie in der Akte.
        placeQuestions: ref.watch(placeQuestionsAreOnProvider)
            ? (Fact fact, Color accent) => placeQuestionsOf(
                factId: fact.id.value,
                accent: accent,
                onSignIn: () => unawaited(
                  const LoginRoute(returnToOrigin: true).push<void>(context),
                ),
                onOpenKiosk: () =>
                    unawaited(const KioskRoute().push<void>(context)),
              )
            : null,
        // P97: dieselben Knöpfe wie in der Akte, auch im Leser.
        moderation: (Fact fact) => readerStoryModerationActions(
          ref,
          fact,
          account: account,
          onSignIn: () => unawaited(
            const LoginRoute(returnToOrigin: true).push<void>(context),
          ),
        ),
      );
    },
  );

  /// Öffnet die Akte und schickt die Karte darunter zum Fakt (J40).
  ///
  /// Derselbe Flugwunsch wie nach dem Stadt-Intro. Er stellt die Kamera frei,
  /// sie bleibt also dort, bis jemand schiebt oder den Standort-Knopf tippt.
  static void _openSaved(BuildContext context, WidgetRef ref, Fact fact) {
    final FactCoordinates? at = fact.coordinates;
    if (at != null) {
      ref
          .read(mapFlightRequestProvider.notifier)
          .toFact(
            factId: '${fact.id.value}',
            position: MapPosition(
              latitude: at.latitude,
              longitude: at.longitude,
            ),
          );
    }
    FactRoute(factId: fact.id.value).go(context);
  }
}

/// Wurzelseite des Challenge-Tabs.
class ChallengesRoute extends GoRouteData with $ChallengesRoute {
  /// Erzeugt die Route.
  const ChallengesRoute();

  /// P157: der Zweig bleibt im Baum, damit die Nummern der übrigen Reiter
  /// stehen. Ohne „Spielen“ führt er auf die Karte.
  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.play);

  @override
  Widget build(BuildContext context, GoRouterState state) => _OverviewAware(
    tab: ShellTab.challenges,
    // P18: der Weg zur Karte kommt von hier, `challenges` kennt die Routen
    // der App nicht.
    // P126: davor steht mit dem Schalter `rally` die Frage „Alleine oder mit
    // Freunden?“.
    builder: (int overviewRequests) => RallyPlayTab(
      overviewRequests: overviewRequests,
      onOpenRound: () => unawaited(const RallyRoundRoute().push<void>(context)),
      onNewRound: () => unawaited(const RallyNewRoute().push<void>(context)),
      onJoinRound: () => unawaited(const RallyJoinRoute().push<void>(context)),
      onPlanRound: ({required bool hasPlans}) => unawaited(
        hasPlans
            ? const RallyPlansRoute().push<void>(context)
            : const RallyPlannerRoute(
                id: RallyPlannerRoute.fresh,
              ).push<void>(context),
      ),
      onOpenAppointment: (RoundId round) =>
          unawaited(RallyMeetRoute(id: round.value).push<void>(context)),
      hunt: (VoidCallback? onBackToStart) => Consumer(
        builder: (BuildContext context, WidgetRef ref, _) => ChallengesPage(
          overviewRequests: overviewRequests,
          mayStart: () => mayStartHunt(context, ref),
          onBackToMap: () => const MapRoute().go(context),
          onOpenStory: (int factId) =>
              unawaited(HuntStoryRoute(factId: factId).push<void>(context)),
          onBackToStart: onBackToStart,
        ),
      ),
    ),
  ).inColumn(maxWidth: PageColumn.tiles);
}

/// Reicht den Zähler „aktiver Tab erneut angetippt“ an die Wurzelseite (P32).
///
/// Kompositions-Adapter auf App-Ebene wie die übrigen in dieser Datei: die
/// Seite bekommt eine Zahl und kennt `app/shell/` nicht. `select` auf den
/// eigenen Tab, damit ein Tipp auf einen anderen Tab diese Seite nicht neu
/// baut. Siehe `tab_overview_requests.dart`.
class _OverviewAware extends ConsumerWidget {
  const _OverviewAware({required this.tab, required this.builder});

  final ShellTab tab;
  final Widget Function(int overviewRequests) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) => builder(
    ref.watch(
      tabOverviewRequestsProvider.select(
        (TabOverviewRequests requests) => requests.of(tab),
      ),
    ),
  );
}

/// Wurzelseite des Profil-Tabs.
class ProfileRoute extends GoRouteData with $ProfileRoute {
  /// Erzeugt die Route.
  const ProfileRoute();

  /// Kompositions-Adapter wie bei `MapRoute`: die Sitzung gehört `identity`,
  /// das Tutorial der App, und `profile` darf beides nicht importieren
  /// (Regel 8). Die Seite bekommt nur, was sie zeigt und meldet.
  @override
  Widget build(BuildContext context, GoRouterState state) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) =>
        ProfilePage(
          isSignedIn: ref.watch(
            authSessionProvider.select(
              (AuthSession session) => session.isSignedIn,
            ),
          ),
          isSigningOut: ref.watch(accountSignOutProvider),
          // P10: die Rangliste gehört `progression` (Regel 8), die Städte
          // für ihre Filter kommen aus `city` (P24).
          ranking: LeaderboardSection(
            cities: _rankingCities(ref),
            // P84: Melden und Blockieren auf fremden Karten.
            playerActions: (BuildContext sheet, RankedPlayer player) =>
                playerModerationActions(
                  sheet,
                  ref,
                  player,
                  onSignIn: () => unawaited(
                    const LoginRoute(returnToOrigin: true).push<void>(context),
                  ),
                ),
          ),
          medals: const MedalSection(showHeading: false, showShowcase: true),
          rankingVisibility: const RankingVisibilitySwitch(),
          // P54: der Schalter gehört `daily` (Regel 8).
          dailyOnMap: const DailyMapSwitch(),
          // P130: der Widerruf der Einwilligung, hinter `ai-guide`.
          placeConsent: placeConsentSwitchOf(ref),
          // P66: der Einstieg gehört `creator`.
          creatorHint: CreatorProfileHint(
            onOpen: () => unawaited(const CreatorRoute().push<void>(context)),
          ),
          // P141: der Eintrag gehört `editorial` und bleibt ohne Rolle leer.
          editorial: EditorialProfileCard(
            onOpen: () => unawaited(const EditorialRoute().push<void>(context)),
          ),
          // P60, P123: Name, Zahlen, Level und Serie für den Kopf.
          passport: _passportFacts(ref),
          shirt: wornShirt(ref),
          // P123: „Alle Level“ im Pass, dasselbe Blatt wie an der Karte.
          onOpenLevels: () => unawaited(
            showLevelPathSheet(
              context,
              onOpenKiosk: () =>
                  unawaited(const KioskRoute().push<void>(context)),
            ),
          ),
          onSignIn: () => unawaited(
            const LoginRoute(returnToOrigin: true).push<void>(context),
          ),
          onCreateAccount: () => unawaited(
            const SignupRoute(returnToOrigin: true).push<void>(context),
          ),
          onSignOut: () => reportDetached(
            ref.read(accountSignOutProvider.notifier).signOut(),
            origin: 'app.account.sign_out',
          ),
          signOutNote: ref.watch(signOutNoteProvider),
          // P73, P79: solange der Server Konten nicht selbst löschen kann,
          // beantragt man es per E-Mail. Der Schalter steht an einer Stelle.
          inAppDeletion: ref.watch(inAppAccountDeletionProvider),
          onDeleteAccount: (AccountDeletionConsent consent) => reportDetached(
            ref
                .read(accountDeletionProvider.notifier)
                .delete(removeStories: consent.removeStories),
            origin: 'app.account.delete',
          ),
          onConfirmPassword: (String password) => ref
              .read(accountDeletionProvider.notifier)
              .confirmPassword(password),
          onForgotPassword: () =>
              ref.read(accountDeletionProvider.notifier).requestPasswordReset(),
          onReplayTutorial: () {
            ref.read(tutorialReplayProvider.notifier).request();
            const MapRoute().go(context);
          },
          // P44b: der Kiosk gehört `progression` (Regel 8).
          onOpenKiosk: () => unawaited(const KioskRoute().push<void>(context)),
          // P83: Impressum in der App, Version für Hilfe und Lizenzseite.
          onOpenImprint: () =>
              unawaited(const ImprintRoute().push<void>(context)),
          // P95: die Stadtbilder gehören `city` (Regel 8).
          onOpenImageCredits: () =>
              unawaited(const CityPictureCreditsRoute().push<void>(context)),
          // P98: die Blocks gehören `moderation` (Regel 8).
          onOpenBlocked: () =>
              unawaited(const BlockedPeopleRoute().push<void>(context)),
          // P129d: nur, wenn es eigene gibt.
          onOpenComments: hasMyComments(ref)
              ? () => unawaited(const MyCommentsRoute().push<void>(context))
              : null,
          appVersion: appVersionLabel,
        ),
  ).inColumn(maxWidth: PageColumn.tiles);
}

/// Das Impressum, `/profile/imprint` (P83).
///
/// Im Zweig des Profils und nicht als Vollbild wie der Kiosk: es ist eine
/// Leseseite, und die Tab-Leiste darf bleiben. Die PWA hat keine (E-249).
class ImprintRoute extends GoRouteData with $ImprintRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const ImprintRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => ImprintPage(
    onClose: () =>
        context.canPop() ? context.pop() : const ProfileRoute().go(context),
  ).inColumn();
}

/// Alle Bildnachweise der Stadt-Intros, `/profile/image-credits` (P95). Im
/// Zweig des Profils wie das Impressum.
class CityPictureCreditsRoute extends GoRouteData
    with $CityPictureCreditsRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const CityPictureCreditsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      CityPictureCreditsPage(
        onClose: () =>
            context.canPop() ? context.pop() : const ProfileRoute().go(context),
      ).inColumn();
}

/// Die eigenen Blocks, `/profile/blocked` (P98). Im Zweig des Profils wie das
/// Impressum.
class BlockedPeopleRoute extends GoRouteData
    with $BlockedPeopleRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const BlockedPeopleRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => BlockedPeoplePage(
    onClose: () =>
        context.canPop() ? context.pop() : const ProfileRoute().go(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
  ).inColumn();
}

/// „Meine Kommentare“, `/profile/comments` (P129d). Hinter `NEW_FEATURES`.
class MyCommentsRoute extends GoRouteData
    with $MyCommentsRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const MyCommentsRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.comments);

  @override
  Widget build(BuildContext context, GoRouterState state) => MyCommentsScreen(
    onClose: () =>
        context.canPop() ? context.pop() : const ProfileRoute().go(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
    // Wie beim Gemerkten: aus der Ferne steht dort nur der erste Absatz,
    // solange die Geschichte nicht gesammelt ist.
    onOpenStory: (int factId) => FactRoute(factId: factId).go(context),
  ).inColumn();
}

/// Die Prüfseite der Moderation, `/profile/review` (P129e). Ohne Eintrag im
/// Profil; ob jemand darf, entscheidet der Server. Hinter `NEW_FEATURES`.
class CommentReviewRoute extends GoRouteData
    with $CommentReviewRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const CommentReviewRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.comments);

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      CommentReviewScreen(
        onClose: () =>
            context.canPop() ? context.pop() : const ProfileRoute().go(context),
        onSignIn: () => unawaited(
          const LoginRoute(returnToOrigin: true).push<void>(context),
        ),
      ).inColumn();
}

/// Was der Pass im Profil zeigt (P60), aus fünf Features zusammengesetzt.
///
/// Ohne Netz stehen Name und Münzen so da, wie der Server sie zuletzt genannt
/// hat, mit einem Satz dazu; kennt das Gerät sie nicht, ein Strich (P117,
/// E-330). Münzen kommen über `knownProgressProvider`, wie die Pille auf der
/// Karte; ein Gast steht dort bei 0 (Runde 2).
ProfilePassportFacts _passportFacts(WidgetRef ref) {
  final String? account = ref.watch(authSessionProvider).userId;
  final AsyncValue<String?>? username = account == null
      ? null
      : ref.watch(ownUsernameProvider(account));
  final bool usernameLoaded =
      username == null || (username.hasValue && !username.hasError);
  final String? shownName = usernameLoaded
      ? username?.value
      : username.value ?? ref.watch(lastUsernameStoreProvider).read(account!);
  final int? coins = ref.watch(knownProgressProvider)?.coinBalance;
  final bool usernameKnown = usernameLoaded || shownName != null;
  final bool loadFailed =
      ref.watch(progressLoadFailedProvider) || (username?.hasError ?? false);
  final MedalFlair flair = ref.watch(ownMedalFlairProvider);
  final Map<String, String> worn = ref.watch(equippedItemKeysProvider);
  return ProfilePassportFacts(
    username: shownName,
    usernameKnown: usernameKnown,
    note: !loadFailed
        ? null
        : coins != null && usernameKnown
        ? ref.watch(appStringsProvider).text('standing.stale')
        : ref.watch(failedTextProvider('standing.unknown')),
    facts: ref.watch(collectedFactsProvider).length,
    coins: coins,
    // P123, E-664: eigene Geschichten, die auf der Karte stehen. Ein Gast hat
    // keine; ohne Netz ist die Zahl unbekannt.
    created: account == null ? 0 : publishedCount(ref.watch(myStoriesProvider)),
    medals: ref.watch(earnedMedalCountProvider),
    level: passportLevel(ref),
    streakDays: ref.watch(readingStreakProvider),
    // P62: Rahmen, Siegel und Vitrine gehören `progression` (Regel 8).
    medalFrame: flair.bestTier == null ? null : MedalLook.color(flair.bestTier),
    medalFrameTier: switch (flair.bestTier) {
      null => null,
      final MedalTier tier => MedalLook.tierNameOf(
        ref.watch(appStringsProvider),
        tier,
      ),
    },
    sealed: flair.sealedCitySlugs.isNotEmpty,
    showcase: flair.showcase.isEmpty
        ? null
        : ShowcaseStrip(medals: flair.showcase),
    // P44c: gekaufter Rahmen und Titel, aus `progression` wie die Medaillen.
    kioskFrame: kioskFrameOf(worn['frame']),
    title: kioskTitleOf(ref.watch(appStringsProvider), worn['title']),
  );
}

/// Der Startbildschirm, `/splash`.
///
/// Kein Ladebildschirm: diese Route zeigt `SplashScreen` aus
/// `screen-auth.jsx` und wartet auf einen Tipp. Den zeitgesteuerten
/// Lade-Splash der PWA (`index.html:229-300`) trägt `LaunchVeil` (P34) in
/// `lib/app/launch/`, über jedem ersten Bildschirm und nicht als Route.
///
/// ## Hier hängen zwei Features zusammen, und nur hier dürfen sie das
///
/// Der Startbildschirm gehört `identity`, die Audio-Präferenz gehört
/// `settings` (`lib/features/README.md:22`). Regel 8 der `dependency-rules.md`
/// verbietet `identity/presentation` jeden Import aus `settings/presentation`.
/// Regel 10 erlaubt stattdessen "an app-level composition adapter", und die
/// Tabelle in derselben Datei gibt der App-Komposition Zugriff auf "all public
/// feature entry points". Das ist diese Zeile: der Bildschirm nennt nur, dass
/// sein Kopfhörer-Knopf getippt wurde, und `settings` liefert die
/// Öffnen-Funktion.
///
/// Der Dialog ist eine Route (`showAudioActivationDialog`), keine Ebene im
/// `Stack` des Bildschirms. `architecture-overview.md:274`:
/// "Modals and full-screen pages are routing decisions".
@TypedGoRoute<SplashRoute>(path: '/splash')
class SplashRoute extends GoRouteData with $SplashRoute {
  /// Erzeugt die Route.
  const SplashRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => SplashPage(
    // `context` ist der Build-Kontext dieser Route, liegt also unter dem
    // Navigator von go_router. Genau den braucht `showDialog`.
    //
    // `unawaited` und nicht `reportDetached` aus `core/async`: dieses `Future`
    // wird erfüllt, wenn der Dialog schließt. Es trägt keinen
    // Schreibvorgang, dessen Scheitern zu melden wäre.
    onAudioGuidePressed: () => unawaited(showAudioActivationDialog(context)),
    // P18: die Wege aus dem Startbildschirm stehen hier, `identity` kennt
    // die Routen der App nicht. `push` für Anmeldung und Registrierung, damit
    // deren Zurück-Pfeil auf den Startbildschirm führt
    // (`screen-auth.jsx:486`). `unawaited`: das `Future` von `push` trägt
    // keinen Schreibvorgang.
    onDone: () => const MapRoute().go(context),
    onOpenLogin: () => unawaited(const LoginRoute().push<void>(context)),
    onOpenSignup: () => unawaited(const SignupRoute().push<void>(context)),
  );
}

/// Ein Rätsel aus der Fakt-Akte, P21.
///
/// Neben der Shell wie die Anmeldung: beim Antworten wäre die Tab-Leiste über
/// der Tastatur im Weg.
@TypedGoRoute<FactPuzzleRoute>(path: '/puzzle/:factId/:puzzleId')
class FactPuzzleRoute extends GoRouteData with $FactPuzzleRoute {
  /// Erzeugt die Route.
  const FactPuzzleRoute({
    required this.factId,
    required this.puzzleId,
    this.number = 1,
  });

  /// `facts.id`, ein `int` aus demselben Grund wie bei [FactRoute].
  final int factId;

  /// Die Kennung des Rätsels.
  final String puzzleId;

  /// Die Stelle in der Liste der Akte, ab 1.
  final int number;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.play);

  /// Kommt herein wie in der PWA, siehe [SheetEntrance] (P123).
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      sheetTransitionPage(
        context: context,
        state: state,
        entrance: SheetEntrance.puzzle,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) => FactPuzzlePage(
    factId: factId,
    puzzleId: puzzleId,
    number: number,
    onClose: () => _closeToMap(context),
    // P121: zuerst zum neuen Konto, dort geht es auch zur Anmeldung.
    onSignIn: () =>
        unawaited(const SignupRoute(returnToOrigin: true).push<void>(context)),
  );
}

/// „Damals & Heute“ zu einem Fakt, F2. Hinter `NEW_FEATURES`.
///
/// Neben der Shell wie das Rätsel, die Reiter lägen sonst auf dem Bild. Wer die
/// Adresse direkt öffnet und den Fakt nicht hat, landet auf der Fakt-Seite.
@TypedGoRoute<ThenAndNowRoute>(path: '/then-and-now/:factId')
class ThenAndNowRoute extends GoRouteData
    with $ThenAndNowRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const ThenAndNowRoute({required this.factId});

  /// `facts.id`, ein `int` aus demselben Grund wie bei [FactRoute].
  final int factId;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.thenAndNow);

  @override
  Widget build(BuildContext context, GoRouterState state) {
    void showFact() => FactRoute(factId: factId).go(context);
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) =>
          ThenAndNowPage(
            factId: FactId(factId),
            onClose: () => context.canPop() ? context.pop() : showFact(),
            onUnavailable: showFact,
            // F3: gefragt wird hier nie. Entzieht jemand die Freigabe, zählt
            // auch die letzte Ortung nicht mehr.
            position: ref.watch(locationAccessProvider) == LocationPhase.active
                ? ref.watch(
                    userLocationProvider.select(
                      (UserLocationState state) => state.fix,
                    ),
                  )
                : null,
          ),
    );
  }
}

/// Das Rätsel einer Station der Schnitzeljagd, P21.
@TypedGoRoute<HuntPuzzleRoute>(path: '/hunt/:stopIndex')
class HuntPuzzleRoute extends GoRouteData with $HuntPuzzleRoute {
  /// Erzeugt die Route.
  const HuntPuzzleRoute({required this.stopIndex});

  /// Die Station, ab 0.
  final int stopIndex;

  /// In einer Runde mit Freunden ruht die Jagd (P126).
  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.play) ??
      (ProviderScope.containerOf(
            context,
            listen: false,
          ).read(roundIsActiveProvider)
          ? const RallyRoundRoute().location
          : null);

  /// Kommt herein wie in der PWA, siehe [SheetEntrance] (P123).
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      sheetTransitionPage(
        context: context,
        state: state,
        entrance: SheetEntrance.puzzle,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) => HuntPuzzlePage(
    stopIndex: stopIndex,
    onClose: () => _closeToMap(context),
    // P121: zuerst zum neuen Konto, dort geht es auch zur Anmeldung.
    onSignIn: () =>
        unawaited(const SignupRoute(returnToOrigin: true).push<void>(context)),
    onShowResult: () => const ChallengesRoute().go(context),
    onOpenStory: (int factId) =>
        unawaited(HuntStoryRoute(factId: factId).push<void>(context)),
  );
}

/// Die Geschichte einer erledigten Station, E-520.
///
/// Dieselbe Seite wie [FactRoute], aber über der Jagd statt im Kartenreiter:
/// so führt jedes Zurück genau dorthin, wo man in der Jagd stand. Offen ist sie
/// nur, wenn [HuntRunStop.opensStory] es sagt, sonst geht es zur Karte. Aus der
/// Ferne ohne Sammeln steht auch hier nur der erste Absatz.
@TypedGoRoute<HuntStoryRoute>(path: '/hunt-story/:factId')
class HuntStoryRoute extends GoRouteData with $HuntStoryRoute {
  /// Erzeugt die Route.
  const HuntStoryRoute({required this.factId});

  /// `facts.id`, ein `int` aus demselben Grund wie bei [FactRoute].
  final int factId;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.play) ??
      (huntStoryIsOpen(
            ProviderScope.containerOf(context, listen: false),
            factId,
          )
          ? null
          : const MapRoute().location);

  /// Kommt herein wie in der PWA, siehe [SheetEntrance] (P123).
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      sheetTransitionPage(
        context: context,
        state: state,
        entrance: SheetEntrance.fact,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      _FactDetail(factId: factId, isOverHunt: true);
}

/// Eine Runde mit Freunden einrichten, `/rally/new` (P126).
///
/// Alle Wege der Rallye liegen als Vollbild über der Shell und stehen hinter
/// dem Schalter `rally`.
@TypedGoRoute<RallyNewRoute>(path: '/rally/new')
class RallyNewRoute extends GoRouteData with $RallyNewRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyNewRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyNewScreen(
    onClose: () => _closeToPlay(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
    onShowRound: () => const RallyRoundRoute().pushReplacement(context),
  ).inColumn();
}

/// Mit einem Code beitreten, `/rally/join` (P126).
@TypedGoRoute<RallyJoinRoute>(path: '/rally/join')
class RallyJoinRoute extends GoRouteData with $RallyJoinRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyJoinRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyJoinScreen(
    onClose: () => _closeToPlay(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
    onShowRound: () => const RallyRoundRoute().pushReplacement(context),
    onShowAppointment: (RoundId round) =>
        RallyMeetRoute(id: round.value).pushReplacement(context),
  ).inColumn();
}

/// Die eigenen Rallyes, `/rally/plans` (P126, R14).
@TypedGoRoute<RallyPlansRoute>(path: '/rally/plans')
class RallyPlansRoute extends GoRouteData
    with $RallyPlansRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyPlansRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyPlansScreen(
    onClose: () => _closeToPlay(context),
    onNew: () => unawaited(
      const RallyPlannerRoute(id: RallyPlannerRoute.fresh).push<void>(context),
    ),
    onOpen: (String plan) =>
        unawaited(RallyPlannerRoute(id: plan).push<void>(context)),
  ).inColumn();
}

/// Eine Rallye planen, `/rally/plans/:id` (P126, R14). Die Karte füllt auch ein
/// Tablet, deshalb ohne Spalte.
@TypedGoRoute<RallyPlannerRoute>(path: '/rally/plans/:id')
class RallyPlannerRoute extends GoRouteData
    with $RallyPlannerRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyPlannerRoute({required this.id});

  /// Steht statt einer Kennung für eine neue Rallye.
  static const String fresh = 'new';

  /// Der Plan oder Entwurf, oder [fresh].
  final String id;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyPlannerScreen(
    planKey: id == fresh ? null : id,
    onClose: () => _closeToPlay(context),
    onInvite: (PlanId plan) =>
        RallyPlanRoute(plan: plan.value).pushReplacement(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
    onQuickRound: () => const RallyNewRoute().pushReplacement(context),
  );
}

/// Eine Rallye mit Termin verabreden, `/rally/plan` (P126, R16).
@TypedGoRoute<RallyPlanRoute>(path: '/rally/plan')
class RallyPlanRoute extends GoRouteData with $RallyPlanRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyPlanRoute({this.plan});

  /// Der Plan. Ohne ihn fragt die Seite.
  final String? plan;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyPlanScreen(
    plan: plan == null ? null : PlanId(plan!),
    onClose: () => _closeToPlay(context),
    onCreated: (RoundId round) {
      // Zurück führt zu „Spielen“, wo die Verabredung liegt, und nicht zum
      // Plan oder zur Liste.
      final GoRouter router = GoRouter.of(context);
      const ChallengesRoute().go(context);
      unawaited(router.push<void>(RallyMeetRoute(id: round.value).location));
    },
  ).inColumn();
}

/// Eine Verabredung bis zum eigenen Team, `/rally/meet/:id` (P126, R16).
@TypedGoRoute<RallyMeetRoute>(path: '/rally/meet/:id')
class RallyMeetRoute extends GoRouteData with $RallyMeetRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyMeetRoute({required this.id});

  /// Die Runde.
  final String id;

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyMeetScreen(
    round: RoundId(id),
    onClose: () => _closeToPlay(context),
    onShowRound: () => const RallyRoundRoute().pushReplacement(context),
  ).inColumn();
}

/// Die eigene Runde, `/rally/round` (P126): Warteraum, Spiel und Ergebnis je
/// nach Stand. Ein Weg für alles, damit Zurück nie in einen vergangenen Stand
/// führt.
@TypedGoRoute<RallyRoundRoute>(path: '/rally/round')
class RallyRoundRoute extends GoRouteData
    with $RallyRoundRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const RallyRoundRoute();

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      mapUnlessOn(context, NewFeature.rally);

  @override
  Widget build(BuildContext context, GoRouterState state) => RallyRoundScreen(
    onClose: () => _closeToPlay(context),
    // Wie unter „Meine Kommentare“: aus der Ferne steht dort nur der erste
    // Absatz, solange die Geschichte nicht gesammelt ist.
    onOpenFact: (int factId) => FactRoute(factId: factId).go(context),
    onCreateAccount: () =>
        unawaited(const SignupRoute(returnToOrigin: true).push<void>(context)),
    onPickTeam: (RoundId round) =>
        RallyMeetRoute(id: round.value).pushReplacement(context),
    onOpenPlan: (PlanId plan) =>
        unawaited(RallyPlannerRoute(id: plan.value).push<void>(context)),
  ).inColumn();
}

/// Zurück, oder zu „Spielen“, wenn darunter nichts liegt.
void _closeToPlay(BuildContext context) {
  if (!context.mounted) {
    return;
  }
  if (context.canPop()) {
    context.pop();
  } else {
    const ChallengesRoute().go(context);
  }
}

/// Zurück, oder auf die Karte, wenn darunter nichts liegt.
void _closeToMap(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    const MapRoute().go(context);
  }
}

/// Die Geschichte des Tages als Vollbild, `/daily` (P22).
///
/// Die PWA legt sie als Blatt über die Karte (`screen-map.jsx:6114`), auch
/// wenn man aus dem Reisebuch kommt. Hier liegt sie über dem Ausgangsort, und
/// Schließen führt dorthin zurück.
@TypedGoRoute<DailyRoute>(path: '/daily')
class DailyRoute extends GoRouteData with $DailyRoute {
  /// Erzeugt die Route.
  const DailyRoute({this.fromDiscover = false});

  /// Aus „Entdecken“ geöffnet: der Ausgang am Ende führt dorthin zurück.
  final bool fromDiscover;

  /// Kommt herein wie in der PWA, siehe [SheetEntrance] (P123).
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      sheetTransitionPage(
        context: context,
        state: state,
        entrance: SheetEntrance.daily,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) => DailyPage(
      onClose: () => _closeToMap(context),
      onBackToMap: () => fromDiscover
          ? _closeDiscoverDetail(context)
          : const MapRoute().go(context),
      backLabel: fromDiscover
          ? ref.watch(appStringsProvider).text('common.back')
          : null,
      creditBuilder: (BuildContext context, String cityId) =>
          dailyCityCredit(ref, cityId),
      // P64: „Mehr über …“ und die Reiseliste, über `lib/app/daily/`.
      onOpenCity: (String cityId) => openDailyCity(
        context,
        ref,
        cityId,
        showMap: () => const MapRoute().go(context),
      ),
    ),
  );
}

/// Eine eigene Geschichte schreiben, `/creator` (P66).
///
/// Ein Vollbild über dem Profil, wie die Daily über ihrem Ausgangsort. Die
/// PWA führt nach dem Einreichen auf die Karte (`app.jsx:1292-1293`), wo die
/// Geschichte als „In Prüfung“ stünde; hier steht sie nicht auf der Karte,
/// darum führt der Weg zu „Meine Geschichten“ im Reisebuch (J59).
///
/// Die Karte zum Wählen des Orts ist eine zweite neben der Hauptkarte, mit
/// eigener Steuerung (P99). Fläche, Nachweis und Vorschau setzt die Route ein
/// (Regeln 8 und 18).
@TypedGoRoute<CreatorRoute>(path: '/creator')
class CreatorRoute extends GoRouteData with $CreatorRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const CreatorRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) =>
        _page(context, ref),
  );

  static Widget _page(BuildContext context, WidgetRef ref) => CreatorPage(
    map: (MapSpotPicker picker) => MapSpotSurface(picker: picker),
    attribution: const MapAttribution(),
    preview: (StoryDraft draft, String? author) => _storyPreview(
      author: author,
      title: draft.title,
      body: draft.body,
      source: draft.source,
      categoryId: draft.categoryId,
      picture: switch (draft.photo?.file) {
        final String file when ref.watch(creatorPhotosAreOnProvider) =>
          CreatorPhotoPicture(file),
        _ => null,
      },
    ),
    onClose: () =>
        context.canPop() ? context.pop() : const ProfileRoute().go(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
    // Zum Regal, auch wenn im Reisebuch noch ein Band offen ist: nur dort steht
    // „Meine Geschichten“.
    onShowStories: () {
      ref
          .read(tabOverviewRequestsProvider.notifier)
          .request(ShellTab.collection);
      const CollectionRoute().go(context);
    },
  );
}

/// Die Seite der Redaktion, `/editorial` (P141).
///
/// Ein Vollbild über dem Profil wie der Creator. Wer die Adresse ohne Rolle
/// öffnet, liest einen Satz und kommt zurück; entschieden wird am Server.
@TypedGoRoute<EditorialRoute>(path: '/editorial')
class EditorialRoute extends GoRouteData with $EditorialRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const EditorialRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => EditorialPage(
    parts: EditorialParts(
      map: (double latitude, double longitude) => EditorialMap(
        key: ValueKey<(double, double)>((latitude, longitude)),
        latitude: latitude,
        longitude: longitude,
      ),
      categoryBadge: (String? categoryId, double size) =>
          EditorialCategoryBadge(categoryId: categoryId, size: size),
      preview:
          (StoryText text, String source, String? categoryId, String? author) =>
              _storyPreview(
                author: author,
                title: text.title,
                body: text.body,
                source: source,
                categoryId: categoryId,
              ),
      nearbyStory: (int factId) => EditorialNearbyStory(factId: factId),
    ),
    onClose: () =>
        context.canPop() ? context.pop() : const ProfileRoute().go(context),
    onSignIn: () =>
        unawaited(const LoginRoute(returnToOrigin: true).push<void>(context)),
  ).inColumn();
}

/// Eine eigene Geschichte lesen, `/my-story/…` (P107).
///
/// Ein Vollbild über Karte oder Reisebuch, wie der Creator. Kein Fakt und darum
/// auch nicht unter dessen Route: hier gilt weder Abstand noch Sammeln.
@TypedGoRoute<MyStoryRoute>(path: '/my-story/:submissionId')
class MyStoryRoute extends GoRouteData with $MyStoryRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const MyStoryRoute({required this.submissionId});

  /// Kennung der Einreichung.
  final String submissionId;

  @override
  Widget build(BuildContext context, GoRouterState state) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) =>
        MyStoryPage(
          submissionId: submissionId,
          preview: (MyStory story, String? author) => _storyPreview(
            author: author,
            title: story.title,
            body: story.body,
            source: story.source,
            categoryId: story.categoryId,
            // Wie auf der Karte: blass, solange nur du sie siehst.
            isPale: !story.isPublished,
          ),
          onClose: () => context.canPop()
              ? context.pop()
              : const CollectionRoute().go(context),
          // Statt dieser Seite: nach dem Abschicken führte Zurück sonst wieder
          // zur alten Fassung mit „Überarbeiten“.
          onRevise: () =>
              _toCreator(context, ref, CreatorRevisionEntry(submissionId)),
          onContinue: () =>
              _toCreator(context, ref, CreatorContinueEntry(submissionId)),
          onOpen: (String id) =>
              unawaited(MyStoryRoute(submissionId: id).push<void>(context)),
          // P129d: auch wer die eigene Geschichte nie gesammelt hat, liest und
          // beantwortet hier.
          conversation: ref.watch(commentsAreOnProvider)
              ? (int factId, String? categoryId) => commentConversation(
                  context,
                  ref,
                  factId: factId,
                  categoryId: categoryId,
                  onSignIn: () => unawaited(
                    const LoginRoute(returnToOrigin: true).push<void>(context),
                  ),
                )
              : null,
        ),
  ).inColumn();
}

void _toCreator(BuildContext context, WidgetRef ref, CreatorEntry entry) {
  ref.read(creatorEntryProvider.notifier).set(entry);
  const CreatorRoute().pushReplacement(context);
}

/// Eine eigene Geschichte im Aussehen der Fakt-Seite, mit ihrem Ballon.
Widget _storyPreview({
  required String title,
  required String body,
  required String source,
  required String? categoryId,
  required String? author,
  bool isPale = false,
  Widget? picture,
}) => FactStoryPreview(
  picture: picture,
  author: author,
  title: title.trim(),
  body: body.trim(),
  source: source.trim(),
  categoryId: categoryId,
  balloon: CreatorBalloon(
    headSize: 84,
    category: switch (categoryId) {
      final String id => FactCategory.ofId(id),
      null => null,
    },
    hasGround: false,
    paleness: isPale ? 1 : 0,
  ),
);

/// Der Kiosk, `/kiosk` (P44b).
///
/// In der PWA ein Unterbildschirm des Profils (`screen-profil.jsx:1580`);
/// hier ein Vollbild darüber wie der Creator. Erreichbar aus dem Profil, der
/// Münz-Blase und „Dein Weg“. Figur, Münzen je Geschichte und Städtenamen
/// gehören `settings`, `discovery` und `city`; die Route reicht sie herein.
@TypedGoRoute<KioskRoute>(path: '/kiosk')
class KioskRoute extends GoRouteData with $KioskRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const KioskRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => Consumer(
    builder: (BuildContext context, WidgetRef ref, Widget? child) {
      final String language = ref.watch(appLanguageProvider).code;
      final AvatarFigureBuilder buildFigure = ref.watch(
        avatarFigureBuilderProvider,
      );
      final AvatarGender gender = ref.watch(avatarGenderProvider);
      return KioskPage(
        onClose: () =>
            context.canPop() ? context.pop() : const ProfileRoute().go(context),
        onSignIn: () => unawaited(
          const LoginRoute(returnToOrigin: true).push<void>(context),
        ),
        figure: switch (ref.watch(shownFigureProvider)) {
          FigureChoice.male => BookSymbols.figureMale,
          FigureChoice.female => BookSymbols.figureFemale,
        },
        // P44c: die 3D-Figur der Karte, angezogen mit dem, was der Kiosk
        // zeigt oder anprobiert. Über `avatarFigureBuilderProvider`, damit ein
        // Test keinen WebView braucht. Frontal (180 Grad) wie die Anprobe der
        // PWA (`screen-profil.jsx:318-320`).
        figureBuilder: (Map<String, String> itemsBySlot) => buildFigure(
          AvatarFigure(
            animation: AvatarAnimation.idle,
            yawDegrees: 180,
            gender: gender,
            outfit: avatarOutfitOfItems(itemsBySlot),
          ),
        ),
        coinsPerStory: MapPage.collectCoinAmount,
        cityNames: <String, String>{
          for (final City city
              in ref.watch(citiesProvider).value ?? const <City>[])
            city.slug: city.nameIn(language),
        },
      );
    },
  ).inColumn(maxWidth: PageColumn.tiles);
}

/// Die Anmeldung, `/login`.
@TypedGoRoute<LoginRoute>(path: '/login')
class LoginRoute extends GoRouteData with $LoginRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const LoginRoute({this.returnToOrigin = false});

  /// Nach Erfolg zurück an den Ausgangsort statt auf die Karte (P40), siehe
  /// `LoginPage.returnToOrigin`.
  final bool returnToOrigin;

  @override
  Widget build(BuildContext context, GoRouterState state) => LoginPage(
    returnToOrigin: returnToOrigin,
    // P18: die Wege stehen hier, `identity` kennt die Routen der App nicht.
    onBackToStart: () => const SplashRoute().go(context),
    onDone: () => const MapRoute().go(context),
    // `pushReplacement`, damit der Zurück-Pfeil der Registrierung auf den
    // Startbildschirm führt und nicht auf die Anmeldung
    // (`screen-auth.jsx:816`). Es liefert kein `Future`.
    onOpenSignup: () =>
        SignupRoute(returnToOrigin: returnToOrigin).pushReplacement(context),
  );
}

/// „Neues Passwort“ nach dem Link aus der Rücksetz-Mail, `/new-password`,
/// P40.
///
/// Dorthin führt die Weiche in `route_guards.dart`, sobald Supabase
/// `PASSWORD_RECOVERY` meldet.
@TypedGoRoute<NewPasswordRoute>(path: '/new-password')
class NewPasswordRoute extends GoRouteData
    with $NewPasswordRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const NewPasswordRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      NewPasswordPage(onDone: () => const MapRoute().go(context));
}

/// Die Registrierung, `/signup`.
@TypedGoRoute<SignupRoute>(path: '/signup')
class SignupRoute extends GoRouteData with $SignupRoute, SwipeBackRoute {
  /// Erzeugt die Route.
  const SignupRoute({this.returnToOrigin = false});

  /// Siehe `LoginRoute.returnToOrigin`.
  final bool returnToOrigin;

  @override
  Widget build(BuildContext context, GoRouterState state) => SignupPage(
    returnToOrigin: returnToOrigin,
    // P18, wie bei `LoginRoute`.
    onBackToStart: () => const SplashRoute().go(context),
    onDone: () => const MapRoute().go(context),
    onOpenLogin: () =>
        LoginRoute(returnToOrigin: returnToOrigin).pushReplacement(context),
  );
}
