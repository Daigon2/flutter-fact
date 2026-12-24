import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:flutter/widgets.dart';

/// Vorzeile, Überschrift und ein Satz darunter, auf Anmeldung, Registrierung
/// und „Neues Passwort“ gleich gebaut (`screen-auth.jsx:599-605`, `:778-785`,
/// `:942-948`). Verschieden sind nur Größe und Außenabstand.
class AuthHero extends StatelessWidget {
  /// Erzeugt den Kopf.
  const AuthHero({
    required this.kicker,
    required this.title,
    required this.body,
    required this.titleFontSize,
    required this.padding,
    super.key,
  });

  /// Die rote Vorzeile, wird groß geschrieben gezeigt.
  final String kicker;

  /// Die Überschrift.
  final String title;

  /// Der Satz darunter.
  final String body;

  /// Schriftgröße der Überschrift.
  final double titleFontSize;

  /// Der Außenabstand des Blocks.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          WholeWordText(
            kicker.toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.redText,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) =>
                WholeWordText(
                  title,
                  style: keepingWordsWhole(
                    context,
                    title,
                    FactTypography.displayTitle.copyWith(
                      fontSize: titleFontSize,
                      color: colors.ink,
                      height: 1.05,
                      letterSpacing: FactTypography.displayTracking(
                        titleFontSize,
                      ),
                    ),
                    maxWidth: constraints.maxWidth,
                  ),
                ),
          ),
          const SizedBox(height: 10),
          WholeWordText(
            body,
            style: FactTypography.bodyText.copyWith(
              fontSize: 14,
              color: colors.ink2,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
