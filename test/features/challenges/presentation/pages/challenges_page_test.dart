import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/notifiers/hunt_start_providers.dart';
import 'package:fact_app/features/challenges/presentation/pages/challenges_page.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_bubble.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_genre_filter.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_setup_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_far_start_dialog.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pause_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_result_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_start_point_view.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/fake_notifiers.dart';
import '../../../../support/text_contrast.dart';
import '../../../../support/unbroken_words.dart';

/// Der Schnitzeljagd-Assistent, `02_Frontend/app/screen-challenge.jsx:1584`.
///
/// ## Der Rahmen bildet die Kette der App nach
///
/// `MaterialApp` mit `FactTheme`, darunter ein `Scaffold`, wie in
/// `fact_page_test.dart`. Ohne beides erben die Texte Flutters
/// `_errorTextStyle` statt `theme.textTheme.bodyMedium`, und jede Maßzahl wäre
/// belegt, grün und trotzdem nicht das, was der Nutzer sieht (E-40).
void main() {
  setUpAll(loadAppFonts);

  // Ein `tap()`, das danebengeht, schreibt sonst nur eine Warnung und lässt
  // den Test grün weiterlaufen.
  setUpAll(() => WidgetController.hitTestWarningShouldBeFatal = true);
  tearDownAll(() => WidgetController.hitTestWarningShouldBeFatal = false);

  /// Das Rahmenmaß der PWA, `chrome.jsx:134-135`.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    AppLanguage language = AppLanguage.de,
    List<Fact> facts = const <Fact>[],
    // `null` heißt: der echte `HuntRunNotifier` startet ohne laufende Jagd,
    // wie er es auch außerhalb von Tests tut. Ein Wert seedet nur den
    // Startzustand, der Schreibweg (`start`, `end`, …) bleibt der echte, siehe
    // `SeededHuntRunNotifier` und `hunt_pill_test.dart`, das dasselbe Muster
    // vormacht.
    HuntRun? seededRun,
    _OverviewCounter? overview,
    // Die Stadt, in der der Nutzer steht. `null` heißt: in keiner.
    City? city = _muenchen,
    // Die freigeschalteten Städte. `null` heißt: kein Override.
    Future<List<City>> Function()? cities,
    DevicePosition? position,
    double statusBar = 0,
    String? account,
    // `null` heißt: der Server hat noch nicht geantwortet.
    List<PuzzleProgress>? progress = const <PuzzleProgress>[],
    ThemeData? theme,
    Future<bool> Function()? mayStart,
    VoidCallback? onBackToMap,
    VoidCallback? onBackToStart,
    Stream<DevicePosition>? positions,
    CityPoint? knownPosition,
    List<FactId> collected = const <FactId>[],
    int? seed,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..padding = FakeViewPadding(top: statusBar * 3)
      ..viewPadding = FakeViewPadding(top: statusBar * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        // Ohne Wiederholung, sonst überlebt ihr Zeitgeber den Test.
        retry: cities == null ? null : (_, _) => null,
        overrides: [
          if (cities != null) citiesProvider.overrideWith((ref) => cities()),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          // **Pflicht, kein Beiwerk.** Ohne Override liefert
          // `unavailableFactRepository` eine `FactBackendUnreachable`, und
          // Riverpod wiederholt einen gescheiterten Provider zehnmal über rund
          // 38 Sekunden. Der erste dieser Zeitgeber überlebt den Widget-Baum
          // und der Test endet mit „A Timer is still pending". Derselbe Grund,
          // aus dem `map_page_test.dart` `factOverlayProvider` überschreibt.
          allFactsProvider.overrideWith((ref) async => facts),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(collected),
          ),
          positionCityProvider.overrideWithValue(city),
          if (position != null)
            locationServiceProvider.overrideWithValue(_FixedLocation(position)),
          if (positions != null)
            locationServiceProvider.overrideWithValue(
              _StreamLocation(positions),
            ),
          if (knownPosition != null)
            cityPositionProvider.overrideWithValue(knownPosition),
          huntRunProvider.overrideWith(() => SeededHuntRunNotifier(seededRun)),
          if (account != null)
            progressionAccountProvider.overrideWithValue(account),
          if (seed != null)
            huntRandomProvider.overrideWithValue(math.Random(seed)),
        ],
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          // Der Dialog vor einem weiten Weg schließt über `go_router`.
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (_, _) => Scaffold(
                  body: overview == null
                      ? ChallengesPage(
                          onBackToMap: onBackToMap ?? () {},
                          onOpenStory: (_) {},
                          onBackToStart: onBackToStart,
                          mayStart: mayStart,
                        )
                      : ListenableBuilder(
                          listenable: overview,
                          builder: (context, _) => ChallengesPage(
                            overviewRequests: overview.value,
                            onBackToMap: () {},
                            onOpenStory: (_) {},
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (account != null && progress != null) {
      ProviderScope.containerOf(
        tester.element(find.byType(ChallengesPage)),
      ).read(puzzleProgressProvider(account).notifier).complete(progress);
    }
    await tester.pumpAndSettle();
  }

  AppStrings stringsOf([AppLanguage language = AppLanguage.de]) =>
      AppStrings.of(language);

  /// Tippt und scrollt vorher hin.
  ///
  /// Bei Systemschrift 2.0 rutschen die unteren Karten aus dem Sichtfeld, und
  /// `tap()` warnt dort nur, statt zu scheitern.
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Bedient den Assistenten bis zum Startpunkt-Picker.
  Future<void> goToPicker(WidgetTester tester) async {
    await tapAt(
      tester,
      find.byKey(ChallengeSetupView.difficultyKey(PuzzleDifficulty.leicht)),
    );
    await tapAt(
      tester,
      find.byKey(ChallengeSetupView.durationKey(HuntDuration.thirty)),
    );
    await tapAt(tester, find.byKey(ChallengeSetupView.startKey));
  }

  testWidgets('J116: die Zurück-Taste geht vom Startpunkt zum Assistenten, '
      'wie der Pfeil oben', (tester) async {
    await pump(tester);
    await goToPicker(tester);
    expect(find.byType(HuntStartPointView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HuntStartPointView), findsNothing);
    expect(find.byKey(ChallengeSetupView.startKey), findsOneWidget);
  });

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    // Hoch genug, dass der ganze Assistent ohne Scrollen dasteht: Text unter
    // dem Rand des Scrollbereichs prüft die Kontrastprüfung nicht (P66).
    const Size tall = Size(390, 2200);

    Future<void> expectReadable(WidgetTester tester) async {
      final Evaluation r = await specifiedTextContrastGuideline.evaluate(
        tester,
      );
      expect(r.passed, isTrue, reason: r.reason);
    }

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('$name, Assistent leer', (WidgetTester tester) async {
        await pump(tester, size: tall, theme: theme());
        await expectReadable(tester);
      });

      // Ein anderer Titel schiebt den Zähler an eine andere Stelle des
      // Verlaufs der Kopfblase.
      testWidgets('$name, Assistent auf Englisch', (WidgetTester tester) async {
        await pump(
          tester,
          size: tall,
          theme: theme(),
          language: AppLanguage.en,
        );
        await expectReadable(tester);
      });

      testWidgets('$name, Assistent mit Stufe, Dauer und Thema', (
        WidgetTester tester,
      ) async {
        await pump(tester, size: tall, theme: theme());
        await tapAt(
          tester,
          find.byKey(ChallengeSetupView.difficultyKey(PuzzleDifficulty.leicht)),
        );
        await tapAt(
          tester,
          find.byKey(ChallengeSetupView.durationKey(HuntDuration.thirty)),
        );
        await tapAt(
          tester,
          find.byKey(ChallengeGenreFilter.tileKey(FactTopic.history)),
        );
        await expectReadable(tester);
      });

      testWidgets('$name, Startpunkt-Picker', (WidgetTester tester) async {
        await pump(tester, theme: theme());
        await goToPicker(tester);
        expect(find.byType(HuntStartPointView), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, Meldung über dem Assistenten', (
        WidgetTester tester,
      ) async {
        await pump(tester, size: tall, theme: theme());
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));
        expect(find.byKey(ChallengesPage.toastKey), findsOneWidget);
        await expectReadable(tester);
      });
    }
  });

  group('E-114: unter der Statusleiste', () {
    // Gesehen am Emulator (P46): die Uhr stand im Titel der Kopfblase und im
    // Zähler des Startpunkt-Bildschirms.
    testWidgets('der Assistent beginnt darunter', (WidgetTester tester) async {
      await pump(tester, statusBar: 50);
      expect(
        tester.getTopLeft(find.byType(ChallengeBubble)).dy,
        greaterThanOrEqualTo(50),
      );
    });

    testWidgets('gescrollter Inhalt läuft nicht hinter die Uhr', (
      WidgetTester tester,
    ) async {
      await pump(tester, statusBar: 50);

      expect(tester.getTopLeft(find.byType(SingleChildScrollView)).dy, 50);
    });

    testWidgets('der Startpunkt-Bildschirm beginnt darunter', (
      WidgetTester tester,
    ) async {
      await pump(tester, statusBar: 50);
      await goToPicker(tester);

      expect(
        tester
            .getTopLeft(
              find.descendant(
                of: find.byType(HuntStartPointView),
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .dy,
        50,
      );
    });
  });

  testWidgets('E-115: jede Pille zeigt genau ein Sinnbild', (
    WidgetTester tester,
  ) async {
    // Das Emoji steckt im übersetzten Text. Ein zweites daneben stand bis P46
    // da, die PWA hat ihres inzwischen entfernt (`screen-challenge.jsx:501`).
    await pump(tester);

    for (final String icon in <String>['🗺', '📍', '🎮', '📸']) {
      expect(find.text(icon), findsNothing, reason: icon);
    }
  });

  group('Der Kopf', () {
    testWidgets('zeigt den dunklen Kasten mit drei Pillen', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      expect(find.text('SCHNITZELJAGD IN MÜNCHEN'), findsOneWidget);
      expect(
        find.text(stringsOf().text('challenge.hero.descSolo')),
        findsOneWidget,
      );
      for (final String key in <String>[
        'challenge.pills.routes',
        'challenge.pills.stops',
        'challenge.pills.photo',
      ]) {
        expect(find.text(stringsOf().text(key)), findsOneWidget, reason: key);
      }
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('E-127: weder Gruppe noch Einladungscode noch Freunde, '
          '${language.code}', (WidgetTester tester) async {
        await pump(tester, language: language);

        for (final String key in <String>[
          'challenge.select.solo',
          'challenge.select.group',
          'challenge.step.friends',
          'challenge.pills.modes',
          'group.join.cta',
        ]) {
          expect(
            find.text(stringsOf(language).text(key)),
            findsNothing,
            reason: key,
          );
        }
        expect(
          find.textContaining(
            RegExp('freund|friend|gemeinsam', caseSensitive: false),
          ),
          findsNothing,
        );
      });
    }

    testWidgets('der Kopf nennt die Stadt in der Sprache der App', (
      WidgetTester tester,
    ) async {
      await pump(tester, language: AppLanguage.en);
      expect(find.text('SCAVENGER HUNT IN MUNICH'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await pump(tester, city: _rom);
      expect(find.text('SCHNITZELJAGD IN ROM'), findsOneWidget);
    });

    testWidgets('ohne Stadt nennt der Kopf keine', (WidgetTester tester) async {
      await pump(tester, city: null);

      expect(find.text('SCHNITZELJAGD VOR ORT'), findsOneWidget);
      expect(find.textContaining('MÜNCHEN'), findsNothing);
    });

    testWidgets('der Zähler steht auf 1/2', (WidgetTester tester) async {
      await pump(tester);

      // Einstellen, dann Startpunkt. Die Frage nach der Gesellschaft fehlt
      // bis zur Gruppen-Jagd (J35).
      expect(find.byKey(ChallengeBubble.counterKey), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
    });
  });

  group('Die Einstellungen', () {
    testWidgets('Schwierigkeit, Dauer, Route und Themen stehen sofort da', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      expect(
        find.text(stringsOf().text('challenge.step.both')),
        findsOneWidget,
      );
      expect(
        find.text(stringsOf().text('challenge.difficulty').toUpperCase()),
        findsOneWidget,
      );
      for (final PuzzleDifficulty difficulty in PuzzleDifficulty.values) {
        expect(
          find.byKey(ChallengeSetupView.difficultyKey(difficulty)),
          findsOneWidget,
          reason: difficulty.code,
        );
      }
      for (final HuntDuration duration in HuntDuration.values) {
        expect(
          find.byKey(ChallengeSetupView.durationKey(duration)),
          findsOneWidget,
          reason: '${duration.minutes}',
        );
      }
      expect(find.byKey(ChallengeSetupView.randomRouteKey), findsOneWidget);
      expect(find.byType(ChallengeGenreFilter), findsOneWidget);
    });

    testWidgets('die Karten zeigen die langen Beschreibungen der Quelle', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      // `:1851-1853`. Die kürzere `challenge.easyDesc` gehört zum alten
      // Demo-Pfad und darf hier gerade nicht stehen.
      expect(
        find.text(stringsOf().text('challenge.solo.easyLong')),
        findsOneWidget,
      );
      expect(find.text(stringsOf().text('challenge.easyDesc')), findsNothing);
    });

    testWidgets('jede Dauer nennt ihre Stationszahl', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      // `:1910-1913`. Die erwarteten Zahlen stehen hier ausgeschrieben, damit
      // die Zusicherung nicht über dieselbe Aufzählung läuft wie der Code.
      expect(find.text('30 Min.'), findsOneWidget);
      expect(find.text('BIS ZU 4 STATIONEN'), findsOneWidget);
      expect(find.text('60 Min.'), findsOneWidget);
      expect(find.text('BIS ZU 7 STATIONEN'), findsOneWidget);
      expect(find.text('90 Min.'), findsOneWidget);
      expect(find.text('BIS ZU 9 STATIONEN'), findsOneWidget);
    });
  });

  group('Der Startknopf', () {
    testWidgets('bleibt gesperrt, bis Stufe und Dauer gewählt sind', (
      WidgetTester tester,
    ) async {
      await pump(tester);
      expect(_startEnabled(tester), isFalse);

      await tapAt(
        tester,
        find.byKey(ChallengeSetupView.difficultyKey(PuzzleDifficulty.schwer)),
      );
      // `:1615`: **beides** wird verlangt, nicht eines von beiden.
      expect(_startEnabled(tester), isFalse);

      await tapAt(
        tester,
        find.byKey(ChallengeSetupView.durationKey(HuntDuration.ninety)),
      );
      expect(_startEnabled(tester), isTrue);
    });

    testWidgets('ist im gesperrten Zustand halb durchsichtig', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      // `opacity: (!diff || !duration) ? 0.4 : 1`, `:1982`.
      expect(_startOpacity(tester), 0.4);

      await tapAt(
        tester,
        find.byKey(ChallengeSetupView.difficultyKey(PuzzleDifficulty.leicht)),
      );
      await tapAt(
        tester,
        find.byKey(ChallengeSetupView.durationKey(HuntDuration.sixty)),
      );
      expect(_startOpacity(tester), 1);
    });

    testWidgets('führt in den Startpunkt-Picker', (WidgetTester tester) async {
      // `setView('hotspot')`, `:4325`. Seit Schritt 35 tut der Knopf etwas;
      // der Teil von E-47, der ihn betraf, ist damit erledigt.
      await pump(tester);
      await goToPicker(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(HuntStartPointView), findsOneWidget);
      expect(find.byKey(ChallengeSetupView.startKey), findsNothing);
      expect(find.text('SCHRITT 2 VON 2'), findsOneWidget);
    });
  });

  group('Themen-Filter', () {
    testWidgets('zeigt alle sieben Themen mit den Beschriftungen der Tour', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      expect(FactTopic.values, hasLength(7));
      for (final FactTopic genre in FactTopic.values) {
        expect(
          find.byKey(ChallengeGenreFilter.tileKey(genre)),
          findsOneWidget,
          reason: genre.name,
        );
        expect(
          find.text(stringsOf().text(genre.labelKey)),
          findsOneWidget,
          reason: genre.labelKey,
        );
      }
    });

    testWidgets('ohne Auswahl gibt es weder Hinweis noch Alle-Knopf', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      // `allClear`, `:1540`.
      expect(find.byKey(ChallengeGenreFilter.hintKey), findsNothing);
      expect(find.byKey(ChallengeGenreFilter.clearKey), findsNothing);
    });

    testWidgets('der Hinweis unterscheidet Einzahl und Mehrzahl', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      await tapAt(
        tester,
        find.byKey(ChallengeGenreFilter.tileKey(FactTopic.history)),
      );
      expect(
        find.text('1 Thema gewählt, dadurch gibt es weniger Fakten.'),
        findsOneWidget,
      );

      await tapAt(
        tester,
        find.byKey(ChallengeGenreFilter.tileKey(FactTopic.myth)),
      );
      expect(
        find.text('2 Themen gewählt, dadurch gibt es weniger Fakten.'),
        findsOneWidget,
      );
    });

    testWidgets('ein zweiter Tipp nimmt das Thema wieder heraus', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      final Finder tile = find.byKey(
        ChallengeGenreFilter.tileKey(FactTopic.nature),
      );
      await tapAt(tester, tile);
      await tapAt(tester, tile);

      expect(find.byKey(ChallengeGenreFilter.hintKey), findsNothing);
    });

    testWidgets('der Alle-Knopf leert die Auswahl', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      await tapAt(
        tester,
        find.byKey(ChallengeGenreFilter.tileKey(FactTopic.arts)),
      );
      await tapAt(
        tester,
        find.byKey(ChallengeGenreFilter.tileKey(FactTopic.people)),
      );
      await tapAt(tester, find.byKey(ChallengeGenreFilter.clearKey));

      expect(find.byKey(ChallengeGenreFilter.hintKey), findsNothing);
      expect(find.byKey(ChallengeGenreFilter.clearKey), findsNothing);
    });
  });

  group('Englisch', () {
    testWidgets('der Assistent spricht die eingestellte Sprache', (
      WidgetTester tester,
    ) async {
      await pump(tester, language: AppLanguage.en);

      expect(find.text('Set up your hunt'), findsOneWidget);
      expect(
        find.text(
          'Crack the clues, solve puzzles on the spot and collect stories as '
          'you go.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('auch Dauer, Stationen und Startknopf', (
      WidgetTester tester,
    ) async {
      await pump(tester, language: AppLanguage.en);

      expect(find.text('DURATION'), findsOneWidget);
      expect(find.text('UP TO 4 STOPS'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
    });
  });

  group('Was nur das Bild zeigt', () {
    // Muster 4 aus „Wie Tests hier blind werden": ein Test, der Rechtecke
    // misst, sieht den Inhalt nicht. In Schritt 27 haben elf Mutationen an der
    // Optik der Marken-Blase die ganze Suite überlebt. Hier steht deshalb
    // dieselbe Bauform: einzelne Bildpunkte, vor allem **gegeneinander**
    // verglichen; absolute Werte nur, wo genau sie die Aussage tragen.
    //
    // Keine Golden-Datei: die wäre plattformabhängig und müsste auf jedem
    // Rechner neu erzeugt werden.

    /// Pumpt die Seite unter einer eigenen Zeichengrenze und liest sie aus.
    ///
    /// `toImage()` **muss** in `tester.runAsync` laufen, sonst hängt es bis
    /// zur Zeitüberschreitung (Muster 19).
    Future<(ByteData pixels, int width)> paintPage(WidgetTester tester) async {
      const Key boundaryKey = Key('challenge-paint-boundary');
      tester.view
        ..physicalSize = const Size(390 * 3, 844 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
          ],
          child: MaterialApp(
            theme: FactTheme.light(),
            home: Scaffold(
              body: RepaintBoundary(
                key: boundaryKey,
                child: ChallengesPage(onBackToMap: () {}, onOpenStory: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final RenderRepaintBoundary boundary = tester
          .renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey));
      // Ohne diese Zeile verschieben sich alle Abtastpunkte lautlos, sobald
      // jemand etwas über die Seite legt: die Bildpunkte sind lokal zur
      // Zeichengrenze, die Rechtecke global.
      expect(boundary.localToGlobal(Offset.zero), Offset.zero);

      late ByteData pixels;
      await tester.runAsync(() async {
        // `pixelRatio: 1`, damit ein Bildpunkt einem logischen Pixel
        // entspricht.
        final ui.Image image = await boundary.toImage();
        pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        image.dispose();
      });
      return (pixels, boundary.size.width.round());
    }

    ({int r, int g, int b}) pixelAt(
      ByteData pixels,
      int width,
      double x,
      double y,
    ) {
      final int index = ((y.round() * width) + x.round()) * 4;
      return (
        r: pixels.getUint8(index),
        g: pixels.getUint8(index + 1),
        b: pixels.getUint8(index + 2),
      );
    }

    /// Die Mitte des [index]-ten von zwei Fortschrittsbalken.
    ({int r, int g, int b}) progressSegment(
      WidgetTester tester,
      ByteData pixels,
      int width,
      int index,
    ) {
      final Rect bar = tester.getRect(find.byKey(ChallengeBubble.progressKey));
      return pixelAt(
        pixels,
        width,
        bar.left + bar.width * (index * 2 + 1) / 4,
        // Der Balken ist 3 Pixel hoch und sitzt am unteren Rand des
        // Innenabstands von 14.
        bar.bottom - 1.5,
      );
    }

    testWidgets('der Fortschrittsbalken füllt genau die erledigten Schritte', (
      WidgetTester tester,
    ) async {
      // `:1030-1035`: `background: i < step ? '#FFE066' : rgba(…,0.25)`. Kein
      // Rechteck ändert sich, wenn hier `<=` statt `<` steht.
      final (ByteData pixels, int width) = await paintPage(tester);

      expect(progressSegment(tester, pixels, width, 0), (
        r: 255,
        g: 224,
        b: 102,
      ));
      expect(
        progressSegment(tester, pixels, width, 1).g,
        lessThan(150),
        reason: 'der zweite Balken ist auf Schritt 1 schon voll',
      );
    });

    testWidgets('der Verlauf der Blase läuft schräg', (
      WidgetTester tester,
    ) async {
      // `linear-gradient(135deg, …)`, `:969`: von links oben nach rechts
      // unten. Ohne den senkrechten Vergleich überlebt ein auf 90 Grad
      // geänderter Winkel.
      final (ByteData pixels, int width) = await paintPage(tester);
      final Rect card = tester
          .getRect(find.byType(ChallengeBubble))
          .deflate(16)
          .translate(0, 8);

      final ({int r, int g, int b}) links = pixelAt(
        pixels,
        width,
        card.left + 4,
        card.center.dy,
      );
      final ({int r, int g, int b}) rechts = pixelAt(
        pixels,
        width,
        card.right - 4,
        card.center.dy,
      );
      expect(rechts.r, greaterThan(links.r + 40), reason: 'waagerecht flach');

      // x = 300 liegt rechts vom Text und links von den Zierkreisen.
      final ({int r, int g, int b}) oben = pixelAt(pixels, width, 300, 11);
      final ({int r, int g, int b}) unten = pixelAt(pixels, width, 300, 106);
      expect(unten.g, greaterThan(oben.g + 15), reason: 'senkrecht flach');
    });

    testWidgets('die Lichtkante liegt auf der obersten Zeile der Blase', (
      WidgetTester tester,
    ) async {
      // `inset 0 1px 0 rgba(255,255,255,0.12)`, `:971`. `BoxShadow` kann kein
      // `inset`, deshalb ist es eine ein Pixel hohe Linie. Entfernt man sie,
      // ändert sich kein einziges Rechteck.
      final (ByteData pixels, int width) = await paintPage(tester);

      final ({int r, int g, int b}) kante = pixelAt(pixels, width, 300, 8);
      final ({int r, int g, int b}) darunter = pixelAt(pixels, width, 300, 9);
      expect(kante.g, greaterThan(darunter.g + 10));
    });

    testWidgets('die Zierkreise der Blase bleiben hauchdünn', (
      WidgetTester tester,
    ) async {
      // `background: 'rgba(255,255,255,0.14)'`, `:978`. Weder Rechteck noch
      // Finder sehen die Deckkraft; auf 0,45 gesetzt fällt es nur am Bild
      // auf. Deshalb der Vergleich mit zwei Nachbarn auf derselben Höhe: der
      // Verlauf läuft dort waagerecht fast linear, ihr Mittel ist also der
      // Untergrund ohne Kreis.
      //
      // Der dritte Kreis liegt bei 78 Prozent Breite und 88 Prozent Höhe der
      // Blase und ist 14 Pixel groß, `:974`.
      final (ByteData pixels, int width) = await paintPage(tester);
      final Rect card = tester
          .getRect(find.byType(ChallengeBubble))
          .deflate(16)
          .translate(0, 8);
      final double mitteX = card.left + card.width * 0.78 + 7;
      final double mitteY = card.top + card.height * 0.88 + 7;

      final ({int r, int g, int b}) kreis = pixelAt(
        pixels,
        width,
        mitteX,
        mitteY,
      );
      final ({int r, int g, int b}) links = pixelAt(
        pixels,
        width,
        mitteX - 17,
        mitteY,
      );
      final ({int r, int g, int b}) rechts = pixelAt(
        pixels,
        width,
        mitteX + 17,
        mitteY,
      );
      final double untergrund = (links.g + rechts.g) / 2;

      expect(
        kreis.g - untergrund,
        greaterThan(10),
        reason: 'kein Zierkreis sichtbar',
      );
      expect(
        kreis.g - untergrund,
        lessThan(45),
        reason: 'der Zierkreis ist viel zu deckend',
      );
    });

    testWidgets('der Schimmer der Blase ist gelb', (WidgetTester tester) async {
      // `radial-gradient(circle, rgba(255,224,102,0.30), transparent 70%)`,
      // `:984`, gesetzt mit `top: -40`, `right: -30`, 140 mal 140, `:982`.
      // Sein Mittelpunkt liegt damit 30 Pixel rechts der rechten Blasenkante
      // minus 70, also innerhalb der Blase.
      //
      // Verglichen wird mit einem Punkt 100 Pixel weiter links auf derselben
      // Höhe. Der Verlauf allein hebt Grün dort um wenige Zähler; der
      // Schimmer hebt es um Dutzende. **Und er hebt Grün stärker als Blau**,
      // sonst wäre er nicht gelb: ein blauer Schimmer dreht genau dieses
      // Verhältnis um.
      final (ByteData pixels, int width) = await paintPage(tester);
      final Rect card = tester
          .getRect(find.byType(ChallengeBubble))
          .deflate(16)
          .translate(0, 8);
      final double mitteX = card.right + 30 - 70;
      final double mitteY = card.top - 40 + 70;

      final ({int r, int g, int b}) schimmer = pixelAt(
        pixels,
        width,
        mitteX,
        mitteY,
      );
      final ({int r, int g, int b}) daneben = pixelAt(
        pixels,
        width,
        mitteX - 100,
        mitteY,
      );

      expect(schimmer.g - daneben.g, greaterThan(40), reason: 'kein Schimmer');
      expect(
        schimmer.g - daneben.g,
        greaterThan(schimmer.b - daneben.b),
        reason: 'der Schimmer ist nicht gelb',
      );
    });
  });

  group('Startpunkt-Picker', () {
    testWidgets('ohne Ortung stehen die drei Münchner Hotspots da', (
      WidgetTester tester,
    ) async {
      // Der Ortungsdienst ist im Test der untätige Standard, also gibt es
      // keine Position: „Hier wo ich bin" entfällt, und die Hotspots stehen in
      // Dateireihenfolge, auf drei geschnitten (`:3012`).
      await pump(tester);
      await goToPicker(tester);

      expect(find.text('Hier wo ich bin'), findsNothing);
      expect(find.text('Marienplatz'), findsOneWidget);
      expect(find.text('Viktualienmarkt'), findsOneWidget);
      expect(find.text('Odeonsplatz'), findsOneWidget);
      // Der vierte Münchner Hotspot fällt weg.
      expect(find.text('Englischer Garten / Chinesischer Turm'), findsNothing);
    });

    testWidgets('in Rom stehen römische Startpunkte da und keine Münchner', (
      WidgetTester tester,
    ) async {
      await pump(tester, city: _rom);
      await goToPicker(tester);

      expect(find.byKey(HuntStartPointView.optionKey(0)), findsOneWidget);
      expect(find.text('Marienplatz'), findsNothing);
    });

    testWidgets('ohne Stadt und ohne Ortung wird der Standort gesucht', (
      WidgetTester tester,
    ) async {
      // `screen-challenge.jsx:1209-1223`.
      await pump(tester, city: null, facts: _munichFacts());
      await goToPicker(tester);

      expect(
        find.text(stringsOf().text('hunt.spot.locatingTitle')),
        findsOneWidget,
      );
      expect(find.byKey(HuntStartPointView.startKey), findsNothing);
      expect(find.text('Marienplatz'), findsNothing);

      await tapAt(tester, find.byKey(HuntStartPointView.backKey));
      expect(find.text('1/2'), findsOneWidget);
    });

    group('mit Ortung außerhalb jeder Stadt (J18)', () {
      // Reykjavik. Die Quelle sagt auch hier „Standort wird gesucht …“, obwohl
      // er längst da ist.
      final DevicePosition reykjavik = DevicePosition(
        latitude: 64.1466,
        longitude: -21.9426,
        accuracyInMeters: 8,
        measuredAtUtc: DateTime.utc(2026, 12, 16),
      );

      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('sagt, dass es FACT hier noch nicht gibt, '
            '${language.code}', (WidgetTester tester) async {
          await pump(
            tester,
            language: language,
            city: null,
            cities: () async => <City>[_muenchen],
            facts: _munichFacts(),
            position: reykjavik,
          );
          await goToPicker(tester);

          final AppStrings strings = stringsOf(language);
          expect(
            find.text(strings.text('challenge.hotspot.noCityHere')),
            findsOneWidget,
          );
          expect(
            find.text(strings.text('hunt.spot.locatingTitle')),
            findsNothing,
          );
          expect(
            find.text(strings.text('challenge.hotspot.empty')),
            findsNothing,
          );
          expect(find.byKey(HuntStartPointView.startKey), findsNothing);
        });
      }

      testWidgets('behauptet das nicht, solange keine Stadt freigeschaltet '
          'ist', (WidgetTester tester) async {
        // „Schieb die Karte in eine unserer Städte“ führte ins Leere. Der
        // Satz dafür kommt aus J19.
        await pump(
          tester,
          city: null,
          cities: () async => const <City>[],
          position: reykjavik,
        );
        await goToPicker(tester);

        expect(find.text(stringsOf().text('map.cities.empty')), findsOneWidget);
        expect(
          find.text(stringsOf().text('challenge.hotspot.noCityHere')),
          findsNothing,
        );
      });

      testWidgets('behauptet das nicht, wenn die Städte nicht geladen sind', (
        WidgetTester tester,
      ) async {
        // Ohne Netz mitten in München wäre „Hier gibt es FACT noch nicht“
        // schlicht falsch.
        await pump(
          tester,
          city: null,
          cities: () async => throw const CityListUnavailable('offline'),
          position: reykjavik,
        );
        await goToPicker(tester);

        expect(
          find.text(stringsOf().text('map.cities.failed')),
          findsOneWidget,
        );
        expect(
          find.text(stringsOf().text('challenge.hotspot.noCityHere')),
          findsNothing,
        );
      });
    });

    testWidgets('eine Jagd in Rom nimmt keine Münchner Fakten', (
      WidgetTester tester,
    ) async {
      await pump(tester, city: _rom, facts: _munichFacts());
      await goToPicker(tester);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));

      expect(find.byKey(ChallengesPage.toastKey), findsOneWidget);
      expect(find.byType(HuntPauseView), findsNothing);
    });

    testWidgets('die Jagd behält ihre Stadt, auch wenn die aktuelle wechselt', (
      WidgetTester tester,
    ) async {
      // `hunt.city`, `screen-challenge.jsx:975`.
      await pump(
        tester,
        city: _rom,
        seededRun: HuntRun.start(
          _testPlan(stopCount: 2, city: const FactCity('München')),
          startedAt: _start,
        ),
      );

      expect(find.textContaining('München · '), findsOneWidget);
      expect(find.textContaining('Rom'), findsNothing);
    });

    testWidgets(
      '„Zurück" führt in den Assistenten, die Auswahl bleibt (E-137)',
      (WidgetTester tester) async {
        // `onBack={() => setView('setup')}`, `:4444`. Die Quelle baut den
        // Assistenten dabei neu auf und verliert die Auswahl. Hier nicht.
        await pump(tester);
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.backKey));

        expect(find.byType(HuntStartPointView), findsNothing);
        expect(find.text('1/2'), findsOneWidget);
        expect(_startEnabled(tester), isTrue, reason: 'die Auswahl bleibt');
      },
    );

    testWidgets('ohne Fakten meldet der Picker und schickt zurück', (
      WidgetTester tester,
    ) async {
      // `:4347-4352`: liefert der Generator nichts, zeigt die Quelle eine
      // kurze Meldung und stellt den Assistenten wieder her.
      await pump(tester);
      await goToPicker(tester);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));

      expect(find.byKey(ChallengesPage.toastKey), findsOneWidget);
      expect(find.text(stringsOf().text('hunt.gen.noFacts')), findsOneWidget);
      expect(find.byType(HuntStartPointView), findsNothing);
      expect(find.text('1/2'), findsOneWidget);
    });

    group('Gelöst, gesperrt, andere Sprache (P52)', () {
      List<Fact> withPuzzles({List<String>? languages}) => <Fact>[
        for (final Fact fact in _munichFacts())
          fact.copyWith(
            puzzles: <FactPuzzle>[
              FactPuzzle(
                question: 'Wie viele Löwen?',
                type: 'inschrift',
                confidence: 'curated',
                id: 'p${fact.id.value}',
                languageCodes: languages,
              ),
            ],
          ),
      ];

      List<PuzzleProgress> solved(Iterable<int> ids) => <PuzzleProgress>[
        for (final int id in ids)
          PuzzleProgress(puzzleId: 'p$id', isSolved: true),
      ];

      Future<void> start(WidgetTester tester) async {
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));
      }

      testWidgets('ist alles gelöst oder gesperrt, steht genau das da', (
        WidgetTester tester,
      ) async {
        await pump(
          tester,
          facts: withPuzzles(),
          account: 'anna',
          progress: <PuzzleProgress>[
            ...solved(<int>[for (int i = 2; i <= 25; i++) i]),
            PuzzleProgress(
              puzzleId: 'p1',
              isSolved: false,
              lockedUntilUtc: DateTime.now().toUtc().add(
                const Duration(hours: 5),
              ),
            ),
          ],
        );
        await start(tester);

        expect(find.text(stringsOf().text('hunt.gen.allDone')), findsOneWidget);
        expect(find.byType(HuntPauseView), findsNothing);
      });

      for (final bool isAllowed in <bool>[true, false]) {
        testWidgets('P125: die App ${isAllowed ? 'erlaubt' : 'verbietet'} den '
            'Start', (WidgetTester tester) async {
          int asked = 0;
          HuntRun? whenAsked;
          await pump(
            tester,
            facts: withPuzzles(),
            mayStart: () async {
              asked++;
              whenAsked = ProviderScope.containerOf(
                tester.element(find.byType(ChallengesPage)),
              ).read(huntRunProvider);
              return isAllowed;
            },
          );
          await start(tester);
          expect(asked, 1);
          expect(whenAsked, isNull);
          expect(
            find.byType(HuntPauseView),
            isAllowed ? findsOneWidget : findsNothing,
          );
        });
      }

      testWidgets('„Die Stadt entscheidet“: vom selben Ort jedes Mal eine '
          'andere Jagd (P121, E-633)', (WidgetTester tester) async {
        final Set<String> routes = <String>{};
        for (int seed = 0; seed < 4; seed++) {
          await pump(tester, facts: _munichFacts(), seed: seed);
          await start(tester);
          routes.add(
            ProviderScope.containerOf(
                  tester.element(find.byType(ChallengesPage)),
                )
                .read(huntRunProvider)!
                .stops
                .map((HuntRunStop stop) => stop.stop.fact.id.value)
                .join(' '),
          );
          await tester.pumpWidget(const SizedBox.shrink());
        }
        expect(routes.length, greaterThan(1));
      });

      testWidgets('die Jagd beginnt nicht bei etwas schon Gesammeltem '
          '(P121, E-557)', (WidgetTester tester) async {
        FactId firstStop() => ProviderScope.containerOf(
          tester.element(find.byType(ChallengesPage)),
        ).read(huntRunProvider)!.stops.first.stop.fact.id;

        await pump(tester, facts: _munichFacts());
        await start(tester);
        final FactId fountain = firstStop();
        await tester.pumpWidget(const SizedBox.shrink());

        await pump(
          tester,
          facts: _munichFacts(),
          collected: <FactId>[fountain],
        );
        await start(tester);
        expect(firstStop(), isNot(fountain));
      });

      testWidgets('die Jagd nimmt nur, was offen ist', (
        WidgetTester tester,
      ) async {
        await pump(
          tester,
          facts: withPuzzles(),
          account: 'anna',
          progress: solved(<int>[for (int i = 4; i <= 25; i++) i]),
        );
        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(ChallengesPage)),
        );
        await start(tester);
        // Übrig sind nur Orte am Rand, 13 Minuten entfernt (E-526).
        await tapAt(tester, find.byKey(HuntFarStartDialog.goKey));

        final HuntRun run = container.read(huntRunProvider)!;
        expect(
          run.stops.map((HuntRunStop stop) => stop.stop.fact.id.value),
          everyElement(lessThan(4)),
        );
      });

      testWidgets('gibt es sie nur auf Deutsch, sagt die App das auf '
          'Englisch', (WidgetTester tester) async {
        await pump(
          tester,
          facts: withPuzzles(languages: const <String>['de']),
          language: AppLanguage.en,
        );
        await start(tester);
        expect(
          find.text(stringsOf(AppLanguage.en).text('hunt.gen.noneInLanguage')),
          findsOneWidget,
        );
      });

      testWidgets('kam der Stand nie an, geht es los, mit Vorbehalt', (
        WidgetTester tester,
      ) async {
        await pump(
          tester,
          facts: withPuzzles(),
          account: 'anna',
          progress: null,
        );
        await start(tester);

        expect(find.byType(HuntPauseView), findsOneWidget);
        expect(
          find.text(stringsOf().text('hunt.gen.progressUnknown')),
          findsOneWidget,
        );
      });
    });

    group('Themenwahl, E-131', () {
      Future<void> startWith(WidgetTester tester, FactTopic genre) async {
        await tapAt(tester, find.byKey(ChallengeGenreFilter.tileKey(genre)));
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));
      }

      List<Fact> threeHistoric() => <Fact>[
        for (final Fact fact in _munichFacts())
          fact.copyWith(categoryId: fact.id.value <= 3 ? 'hist' : 'geo'),
      ];

      testWidgets('reicht es nicht für die volle Länge, sagt die App es', (
        WidgetTester tester,
      ) async {
        await pump(tester, facts: threeHistoric().skip(1).toList());
        await startWith(tester, FactTopic.history);
        await tapAt(tester, find.byKey(HuntFarStartDialog.goKey));

        expect(find.byType(HuntPauseView), findsOneWidget);
        expect(
          find.text(stringsOf().plural('hunt.gen.fewer', 2)),
          findsOneWidget,
        );
      });

      testWidgets('E-524: ein Thema ohne spielbare Geschichte steht nicht da', (
        WidgetTester tester,
      ) async {
        await pump(tester, facts: threeHistoric());

        expect(
          <FactTopic>[
            for (final FactTopic topic in FactTopic.values)
              if (find
                  .byKey(ChallengeGenreFilter.tileKey(topic))
                  .evaluate()
                  .isNotEmpty)
                topic,
          ],
          <FactTopic>[FactTopic.history, FactTopic.nature],
        );
      });

      testWidgets('reicht es, steht keine Meldung da', (
        WidgetTester tester,
      ) async {
        await pump(tester, facts: threeHistoric());
        await startWith(tester, FactTopic.nature);

        expect(find.byType(HuntPauseView), findsOneWidget);
        expect(find.byKey(ChallengesPage.toastKey), findsNothing);
      });
    });

    testWidgets('die Meldung verschwindet nach 2800 Millisekunden', (
      WidgetTester tester,
    ) async {
      // `setTimeout(() => setChalToast(null), 2800)`, `:4166`.
      //
      // **Ohne `pumpAndSettle` nach dem Tipp.** Das würde die Uhr um die
      // Einblendung weiterdrehen, und die 2800 wären danach nicht mehr von
      // diesem Zeitpunkt aus gemessen. Die Zahl steht hier ausgeschrieben und
      // nicht als `ChallengeToast.visibleFor`: eine Zusicherung gegen die
      // Konstante, die sie festnageln soll, prüft nichts (Muster 18).
      await pump(tester);
      await goToPicker(tester);
      await tester.ensureVisible(find.byKey(HuntStartPointView.startKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HuntStartPointView.startKey));
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 2799));
      expect(find.byKey(ChallengesPage.toastKey), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2));
      expect(find.byKey(ChallengesPage.toastKey), findsNothing);
    });

    testWidgets('die Meldung sitzt 64 Pixel unter der Oberkante, nicht 300', (
      WidgetTester tester,
    ) async {
      // `top: 64`, `:4410`. Farbe und Einblendezeit prüft
      // `challenge_toast_test.dart` isoliert; die Position ist Sache dieser
      // Seite, die den Toast dort platziert.
      await pump(tester);
      await goToPicker(tester);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));

      final Rect page = tester.getRect(find.byType(ChallengesPage));
      final Rect toast = tester.getRect(find.byKey(ChallengesPage.toastKey));

      expect(toast.top - page.top, closeTo(64, 0.5));
    });

    testWidgets(
      'mit genug Fakten erscheint keine Meldung, sondern der Pausebildschirm',
      (WidgetTester tester) async {
        // Der Gegenbeweis zur Meldung: derselbe Weg mit einem Bestand, aus dem
        // der Generator eine Jagd bauen kann. **D-16 ist seit Schritt 39
        // beantwortet und der Empfänger eingehängt**: die fertige Jagd geht an
        // `huntRunProvider.start`, und der Reiter zeigt danach den
        // Pausebildschirm statt des Pickers. Vorher endete dieser Test an der
        // Stelle, die auffiel, sobald jemand den Empfänger einhängt; das ist
        // jetzt geschehen.
        await pump(tester, facts: _munichFacts());
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));

        expect(find.byKey(ChallengesPage.toastKey), findsNothing);
        expect(find.byType(HuntStartPointView), findsNothing);
        expect(find.byType(HuntPauseView), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('ein Fakt ohne Stadt landet nicht im Kandidatenpool', (
      WidgetTester tester,
    ) async {
      // `facts.city` darf `NULL` sein, und die Quelle rät dann mit
      // `detectCity` die nächste Pilotstadt (`hunt-generator.jsx:110-121`).
      // Dieses Raten ist E-11 und wird hier nicht nachgebaut: derselbe
      // Bestand ohne Stadt ergibt keine Jagd.
      await pump(tester, facts: _munichFacts(withCity: false));
      await goToPicker(tester);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));

      expect(find.byKey(ChallengesPage.toastKey), findsOneWidget);
    });

    for (final String spelling in <String>['münchen', 'muenchen', 'MÜNCHEN']) {
      testWidgets(
        'ein Kandidatenpool mit der Schreibweise "$spelling" fällt nicht weg '
        '(E-11)',
        (WidgetTester tester) async {
          // `_factsOfCity` vergleicht über `FactCity.matchesSlug` und nicht
          // über einen reinen Anzeigenamen-Vergleich. Dreht man das zurück,
          // bleibt der Kandidatenpool für jede Schreibweise außer der exakten
          // `München` leer, und der Nutzer sieht nur die Meldung, obwohl
          // Fakten da wären. Dieselben drei Schreibweisen prüft
          // `hunt_hotspot_test.dart` schon für die Hotspots.
          await pump(tester, facts: _munichFacts(citySpelling: spelling));
          await goToPicker(tester);
          await tapAt(tester, find.byKey(HuntStartPointView.startKey));

          expect(find.byKey(ChallengesPage.toastKey), findsNothing);
          expect(find.byType(HuntPauseView), findsOneWidget);
        },
      );
    }
  });

  group('Die laufende Jagd verdrängt Assistent und Picker (`:4292-4317`)', () {
    // Drei Fälle, drei Tests: `huntRunProvider` entscheidet, was der Reiter
    // zeigt, unabhängig davon, was `_choice` gerade trägt.

    testWidgets('ohne Jagd steht weiterhin der Assistent da', (
      WidgetTester tester,
    ) async {
      await pump(tester);

      expect(find.byType(ChallengeSetupView), findsOneWidget);
      expect(find.byType(HuntPauseView), findsNothing);
      expect(find.byType(HuntResultView), findsNothing);
    });

    testWidgets(
      'eine laufende, nicht beendete Jagd zeigt den Pausebildschirm statt '
      'des Assistenten',
      (WidgetTester tester) async {
        final HuntRun run = HuntRun.start(
          _testPlan(stopCount: 3),
          startedAt: _start,
        );
        expect(run.isFinished, isFalse, reason: 'Vorbedingung des Tests');

        await pump(tester, seededRun: run);

        expect(find.byType(HuntPauseView), findsOneWidget);
        expect(find.byType(ChallengeSetupView), findsNothing);
        expect(find.byType(HuntResultView), findsNothing);
      },
    );

    testWidgets('eine beendete Jagd zeigt den Ergebnisbildschirm', (
      WidgetTester tester,
    ) async {
      HuntRun run = HuntRun.start(_testPlan(stopCount: 1), startedAt: _start);
      run = run.solveStop(0, coins: 10, at: _start);
      expect(run.isFinished, isTrue, reason: 'Vorbedingung des Tests');

      await pump(tester, seededRun: run);

      expect(find.byType(HuntResultView), findsOneWidget);
      expect(find.byType(HuntPauseView), findsNothing);
      expect(find.byType(ChallengeSetupView), findsNothing);
    });

    testWidgets(
      '„Ja, abbrechen" und „Fertig" beenden die Jagd über denselben Weg',
      (WidgetTester tester) async {
        // `onHuntAbort`, `:4300` und `:4312`: dieselbe Methode für Abbruch
        // und planmäßiges Ende. Geprüft am Pausebildschirm: nach der
        // Rückfrage verschwindet er, ohne dass irgendwo eine Ausnahme fällt.
        final HuntRun run = HuntRun.start(
          _testPlan(stopCount: 1),
          startedAt: _start,
        );

        await pump(tester, seededRun: run);
        expect(find.byType(HuntPauseView), findsOneWidget);

        await tapAt(tester, find.byKey(HuntPauseView.abortButtonKey));
        await tapAt(tester, find.byKey(HuntPauseView.confirmAbortKey));

        expect(find.byType(HuntPauseView), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('E-522: vom Start bis „Fertig“', () {
    testWidgets('eine Jagd beginnt auf der Karte, wie im Prototyp', (
      WidgetTester tester,
    ) async {
      int toMap = 0;
      await pump(tester, facts: _munichFacts(), onBackToMap: () => toMap++);
      await goToPicker(tester);
      expect(toMap, 0);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));

      expect(toMap, 1);
      expect(find.byType(HuntPauseView), findsOneWidget);
    });

    testWidgets('findet sich keine Jagd, bleibt man hier', (
      WidgetTester tester,
    ) async {
      int toMap = 0;
      await pump(tester, onBackToMap: () => toMap++);
      await goToPicker(tester);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));

      expect(toMap, 0);
      expect(find.byType(ChallengeSetupView), findsOneWidget);
      expect(
        _startEnabled(tester),
        isTrue,
        reason: 'man ändert nur die Auswahl (E-137)',
      );
    });

    for (final bool aborts in <bool>[false, true]) {
      testWidgets('nach „${aborts ? 'Ja, beenden' : 'Fertig'}“ steht der '
          'Assistent am Anfang und nicht mitten in der alten Auswahl', (
        WidgetTester tester,
      ) async {
        await pump(tester, facts: _munichFacts());
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));
        if (aborts) {
          await tapAt(tester, find.byKey(HuntPauseView.abortButtonKey));
          await tapAt(tester, find.byKey(HuntPauseView.confirmAbortKey));
        } else {
          final ProviderContainer container = ProviderScope.containerOf(
            tester.element(find.byType(ChallengesPage)),
          );
          final int count = container.read(huntRunProvider)!.stops.length;
          for (int i = 0; i < count; i++) {
            await container.read(huntRunProvider.notifier).skipStop(i);
          }
          await tester.pumpAndSettle();
          await tapAt(tester, find.byKey(HuntResultView.closeKey));
        }

        expect(find.byType(HuntStartPointView), findsNothing);
        expect(find.byKey(ChallengeSetupView.startKey), findsOneWidget);
        expect(_startEnabled(tester), isFalse);
      });
    }
  });

  testWidgets('E-524: unter dem Startknopf bleibt Luft', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(ChallengeSetupView.startKey)).bottom,
      lessThanOrEqualTo(844 - 24),
    );
  });

  group('E-525: die Liste der Startpunkte steht still', () {
    List<String> names(WidgetTester tester) => <String>[
      for (int i = 0; i < 5; i++)
        if (find.byKey(HuntStartPointView.optionKey(i)) case final Finder row
            when row.evaluate().isNotEmpty)
          tester
              .widget<Text>(
                find.descendant(of: row, matching: find.byType(Text)).first,
              )
              .data!,
    ];

    testWidgets('kennt die App den Ort schon, steht „Hier“ sofort oben', (
      WidgetTester tester,
    ) async {
      await pump(
        tester,
        positions: const Stream<DevicePosition>.empty(),
        knownPosition: CityPoint.tryFrom(latitude: 48.1374, longitude: 11.5755),
      );
      await goToPicker(tester);

      expect(names(tester).first, 'Hier, wo ich bin');
    });

    testWidgets('kommt der Ort später, rückt keine Zeile weg', (
      WidgetTester tester,
    ) async {
      final StreamController<DevicePosition> positions =
          StreamController<DevicePosition>.broadcast();
      addTearDown(positions.close);
      await pump(tester, positions: positions.stream);
      await goToPicker(tester);
      final List<String> before = names(tester);
      expect(before, <String>['Marienplatz', 'Viktualienmarkt', 'Odeonsplatz']);
      await tapAt(tester, find.byKey(HuntStartPointView.optionKey(2)));

      // Am Chinesischen Turm: nach Entfernung stünde alles anders.
      for (final double latitude in <double>[48.1526, 48.1374]) {
        positions.add(
          DevicePosition(
            latitude: latitude,
            longitude: 11.592,
            accuracyInMeters: 8,
            measuredAtUtc: DateTime.utc(2026, 12, 23),
          ),
        );
        await tester.pumpAndSettle();
        expect(names(tester), <String>[...before, 'Hier, wo ich bin']);
      }
      expect(find.textContaining('zu Fuß'), findsNWidgets(3));
    });

    testWidgets('mit der Frage „alleine oder mit Freunden“ ist es Schritt 3', (
      WidgetTester tester,
    ) async {
      await pump(tester, onBackToStart: () {});
      expect(find.text('2/3'), findsOneWidget);
      await goToPicker(tester);
      expect(find.text('SCHRITT 3 VON 3'), findsOneWidget);
    });
  });

  group('E-526: der Weg zur ersten Station', () {
    // Pasing, 7 km vom Marienplatz.
    final CityPoint pasing = CityPoint.tryFrom(
      latitude: 48.1499,
      longitude: 11.4612,
    )!;
    // Zur nächsten Ecke des Gitters sind es 7,9 km Luftlinie.
    const String distance = 'Nächste Geschichte 7,9 km entfernt';

    testWidgets('von weit draußen ist „Hier“ ehrlich und nicht vorausgewählt', (
      WidgetTester tester,
    ) async {
      await pump(tester, facts: _munichFacts(), knownPosition: pasing);
      await goToPicker(tester);

      expect(find.text(distance), findsOneWidget);
      expect(find.textContaining('Wenige Fakten hier'), findsNothing);
      await tapAt(tester, find.byKey(HuntStartPointView.startKey));
      expect(
        find.byType(HuntPauseView),
        findsOneWidget,
        reason: 'am nächsten Startpunkt gibt es nichts zu fragen',
      );
    });

    for (final bool goes in <bool>[true, false]) {
      testWidgets('ein weiter Weg wird genannt, '
          '${goes ? 'und man geht ihn' : 'und man wählt anders'}', (
        WidgetTester tester,
      ) async {
        await pump(tester, facts: _munichFacts(), knownPosition: pasing);
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.optionKey(0)));
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));

        expect(find.byType(HuntPauseView), findsNothing);
        expect(
          find.textContaining(RegExp(r'ersten Station sind es etwa 1\d\d')),
          findsOneWidget,
        );
        expect(
          find.textContaining('zu deinen 30 Minuten dazu'),
          findsOneWidget,
        );
        await tapAt(
          tester,
          find.byKey(
            goes ? HuntFarStartDialog.goKey : HuntFarStartDialog.otherKey,
          ),
        );
        expect(
          find.byType(HuntPauseView),
          goes ? findsOneWidget : findsNothing,
        );
        expect(
          find.byType(HuntStartPointView),
          goes ? findsNothing : findsOneWidget,
        );
      });
    }

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('die Frage passt auf 320 bei Schrift 3, ${language.code}', (
        WidgetTester tester,
      ) async {
        await pump(
          tester,
          facts: _munichFacts(),
          knownPosition: pasing,
          size: const Size(320, 568),
          textScale: 3,
          language: language,
        );
        await goToPicker(tester);
        await tapAt(tester, find.byKey(HuntStartPointView.optionKey(0)));
        await tapAt(tester, find.byKey(HuntStartPointView.startKey));
        expect(tester.takeException(), isNull);
        expectNoBrokenWords(tester, within: find.byType(HuntFarStartDialog));
        await tapAt(tester, find.byKey(HuntFarStartDialog.goKey));
        expect(find.byType(HuntPauseView), findsOneWidget);
      });
    }
  });

  // P32: der Spielen-Tab wird erneut angetippt. Die Quelle verlässt dabei nur
  // die Rallye (`screen-challenge.jsx:2595-2601`), die es nach E3 in v1 nicht
  // gibt. Gebaut ist die Regel aus `app.jsx:868-869`, „zurück an dessen
  // Anfang“, siehe `docs/rebuild/p32-tabs.md`.
  group('Erneuter Tipp auf den Tab', () {
    testWidgets('holt aus dem Startpunkt-Picker zurück in den Assistenten', (
      WidgetTester tester,
    ) async {
      final _OverviewCounter overview = _OverviewCounter();
      addTearDown(overview.dispose);
      await pump(tester, overview: overview);
      await goToPicker(tester);
      expect(find.byType(HuntStartPointView), findsOneWidget);

      overview.bump();
      await tester.pumpAndSettle();

      expect(find.byType(HuntStartPointView), findsNothing);
      expect(find.byType(ChallengeSetupView), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
    });

    Future<void> choose(WidgetTester tester) async {
      await tapAt(
        tester,
        find.byKey(ChallengeSetupView.difficultyKey(PuzzleDifficulty.leicht)),
      );
      await tapAt(
        tester,
        find.byKey(ChallengeSetupView.durationKey(HuntDuration.thirty)),
      );
      expect(_startEnabled(tester), isTrue);
    }

    testWidgets('leert die Auswahl im Assistenten', (
      WidgetTester tester,
    ) async {
      final _OverviewCounter overview = _OverviewCounter();
      addTearDown(overview.dispose);
      await pump(tester, overview: overview);
      await choose(tester);

      overview.bump();
      await tester.pumpAndSettle();

      expect(_startEnabled(tester), isFalse);
    });

    testWidgets('ein Neuaufbau ohne Tipp lässt die Auswahl stehen', (
      WidgetTester tester,
    ) async {
      final _OverviewCounter overview = _OverviewCounter();
      addTearDown(overview.dispose);
      await pump(tester, overview: overview);
      await choose(tester);

      overview.rebuild();
      await tester.pumpAndSettle();

      expect(_startEnabled(tester), isTrue);
    });

    testWidgets('eine laufende Jagd bleibt stehen', (
      WidgetTester tester,
    ) async {
      // Wie die laufende Rallye der Quelle: „Ein laufendes Rallye-Spiel
      // bleibt gespeichert“ (`screen-challenge.jsx:2596`).
      final _OverviewCounter overview = _OverviewCounter();
      addTearDown(overview.dispose);
      await pump(
        tester,
        overview: overview,
        seededRun: HuntRun.start(_testPlan(stopCount: 3), startedAt: _start),
      );
      expect(find.byType(HuntPauseView), findsOneWidget);

      overview.bump();
      await tester.pumpAndSettle();

      expect(find.byType(HuntPauseView), findsOneWidget);
      expect(find.byType(ChallengeSetupView), findsNothing);
    });
  });

  group('Maße', () {
    // Muster 1 und 2 aus `REBUILD_STATUS.md`: ein Umbruch ist kein Überlauf,
    // und ein `Stack` beschneidet lautlos. Deshalb wird hier beides geprüft,
    // die Ausnahme **und** die Rechtecke der gezeichneten Absätze.
    for (final Size size in <Size>[
      const Size(390, 844),
      const Size(360, 640),
      const Size(320, 568),
    ]) {
      for (final double scale in <double>[1, 2]) {
        testWidgets(
          'der Assistent auf ${size.width.toInt()} bei Schrift $scale läuft nicht '
          'über',
          (WidgetTester tester) async {
            await pump(tester, size: size, textScale: scale);
            expect(tester.takeException(), isNull);
            _expectInsideScreen(tester, size);
          },
        );
      }
    }
  });
}

/// Ist der Startknopf bedienbar?
bool _startEnabled(WidgetTester tester) {
  final PrimaryButton button = tester.widget<PrimaryButton>(
    find.byKey(ChallengeSetupView.startKey),
  );
  return button.onPressed != null;
}

double _startOpacity(WidgetTester tester) {
  return tester
      .widget<Opacity>(
        find.ancestor(
          of: find.byKey(ChallengeSetupView.startKey),
          matching: find.byType(Opacity),
        ),
      )
      .opacity;
}

/// Kein gezeichneter Absatz ragt waagerecht aus dem Bildschirm.
///
/// Senkrecht darf er das, der Bildschirm scrollt. Waagerecht nicht: dort gibt
/// es keinen Ausweg, und genau dort schneidet ein `Stack` lautlos ab.
void _expectInsideScreen(WidgetTester tester, Size size) {
  void walk(RenderObject object) {
    if (object is RenderParagraph) {
      final Offset topLeft = object.localToGlobal(Offset.zero);
      expect(
        topLeft.dx,
        greaterThanOrEqualTo(-0.5),
        reason: 'links draußen: "${object.text.toPlainText()}"',
      );
      expect(
        topLeft.dx + object.size.width,
        lessThanOrEqualTo(size.width + 0.5),
        reason: 'rechts draußen: "${object.text.toPlainText()}"',
      );
    }
    object.visitChildren(walk);
  }

  walk(tester.renderObject(find.byType(ChallengesPage)));
}

const City _muenchen = City(
  id: CityId('id-muenchen'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{'de': 'München', 'en': 'Munich'},
);

const City _rom = City(id: CityId('id-rom'), slug: 'rom', name: 'Rom');

class _FixedLocation implements LocationService {
  const _FixedLocation(this.position);

  final DevicePosition position;

  @override
  Stream<DevicePosition> positionUpdates() =>
      Stream<DevicePosition>.value(position);
}

class _StreamLocation implements LocationService {
  const _StreamLocation(this.positions);

  final Stream<DevicePosition> positions;

  @override
  Stream<DevicePosition> positionUpdates() => positions;
}

/// Ein Bestand, aus dem der Generator eine Jagd über fünf Stationen bauen kann.
///
/// Fünf mal fünf Fakten im Abstand von 300 Metern um den Marienplatz, also
/// diagonal 424 und damit fast genau der bevorzugte Abstand des Generators
/// (`hunt-generator.jsx:126`). Dieselbe Anlage wie in
/// `hunt_route_generator_test.dart`.
List<Fact> _munichFacts({
  bool withCity = true,
  String citySpelling = 'München',
}) {
  const double metersPerDegreeLatitude = 2 * 3.141592653589793 * 6371000 / 360;
  final List<Fact> facts = <Fact>[];
  int id = 1;
  for (int row = -2; row <= 2; row++) {
    for (int column = -2; column <= 2; column++) {
      facts.add(
        Fact(
          id: FactId(id),
          content: FactText(title: 'Fakt $id'),
          city: withCity ? FactCity(citySpelling) : null,
          coordinates: FactCoordinates(
            latitude: 48.1374 + row * 300 / metersPerDegreeLatitude,
            longitude:
                11.5755 + column * 300 / (metersPerDegreeLatitude * 0.6675),
          ),
          puzzles: const <FactPuzzle>[
            FactPuzzle(
              question: 'Wie viele Löwen bewachen das Tor?',
              type: 'inschrift',
              confidence: 'curated',
            ),
          ],
        ),
      );
      id++;
    }
  }
  return facts;
}

/// Ein [HuntPlan] mit [stopCount] Stationen, für die Verzweigungstests im
/// Zustand des Reiters. Anders als [_munichFacts] geht es hier nicht um den
/// Generator, sondern nur darum, einen gültigen [HuntRun] zu bauen.
HuntPlan _testPlan({required int stopCount, FactCity? city}) {
  return HuntPlan(
    stops: <HuntStop>[
      for (int i = 1; i <= stopCount; i++)
        HuntStop(
          fact: Fact(
            id: FactId(i),
            content: FactText(title: 'Fakt $i'),
            city: city,
            coordinates: FactCoordinates(latitude: 48.0 + i, longitude: 11.0),
            puzzles: const <FactPuzzle>[
              FactPuzzle(
                question: 'Wie viele Löwen bewachen das Tor?',
                type: 'inschrift',
                confidence: 'curated',
              ),
            ],
          ),
          puzzle: const FactPuzzle(
            question: 'Wie viele Löwen bewachen das Tor?',
            type: 'inschrift',
            confidence: 'curated',
          ),
        ),
    ],
    difficulty: PuzzleDifficulty.leicht,
    duration: HuntDuration.thirty,
  );
}

/// Der Zähler der Shell im Kleinen: [bump] ist ein erneuter Tipp, [rebuild]
/// ein Neuaufbau ohne Tipp.
class _OverviewCounter extends ChangeNotifier {
  int value = 0;

  void bump() {
    value++;
    notifyListeners();
  }

  void rebuild() => notifyListeners();
}

final DateTime _start = DateTime(2026, 12, 16, 12);
