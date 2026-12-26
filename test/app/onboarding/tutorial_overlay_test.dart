import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_host.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_overlay.dart';
import 'package:fact_app/app/onboarding/tutorial_steps.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_bubble.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_geometry.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_spotlight.dart';
import 'package:fact_app/app/shell/app_shell.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/text_contrast.dart';

/// Das Tutorial nach P33, `docs/rebuild/p33-tutorial.md`.
///
/// Zwei Prüfstände: ein schlanker mit Ankern an bekannten Stellen, an dem
/// sich Schritte, Löcher und Knöpfe genau nachrechnen lassen, und die echte
/// App für den Auslöser (Neuling, Sky-Fall, Merkung).
void main() {
  setUpAll(loadAppFonts);

  final DateTime launch = DateTime.utc(2026, 12, 16, 9);

  // Die Ziele des schlanken Prüfstands, in Punkten auf 390 x 844.
  const Rect userRect = Rect.fromLTWH(170, 380, 50, 70);
  const Rect balloonRect = Rect.fromLTWH(60, 220, 40, 60);
  const Rect collectionRect = Rect.fromLTWH(110, 770, 80, 50);
  const Rect challengesRect = Rect.fromLTWH(200, 770, 80, 50);

  void useSurface(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  void useReducedMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  void useTextScale(WidgetTester tester, double scale) {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Widget target(AnchorId id, Rect rect) => Positioned.fromRect(
    rect: rect,
    child: AnchorTarget(anchorId: id, child: const SizedBox.expand()),
  );

  /// Der schlanke Prüfstand. [user] und [realBalloon] schalten die beiden
  /// Ziele, die es nur zeitweise gibt.
  Future<List<int>> pumpHarness(
    WidgetTester tester, {
    bool user = true,
    ValueListenable<bool>? userLater,
    bool located = false,
    bool realBalloon = true,
    Size size = const Size(390, 844),
    Rect collection = collectionRect,
    Rect challenges = challengesRect,
    ThemeData? theme,
  }) async {
    useSurface(tester, size);
    final List<int> finished = <int>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // P157: hier geht es um „Spielen“.
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          if (located)
            userLocationProvider.overrideWithBuild(
              (ref, notifier) => UserLocationState(
                fix: DevicePosition(
                  latitude: 51.53,
                  longitude: 9.93,
                  accuracyInMeters: 5,
                  measuredAtUtc: launch,
                ),
              ),
            ),
        ],
        child: MaterialApp(
          theme: theme,
          builder: (BuildContext context, Widget? child) => AnchorScope(
            knownMissingAnchors: DiscoveryAnchors.knownMissing,
            child: child!,
          ),
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (userLater != null)
                  Positioned.fromRect(
                    rect: userRect,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: userLater,
                      builder: (context, shown, _) => shown
                          ? const AnchorTarget(
                              anchorId: DiscoveryAnchors.userMarker,
                              child: SizedBox.expand(),
                            )
                          : const SizedBox.shrink(),
                    ),
                  )
                else if (user)
                  target(DiscoveryAnchors.userMarker, userRect),
                target(
                  realBalloon
                      ? DiscoveryAnchors.balloon
                      : DiscoveryAnchors.balloonPlaceholder,
                  balloonRect,
                ),
                target(ShellTab.collection.anchorId, collection),
                target(ShellTab.challenges.anchorId, challenges),
                Material(
                  type: MaterialType.transparency,
                  textStyle: OnboardingHost.overlayTextStyle,
                  child: TutorialOverlay(onFinished: () => finished.add(1)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return finished;
  }

  TutorialSpot? spotNow(WidgetTester tester) =>
      tester.widget<TutorialSpotlight>(find.byType(TutorialSpotlight)).spot;

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(TutorialBubble.nextKey));
    await tester.pump();
    await tester.pump();
  }

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      for (final bool realBalloon in <bool>[true, false]) {
        testWidgets(
          '$name, jeder Schritt, ${realBalloon ? 'echter' : 'Muster-'}Ballon',
          (tester) async {
            useReducedMotion(tester);
            await pumpHarness(tester, realBalloon: realBalloon, theme: theme());
            for (var step = 1; step <= 4; step++) {
              expect(find.text('$step VON 4'), findsOneWidget);
              final Evaluation r = await specifiedTextContrastGuideline
                  .evaluate(tester);
              expect(r.passed, isTrue, reason: 'Schritt $step: ${r.reason}');
              if (step < 4) await next(tester);
            }
          },
        );
      }
    }
  });

  group('Vier Schritte mit Spotlight', () {
    testWidgets('in der Reihenfolge der Quelle, jeder auf seinem Ziel', (
      tester,
    ) async {
      useReducedMotion(tester);
      await pumpHarness(tester);

      // 1: die Figur, Kreis mit Rand 16.
      expect(find.text('1 VON 4'), findsOneWidget);
      expect(find.text('Das bist du'), findsOneWidget);
      expect(
        spotNow(tester),
        tutorialSpotFor(userRect, TutorialSpotShape.circle, 16),
      );

      // 2: der Ballon, Kreis mit Rand 10, mit dem Sammelradius im Text.
      await next(tester);
      expect(find.text('2 VON 4'), findsOneWidget);
      expect(find.text('Jeder Ballon ist eine Geschichte'), findsOneWidget);
      expect(find.textContaining('bis auf 50 m'), findsOneWidget);
      expect(
        spotNow(tester),
        tutorialSpotFor(balloonRect, TutorialSpotShape.circle, 10),
      );
      expect(find.byKey(TutorialSpotlight.demoBalloonKey), findsNothing);

      // 3: in v1 der Spielen-Tab (J6), ohne Freunde (J35).
      await next(tester);
      expect(find.text('3 VON 4'), findsOneWidget);
      expect(find.text('Schnitzeljagd'), findsOneWidget);
      expect(
        find.text(
          'Unten bei „Spielen“ startest du eine Schnitzeljagd durch die '
          'Stadt.',
        ),
        findsOneWidget,
      );
      expect(
        spotNow(tester),
        tutorialSpotFor(challengesRect, TutorialSpotShape.pill, 6),
      );

      // 4: nur das Reisebuch (J10). Vom Spielen ist hier keine Rede mehr.
      await next(tester);
      expect(find.text('4 VON 4'), findsOneWidget);
      expect(find.text('Reisebuch'), findsOneWidget);
      expect(
        find.text(
          'Im Reisebuch findest du jede Geschichte wieder, die du gesammelt '
          'hast.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Schnitzeljagd'), findsNothing);
      expect(
        spotNow(tester),
        tutorialSpotFor(collectionRect, TutorialSpotShape.pill, 6),
      );
      expect(find.text('Los geht’s'), findsOneWidget);
      expect(find.byKey(TutorialBubble.skipKey), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ohne Figur im Bild fällt Schritt 1 weg', (tester) async {
      useReducedMotion(tester);
      await pumpHarness(tester, user: false);

      expect(find.text('1 VON 3'), findsOneWidget);
      expect(find.text('Jeder Ballon ist eine Geschichte'), findsOneWidget);
    });

    testWidgets('E-117: mit Standort wartet die Tour auf die Figur', (
      tester,
    ) async {
      // Am Emulator gesehen (P46): nach „Einführung noch einmal zeigen“ kam
      // die Karte erst in demselben Bild zurück, die Figur stand noch nicht,
      // und „Das bist du“ fiel weg, obwohl sie Sekundenbruchteile später da
      // war.
      useReducedMotion(tester);
      final ValueNotifier<bool> shown = ValueNotifier<bool>(false);
      addTearDown(shown.dispose);
      await pumpHarness(tester, userLater: shown, located: true);
      expect(find.byType(TutorialBubble), findsNothing);

      shown.value = true;
      await tester.pump();
      await tester.pump(tutorialMeasureInterval);
      await tester.pump();

      expect(find.text('1 VON 4'), findsOneWidget);
      expect(find.text('Das bist du'), findsOneWidget);
    });

    testWidgets('E-117: bleibt die Figur aus, geht es trotzdem los', (
      tester,
    ) async {
      useReducedMotion(tester);
      await pumpHarness(tester, user: false, located: true);
      await tester.pump(tutorialUserMarkerWait);
      await tester.pump(tutorialMeasureInterval);
      await tester.pump();

      expect(find.text('1 VON 3'), findsOneWidget);
    });

    testWidgets('ohne echten Ballon liegt ein Muster-Ballon im Kreis', (
      tester,
    ) async {
      useReducedMotion(tester);
      await pumpHarness(tester, realBalloon: false);
      await next(tester);

      expect(find.byKey(TutorialSpotlight.demoBalloonKey), findsOneWidget);
      expect(spotNow(tester), tutorialDemoSpotFor(balloonRect));
    });

    testWidgets('die Blase dockt am Loch an: oben darunter, unten darüber', (
      tester,
    ) async {
      useReducedMotion(tester);
      await pumpHarness(tester);
      await next(tester); // Ballon oben: Blase darunter.

      final Rect balloonSpot = spotNow(tester)!.rect;
      expect(
        tester.getTopLeft(find.byKey(TutorialBubble.bubbleKey)).dy,
        balloonSpot.bottom + tutorialBubbleGap,
      );

      await next(tester);
      await next(tester); // Tabs unten: Blase darüber.
      final Rect tabsSpot = spotNow(tester)!.rect;
      expect(
        tester.getBottomLeft(find.byKey(TutorialBubble.bubbleKey)).dy,
        tabsSpot.top - tutorialBubbleGap,
      );
    });
  });

  group('Bedienung', () {
    testWidgets('ein Tipp neben die Blase schaltet weiter, auf die Blase '
        'nicht', (tester) async {
      useReducedMotion(tester);
      await pumpHarness(tester);

      await tester.tapAt(const Offset(20, 120));
      await tester.pump();
      await tester.pump();
      expect(find.text('2 VON 4'), findsOneWidget);

      await tester.tap(find.text('Jeder Ballon ist eine Geschichte'));
      await tester.pump();
      expect(find.text('2 VON 4'), findsOneWidget);
    });

    testWidgets('Überspringen beendet sofort, genau einmal', (tester) async {
      useReducedMotion(tester);
      final List<int> finished = await pumpHarness(tester);

      await tester.tap(find.byKey(TutorialBubble.skipKey));
      await tester.pump();

      expect(finished, hasLength(1));
    });

    testWidgets('Los geht’s im letzten Schritt beendet', (tester) async {
      useReducedMotion(tester);
      final List<int> finished = await pumpHarness(tester);
      for (int i = 0; i < 3; i++) {
        await next(tester);
      }
      expect(finished, isEmpty);

      await next(tester);

      expect(finished, hasLength(1));
    });
  });

  group('Barrierefreiheit', () {
    testWidgets('Schrift 2,0 auf 320 Punkten: kein Überlauf, Blase im Bild', (
      tester,
    ) async {
      useReducedMotion(tester);
      useTextScale(tester, 2);
      const Size small = Size(320, 568);
      await pumpHarness(
        tester,
        size: small,
        collection: const Rect.fromLTWH(70, 500, 80, 50),
        challenges: const Rect.fromLTWH(160, 500, 80, 50),
      );

      for (int step = 0; step < 4; step++) {
        expect(tester.takeException(), isNull, reason: 'Schritt ${step + 1}');
        final Rect bubble = tester.getRect(
          find.byKey(TutorialBubble.bubbleKey),
        );
        expect(bubble.left, greaterThanOrEqualTo(0), reason: '$step');
        expect(bubble.right, lessThanOrEqualTo(small.width), reason: '$step');
        expect(bubble.top, greaterThanOrEqualTo(0), reason: '$step');
        expect(bubble.bottom, lessThanOrEqualTo(small.height), reason: '$step');
        // Die Knöpfe bleiben erreichbar, auch wenn die Blase scrollt.
        await tester.ensureVisible(find.byKey(TutorialBubble.nextKey));
        await tester.pump();
        if (step < 3) {
          await next(tester);
        }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Bewegung reduzieren: der Ring steht still', (tester) async {
      useReducedMotion(tester);
      await pumpHarness(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(find.byKey(TutorialSpotlight.ringKey), findsOneWidget);
    });

    testWidgets('ohne die Einstellung pulsiert er', (tester) async {
      await pumpHarness(tester);
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('kein Text trägt die gelbe Doppellinie', (tester) async {
      useReducedMotion(tester);
      await pumpHarness(tester);

      final paragraphs = tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(TutorialOverlay),
          matching: find.byType(RichText),
        ),
      );
      expect(paragraphs, isNotEmpty);
      for (final paragraph in paragraphs) {
        final decoration = paragraph.text.style?.decoration;
        expect(
          decoration == null || decoration == TextDecoration.none,
          isTrue,
          reason: paragraph.text.toPlainText(),
        );
      }
    });
  });

  group('Auslöser in der echten App', () {
    Future<ProviderContainer> pumpApp(
      WidgetTester tester,
      TutorialStore store,
    ) async {
      useSurface(tester, const Size(390, 844));
      useReducedMotion(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            // P157: hier geht es um „Spielen“.
            newFeaturesProvider.overrideWithValue(const <NewFeature>{
              NewFeature.play,
            }),
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
            firstLaunchStoreProvider.overrideWithValue(
              InMemoryFirstLaunchStore(hasLaunched: true),
            ),
            tutorialStoreProvider.overrideWithValue(store),
            tutorialClockProvider.overrideWithValue(() => launch),
          ],
          child: const FactApp(),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(FactApp)));
    }

    Future<void> settleMap(WidgetTester tester, ProviderContainer c) async {
      c.read(mapSettledProvider.notifier).markSettled();
      await tester.pumpAndSettle();
    }

    testWidgets('erst wenn die Karte nach dem Sky-Fall steht', (tester) async {
      final c = await pumpApp(
        tester,
        InMemoryTutorialStore(firstLaunchAt: launch),
      );

      expect(find.byType(TutorialOverlay), findsNothing);

      await settleMap(tester, c);

      expect(find.byType(TutorialOverlay), findsOneWidget);
      // Ohne Ortung keine Figur, ohne Kamera kein echter Ballon: drei
      // Schritte, und der erste zeigt den Muster-Ballon.
      expect(find.text('1 VON 3'), findsOneWidget);
      expect(find.byKey(TutorialSpotlight.demoBalloonKey), findsOneWidget);
    });

    testWidgets('nur für Neulinge', (tester) async {
      final c = await pumpApp(tester, InMemoryTutorialStore());
      await settleMap(tester, c);

      expect(find.byType(TutorialOverlay), findsNothing);
    });

    testWidgets('Überspringen merkt sich, und die Tour kommt nicht wieder', (
      tester,
    ) async {
      final store = InMemoryTutorialStore(firstLaunchAt: launch);
      final c = await pumpApp(tester, store);
      await settleMap(tester, c);
      final Element shellBefore = tester.element(find.byType(AppShell));

      await tester.tap(find.byKey(TutorialBubble.skipKey));
      await tester.pumpAndSettle();

      expect(find.byType(TutorialOverlay), findsNothing);
      expect(store.hasSeenTutorial(), isTrue);
      // Das Ende baut die Shell nicht neu (siehe `OnboardingHost`).
      expect(tester.element(find.byType(AppShell)), same(shellBefore));

      // Neustart mit demselben Speicher.
      await tester.pumpWidget(const SizedBox.shrink());
      final c2 = await pumpApp(tester, store);
      await settleMap(tester, c2);
      expect(find.byType(TutorialOverlay), findsNothing);
    });

    testWidgets('während der Tour ist die Tab-Leiste nicht bedienbar', (
      tester,
    ) async {
      final c = await pumpApp(
        tester,
        InMemoryTutorialStore(firstLaunchAt: launch),
      );
      await settleMap(tester, c);
      final Offset tab = tester.getCenter(
        find.byWidgetPredicate(
          (Widget w) =>
              w is AnchorTarget && w.anchorId == ShellTab.profile.anchorId,
        ),
      );

      await tester.tapAt(tab);
      await tester.pumpAndSettle();

      // Der Tipp traf die Tour und schaltete weiter, statt den Tab zu wechseln.
      expect(find.text('2 VON 3'), findsOneWidget);
    });
  });
}
