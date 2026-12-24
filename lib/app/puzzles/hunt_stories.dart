/// Wann eine Geschichte während der Schnitzeljagd aufgeht (E-520).
library;

import 'dart:async';

import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob die Jagd die Geschichte des Fakts [factId] zeigen darf.
bool huntStoryIsOpen(ProviderContainer container, int factId) {
  final bool isCollected = container
      .read(collectedFactsProvider)
      .contains(FactId(factId));
  return container
          .read(huntRunProvider)
          ?.stops
          .any(
            (HuntRunStop stop) =>
                stop.stop.fact.id.value == factId &&
                stop.opensStory(isCollected: isCollected),
          ) ??
      false;
}

/// Fängt den Tipp auf einen Ballon ab, dessen Rätsel in der Jagd noch offen
/// ist: Die Geschichte verriete die Antwort. `false`, wenn der Fakt mit der
/// Jagd nichts zu tun hat.
///
/// An der aktuellen Station geht statt der Geschichte das Rätsel auf. Eine
/// spätere bleibt zu, mit dem Grund: Sie außer der Reihe zu lösen, ließe die
/// Stationen davor liegen.
bool openHuntStation(BuildContext context, WidgetRef ref, int factId) {
  final HuntRun? run = ref.read(huntRunProvider);
  if (run == null || ref.read(groupRoundRunningProvider)) {
    return false;
  }
  final int index = run.stops.indexWhere(
    (HuntRunStop stop) =>
        stop.stop.fact.id.value == factId &&
        stop.status == HuntStopStatus.pending,
  );
  if (index < 0) {
    return false;
  }
  if (index == run.currentStopIndex) {
    unawaited(HuntPuzzleRoute(stopIndex: index).push<void>(context));
  } else {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          ref.read(appStringsProvider).text('hunt.story.afterPuzzle'),
        ),
      ),
    );
  }
  return true;
}
