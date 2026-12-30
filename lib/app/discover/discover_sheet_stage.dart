/// Die gewünschte Stufe des Blatts „Entdecken“ (P173). Sie gilt für die
/// Sitzung und liegt nicht am Gerät.
///
/// Sie ändert sich nur durch Bedienung und durch einen Flugwunsch, nie durch
/// Nachladen: etwas anderes beobachtet der Notifier nicht.
library;

import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was gewünscht ist. Was davon zu sehen ist, sagt `visibleSheetStage`.
final NotifierProvider<DiscoverSheetStageNotifier, SheetStage>
discoverSheetStageProvider =
    NotifierProvider<DiscoverSheetStageNotifier, SheetStage>(
      DiscoverSheetStageNotifier.new,
    );

/// Wie oft der Inhalt nach oben rollen sollte. Ein Zähler aus demselben Grund
/// wie `tabOverviewRequestsProvider`: Die Stufe kann dabei gleich bleiben.
final NotifierProvider<DiscoverSheetTopRequestsNotifier, int>
discoverSheetTopRequestsProvider =
    NotifierProvider<DiscoverSheetTopRequestsNotifier, int>(
      DiscoverSheetTopRequestsNotifier.new,
    );

/// Besitzer von [discoverSheetTopRequestsProvider].
class DiscoverSheetTopRequestsNotifier extends Notifier<int> {
  @override
  int build() => 0;

  /// Noch einmal nach oben.
  void request() => state++;
}

/// Besitzer von [discoverSheetStageProvider].
class DiscoverSheetStageNotifier extends Notifier<SheetStage> {
  /// Wohin Zurück aus „voll“ führt.
  SheetStage _beforeFull = SheetStage.medium;

  /// Jeder Flugwunsch, auch die Stadtwahl, stellt klein ein, damit das Ziel zu
  /// sehen ist (S5).
  ///
  /// `watch` statt `listen`: So zählt auch ein Wunsch, der älter ist als die
  /// Karte oder bei verdeckter Karte kam. Ob er schon geflogen ist, spielt
  /// keine Rolle, das Blatt bleibt danach klein.
  @override
  SheetStage build() => ref.watch(mapFlightRequestProvider) == null
      ? SheetStage.medium
      : SheetStage.small;

  /// Ziehen oder Knopf.
  void show(SheetStage stage) {
    if (stage == SheetStage.full && state != SheetStage.full) {
      _beforeFull = state;
    }
    state = stage;
  }

  /// Ein Tipp auf den Reiter „Karte“, auch wenn sie schon vorn ist (S6).
  void onMapTab() {
    show(stageOnMapTab(isUnderway: ref.read(tourUnderwayProvider)));
    ref.read(discoverSheetTopRequestsProvider.notifier).request();
  }

  /// Zurück. `false`, wenn das Blatt nicht voll ist und der Schritt anderen
  /// gehört.
  bool back() {
    if (state != SheetStage.full) {
      return false;
    }
    state = _beforeFull;
    return true;
  }
}
