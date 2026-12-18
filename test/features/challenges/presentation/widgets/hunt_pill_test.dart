import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Jagd-Pille, `HuntPill` in `02_Frontend/app/screen-map.jsx:1668-1858`.
///
/// ## Der Rahmen
///
/// `MaterialApp` mit `FactTheme` über einem `Scaffold`, dasselbe Vorbild wie
/// `hunt_start_point_view_test.dart`, damit Farben und Schriftrollen über
/// `Theme.of(context)` wirklich ankommen.
///
/// ## Wie der Jagdzustand hereinkommt
///
/// [huntRunProvider] ist ein `NotifierProvider`, sein Standard `null` (keine
/// laufende Jagd). Ein Test, der eine laufende Jagd braucht, überschreibt ihn
/// mit [_SeededHuntRunNotifier], deren `build()` den vorbereiteten [HuntRun]
/// liefert, statt `null` wie der echte Notifier. Der Schreibweg
/// (`skipStop`, `_apply`) bleibt dabei der echte: nur der Startwert ist
/// gestellt.
void main() {
  Future<ProviderContainer> pumpPill(
    WidgetTester tester, {
    HuntRun? initialRun,
    MapPosition? userPosition,
    ActiveHuntStore? store,
    AppLanguage? language,
    ValueChanged<int>? onOpenPuzzle,
    VoidCallback? onShowResult,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        huntRunProvider.overrideWith(() => _SeededHuntRunNotifier(initialRun)),
        if (store != null) activeHuntStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: HuntPill(
                userPosition: userPosition,
                onOpenPuzzle: onOpenPuzzle ?? (_) {},
                onShowResult: onShowResult ?? () {},
              ),
            ),
          ),
        ),
      ),
    );
    return container;
  }

  group('Ohne laufende Jagd', () {
    testWidgets('zeigt die Pille nichts', (tester) async {
      await pumpPill(tester);

      expect(
        find.descendant(
          of: find.byType(HuntPill),
          matching: find.byType(DecoratedBox),
        ),
        findsNothing,
      );
    });
  });

  group('Die eingeklappte Zeile', () {
    testWidgets('nennt die Station, aber nicht, wohin es geht', (tester) async {
      await pumpPill(
        tester,
        initialRun: HuntRun.start(_plan(stopCount: 3), startedAt: _start),
      );

      expect(find.text('STATION 1 / 3'), findsOneWidget);
      expect(find.text('Finde den nächsten Ort'), findsOneWidget);
      expect(find.textContaining('Fakt 1'), findsNothing);
    });

    testWidgets('leicht mit Nutzerposition und Peilung: Pfeil und Distanz', (
      tester,
    ) async {
      final HuntRun run = HuntRun.start(
        _plan(stopCount: 2, difficulty: PuzzleDifficulty.leicht),
        startedAt: _start,
      );

      await pumpPill(
        tester,
        initialRun: run,
        userPosition: _stationPositionOf(run, offsetMeters: 400),
      );

      // Die Peilung ist **nicht** vorgegeben, sondern gerechnet: die
      // Testvorgabe setzt den Nutzer genau südlich der Station, und
      // `MapPosition.bearingInDegreesTo` liefert dafür 0, also Norden.
      expect(find.text('↑'), findsOneWidget, reason: 'Peilung 0 = Norden');
      expect(find.text('400m'), findsOneWidget);
    });

    testWidgets('mittel mit Nutzerposition und Peilung: Distanz, kein Pfeil', (
      tester,
    ) async {
      // Dieselbe Peilung wie im Leicht-Fall: überlebt die Pflichtmutation
      // "showsArrow ignorieren", zeigt dieser Test trotzdem den Pfeil.
      final HuntRun run = HuntRun.start(
        _plan(stopCount: 2, difficulty: PuzzleDifficulty.mittel),
        startedAt: _start,
      );

      await pumpPill(
        tester,
        initialRun: run,
        userPosition: _stationPositionOf(run, offsetMeters: 400),
      );

      expect(find.text('↑'), findsNothing);
      expect(find.text('400m'), findsOneWidget);
    });

    testWidgets('schwer mit Nutzerposition und Peilung: weder noch', (
      tester,
    ) async {
      final HuntRun run = HuntRun.start(
        _plan(stopCount: 2, difficulty: PuzzleDifficulty.schwer),
        startedAt: _start,
      );

      await pumpPill(
        tester,
        initialRun: run,
        userPosition: _stationPositionOf(run, offsetMeters: 400),
      );

      expect(find.text('↑'), findsNothing);
      expect(find.text('400m'), findsNothing);
    });

    testWidgets('ohne Nutzerposition keine Distanz, auch bei leicht', (
      tester,
    ) async {
      final HuntRun run = HuntRun.start(
        _plan(stopCount: 2, difficulty: PuzzleDifficulty.leicht),
        startedAt: _start,
      );

      await pumpPill(tester, initialRun: run);

      expect(find.text('↑'), findsNothing);
      expect(find.textContaining('m'), findsNothing);
    });

    test('die Distanzformatierung: knapp unter, genau und weit über 1000', () {
      expect(formatHuntPillDistance(999, _strings), '999m');
      expect(formatHuntPillDistance(1000, _strings), '1.0km');
      expect(formatHuntPillDistance(5000, _strings), '5.0km');
    });

    test(
      'der Pfeil zeigt die richtige Glyphe für mindestens zwei Peilungen',
      () {
        expect(huntArrowGlyphFor(0), '↑');
        expect(huntArrowGlyphFor(90), '→');
        expect(huntArrowGlyphFor(180), '↓');
      },
    );
  });

  group('Ankunft', () {
    for (final PuzzleDifficulty difficulty in PuzzleDifficulty.values) {
      testWidgets('${difficulty.code}: bis 150 m geht das Rätsel auf', (
        tester,
      ) async {
        final HuntRun run = HuntRun.start(
          _plan(stopCount: 2, difficulty: difficulty),
          startedAt: _start,
        ).skipStop(0, at: _start);
        final List<int> opened = <int>[];

        await pumpPill(
          tester,
          initialRun: run,
          userPosition: _stationPositionOf(run, offsetMeters: 149),
          onOpenPuzzle: opened.add,
        );
        expect(find.text('Du bist da. Löse das Rätsel!'), findsOneWidget);
        await tester.tap(find.byKey(HuntPill.openPuzzleKey));
        expect(opened, <int>[1]);
      });
    }

    testWidgets('weiter weg nicht', (tester) async {
      final HuntRun run = HuntRun.start(_plan(stopCount: 2), startedAt: _start);
      await pumpPill(
        tester,
        initialRun: run,
        userPosition: _stationPositionOf(run, offsetMeters: 151),
      );
      expect(find.byKey(HuntPill.openPuzzleKey), findsNothing);
    });
  });

  testWidgets('am Ende führt die Pille zum Ergebnis', (tester) async {
    int shown = 0;
    await pumpPill(
      tester,
      initialRun: HuntRun.start(
        _plan(stopCount: 1),
        startedAt: _start,
      ).skipStop(0, at: _start),
      onShowResult: () => shown++,
    );
    expect(find.textContaining('Schnitzeljagd geschafft!'), findsOneWidget);
    await tester.tap(find.byKey(HuntPill.resultKey));
    expect(shown, 1);
  });

  group('Ausgeklappt', () {
    Future<void> expand(WidgetTester tester) async {
      await tester.tap(find.byKey(HuntPill.rowKey));
      await tester.pump();
    }

    testWidgets('nur der freie Hinweis, und zwar zur aktuellen Station', (
      tester,
    ) async {
      // E-60. Für die bezahlten gibt es auf dem Server weder Preis noch
      // Abzug, also steht auch keiner da.
      await pumpPill(
        tester,
        initialRun: HuntRun.start(_plan(stopCount: 2), startedAt: _start),
      );
      await expand(tester);

      expect(find.text('Hinweis 1.1'), findsOneWidget);
      expect(find.textContaining('Hinweis 2'), findsNothing);
      expect(find.textContaining('Coins'), findsNothing);
    });

    testWidgets('der Hinweis steht in der Sprache der App, wenn es ihn dort '
        'gibt (E-135)', (tester) async {
      final Fact fact = _fact(1, hints: const <String>['Hinweis 1.1']).copyWith(
        stationHintByLanguage: const <String, String>{
          'de': 'Hinweis 1.1',
          'en': 'Look up.',
        },
      );
      expect(fact.stationHintIn('en'), 'Look up.');
      expect(fact.stationHintIn('de'), 'Hinweis 1.1');
      expect(fact.stationHintIn('it'), isNull);
      expect(
        _fact(1, hints: const <String>['Nur flach']).stationHintIn('de'),
        'Nur flach',
      );
    });

    testWidgets('auf Englisch kein deutscher Hinweis', (tester) async {
      await pumpPill(
        tester,
        initialRun: HuntRun.start(_plan(stopCount: 2), startedAt: _start),
        language: AppLanguage.en,
      );
      await expand(tester);
      expect(find.textContaining('Hinweis'), findsNothing);
      expect(find.text('Take a careful look around you.'), findsOneWidget);
    });

    testWidgets('überspringen fragt erst nach', (tester) async {
      final ProviderContainer container = await pumpPill(
        tester,
        initialRun: HuntRun.start(_plan(stopCount: 2), startedAt: _start),
      );
      await expand(tester);
      await tester.tap(find.byKey(HuntPill.skipKey));
      await tester.pump();
      expect(container.read(huntRunProvider)!.currentStopIndex, 0);

      await tester.tap(find.byKey(HuntPill.confirmSkipKey));
      await tester.pump();
      expect(container.read(huntRunProvider)!.currentStopIndex, 1);
      expect(
        container.read(huntRunProvider)!.stops.first.status,
        HuntStopStatus.skipped,
      );
    });

    testWidgets('scheitert das Speichern, wird es gemeldet', (tester) async {
      final List<FlutterErrorDetails> reported = <FlutterErrorDetails>[];
      await pumpPill(
        tester,
        initialRun: HuntRun.start(_plan(stopCount: 2), startedAt: _start),
        store: _FailingWriteStore(),
      );
      await expand(tester);
      await tester.tap(find.byKey(HuntPill.skipKey));
      await tester.pump();

      final FlutterExceptionHandler? previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      try {
        await tester.tap(find.byKey(HuntPill.confirmSkipKey));
        await tester.pump();
      } finally {
        FlutterError.onError = previous;
      }
      expect(reported.single.exception, isA<StateError>());
    });

    testWidgets('große Schrift auf schmalem Gerät läuft nicht über', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(336, 900)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final HuntRun run = HuntRun.start(_plan(stopCount: 2), startedAt: _start);
      await pumpPill(
        tester,
        initialRun: run,
        userPosition: _stationPositionOf(run, offsetMeters: 100),
      );
      await expand(tester);
      await tester.ensureVisible(find.byKey(HuntPill.skipKey));
      await tester.tap(find.byKey(HuntPill.skipKey));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}

final DateTime _start = DateTime(2026, 12, 16, 12);

/// Ein feststehendes [AppStrings] für den reinen Funktionstest der
/// Distanzformatierung, ohne Widget-Baum.
final _strings = AppStrings.of(AppLanguage.de);

/// Die Position der aktuellen Station des Laufs, um [offsetMeters] nach Norden
/// versetzt (entlang eines Meridians, wo die Großkreisdistanz exakt
/// `Erdradius * Bogenmaß` ist, ohne Rundungsfehler durch eine zweite Achse).
MapPosition _stationPositionOf(HuntRun run, {required double offsetMeters}) {
  final MapPosition station = run.currentStop.stop.position;
  final double deltaLatitude =
      (offsetMeters / MapPosition.earthRadiusInMeters) *
      180 /
      3.141592653589793;
  return MapPosition(
    latitude: station.latitude - deltaLatitude,
    longitude: station.longitude,
  );
}

/// Jede Station trägt ihre eigenen drei Hinweise, `Hinweis {n}.1` bis `.3`.
HuntPlan _plan({
  required int stopCount,
  PuzzleDifficulty difficulty = PuzzleDifficulty.leicht,
}) {
  return HuntPlan(
    stops: <HuntStop>[
      for (int i = 1; i <= stopCount; i++)
        HuntStop(
          fact: _fact(
            i,
            hints: <String>['Hinweis $i.1', 'Hinweis $i.2', 'Hinweis $i.3'],
          ),
          puzzle: _puzzle(),
        ),
    ],
    difficulty: difficulty,
    duration: HuntDuration.thirty,
  );
}

Fact _fact(int id, {required List<String> hints}) => Fact(
  id: FactId(id),
  content: FactText(title: 'Fakt $id'),
  translations: <String, FactText>{'en': FactText(title: 'Fact $id')},
  coordinates: FactCoordinates(latitude: 48.0 + id, longitude: 11.0 + id),
  puzzles: <FactPuzzle>[_puzzle()],
  stationHints: hints,
);

FactPuzzle _puzzle() => const FactPuzzle(
  question: 'Wie viele Löwen bewachen das Tor?',
  type: 'inschrift',
  difficulty: PuzzleDifficulty.leicht,
  confidence: 'curated',
);

/// Ein Speicher, dessen Schreiben scheitert.
class _FailingWriteStore implements ActiveHuntStore {
  @override
  ActiveHunt? readActiveHunt() => null;

  @override
  Future<void> writeActiveHunt(ActiveHunt hunt) =>
      Future<void>.error(StateError('Speichern gescheitert'));

  @override
  Future<void> clearActiveHunt() async {}
}

/// Liefert [initial] als Startwert statt `null`, siehe den Dateikopf.
class _SeededHuntRunNotifier extends HuntRunNotifier {
  _SeededHuntRunNotifier(this.initial);

  final HuntRun? initial;

  @override
  HuntRun? build() => initial;
}
