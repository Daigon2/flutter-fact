part of 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';

/// Die Stadt-Pille links oben, `screen-map.jsx:3105-3116`.
@visibleForTesting
class MapCityPill extends StatelessWidget {
  /// Erzeugt die Stadt-Pille.
  const MapCityPill({
    required this.palette,
    required this.name,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  /// Farben der aktiven Fassung.
  final MapChromePalette palette;

  /// Der angezeigte Stadtname.
  final String name;

  /// Beschriftung für die Sprachausgabe, `aria-label` der Quelle. Sie nennt
  /// die Stadt schon, deshalb ersetzt sie den sichtbaren Text.
  final String tooltip;

  /// Tipp auf die Pille. `null` heißt: nicht antippbar.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = _Blurred(
      // `borderRadius: 12`, `:3109`.
      radius: 12,
      sigma: _blurStrong,
      background: palette.background,
      border: palette.border,
      shadow: _softShadow,
      // `padding: '8px 15px'`, `:3109`.
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // `fontFamily: 'Nunito', fontWeight: 900, fontSize: 24`, `:3110`.
          final TextStyle style = FactTypography.emphasis.copyWith(
            fontSize: 24,
            color: palette.text,
          );
          // Die Quelle kennt keinen Überlauf, weil ihre Schrift nicht
          // mitwächst. Hier wird die Schrift erst nur so groß, wie der Name in
          // die Zeile passt, aber nie kleiner als ohne Vergrößerung; erst
          // danach wird gekürzt. Eine gekürzte Stadt ist besser als eine, die
          // unter der Coin-Pille verschwindet.
          final double needed = longestWordWidth(
            context,
            name.replaceAll(' ', '\u00A0'),
            style,
          );
          final double scale = MediaQuery.textScalerOf(context).scale(24) / 24;
          return Text(
            name,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            textScaler: needed <= constraints.maxWidth || scale <= 1
                ? null
                : TextScaler.linear(
                    math.max(1, 0.98 * scale * constraints.maxWidth / needed),
                  ),
          );
        },
      ),
    );

    if (onTap == null) {
      return pill;
    }
    return Semantics(
      container: true,
      button: true,
      label: tooltip,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: pill,
      ),
    );
  }
}
