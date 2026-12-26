import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/new_feature_route.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Die Schalter der Funktionen nach v1 (P124).
void main() {
  test('ohne Angabe beim Bauen ist alles aus', () {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(newFeaturesProvider), isEmpty);
  });

  test('eine Liste schaltet genau die genannten ein', () {
    expect(newFeaturesOf('then-and-now, comments'), <NewFeature>{
      NewFeature.thenAndNow,
      NewFeature.comments,
    });
  });

  test('jeder Name aus der Anleitung schaltet seine Funktion ein', () {
    expect(
      <String, NewFeature>{
        for (final String name in <String>[
          'walking-tour',
          'rally',
          'creator-photo',
          'picture-puzzles',
          'then-and-now',
          'comments',
          'ai-guide',
          'read-anywhere',
          'play',
        ])
          name: newFeaturesOf(name).single,
      },
      <String, NewFeature>{
        'walking-tour': NewFeature.walkingTour,
        'rally': NewFeature.rally,
        'creator-photo': NewFeature.creatorPhoto,
        'picture-puzzles': NewFeature.picturePuzzles,
        'then-and-now': NewFeature.thenAndNow,
        'comments': NewFeature.comments,
        'ai-guide': NewFeature.aiGuide,
        'read-anywhere': NewFeature.readAnywhere,
        'play': NewFeature.play,
      },
    );
  });

  test('all schaltet alles ein', () {
    expect(newFeaturesOf('all'), NewFeature.values.toSet());
  });

  test('ein unbekannter Name bricht ab und nennt sich und die richtigen', () {
    expect(
      () => newFeaturesOf('then-and-now,koments'),
      throwsA(
        isA<ArgumentError>().having(
          (ArgumentError error) => '$error',
          'Meldung',
          allOf(contains('koments'), contains('comments'), contains('all')),
        ),
      ),
    );
  });

  test('in der fertigen App zählt ein unbekannter Name nur nicht', () {
    expect(
      newFeaturesOf('then-and-now,koments', rejectUnknown: false),
      <NewFeature>{NewFeature.thenAndNow},
    );
  });

  test('Rallye und Bildrätsel zählen nur innerhalb von play', () {
    for (final NewFeature part in <NewFeature>[
      NewFeature.rally,
      NewFeature.picturePuzzles,
    ]) {
      expect(<NewFeature>{part}.isOn(part), isFalse, reason: part.switchName);
      expect(<NewFeature>{part, NewFeature.play}.isOn(part), isTrue);
    }
    expect(<NewFeature>{NewFeature.comments}.isOn(NewFeature.comments), isTrue);
    expect(<NewFeature>{NewFeature.play}.isOn(NewFeature.rally), isFalse);
  });

  group('eine Route hinter einem Schalter', () {
    Future<void> open(WidgetTester tester, Set<NewFeature> on) async {
      final GoRouter router = GoRouter(
        initialLocation: '/neu',
        routes: <RouteBase>[
          GoRoute(path: '/map', builder: (_, _) => const Text('Karte')),
          GoRoute(
            path: '/neu',
            redirect: (BuildContext context, _) =>
                mapUnlessOn(context, NewFeature.comments),
            builder: (_, _) => const Text('Neu'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [newFeaturesProvider.overrideWithValue(on)],
          child: WidgetsApp.router(
            routerConfig: router,
            color: const Color(0xFF000000),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('führt ohne ihn auf die Karte', (tester) async {
      await open(tester, <NewFeature>{NewFeature.aiGuide});
      expect(find.text('Neu'), findsNothing);
      expect(find.text('Karte'), findsOneWidget);
    });

    testWidgets('öffnet mit ihm', (tester) async {
      await open(tester, <NewFeature>{NewFeature.comments});
      expect(find.text('Neu'), findsOneWidget);
    });
  });
}
