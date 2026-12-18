import 'dart:async';

import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_repository.dart';

/// Medaillen je Konto, ohne Netz. [error] lässt jede Anfrage scheitern,
/// [gate] hält sie an, bis der Test es öffnet.
class FakeMedalRepository implements MedalRepository {
  /// Stand je Konto.
  final Map<String, MedalBoard> boards = <String, MedalBoard>{};

  /// Alle Anfragen in Reihenfolge.
  final List<String> calls = <String>[];

  /// Lässt die nächste Anfrage scheitern.
  Object? error;

  /// Hält Anfragen an, solange gesetzt.
  Completer<void>? gate;

  @override
  Future<MedalBoard> mine(String account) async {
    calls.add(account);
    final Completer<void>? waiting = gate;
    if (waiting != null) {
      await waiting.future;
    }
    final Object? failure = error;
    if (failure != null) {
      throw failure;
    }
    return boards[account] ??
        const MedalBoard(
          medals: <MedalProgress>[],
          cities: <CityMedalProgress>[],
          citySteps: <int>[10, 25, 50, 80],
        );
  }
}

/// Eine Übersicht mit der Medaille [key] auf [tier].
MedalBoard medalBoardWith({
  String key = 'collector',
  MedalTier? tier = MedalTier.bronze,
  int value = 12,
  List<CityMedalProgress> cities = const <CityMedalProgress>[],
}) => MedalBoard(
  medals: <MedalProgress>[
    MedalProgress(
      key: key,
      title: 'Geschichtensammler',
      thresholds: const <int>[10, 50, 200, 750],
      value: value,
      tier: tier,
    ),
    const MedalProgress(
      key: 'nightowl',
      title: 'Nachteule',
      thresholds: <int>[1, 10, 30, 100],
      value: 0,
    ),
  ],
  cities: cities,
  citySteps: const <int>[10, 25, 50, 80],
);
