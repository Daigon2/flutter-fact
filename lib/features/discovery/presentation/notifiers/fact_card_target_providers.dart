/// Welcher Fakt gerade unten in der Karte steht (P65).
///
/// Die Quelle schreibt dafür eine eigene CSS-Regel, die genau diesem Pin einen
/// Ring gibt (`fact-target-style`, `screen-map.jsx:4955-4966`). Hier braucht
/// es den Wert an zwei Stellen, die sich nicht kennen: am lebenden Ballon
/// (`FactBalloonOverlay`) und an der nativen Liste (`MapPage`). Entscheiden
/// tut ihn allein `FactCollectOverlay`, das die Karte unten baut; es schreibt
/// ihn nach dem Bild, in dem sich die Karte geändert hat.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung des Fakts der Karte unten, oder `null`.
///
/// `autoDispose` wie `factWayProvider`: verlässt man die Karte, darf beim
/// nächsten Kartenbildschirm kein alter Ring stehen bleiben.
final NotifierProvider<FactCardTargetNotifier, String?> factCardTargetProvider =
    NotifierProvider.autoDispose<FactCardTargetNotifier, String?>(
      FactCardTargetNotifier.new,
    );

/// Hält [factCardTargetProvider].
class FactCardTargetNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  /// Setzt das Ziel; ein gleicher Wert meldet nichts.
  void show(String? factId) {
    if (state != factId) {
      state = factId;
    }
  }
}
