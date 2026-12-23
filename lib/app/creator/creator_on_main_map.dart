/// Der Creator auf der Hauptkarte: hier treffen sich `creator`, `discovery` und
/// `challenges` (P107).
library;

import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_on_map.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_touch_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Hier weiß ich was“, solange auf der Karte nichts anderes läuft.
class StoryPromptOnMainMap extends ConsumerWidget {
  /// Erzeugt es.
  const StoryPromptOnMainMap({required this.onOpen, super.key});

  /// Öffnet den Creator mit der Stelle.
  final ValueChanged<CreatorSpotEntry> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CreatorMapPrompt(
    isEnabled:
        !ref.watch(huntRunningProvider) &&
        !ref.watch(mapHasTourProvider) &&
        ref.watch(factWayProvider) == null &&
        ref.watch(mapModeProvider) == MapMode.factFinder,
    closesOn: ref.watch(factTouchesProvider),
    onOpen: onOpen,
  );
}

/// Die eigenen, noch ungeprüften Geschichten.
class OwnStoriesOnMainMap extends ConsumerWidget {
  /// Erzeugt sie.
  const OwnStoriesOnMainMap({required this.onOpen, super.key});

  /// Öffnet eine zum Lesen.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CreatorMapStories(
    isShown: !ref.watch(huntRunningProvider) && !ref.watch(mapHasTourProvider),
    below: factOverlayId,
    onOpen: onOpen,
  );
}

/// Öffnet den Creator mit [entry]. [push] kehrt zurück, wenn er wieder zu ist;
/// was bis dahin niemand gebraucht hat, gilt dann nicht mehr: ein Gast, der sich
/// nicht anmeldet, soll Tage später nicht an der alten Stelle landen.
Future<void> openCreatorWith(
  CreatorEntry entry, {
  required CreatorEntries entries,
  required Future<void> Function() push,
}) async {
  entries.set(entry);
  await push();
  entries.clear();
}
