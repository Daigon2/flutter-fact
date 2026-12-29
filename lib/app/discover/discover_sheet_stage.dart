/// Die gewünschte Stufe des Blatts „Entdecken“ (P173). Sie gilt für die
/// Sitzung und liegt nicht am Gerät.
///
/// Sie ändert sich nur durch Bedienung und durch Ereignisse, nie durch
/// Nachladen: der Notifier beobachtet nichts.
library;

import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was gewünscht ist. Was davon zu sehen ist, sagt `visibleSheetStage`.
final NotifierProvider<DiscoverSheetStageNotifier, SheetStage>
discoverSheetStageProvider =
    NotifierProvider<DiscoverSheetStageNotifier, SheetStage>(
      DiscoverSheetStageNotifier.new,
    );

/// Besitzer von [discoverSheetStageProvider].
class DiscoverSheetStageNotifier extends Notifier<SheetStage> {
  /// Wohin Zurück aus „voll“ führt.
  SheetStage _beforeFull = SheetStage.medium;

  @override
  SheetStage build() => SheetStage.medium;

  /// Ziehen oder Knopf.
  void show(SheetStage stage) {
    if (stage == SheetStage.full && state != SheetStage.full) {
      _beforeFull = state;
    }
    state = stage;
  }

  /// Flug oder Stadtwahl: klein, damit das Ziel auf der Karte zu sehen ist.
  void makeRoomForMap() => show(SheetStage.small);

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
