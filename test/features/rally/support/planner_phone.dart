/// Ein Handy, auf dem jemand eine Rallye plant.
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/data/in_memory/rally_puzzle.dart';
import 'package:fact_app/features/rally/data/key_value_plan_draft_store.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'in_memory_rally_world.dart';
import 'plans.dart';
import 'rally_world.dart';
import 'unsteady_plans.dart';

const List<String> _hooks = <String>[
  'Hier stand einmal ein Tor, das niemand vermisst hat.',
  'Der Löwe schaut seit 1862 in die falsche Richtung.',
  'Unter diesem Platz liegt ein vergessener Bach.',
  'Ein Bäcker hat diese Mauer mit Mehl bezahlt.',
  'Wer genau hinsieht, findet eine Kanonenkugel.',
];

const List<String> _categories = <String>[
  'Architektur',
  'Geschichte',
  'Kunst & Kultur',
  'Kurioses',
];

/// Eine Innenstadt aus [count] Orten im Umkreis von [radius] Metern, mit festem
/// Zufall. Die Kennungen beginnen bei [first].
List<PlanFact> town(
  int count, {
  double radius = 1100,
  int seed = 5,
  int first = 1,
  CityId city = testCity,
  double east = 0,
}) {
  final math.Random random = math.Random(seed);
  double off() => (random.nextDouble() * 2 - 1) * radius;
  return <PlanFact>[
    for (int id = first; id < first + count; id++)
      PlanFact(
        station: StationFact(
          factId: id,
          place: 'Ort $id',
          point: metersOff(east + off(), off()),
          puzzles: <StationPuzzle>[
            StationPuzzle(id: 'p$id', question: 'Was hält die Figur $id?'),
          ],
        ),
        cityId: city,
        category: _categories[id % _categories.length],
        hook: _hooks[id % _hooks.length],
      ),
  ];
}

/// Siehe Bibliothek.
final class PlannerPhone {
  PlannerPhone._(this.world, this.server, this.net, this.storage);

  /// Ein Handy mit Konto, dessen Stadt [facts] hat.
  static Future<PlannerPhone> of(
    List<PlanFact> facts, {
    InMemoryRallyWorld? world,
    KeyValueStore? storage,
    bool isGuest = false,
  }) async {
    final InMemoryRallyWorld w = world ?? InMemoryRallyWorld();
    final RallyPlans server = await w.plans(
      isGuest ? Person.guest('Anna') : Person.account('Anna'),
    );
    final PlannerPhone phone = PlannerPhone._(
      w,
      server,
      UnsteadyPlans(server),
      storage ?? InMemoryKeyValueStore(),
    )..account = isGuest ? null : 'anna';
    return phone..learn(facts);
  }

  /// Der gespielte Server.
  final InMemoryRallyWorld world;

  /// Die Pläne ohne Umweg.
  final RallyPlans server;

  /// Der Weg dorthin.
  final UnsteadyPlans net;

  /// Was am Gerät liegt.
  final KeyValueStore storage;

  /// Wer angemeldet ist.
  String? account;

  /// Die geladenen Fakten.
  AsyncValue<PlanFacts> facts = const AsyncLoading<PlanFacts>();

  /// Bekannte Orte.
  List<OwnPlace> places = <OwnPlace>[
    const OwnPlace(planStart, name: 'Marienplatz'),
    OwnPlace(metersOff(600, 200), name: 'Isartor'),
    OwnPlace(metersOff(9000, 0), name: 'Tierpark'),
  ];

  /// Was schon verabredet ist.
  List<RoundSnapshot> appointments = <RoundSnapshot>[];

  /// Handy und Server kennen ab jetzt genau [facts].
  void learn(List<PlanFact> facts) {
    this.facts = AsyncData<PlanFacts>(PlanFacts(facts));
    world.server.addPuzzles(<RallyPuzzle>[
      for (final PlanFact fact in facts)
        for (final StationPuzzle puzzle in fact.station.puzzles)
          RallyPuzzle(
            puzzleId: puzzle.id,
            versionId: 'v-${puzzle.id}',
            factId: fact.station.factId,
            cityId: fact.cityId,
            point: fact.station.point,
            grading: PuzzleGrading.text,
            texts: <String, RallyPuzzleText>{
              for (final String language in <String>['de', 'en'])
                language: RallyPuzzleText(
                  place: fact.station.place,
                  question: puzzle.question,
                  explanation: '',
                  accepted: const <String>['7'],
                ),
            },
          ),
    ]);
  }

  /// Die Anschlüsse.
  List<Override> get overrides => <Override>[
    rallyRoundsProvider.overrideWith((_) => throw UnimplementedError()),
    rallyPlansProvider.overrideWith((_) => net),
    appointmentsProvider.overrideWith((_) => appointments),
    rallyAccountProvider.overrideWith((_) => account),
    roundAccountProvider.overrideWith((_) => account),
    planDraftStoreProvider.overrideWith(
      (Ref ref, String? account) =>
          KeyValuePlanDraftStore(storage, account: account),
    ),
    planFactsProvider.overrideWith((_) => facts),
    planPlacesProvider.overrideWith((_) => places),
    planHomeProvider.overrideWith(
      (_) => (id: testCity, name: 'München', center: planStart),
    ),
  ];

  /// Die App ohne Oberfläche.
  ProviderContainer start() =>
      ProviderContainer(
          retry: (_, _) => null,
          overrides: <Override>[
            ...overrides,
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
          ],
        )
        ..listen(planDraftsProvider, (_, _) {})
        ..listen(rallyPlannerProvider, (_, _) {});
}

/// Der Vorschlag für den Namen, solange es nur um den Ablauf geht.
String plainTitleOf(PlanOccasion occasion) => 'Titel ${occasion.name}';
