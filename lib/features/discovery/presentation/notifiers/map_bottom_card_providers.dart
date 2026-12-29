/// Ob unten auf der Karte gerade etwas steht (P173).
///
/// Das weiß nur `FactCollectOverlay`. Es schreibt den Wert nach dem Bild, die
/// Komposition räumt danach das Blatt „Entdecken“ weg.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Karte zum Fakt, Hinweis oder laufendes Einsammeln.
///
/// `autoDispose` wie `factCardTargetProvider`: ein neuer Kartenbildschirm
/// beginnt ohne Karte.
final NotifierProvider<MapBottomCardNotifier, bool> mapBottomCardProvider =
    NotifierProvider.autoDispose<MapBottomCardNotifier, bool>(
      MapBottomCardNotifier.new,
    );

/// Hält [mapBottomCardProvider].
class MapBottomCardNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Setzt den Wert; ein gleicher meldet nichts.
  void show({required bool isShown}) {
    if (state != isShown) {
      state = isShown;
    }
  }
}
