import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_city.dart';
import 'package:fact_app/features/challenges/application/hunt_hotspot.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_playable_puzzles.dart';
import 'package:fact_app/features/challenges/application/hunt_route_generator.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/application/hunt_start_options.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/notifiers/hunt_start_providers.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_setup_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_toast.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_far_start_dialog.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pause_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_result_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_start_point_view.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Challenge-Reiter, `02_Frontend/app/screen-challenge.jsx`.
///
/// Zeigt den Assistenten und, nachdem er zu Ende bedient ist, den
/// Startpunkt-Picker. Beides ist **ein** Bildschirm mit Zustand und keine
/// zweite Route: die Quelle schaltet `view` um (`:4153`, `:4319-4329`,
/// `:4423-4447`), und E-25 hat die öffentliche Routenfläche auf sieben Pfade
/// festgelegt.
///
/// ## Die laufende Jagd geht vor Assistent und Picker (`:4292-4317`)
///
/// `huntRunProvider` entscheidet, was dieser Reiter zeigt: läuft keine Jagd,
/// bleibt alles wie zuvor (Assistent oder Picker über [_choice]); läuft eine
/// und ist sie fertig ([HuntRun.isFinished]), zeigt der Reiter [HuntResultView];
/// läuft sie noch, zeigt er [HuntPauseView]. Diese Prüfung steht **vor** der
/// Fallunterscheidung nach [_choice] und nicht daneben, exakt wie die Quelle
/// mit ihrem frühen `if (activeHunt)`.
///
/// **Warum `huntRunProvider` und nicht `activeHuntProvider` (Entscheidung
/// 1 aus Schritt 39).** `activeHuntProvider` liefert auch eine aus dem
/// Speicher wiederhergestellte Jagd, und die trägt weder Stationszustände
/// noch Punkte, also genau das, was diese beiden Bildschirme brauchen.
///
/// `HuntPill` liest ebenfalls `huntRunProvider` (`hunt_pill.dart:136`), und
/// `activeHuntProvider` hat in `lib/` keinen Verbraucher. Nach einem Neustart
/// stellt `HuntRunNotifier` die Jagd vollständig wieder her, mit
/// Stationszuständen und Coins (E-65), und dieser Reiter zeigt sie dann wie
/// vor dem Neustart.
///
/// ## Mit Freunden
///
/// Die Runde mit Freunden steht hinter dem Schalter `rally` (P126) und davor,
/// siehe `lib/app/rally/rally_play_tab.dart` und [ChallengesPage.onBackToStart].
class ChallengesPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const ChallengesPage({
    required this.onBackToMap,
    required this.onOpenStory,
    this.overviewRequests = 0,
    this.onBackToStart,
    this.mayStart,
    super.key,
  });

  /// „Zurück zur Karte“ in der pausierten Jagd.
  ///
  /// Kommt aus `lib/app/routing/`, weil die Route der Karte der App gehört
  /// und kein Feature `lib/app/` importiert (P18). Verpflichtend wie
  /// `DailyPage.onBackToMap`: ein Knopf ohne Ziel wäre ein stiller Defekt.
  final VoidCallback onBackToMap;

  /// Öffnet die Geschichte einer erledigten Station (E-520). Die Route gehört
  /// der App.
  final ValueChanged<int> onOpenStory;

  /// Wie oft der Spielen-Tab erneut angetippt wurde, während er aktiv war.
  ///
  /// Steigt der Wert, steht wieder der leere Assistent da: der
  /// Startpunkt-Picker schließt, der Assistent beginnt vorn. Eine laufende
  /// Jagd bleibt, wie die laufende Rallye der Quelle
  /// (`screen-challenge.jsx:2595-2601`). Die Quelle verlässt beim erneuten
  /// Tipp nur die Rallye, die es nach E3 in v1 nicht gibt; gebaut ist ihre
  /// Regel „zurück an dessen Anfang“ (`app.jsx:868-869`), siehe
  /// `docs/rebuild/p32-tabs.md`. Nur die Änderung zählt, nicht der Wert.
  final int overviewRequests;

  /// Zur Auswahl „Alleine oder mit Freunden“ (P126). `null`: Es gibt keine.
  final VoidCallback? onBackToStart;

  /// Wird gefragt, bevor eine Jagd beginnt. `null` heißt immer ja. Die App
  /// fragt hier, ob ein laufender Rundgang enden soll (P125).
  final Future<bool> Function()? mayStart;

  /// Die Meldung, für Tests.
  static const Key toastKey = Key('challenges-toast');

  @override
  ConsumerState<ChallengesPage> createState() => _ChallengesPageState();
}

/// Was der Assistent an den Picker weiterreicht.
///
/// `handleSetupStart` merkt sich in der Quelle dieselben Werte im Zustand des
/// Bildschirms (`:4319-4321`) und benutzt sie erst in `handleHotspotPick`
/// (`:4331-4358`). Der Modus fehlt, weil dieser Assistent nur den Solo-Pfad
/// zu Ende führt, und `routeKey` fehlt mit den kuratierten Themenrouten.
typedef _HuntChoice = ({
  PuzzleDifficulty difficulty,
  HuntDuration duration,
  Set<FactCategory> categories,
});

class _ChallengesPageState extends ConsumerState<ChallengesPage> {
  /// `view`, `:4153`. `null` heißt Assistent, sonst Picker.
  _HuntChoice? _choice;

  /// Wo man stand, als die Liste der Startpunkte aufging. Solange sie offen
  /// ist, bleibt ihre Reihenfolge (E-525).
  ({MapPosition? position})? _openedAt;

  /// `chalToast`, `:4163`.
  String? _toast;

  Timer? _toastTimer;

  @override
  void didUpdateWidget(ChallengesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.overviewRequests != widget.overviewRequests) {
      // Der Picker schließt. Kein `setState`: `didUpdateWidget` läuft
      // unmittelbar vor `build`.
      _choice = null;
    }
  }

  @override
  void dispose() {
    // Ohne das überlebt der Zeitgeber den Baum, und im Test heißt das
    // „A Timer is still pending".
    _toastTimer?.cancel();
    super.dispose();
  }

  /// `showChalToast`, `:4164-4167`.
  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(ChallengeToast.visibleFor, () {
      if (mounted) {
        setState(() => _toast = null);
      }
    });
  }

  /// `handleSetupStart` für den Solo-Pfad, `:4319-4329`.
  void _onSetupDone(
    PuzzleDifficulty difficulty,
    HuntDuration duration,
    Set<FactCategory> categories,
  ) {
    setState(() {
      _choice = (
        difficulty: difficulty,
        duration: duration,
        categories: categories,
      );
      _openedAt = null;
    });
  }

  /// `handleHotspotPick`, `:4331-4358`.
  ///
  /// ## Der Empfänger
  ///
  /// Die Quelle reicht die erzeugte Jagd mit `onHuntStart(generated)`
  /// (`:4354`) eine Ebene höher, und der Kartenbildschirm spielt sie. Hier ist
  /// `huntRunProvider` (`active_hunt_providers.dart`) der Besitzer des
  /// Zustands (ADR-007, ADR-009, D-16): [HuntRunNotifier.start] setzt den Lauf,
  /// `ChallengesPage.build` sieht ihn über `huntRunProvider` und zeigt ab dem
  /// nächsten Bild [HuntPauseView] statt des Pickers, siehe den Klassenkopf.
  ///
  /// Findet der Generator keine einzige Station, zeigt die Quelle eine kurze
  /// Meldung und schickt zurück in den Assistenten (`:4347-4352`), hier genauso.
  ///
  /// [cityFacts] sind die Fakten **einer** Stadt, siehe [factsInCity].
  void _startHunt(_HuntChoice choice, MapPosition point, List<Fact> cityFacts) {
    final AppStrings strings = ref.read(appStringsProvider);
    final String languageCode = strings.language.code;
    final PuzzleProgressBook progress = ref.read(
      puzzleProgressProvider(ref.read(progressionAccountProvider)),
    );
    final DateTime now = ref.read(puzzleClockProvider)();
    final HuntPlan? plan = generateHuntRoute(
      facts: cityFacts,
      difficulty: choice.difficulty,
      duration: choice.duration,
      startNear: point,
      categories: choice.categories,
      known: ref.read(collectedFactsProvider).toSet(),
      random: ref.read(huntRandomProvider),
      isPlayable: (FactPuzzle puzzle) => isPuzzleWorthAStation(
        puzzle,
        languageCode: languageCode,
        progress: progress.byPuzzleId,
        now: now,
      ),
    );

    if (plan == null) {
      // `:4347`: die Quelle prüft `!generated || !generated.stops ||
      // generated.stops.length === 0`. [generateHuntRoute] fasst alle drei zu
      // `null` zusammen. Der Nutzer muss erfahren, woran es liegt, sonst hält
      // er die ganze Stadt für leer (E-131, E-136).
      final NoHuntReason reason = whyNoHunt(
        facts: cityFacts,
        categories: choice.categories,
        languageCode: languageCode,
      );
      _showToast(
        strings.text(switch (reason) {
          NoHuntReason.noPuzzles => 'hunt.gen.noFacts',
          NoHuntReason.noneForThemes => 'challenge.genre.noMatch',
          NoHuntReason.noneInLanguage => 'hunt.gen.noneInLanguage',
          NoHuntReason.allDone => 'hunt.gen.allDone',
        }),
      );
      setState(() => _choice = null);
      return;
    }

    // Eine zu kurze Jagd ist kein Fehlschlag, aber sie wird gesagt, wie in der
    // PWA vom Oktober (`hunt.gen.fewer`). Eine Station weniger, die trotzdem
    // die ganze Zeit füllt, ist nicht kürzer.
    // Dasselbe gilt, wenn der Stand des Kontos nie ankam: dann sind womöglich
    // gelöste Rätsel dabei.
    final List<String> notes = <String>[
      if (isHuntShorterThanAsked(plan, point))
        strings.plural('hunt.gen.fewer', plan.stops.length),
      if (!progress.isComplete) strings.text('hunt.gen.progressUnknown'),
    ];
    unawaited(_launch(plan, notes, walk: huntFirstWalkMinutes(plan, point)));
  }

  /// Startet [plan] und führt auf die Karte, wo die Jagd stattfindet, wie
  /// `huntStart` (`app.jsx:1467-1471`). Ohne das stand man vor einer Liste
  /// leerer Stationen (E-522).
  ///
  /// Passt der Weg zur ersten Station ([walk] Minuten) nicht in die gewählte
  /// Zeit, sagt es vorher ein Dialog.
  Future<void> _launch(
    HuntPlan plan,
    List<String> notes, {
    required double walk,
  }) async {
    if (!isFirstWalkWithin(walk, plan.duration)) {
      final bool goes = await HuntFarStartDialog.ask(
        context,
        strings: ref.read(appStringsProvider),
        walkMinutes: walk.round(),
        huntMinutes: plan.duration.minutes,
      );
      if (!goes || !mounted) {
        return;
      }
    }
    final Future<bool> Function()? mayStart = widget.mayStart;
    if (mayStart != null && !await mayStart()) {
      return;
    }
    if (!mounted) {
      return;
    }
    // Der Zustand steht sofort, nur das Speichern läuft weiter. Schlägt es
    // fehl, meldet das der Speicher selbst an die Diagnose.
    unawaited(ref.read(huntRunProvider.notifier).start(plan));
    if (ref.read(huntRunProvider) == null) {
      return;
    }
    if (notes.isNotEmpty) {
      // Nicht [_showToast]: der bliebe auf dieser Seite zurück.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(notes.join('\n'))));
    }
    widget.onBackToMap();
  }

  @override
  Widget build(BuildContext context) {
    // Die Auswahl gilt für eine Jagd. Bliebe sie stehen, stünde man nach
    // „Fertig“ mitten in der alten (E-522).
    ref.listen(huntRunProvider, (_, HuntRun? next) {
      if (next != null) {
        _choice = null;
      }
    });
    final HuntRun? run = ref.watch(huntRunProvider);
    final _HuntChoice? choice = _choice;
    final String? toast = _toast;

    return Stack(
      children: <Widget>[
        // Die Meldung liegt über allen drei Zweigen, `:4163-4167` und der
        // ganze `<Stack>` der Quelle, unverändert seit Schritt 35.
        if (run != null && run.isFinished)
          HuntResultView(
            run: run,
            onClose: _endHunt,
            onOpenStory: widget.onOpenStory,
          )
        else if (run != null)
          HuntPauseView(
            run: run,
            cityName: huntCityName(
              run.plan,
              ref.watch(citiesProvider).value ?? const <City>[],
              ref.watch(appLanguageProvider).code,
            ),
            onBackToMap: widget.onBackToMap,
            onAbort: _endHunt,
            onOpenStory: widget.onOpenStory,
            onPlayWithFriends: widget.onBackToStart,
          )
        else ...<Widget>[
          // Bleibt unsichtbar stehen, solange der Picker offen ist. So ist die
          // Auswahl noch da, wenn es zu ihr keine Jagd gibt (E-137).
          Offstage(offstage: choice != null, child: _setup()),
          if (choice == null)
            if (widget.onBackToStart case final VoidCallback back)
              PopScope<Object?>(
                canPop: false,
                onPopInvokedWithResult: (bool didPop, _) {
                  if (!didPop) {
                    back();
                  }
                },
                child: const SizedBox.shrink(),
              ),
          if (choice != null)
            // J116: wie der Pfeil oben, sonst ginge die Zurück-Taste hier an
            // der eigenen Seite vorbei.
            PopScope<Object?>(
              canPop: false,
              onPopInvokedWithResult: (bool didPop, _) {
                if (!didPop) {
                  setState(() => _choice = null);
                }
              },
              child: _picker(choice),
            ),
        ],
        if (toast != null)
          Positioned(
            top: ChallengeToast.topOffset,
            left: ChallengeToast.horizontalInset,
            right: ChallengeToast.horizontalInset,
            child: Center(
              child: ChallengeToast(
                key: ChallengesPage.toastKey,
                message: toast,
              ),
            ),
          ),
      ],
    );
  }

  /// `onHuntAbort`, `:4300` und `:4312`: die Quelle ruft für „Ja, abbrechen"
  /// und für „Fertig" denselben Rückruf, ohne zwischen Abbruch und
  /// planmäßigem Ende zu unterscheiden. [HuntRunNotifier.end] räumt in beiden
  /// Fällen dasselbe auf: Zustand löschen, Speicher leeren.
  ///
  /// `unawaited` aus demselben Grund wie in [_startHunt], und hier ist die
  /// Klammer auch das einzige Zeichen, das es sagt: ohne sie fiele das Future
  /// still weg, und kein Lint meldet das, weil diese Methode nicht `async`
  /// ist.
  void _endHunt() => unawaited(ref.read(huntRunProvider.notifier).end());

  Widget _setup() {
    final City? city = ref.watch(huntCityProvider);
    final List<Fact> facts =
        ref.watch(allFactsProvider).value ?? const <Fact>[];
    final List<FactTopic> topics = city == null
        ? const <FactTopic>[]
        : playableTopics(
            factsInCity(facts, city),
            languageCode: ref.watch(appLanguageProvider).code,
          );
    return ChallengeSetupView(
      // Solange nichts geladen ist, weiß niemand, was fehlt.
      topics: topics.isEmpty ? FactTopic.values : topics,
      // Der Assistent hält seine Auswahl selbst. Ein neuer Schlüssel je
      // erneutem Tipp auf den Tab baut ihn frisch auf.
      key: ValueKey<int>(widget.overviewRequests),
      cityName: city?.nameIn(ref.watch(appLanguageProvider).code),
      onStart: _onSetupDone,
      onBack: widget.onBackToStart,
    );
  }

  /// `view === 'hotspot'`, `:4441-4446`.
  ///
  /// Beide Eingaben sind bewusst **weich**: solange die Fakten laden, wird mit
  /// einer leeren Liste gerechnet, und ohne Ortung fehlt „Hier wo ich bin".
  /// Genau so verhält sich die Quelle, deren `window.FACTS` beim ersten
  /// Rendern ebenfalls leer sein kann und deren `userPosition` `undefined`
  /// ist, bis die erste Ortung eintrifft. Ein Ladebildschirm davor wäre neues
  /// Verhalten.
  ///
  /// Ein Fehlschlag beim Laden führt damit auf dieselbe Anzeige wie „noch
  /// nichts geladen". Sichtbar wird er trotzdem, nur eine Stufe später: ohne
  /// Fakten liefert der Generator `null`, und dann steht die Meldung da.
  ///
  /// Ohne Stadt gibt es nichts zu wählen (`screen-challenge.jsx:1209-1223`).
  /// Die Quelle bittet dann immer um den Standort, auch wenn er längst da ist
  /// und nur keine Stadt in der Nähe liegt. Hier steht die Bitte nur, solange
  /// er wirklich fehlt. Ist er da, sagt [_noCityTextKey], woran es liegt.
  Widget _picker(_HuntChoice choice) {
    final List<Fact> facts =
        ref.watch(allFactsProvider).value ?? const <Fact>[];
    // Die App kennt den Ort meist schon. Der eigene Strom braucht nach dem
    // Öffnen ein paar Sekunden, und dann rutschte die Liste (E-525).
    final MapPosition? position =
        ref.watch(huntUserPositionProvider).value ??
        switch (ref.watch(cityPositionProvider)) {
          null => null,
          final CityPoint known => MapPosition(
            latitude: known.latitude,
            longitude: known.longitude,
          ),
        };
    final City? city = ref.watch(huntCityProvider);
    if (city == null) {
      final AsyncValue<List<City>> cities = ref.watch(citiesProvider);
      return HuntStartPointView(
        options: const <HuntStartOption>[],
        // Ohne Städteliste steht noch nicht fest, ob hier eine liegt.
        isLocating: position == null || (!cities.hasValue && !cities.hasError),
        emptyTextKey: _noCityTextKey(cities),
        onPick: (_) {},
        onBack: () => setState(() => _choice = null),
      );
    }

    return HuntStartPointView(
      options: huntStartOptions(
        hotspots: huntHotspotsForCity(
          FactCity(city.name, id: city.id, serverSlug: city.slug),
        ),
        facts: facts,
        userPosition: position,
        openedAt: _openedAt ??= (position: position),
      ),
      steps: widget.onBackToStart == null ? 2 : 3,
      onPick: (MapPosition point) =>
          _startHunt(choice, point, factsInCity(facts, city)),
      onBack: () => setState(() => _choice = null),
    );
  }

  /// Warum der Picker mit bekanntem Standort keine Stadt hat (J18).
  ///
  /// „Hier gibt es FACT noch nicht“ stimmt nur, wenn die Städte geladen sind
  /// und es welche gibt. Ohne Netz stünde der Satz sonst mitten in München.
  /// Die beiden anderen Texte sind die des Städte-Blatts (J19).
  String _noCityTextKey(AsyncValue<List<City>> cities) {
    final List<City>? known = cities.value;
    if (known == null) {
      return 'map.cities.failed';
    }
    return known.isEmpty ? 'map.cities.empty' : 'challenge.hotspot.noCityHere';
  }
}
