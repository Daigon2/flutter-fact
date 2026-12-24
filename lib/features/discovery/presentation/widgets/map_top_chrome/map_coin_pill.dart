part of 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';

/// Die Coin-Pille, `screen-map.jsx:707-728`. Trägt den Anker `coins`.
@visibleForTesting
class MapCoinPill extends StatelessWidget {
  /// Erzeugt die Coin-Pille.
  const MapCoinPill({required this.palette, required this.coins, super.key});

  /// Durchmesser der Münze, `screen-map.jsx:720`.
  static const double discSize = 22;

  /// Farben der aktiven Fassung.
  final MapChromePalette palette;

  /// Der angezeigte Münzstand.
  ///
  /// `null` heißt unbekannt (P117, E-330): dann steht ein Strich da.
  final String? coins;

  @override
  Widget build(BuildContext context) {
    // Der Anker sitzt außen an der Pille, wie `data-tour-anchor` in der Quelle
    // (`:708`). Weiter innen gesetzt, umschlösse der Leuchtring nur die Zahl.
    return AnchorTarget(
      anchorId: DiscoveryAnchors.coins,
      child: _Blurred(
        // `borderRadius: 999`, `:714`.
        radius: _fullRadius,
        sigma: _blurLight,
        background: palette.coinPillBackground,
        border: palette.coinPillBorder,
        shadow: _softShadow,
        // `padding: '4px 10px 4px 4px'`, `:714`.
        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Sie wächst nicht mit der Schrift, die Zahl daneben schon.
            const AppCoin(size: discSize),
            // `gap: 5`, `:712`.
            const SizedBox(width: 5),
            Text(
              coins ?? '–',
              // `fontWeight: 900, fontSize: 13`, `:727`; Farbe siehe
              // [MapChromePalette.coinText].
              style: FactTypography.emphasis.copyWith(
                fontSize: 13,
                color: palette.coinText,
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}
