/// Die zwei Modi des Kartenbildschirms, `02_Frontend/app/screen-map.jsx:3216`.
///
/// ## Das ist **nicht** `ModeBar` aus `chrome.jsx:150-207`
///
/// Die Verwechslung liegt nahe und ist teuer, deshalb steht sie hier fest:
///
/// | | `ModeBar` (`chrome.jsx:150`) | dieser Umschalter (`screen-map.jsx:3205`) |
/// |---|---|---|
/// | Ort | unten, `bottom: 0` | oben, `top: 136` |
/// | Einträge | `entdecken`, `challenge` | `fact-finder`, `tour` |
/// | Anker | keiner | `data-tour-anchor={'mode-' + id}` |
/// | Benutzt von | `screen-entdecken.jsx:399` | dem Kartenbildschirm |
///
/// `mode-tour`, das Ziel von Tutorial-Schritt 3 der Quelle, gehört zum **oberen**
/// Umschalter. `ModeBar` trägt überhaupt keinen Anker und kommt auf dem
/// Kartenbildschirm nicht vor. Der Kopfkommentar von `app/shell/shell_tab.dart`
/// warnt bereits davor, `ModeBar` für eine fünfte Tab-Leiste zu halten; hier
/// steht die zweite Hälfte derselben Falle.
library;

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';

/// Ein Eintrag des Modus-Umschalters über der Karte.
enum MapMode {
  /// `fact-finder`, der Startwert (`screen-map.jsx:1354`).
  factFinder('fact-finder', 'map.factFinder', DiscoveryAnchors.modeFactFinder),

  /// `tour`, Ziel von Tutorial-Schritt 3 der Quelle.
  tour('tour', 'map.tour', DiscoveryAnchors.modeTour);

  const MapMode(this.id, this.labelKey, this.anchorId);

  /// Die Kennung aus der PWA, `screen-map.jsx:3216`.
  ///
  /// Sie steht hier, weil [anchorId] aus ihr entsteht: die Quelle setzt
  /// `data-tour-anchor={'mode-' + modeBtn.id}` (`:3217`). Ein Test hält
  /// beides zusammen, damit ein umbenannter Modus nicht still einen anderen
  /// Anker bekommt.
  final String id;

  /// Schlüssel der Beschriftung in `AppStrings`, `screen-map.jsx:3216`.
  ///
  /// Der Schlüssel und nicht der fertige Text, aus demselben Grund wie bei
  /// `ShellTab.labelKey`: der Umschalter muss einem Sprachwechsel folgen.
  final String labelKey;

  /// Kennung dieses Knopfes als Anker.
  final AnchorId anchorId;

  /// Der Startmodus, `screen-map.jsx:1354`: `useState('fact-finder')`.
  static const MapMode initial = factFinder;

  /// Ob der Umschalter über der Karte zu sehen ist (J6, P32).
  ///
  /// **In v1 aus.** Der Rundgang ist nach E3 nicht in v1, und ein Knopf, der
  /// nur „kommt bald“ sagt, enttäuscht beim ersten Start. Das ist die
  /// Empfehlung zu J6 in `docs/rebuild/fragen.md`; die Frage ist offen, und
  /// dieser Schalter macht die Antwort in einer Zeile umkehrbar.
  ///
  /// Was an ihm hängt, und nur das:
  ///
  /// * `MapTopChrome.showModeToggle` übernimmt ihn als Vorgabe;
  /// * `DiscoveryAnchors.knownMissing` nimmt die beiden Knopf-Anker auf,
  ///   solange er aus ist, damit ein fehlender Knopf nicht
  ///   in Debug anschlägt;
  /// * `TutorialSteps.all` zeigt in Schritt 3 auf den Rundgang-Knopf, wenn er an
  ///   ist, und sonst auf den Spielen-Tab (P33).
  ///
  /// Ohne Umschalter bleibt der Modus bei [initial]; Leuchtfeuer und
  /// Sammel-Overlay fragen ihn weiter ab und sehen immer [factFinder].
  ///
  /// **Vor dem Einschalten nachziehen:** die Quelle beschriftet die Knöpfe
  /// inzwischen mit `map.mode.explore` / `map.mode.tour` („Entdecken“ /
  /// „Rundgang“) statt `map.factFinder` / `map.tour`, mit `minHeight: 44`,
  /// Nunito 900 in 14 und einer dunklen Pille für den aktiven Knopf
  /// (`screen-map.jsx:5153-5191`). Siehe `docs/rebuild/p32-tabs.md`.
  static const bool switcherVisible = false;
}
