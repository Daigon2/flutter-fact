import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/new_feature_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// `/tour-start` von außen (A1).
void main() {
  for (final bool isOn in <bool>[false, true]) {
    testWidgets('Schalter ${isOn ? 'an' : 'aus'}', (tester) async {
      late BuildContext context;
      final GoRouter router = GoRouter(
        initialLocation: '/',
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext c, _) {
              context = c;
              return const SizedBox();
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            newFeaturesProvider.overrideWithValue(<NewFeature>{
              if (isOn) NewFeature.walkingTour,
            }),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      final GoRouterState state = GoRouter.of(context).state;
      expect(
        const TourStartRoute().redirect(context, state),
        isOn ? isNull : const MapRoute().location,
      );
      expect(
        mapUnlessOn(context, NewFeature.walkingTour),
        isOn ? isNull : '/map',
      );
    });
  }
}
