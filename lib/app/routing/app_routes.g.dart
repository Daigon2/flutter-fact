// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_routes.dart';

// **************************************************************************
// GoRouterGenerator
// **************************************************************************

List<RouteBase> get $appRoutes => [
  $appShellRoute,
  $oldDiscoverRoute,
  $oldDiscoverPageRoute,
  $splashRoute,
  $factPuzzleRoute,
  $thenAndNowRoute,
  $huntPuzzleRoute,
  $huntStoryRoute,
  $rallyNewRoute,
  $rallyJoinRoute,
  $rallyPlansRoute,
  $rallyPlannerRoute,
  $rallyPlanRoute,
  $rallyMeetRoute,
  $rallyRoundRoute,
  $dailyRoute,
  $creatorRoute,
  $editorialRoute,
  $myStoryRoute,
  $kioskRoute,
  $loginRoute,
  $newPasswordRoute,
  $signupRoute,
];

RouteBase get $appShellRoute => StatefulShellRouteData.$route(
  restorationScopeId: AppShellRoute.$restorationScopeId,
  navigatorContainerBuilder: AppShellRoute.$navigatorContainerBuilder,
  factory: $AppShellRouteExtension._fromState,
  branches: [
    StatefulShellBranchData.$branch(
      routes: [
        GoRouteData.$route(
          path: '/map',
          hasOverriddenOnExit: false,
          factory: $MapRoute._fromState,
          routes: [
            GoRouteData.$route(
              path: 'fact/:factId',
              hasOverriddenOnExit: false,
              factory: $FactRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'story/:factId',
              hasOverriddenOnExit: false,
              factory: $DiscoverStoryRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'tour/:id',
              hasOverriddenOnExit: false,
              factory: $DiscoverTourRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'topic/:id',
              hasOverriddenOnExit: false,
              factory: $DiscoverTopicRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'district/:id',
              hasOverriddenOnExit: false,
              factory: $DiscoverDistrictRoute._fromState,
            ),
          ],
        ),
      ],
    ),
    StatefulShellBranchData.$branch(
      restorationScopeId: CollectionBranch.$restorationScopeId,
      routes: [
        GoRouteData.$route(
          path: '/collection',
          hasOverriddenOnExit: false,
          factory: $CollectionRoute._fromState,
        ),
      ],
    ),
    StatefulShellBranchData.$branch(
      routes: [
        GoRouteData.$route(
          path: '/challenges',
          hasOverriddenOnExit: false,
          factory: $ChallengesRoute._fromState,
        ),
      ],
    ),
    StatefulShellBranchData.$branch(
      routes: [
        GoRouteData.$route(
          path: '/profile',
          hasOverriddenOnExit: false,
          factory: $ProfileRoute._fromState,
          routes: [
            GoRouteData.$route(
              path: 'imprint',
              hasOverriddenOnExit: false,
              factory: $ImprintRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'image-credits',
              hasOverriddenOnExit: false,
              factory: $CityPictureCreditsRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'blocked',
              hasOverriddenOnExit: false,
              factory: $BlockedPeopleRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'comments',
              hasOverriddenOnExit: false,
              factory: $MyCommentsRoute._fromState,
            ),
            GoRouteData.$route(
              path: 'review',
              hasOverriddenOnExit: false,
              factory: $CommentReviewRoute._fromState,
            ),
          ],
        ),
      ],
    ),
  ],
);

extension $AppShellRouteExtension on AppShellRoute {
  static AppShellRoute _fromState(GoRouterState state) => const AppShellRoute();
}

mixin $MapRoute on GoRouteData {
  static MapRoute _fromState(GoRouterState state) => const MapRoute();

  @override
  String get location => GoRouteData.$location('/map');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $FactRoute on GoRouteData {
  static FactRoute _fromState(GoRouterState state) =>
      FactRoute(factId: int.parse(state.pathParameters['factId']!));

  FactRoute get _self => this as FactRoute;

  @override
  String get location => GoRouteData.$location(
    '/map/fact/${Uri.encodeComponent(_self.factId.toString())}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $DiscoverStoryRoute on GoRouteData {
  static DiscoverStoryRoute _fromState(GoRouterState state) =>
      DiscoverStoryRoute(factId: int.parse(state.pathParameters['factId']!));

  DiscoverStoryRoute get _self => this as DiscoverStoryRoute;

  @override
  String get location => GoRouteData.$location(
    '/map/story/${Uri.encodeComponent(_self.factId.toString())}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $DiscoverTourRoute on GoRouteData {
  static DiscoverTourRoute _fromState(GoRouterState state) =>
      DiscoverTourRoute(id: state.pathParameters['id']!);

  DiscoverTourRoute get _self => this as DiscoverTourRoute;

  @override
  String get location =>
      GoRouteData.$location('/map/tour/${Uri.encodeComponent(_self.id)}');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $DiscoverTopicRoute on GoRouteData {
  static DiscoverTopicRoute _fromState(GoRouterState state) =>
      DiscoverTopicRoute(id: state.pathParameters['id']!);

  DiscoverTopicRoute get _self => this as DiscoverTopicRoute;

  @override
  String get location =>
      GoRouteData.$location('/map/topic/${Uri.encodeComponent(_self.id)}');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $DiscoverDistrictRoute on GoRouteData {
  static DiscoverDistrictRoute _fromState(GoRouterState state) =>
      DiscoverDistrictRoute(id: state.pathParameters['id']!);

  DiscoverDistrictRoute get _self => this as DiscoverDistrictRoute;

  @override
  String get location =>
      GoRouteData.$location('/map/district/${Uri.encodeComponent(_self.id)}');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $CollectionRoute on GoRouteData {
  static CollectionRoute _fromState(GoRouterState state) =>
      const CollectionRoute();

  @override
  String get location => GoRouteData.$location('/collection');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $ChallengesRoute on GoRouteData {
  static ChallengesRoute _fromState(GoRouterState state) =>
      const ChallengesRoute();

  @override
  String get location => GoRouteData.$location('/challenges');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $ProfileRoute on GoRouteData {
  static ProfileRoute _fromState(GoRouterState state) => const ProfileRoute();

  @override
  String get location => GoRouteData.$location('/profile');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $ImprintRoute on GoRouteData {
  static ImprintRoute _fromState(GoRouterState state) => const ImprintRoute();

  @override
  String get location => GoRouteData.$location('/profile/imprint');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $CityPictureCreditsRoute on GoRouteData {
  static CityPictureCreditsRoute _fromState(GoRouterState state) =>
      const CityPictureCreditsRoute();

  @override
  String get location => GoRouteData.$location('/profile/image-credits');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $BlockedPeopleRoute on GoRouteData {
  static BlockedPeopleRoute _fromState(GoRouterState state) =>
      const BlockedPeopleRoute();

  @override
  String get location => GoRouteData.$location('/profile/blocked');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $MyCommentsRoute on GoRouteData {
  static MyCommentsRoute _fromState(GoRouterState state) =>
      const MyCommentsRoute();

  @override
  String get location => GoRouteData.$location('/profile/comments');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

mixin $CommentReviewRoute on GoRouteData {
  static CommentReviewRoute _fromState(GoRouterState state) =>
      const CommentReviewRoute();

  @override
  String get location => GoRouteData.$location('/profile/review');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $oldDiscoverRoute => GoRouteData.$route(
  path: '/discover',
  hasOverriddenOnExit: false,
  factory: $OldDiscoverRoute._fromState,
);

mixin $OldDiscoverRoute on GoRouteData {
  static OldDiscoverRoute _fromState(GoRouterState state) =>
      const OldDiscoverRoute();

  @override
  String get location => GoRouteData.$location('/discover');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $oldDiscoverPageRoute => GoRouteData.$route(
  path: '/discover/:kind/:id',
  hasOverriddenOnExit: false,
  factory: $OldDiscoverPageRoute._fromState,
);

mixin $OldDiscoverPageRoute on GoRouteData {
  static OldDiscoverPageRoute _fromState(GoRouterState state) =>
      OldDiscoverPageRoute(
        kind: state.pathParameters['kind']!,
        id: state.pathParameters['id']!,
      );

  OldDiscoverPageRoute get _self => this as OldDiscoverPageRoute;

  @override
  String get location => GoRouteData.$location(
    '/discover/${Uri.encodeComponent(_self.kind)}/${Uri.encodeComponent(_self.id)}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $splashRoute => GoRouteData.$route(
  path: '/splash',
  hasOverriddenOnExit: false,
  factory: $SplashRoute._fromState,
);

mixin $SplashRoute on GoRouteData {
  static SplashRoute _fromState(GoRouterState state) => const SplashRoute();

  @override
  String get location => GoRouteData.$location('/splash');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $factPuzzleRoute => GoRouteData.$route(
  path: '/puzzle/:factId/:puzzleId',
  hasOverriddenOnExit: false,
  factory: $FactPuzzleRoute._fromState,
);

mixin $FactPuzzleRoute on GoRouteData {
  static FactPuzzleRoute _fromState(GoRouterState state) => FactPuzzleRoute(
    factId: int.parse(state.pathParameters['factId']!),
    puzzleId: state.pathParameters['puzzleId']!,
    number:
        _$convertMapValue('number', state.uri.queryParameters, int.parse) ?? 1,
  );

  FactPuzzleRoute get _self => this as FactPuzzleRoute;

  @override
  String get location => GoRouteData.$location(
    '/puzzle/${Uri.encodeComponent(_self.factId.toString())}/${Uri.encodeComponent(_self.puzzleId)}',
    queryParams: {if (_self.number != 1) 'number': _self.number.toString()},
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

T? _$convertMapValue<T>(
  String key,
  Map<String, String> map,
  T? Function(String) converter,
) {
  final value = map[key];
  return value == null ? null : converter(value);
}

RouteBase get $thenAndNowRoute => GoRouteData.$route(
  path: '/then-and-now/:factId',
  hasOverriddenOnExit: false,
  factory: $ThenAndNowRoute._fromState,
);

mixin $ThenAndNowRoute on GoRouteData {
  static ThenAndNowRoute _fromState(GoRouterState state) =>
      ThenAndNowRoute(factId: int.parse(state.pathParameters['factId']!));

  ThenAndNowRoute get _self => this as ThenAndNowRoute;

  @override
  String get location => GoRouteData.$location(
    '/then-and-now/${Uri.encodeComponent(_self.factId.toString())}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $huntPuzzleRoute => GoRouteData.$route(
  path: '/hunt/:stopIndex',
  hasOverriddenOnExit: false,
  factory: $HuntPuzzleRoute._fromState,
);

mixin $HuntPuzzleRoute on GoRouteData {
  static HuntPuzzleRoute _fromState(GoRouterState state) =>
      HuntPuzzleRoute(stopIndex: int.parse(state.pathParameters['stopIndex']!));

  HuntPuzzleRoute get _self => this as HuntPuzzleRoute;

  @override
  String get location => GoRouteData.$location(
    '/hunt/${Uri.encodeComponent(_self.stopIndex.toString())}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $huntStoryRoute => GoRouteData.$route(
  path: '/hunt-story/:factId',
  hasOverriddenOnExit: false,
  factory: $HuntStoryRoute._fromState,
);

mixin $HuntStoryRoute on GoRouteData {
  static HuntStoryRoute _fromState(GoRouterState state) =>
      HuntStoryRoute(factId: int.parse(state.pathParameters['factId']!));

  HuntStoryRoute get _self => this as HuntStoryRoute;

  @override
  String get location => GoRouteData.$location(
    '/hunt-story/${Uri.encodeComponent(_self.factId.toString())}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyNewRoute => GoRouteData.$route(
  path: '/rally/new',
  hasOverriddenOnExit: false,
  factory: $RallyNewRoute._fromState,
);

mixin $RallyNewRoute on GoRouteData {
  static RallyNewRoute _fromState(GoRouterState state) => const RallyNewRoute();

  @override
  String get location => GoRouteData.$location('/rally/new');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyJoinRoute => GoRouteData.$route(
  path: '/rally/join',
  hasOverriddenOnExit: false,
  factory: $RallyJoinRoute._fromState,
);

mixin $RallyJoinRoute on GoRouteData {
  static RallyJoinRoute _fromState(GoRouterState state) =>
      const RallyJoinRoute();

  @override
  String get location => GoRouteData.$location('/rally/join');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyPlansRoute => GoRouteData.$route(
  path: '/rally/plans',
  hasOverriddenOnExit: false,
  factory: $RallyPlansRoute._fromState,
);

mixin $RallyPlansRoute on GoRouteData {
  static RallyPlansRoute _fromState(GoRouterState state) =>
      const RallyPlansRoute();

  @override
  String get location => GoRouteData.$location('/rally/plans');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyPlannerRoute => GoRouteData.$route(
  path: '/rally/plans/:id',
  hasOverriddenOnExit: false,
  factory: $RallyPlannerRoute._fromState,
);

mixin $RallyPlannerRoute on GoRouteData {
  static RallyPlannerRoute _fromState(GoRouterState state) =>
      RallyPlannerRoute(id: state.pathParameters['id']!);

  RallyPlannerRoute get _self => this as RallyPlannerRoute;

  @override
  String get location =>
      GoRouteData.$location('/rally/plans/${Uri.encodeComponent(_self.id)}');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyPlanRoute => GoRouteData.$route(
  path: '/rally/plan',
  hasOverriddenOnExit: false,
  factory: $RallyPlanRoute._fromState,
);

mixin $RallyPlanRoute on GoRouteData {
  static RallyPlanRoute _fromState(GoRouterState state) =>
      RallyPlanRoute(plan: state.uri.queryParameters['plan']);

  RallyPlanRoute get _self => this as RallyPlanRoute;

  @override
  String get location => GoRouteData.$location(
    '/rally/plan',
    queryParams: {if (_self.plan != null) 'plan': _self.plan},
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyMeetRoute => GoRouteData.$route(
  path: '/rally/meet/:id',
  hasOverriddenOnExit: false,
  factory: $RallyMeetRoute._fromState,
);

mixin $RallyMeetRoute on GoRouteData {
  static RallyMeetRoute _fromState(GoRouterState state) =>
      RallyMeetRoute(id: state.pathParameters['id']!);

  RallyMeetRoute get _self => this as RallyMeetRoute;

  @override
  String get location =>
      GoRouteData.$location('/rally/meet/${Uri.encodeComponent(_self.id)}');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $rallyRoundRoute => GoRouteData.$route(
  path: '/rally/round',
  hasOverriddenOnExit: false,
  factory: $RallyRoundRoute._fromState,
);

mixin $RallyRoundRoute on GoRouteData {
  static RallyRoundRoute _fromState(GoRouterState state) =>
      const RallyRoundRoute();

  @override
  String get location => GoRouteData.$location('/rally/round');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $dailyRoute => GoRouteData.$route(
  path: '/daily',
  hasOverriddenOnExit: false,
  factory: $DailyRoute._fromState,
);

mixin $DailyRoute on GoRouteData {
  static DailyRoute _fromState(GoRouterState state) => DailyRoute(
    fromDiscover:
        _$convertMapValue(
          'from-discover',
          state.uri.queryParameters,
          _$boolConverter,
        ) ??
        false,
  );

  DailyRoute get _self => this as DailyRoute;

  @override
  String get location => GoRouteData.$location(
    '/daily',
    queryParams: {
      if (_self.fromDiscover != false)
        'from-discover': _self.fromDiscover.toString(),
    },
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

bool _$boolConverter(String value) {
  switch (value) {
    case 'true':
      return true;
    case 'false':
      return false;
    default:
      throw UnsupportedError('Cannot convert "$value" into a bool.');
  }
}

RouteBase get $creatorRoute => GoRouteData.$route(
  path: '/creator',
  hasOverriddenOnExit: false,
  factory: $CreatorRoute._fromState,
);

mixin $CreatorRoute on GoRouteData {
  static CreatorRoute _fromState(GoRouterState state) => const CreatorRoute();

  @override
  String get location => GoRouteData.$location('/creator');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $editorialRoute => GoRouteData.$route(
  path: '/editorial',
  hasOverriddenOnExit: false,
  factory: $EditorialRoute._fromState,
);

mixin $EditorialRoute on GoRouteData {
  static EditorialRoute _fromState(GoRouterState state) =>
      const EditorialRoute();

  @override
  String get location => GoRouteData.$location('/editorial');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $myStoryRoute => GoRouteData.$route(
  path: '/my-story/:submissionId',
  hasOverriddenOnExit: false,
  factory: $MyStoryRoute._fromState,
);

mixin $MyStoryRoute on GoRouteData {
  static MyStoryRoute _fromState(GoRouterState state) =>
      MyStoryRoute(submissionId: state.pathParameters['submissionId']!);

  MyStoryRoute get _self => this as MyStoryRoute;

  @override
  String get location => GoRouteData.$location(
    '/my-story/${Uri.encodeComponent(_self.submissionId)}',
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $kioskRoute => GoRouteData.$route(
  path: '/kiosk',
  hasOverriddenOnExit: false,
  factory: $KioskRoute._fromState,
);

mixin $KioskRoute on GoRouteData {
  static KioskRoute _fromState(GoRouterState state) => const KioskRoute();

  @override
  String get location => GoRouteData.$location('/kiosk');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $loginRoute => GoRouteData.$route(
  path: '/login',
  hasOverriddenOnExit: false,
  factory: $LoginRoute._fromState,
);

mixin $LoginRoute on GoRouteData {
  static LoginRoute _fromState(GoRouterState state) => LoginRoute(
    returnToOrigin:
        _$convertMapValue(
          'return-to-origin',
          state.uri.queryParameters,
          _$boolConverter,
        ) ??
        false,
  );

  LoginRoute get _self => this as LoginRoute;

  @override
  String get location => GoRouteData.$location(
    '/login',
    queryParams: {
      if (_self.returnToOrigin != false)
        'return-to-origin': _self.returnToOrigin.toString(),
    },
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $newPasswordRoute => GoRouteData.$route(
  path: '/new-password',
  hasOverriddenOnExit: false,
  factory: $NewPasswordRoute._fromState,
);

mixin $NewPasswordRoute on GoRouteData {
  static NewPasswordRoute _fromState(GoRouterState state) =>
      const NewPasswordRoute();

  @override
  String get location => GoRouteData.$location('/new-password');

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}

RouteBase get $signupRoute => GoRouteData.$route(
  path: '/signup',
  hasOverriddenOnExit: false,
  factory: $SignupRoute._fromState,
);

mixin $SignupRoute on GoRouteData {
  static SignupRoute _fromState(GoRouterState state) => SignupRoute(
    returnToOrigin:
        _$convertMapValue(
          'return-to-origin',
          state.uri.queryParameters,
          _$boolConverter,
        ) ??
        false,
  );

  SignupRoute get _self => this as SignupRoute;

  @override
  String get location => GoRouteData.$location(
    '/signup',
    queryParams: {
      if (_self.returnToOrigin != false)
        'return-to-origin': _self.returnToOrigin.toString(),
    },
  );

  @override
  void go(BuildContext context) => context.go(location);

  @override
  Future<T?> push<T>(BuildContext context) => context.push<T>(location);

  @override
  void pushReplacement(BuildContext context) =>
      context.pushReplacement(location);

  @override
  void replace(BuildContext context) => context.replace(location);
}
