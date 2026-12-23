/// Ein Handy vor der Runde: Konto, Standort und Route sind Stellvertreter,
/// der Server ist die Attrappe.
library;

import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'in_memory_rally_world.dart';
import 'rally_game.dart';
import 'rally_world.dart';

/// Was die App um die Seiten herum anschließt, zum Umstellen im Test.
final class SetupPhone {
  /// Ein Handy an [rounds].
  SetupPhone(this.rounds);

  /// Das Handy von [player].
  SetupPhone.of(RallyPlayer player) : rounds = player.phone {
    if (player.person.isGuest) {
      account = null;
    }
  }

  /// Der Server.
  RallyRounds rounds;

  /// Wer angemeldet ist.
  String? account = 'konto';

  /// Wo es steht.
  RoundPosition position = const PositionKnown(testStart, accuracyMeters: 12);

  /// Baut Routen.
  AsyncValue<RoundRoutePlanner> planner =
      const AsyncLoading<RoundRoutePlanner>();

  /// Wonach gefragt wurde.
  final List<RouteWish> wishes = <RouteWish>[];

  /// Baut Routen aus [stations], immer drei in ihrer Reihenfolge.
  void buildFrom(List<TestStation> stations) =>
      planner = AsyncData<RoundRoutePlanner>((RouteWish wish) {
        wishes.add(wish);
        final List<RouteStation> left = <RouteStation>[
          for (final (int i, TestStation station) in stations.indexed)
            if (!wish.shown.contains(station.versionId) &&
                !wish.refused.contains(station.versionId))
              RouteStation(
                puzzleVersionId: station.versionId,
                point: RoundPoint(
                  wish.start.latitude + (i + 1) * 0.0015,
                  wish.start.longitude + (i.isEven ? 0.001 : -0.001),
                ),
              ),
        ];
        return left.length < 3
            ? null
            : RoundRoute(
                cityId: testCity,
                start: wish.start,
                stations: left.take(3).toList(),
                lengthMeters: 1840,
                time: const Duration(minutes: 41),
              );
      });

  /// Die Anschlüsse. Nach einer Änderung [refresh] rufen.
  List<Override> get overrides => <Override>[
    rallyRoundsProvider.overrideWith((_) => rounds),
    roundAccountProvider.overrideWith((_) => account),
    roundPositionProvider.overrideWith((_) => position),
    roundRoutePlannerProvider.overrideWith((_) => planner),
  ];

  /// Übernimmt geänderte Anschlüsse.
  void refresh(ProviderContainer container) => container
    ..invalidate(rallyRoundsProvider)
    ..invalidate(roundAccountProvider)
    ..invalidate(roundPositionProvider)
    ..invalidate(roundRoutePlannerProvider);
}
