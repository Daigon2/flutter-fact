/// Der Weg zu einem Fakt, ab „Weg zeigen“ bis zur Ankunft oder bis jemand ihn
/// ausblendet. P27d.
///
/// ## Warum ein Provider und nicht ein Feld der Karte zum Ballon
///
/// Drei Bauteile lesen ihn, und nur eines davon sitzt in derselben Datei wie
/// die Karte: der Zielpin (`fact_way_target_pin.dart`), die lebenden Ballons
/// (`fact_balloon_overlay.dart`, sie blenden das Ziel aus) und der
/// Kartenbildschirm (`map_page.dart`, er nimmt das Ziel aus der nativen
/// Punktliste). In der Quelle hängt dasselbe an `overviewTargetRef` und an
/// einer eingespritzten CSS-Regel (`screen-map.jsx:2672-2674`), also auch dort
/// an einem Zustand außerhalb der Karte.
///
/// **Geschrieben wird er an genau einer Stelle**, in `fact_collect_overlay.dart`.
/// Dort hängen auch die Linie und alle Gründe, ihn zu löschen; ein zweiter
/// Schreiber hätte eigene Gründe und eine eigene Linie.
///
/// ## Warum `autoDispose`
///
/// Der Weg gehört zum Kartenbildschirm, der ihn zeigt. Lebte er weiter, wenn
/// der Bildschirm verschwindet, stünde beim nächsten Aufbau ein Zielpin ohne
/// Karte darunter da, und der Ballon des Ziels bliebe unsichtbar.
library;

import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung der Linie von „Weg zeigen“ beim Karten-Host.
///
/// Eine feste Kennung, weil es höchstens einen Weg gibt: ein neuer ersetzt
/// den alten, wie `src.setData(data)` in `screen-map.jsx:2633`.
const String factWayLineId = 'discovery.way';

/// Ein aktiver Weg: zu welchem Fakt, wohin und in welcher Farbe.
@immutable
final class FactWay {
  /// Erzeugt einen Weg.
  const FactWay({
    required this.factId,
    required this.target,
    required this.style,
  });

  /// Der Fakt, zu dem der Weg führt.
  final String factId;

  /// Wohin die Linie führt und wo der Zielpin steht: die Koordinate aus der
  /// Überlagerung, wie `overviewTargetRef` die sichtbare Markerposition nimmt
  /// (`screen-map.jsx:4756-4760`).
  final MapPosition target;

  /// Kategoriefarbe und Zeichen des Zielpins (`sm:2661-2662`).
  final FactCategoryStyle style;

  @override
  bool operator ==(Object other) =>
      other is FactWay &&
      other.factId == factId &&
      other.target == target &&
      other.style == style;

  @override
  int get hashCode => Object.hash(factId, target, style);

  /// Ohne Koordinate, aus demselben Grund wie bei `FactTapDecision`.
  @override
  String toString() => 'FactWay($factId)';
}

/// Der aktive Weg oder `null`. Siehe Bibliothekskopf.
final NotifierProvider<FactWayNotifier, FactWay?> factWayProvider =
    NotifierProvider.autoDispose<FactWayNotifier, FactWay?>(
      FactWayNotifier.new,
    );

/// Besitzer des Wegs.
class FactWayNotifier extends Notifier<FactWay?> {
  @override
  FactWay? build() => null;

  /// Setzt den Weg zu [way] und ersetzt einen alten.
  void show(FactWay way) => state = way;

  /// Löscht den Weg, `mapClearOverview` (`screen-map.jsx:2676-2689`).
  void clear() => state = null;
}
