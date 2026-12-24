part of 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';

/// Coin-Pille, Level-Ring und Kompass in einer Spalte.
///
/// ## Warum eine Spalte und nicht drei absolute Kästen
///
/// Die Quelle setzt `top: 60` für den XP-Streifen (`:705`) und `top: 148` für
/// den Kompass (`:3152`). Beide Zahlen passen nur zueinander, solange die
/// Schrift nicht mitwächst: bei Systemschrift 2.0 ist der Streifen hoch genug,
/// um unter dem Kompass zu liegen, und ein `Stack` meldet das nicht, er
/// zeichnet einfach übereinander.
///
/// In einer Spalte **ergibt** sich die Kompassposition. Bei Skalierung 1.0
/// kommt exakt die 148 der Quelle heraus, nachgerechnet und per Test
/// zugesichert: 60 + 32 (Coin-Pille) + 6 (`gap`, `:705`) + 42 (Level-Ring,
/// `:731`) + 8. Die Höhe 32 der Coin-Pille ist 4 + 22 + 4 plus zwei mal ein
/// Pixel Rahmen; `box-sizing: border-box` aus `styles.css:109` ändert daran
/// nichts, weil die Pille keine gesetzte Höhe hat. Die letzten 8 sind der
/// Rest, und sie sind zugleich der `gap: 8`, den die Quelle der
/// Kompass-Spalte selbst gibt (`:3152`).
@visibleForTesting
class MapTopRightColumn extends StatelessWidget {
  /// Erzeugt die rechte Spalte.
  const MapTopRightColumn({
    required this.palette,
    required this.coins,
    required this.level,
    required this.levelPercent,
    required this.compassSymbol,
    required this.bearingDegrees,
    required this.isCompassDead,
    required this.compassTooltip,
    required this.onCompassTap,
    this.coinsLabel,
    this.levelLabel,
    this.onCoinsTap,
    this.onLevelTap,
    this.coinsLink,
    this.levelLink,
    this.tapGroup,
    super.key,
  });

  /// `gap: 6` zwischen Coin-Pille und Level-Ring, `screen-map.jsx:705`.
  static const double coinToLevelGap = 6;

  /// Abstand zwischen Level-Ring und Kompass, siehe Klassenkommentar.
  static const double levelToCompassGap = 8;

  /// Unsichtbarer Rand über der Münz-Pille. Mit je [_tapGap] zwischen den
  /// Elementen kommen Pille (32) und Ring (42) auf 48 Punkte zum Treffen
  /// (P121, E-621). `MapTopChrome` rückt die Spalte um ihn nach oben.
  static const double tapTopInset = 13;

  static const double _tapGap = coinToLevelGap / 2;

  /// Farben der aktiven Fassung.
  final MapChromePalette palette;

  /// Der Münzstand.
  ///
  /// `null` heißt unbekannt (P117, E-330): dann steht ein Strich da.
  final String? coins;

  /// Die Levelnummer.
  ///
  /// `null` heißt unbekannt (P117, E-330): dann steht ein Strich da.
  final int? level;

  /// Fortschritt im Level in Prozent.
  final double levelPercent;

  /// Was der Kompass zeigt.
  final MapCompassSymbol compassSymbol;

  /// Blickrichtung der Karte in Grad.
  final double bearingDegrees;

  /// Ob der Gerätekompass stumm ist.
  final bool isCompassDead;

  /// Beschriftung des Kompass-Knopfes für die Sprachausgabe.
  final String compassTooltip;

  /// Kurzer Tipp auf den Kompass.
  final VoidCallback? onCompassTap;

  /// Ansage der Münz-Pille, `map.coinsAria`.
  final String? coinsLabel;

  /// Ansage des Level-Rings, `map.levelAria`.
  final String? levelLabel;

  /// Tipp auf die Münz-Pille, öffnet oder schließt die Münz-Blase (P35).
  final VoidCallback? onCoinsTap;

  /// Tipp auf den Level-Ring, öffnet oder schließt die Level-Blase (P35).
  final VoidCallback? onLevelTap;

  /// Woran die Münz-Blase hängt.
  final LayerLink? coinsLink;

  /// Woran die Level-Blase hängt.
  final LayerLink? levelLink;

  /// Die Tipp-Gruppe von Pille, Ring und Blase, siehe `MapTopChrome`.
  final Object? tapGroup;

  /// Macht [child] zu einem Knopf, der die Blase verankert. Ohne [onTap]
  /// bleibt das Element, was es vor P35 war: eine reine Anzeige.
  Widget _tappable({
    required Widget child,
    required VoidCallback? onTap,
    required String? label,
    required LayerLink? link,
    required EdgeInsets inset,
  }) {
    final Widget held = Padding(
      padding: inset,
      child: link == null
          ? child
          : CompositedTransformTarget(link: link, child: child),
    );
    if (onTap == null) {
      return held;
    }
    final Widget result = Semantics(
      container: true,
      button: true,
      label: label,
      onTap: label == null ? null : onTap,
      excludeSemantics: label != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: held,
      ),
    );
    return TapRegion(groupId: tapGroup, child: result);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      // `alignItems: 'flex-end'`, `screen-map.jsx:705`.
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        _tappable(
          onTap: onCoinsTap,
          label: coinsLabel,
          link: coinsLink,
          inset: const EdgeInsets.only(top: tapTopInset, bottom: _tapGap),
          child: MapCoinPill(palette: palette, coins: coins),
        ),
        _tappable(
          onTap: onLevelTap,
          label: levelLabel,
          link: levelLink,
          inset: const EdgeInsets.fromLTRB(6, _tapGap, 0, _tapGap),
          child: MapLevelBadge(
            palette: palette,
            level: level,
            percent: levelPercent,
          ),
        ),
        // Der Kompass trägt oben einen unsichtbaren Rand (J46, P57); um den
        // wird der Abstand kleiner, sichtbar bleibt er 6.
        const SizedBox(
          height: levelToCompassGap - _tapGap - MapCompassButton.tapInset,
        ),
        MapCompassButton(
          palette: palette,
          symbol: compassSymbol,
          bearingDegrees: bearingDegrees,
          isDead: isCompassDead,
          tooltip: compassTooltip,
          onTap: onCompassTap,
        ),
      ],
    );
  }
}
