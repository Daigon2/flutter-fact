import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/launch/launch_veil.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Lade-Splash über dem ersten Bildschirm, P34 (`index.html:170-192`,
/// `316af1c` „Startbildschirm blinkt beim ersten Start nicht mehr“).
void main() {
  const hold = Duration(milliseconds: 600);
  const screen = Size(390, 844);

  /// Ein Inhalt mit Zustand und Knopf: so lässt sich prüfen, dass der
  /// Schleier Tipps schluckt und dass der Inhalt seinen Zustand behält.
  Widget veil({bool reduceMotion = false}) => MediaQuery(
    data: MediaQueryData(size: screen, disableAnimations: reduceMotion),
    child: const Directionality(
      textDirection: TextDirection.ltr,
      child: LaunchVeil(hold: hold, child: _Counter()),
    ),
  );

  void useScreen(WidgetTester tester) {
    tester.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Finder inVeil(Type type) =>
      find.descendant(of: find.byType(LaunchVeil), matching: find.byType(type));

  double markOpacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find.ancestor(
          of: find.byType(LaunchMark),
          matching: find.byType(Opacity),
        ),
      )
      .opacity;

  double markScale(WidgetTester tester) => tester
      .widget<Transform>(
        find
            .ancestor(
              of: find.byType(LaunchMark),
              matching: find.byType(Transform),
            )
            .first,
      )
      .transform
      .getMaxScaleOnAxis();

  double backgroundAlpha(WidgetTester tester) => tester
      .widget<ColoredBox>(
        find
            .ancestor(
              of: find.byType(LaunchMark),
              matching: find.byType(ColoredBox),
            )
            .first,
      )
      .color
      .a;

  group('Haltezeit', () {
    test('1200 ms ab dem Start, mindestens 250 ms nach dem ersten Frame', () {
      expect(LaunchVeil.holdAfter(Duration.zero), LaunchVeil.minimumVisible);
      expect(
        LaunchVeil.holdAfter(const Duration(milliseconds: 500)),
        const Duration(milliseconds: 700),
      );
      expect(
        LaunchVeil.holdAfter(const Duration(milliseconds: 1100)),
        LaunchVeil.minimumHold,
      );
      expect(
        LaunchVeil.holdAfter(const Duration(seconds: 3)),
        LaunchVeil.minimumHold,
      );
    });

    test('länger als das Einschieben des Startbildschirms', () {
      // Sonst sähe man beim Abgang den Bildschirm darunter noch einblenden.
      expect(LaunchVeil.minimumHold, greaterThan(SplashPage.entryDuration));
    });
  });

  group('Kein Blinken', () {
    testWidgets('steht ab dem ersten Frame voll da, die Kachel in der Mitte', (
      tester,
    ) async {
      useScreen(tester);
      await tester.pumpWidget(veil());

      // Kein Einblenden: Grund und Marke sind im ersten Frame vollständig
      // deckend, genau wie das Startbild des Systems davor.
      expect(backgroundAlpha(tester), 1);
      expect(markOpacity(tester), 1);
      expect(markScale(tester), 1);
      expect(
        tester.widget<ColoredBox>(inVeil(ColoredBox).first).color,
        LaunchVeil.background,
      );
      // Mitte der Kachel in der Mitte des Bildschirms, wie `gravity="center"`
      // und `contentMode="center"` der nativen Startbilder.
      final mark = tester.getRect(find.byType(LaunchMark));
      expect(mark.size, const Size.square(LaunchVeil.markExtent));
      expect(mark.center, screen.center(Offset.zero));
    });

    testWidgets('bleibt bis zum Ende der Haltezeit unverändert', (
      tester,
    ) async {
      useScreen(tester);
      await tester.pumpWidget(veil());
      await tester.pump(hold - const Duration(milliseconds: 1));

      expect(backgroundAlpha(tester), 1);
      expect(markOpacity(tester), 1);
    });
  });

  group('Abgang', () {
    testWidgets('Grund wird durchsichtig, Logo wächst und verschwindet', (
      tester,
    ) async {
      useScreen(tester);
      await tester.pumpWidget(veil());
      await tester.pump(hold);
      await tester.pump(const Duration(milliseconds: 150));

      expect(backgroundAlpha(tester), inExclusiveRange(0, 1));
      expect(markOpacity(tester), inExclusiveRange(0, 1));
      expect(markScale(tester), inExclusiveRange(1, LaunchVeil.markEndScale));

      // Das Logo ist nach 300 ms fort, der Grund erst nach 450 ms.
      await tester.pump(const Duration(milliseconds: 150));
      expect(markOpacity(tester), 0);
      expect(backgroundAlpha(tester), greaterThan(0));

      await tester.pump(LaunchVeil.leaveDuration);
      expect(find.byType(LaunchMark), findsNothing);
    });

    testWidgets('mit Bewegung reduzieren: kein Wachsen, Ausblenden bleibt', (
      tester,
    ) async {
      // `@media (prefers-reduced-motion: reduce) { transform: none }`, die
      // Übergänge von Deckkraft und Grund laufen in der Quelle weiter.
      useScreen(tester);
      await tester.pumpWidget(veil(reduceMotion: true));
      await tester.pump(hold);

      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(markScale(tester), 1);
      }
      expect(markOpacity(tester), 0);
      expect(backgroundAlpha(tester), inExclusiveRange(0, 1));

      await tester.pump(LaunchVeil.leaveDuration);
      expect(find.byType(LaunchMark), findsNothing);
    });

    testWidgets('schluckt Tipps, solange er steht, und gibt sie danach frei', (
      tester,
    ) async {
      useScreen(tester);
      await tester.pumpWidget(veil());

      await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
      await tester.pump();
      expect(find.text('0'), findsOneWidget);

      await tester.pump(hold);
      await tester.pump(const Duration(milliseconds: 50));
      // Im Abgang lässt er durch, `pointer-events: none`.
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('der Inhalt behält seinen Zustand, wenn der Schleier geht', (
      tester,
    ) async {
      useScreen(tester);
      await tester.pumpWidget(veil());
      await tester.pump(hold);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump(LaunchVeil.leaveDuration);

      expect(find.byType(LaunchMark), findsNothing);
      expect(find.text('1'), findsOneWidget);
    });
  });

  group('In der App', () {
    Widget app({Duration? launchVeilHold}) => ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        firstLaunchStoreProvider.overrideWithValue(InMemoryFirstLaunchStore()),
        allFactsProvider.overrideWith((ref) async => const <Fact>[]),
      ],
      child: FactApp(launchVeilHold: launchVeilHold),
    );

    testWidgets('liegt über dem ersten Bildschirm, wenn bootstrap ihn setzt', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      useScreen(tester);
      await tester.pumpWidget(app(launchVeilHold: hold));

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(LaunchMark), findsOneWidget);

      await tester.pump(hold);
      await tester.pump(LaunchVeil.leaveDuration);
      expect(find.byType(LaunchMark), findsNothing);
      expect(find.byType(SplashPage), findsOneWidget);
    });

    testWidgets('fehlt ohne Haltezeit, Tests der App warten auf nichts', (
      tester,
    ) async {
      useScreen(tester);
      await tester.pumpWidget(app());
      expect(find.byType(LaunchVeil), findsNothing);
    });
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _taps = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text('$_taps'),
        // Nicht mittig, sonst läge der Knopf unter der Marke: der Test soll
        // den Schleier prüfen, nicht das Logo.
        const SizedBox(height: 200),
        ElevatedButton(
          onPressed: () => setState(() => _taps++),
          child: const Text('tippen'),
        ),
      ],
    ),
  );
}
