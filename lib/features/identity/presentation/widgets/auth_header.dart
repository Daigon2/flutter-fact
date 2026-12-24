import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Die Kopfzeile von Anmeldung und Registrierung,
/// `02_Frontend/app/screen-auth.jsx:159-177` (`AuthHeader`).
///
/// Links der Zurück-Knopf, rechts die kleine Wortmarke, dazwischen optional ein
/// Titel. Die Anmeldung setzt **keinen** Titel (`screen-auth.jsx:485`), die
/// Registrierung tut es; deshalb ist [title] optional und nicht weggelassen.
///
/// Geteilter Baustein: Schritt 10 benutzt dasselbe Widget, statt es zu
/// verdoppeln.
class AuthHeader extends StatelessWidget {
  /// Erzeugt die Kopfzeile.
  const AuthHeader({
    required this.onBack,
    this.title,
    this.backLabel,
    super.key,
  });

  /// `padding: '8px 20px 0'`.
  static const EdgeInsets padding = EdgeInsets.only(
    left: 20 - backTapInset,
    right: 20,
    top: 8 - backTapInset,
  );

  /// Schlüssel des sichtbaren Zurück-Knopfs, für Tests.
  static const Key backButtonKey = Key('auth-back');

  /// Kantenlänge des Zurück-Knopfes, `width/height: 44`.
  static const double backButtonSize = 44;

  /// Unsichtbarer Rand um den Knopf, damit er 48 Pixel annimmt (J46). Die
  /// Zeile rückt dafür um so viel nach links und oben, der Knopf steht damit
  /// genau dort, wo ihn die Quelle hat.
  static const double backTapInset = 2;

  /// `borderRadius: 12` am Zurück-Knopf.
  static const double backButtonRadius = 12;

  /// Kantenlänge der Chevron-Grafik, `width/height: 16`.
  static const double chevronSize = 16;

  /// Was der Zurück-Knopf auslöst.
  ///
  /// Die Quelle ruft `onNav('onboarding')`, springt also auf den
  /// Startbildschirm. Was hier passiert, entscheidet der Bildschirm: er weiß, ob
  /// er über `push` erreicht wurde.
  ///
  /// `null` zeigt keinen Knopf und lässt seinen Platz frei, wie „Neues
  /// Passwort“ in der Quelle (`screen-auth.jsx:214-218`, P40).
  final VoidCallback? onBack;

  /// Ansagetext des Zurück-Knopfes, `auth.back` (`screen-auth.jsx:215`).
  final String? backLabel;

  /// Optionaler Titel in der Mitte.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    return Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          if (onBack case final VoidCallback back)
            _backButton(colors, back)
          else
            const SizedBox(width: backButtonSize + 2 * backTapInset),
          // `Expanded` statt `space-between`: bei doppelter Schrift auf 320
          // Pixeln lief die Zeile um 20 Pixel über (E-366), jetzt bricht der
          // Titel um.
          Expanded(
            child: switch (title) {
              final String text => _title(text, colors),
              null => const SizedBox.shrink(),
            },
          ),
          const AuthWordmarkSmall(),
        ],
      ),
    );
  }

  Widget _backButton(FactColors colors, VoidCallback back) {
    return SplashPressable(
      onPressed: back,
      semanticLabel: backLabel,
      child: Padding(
        padding: const EdgeInsets.all(backTapInset),
        child: Container(
          key: backButtonKey,
          width: backButtonSize,
          height: backButtonSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surface2,
            borderRadius: const BorderRadius.all(
              Radius.circular(backButtonRadius),
            ),
            border: Border.fromBorderSide(BorderSide(color: colors.border2)),
          ),
          // Der Pfad kommt unverändert aus der Quelle. Warum SVG und kein
          // `CustomPainter`: die Pfaddaten **sind** die Verhaltensquelle, wer sie
          // abtippt, kann sie falsch abtippen, und im Diff sieht das niemand.
          // Dieselbe Begründung wie in `app/shell/shell_tab_icon.dart`.
          child: SvgPicture.string(
            '<svg width="16" height="16" viewBox="0 0 16 16" fill="none">'
            '<path d="M10 3L5 8l5 5" stroke="currentColor" stroke-width="2" '
            'stroke-linecap="round" stroke-linejoin="round"/></svg>',
            width: chevronSize,
            height: chevronSize,
            theme: SvgTheme(currentColor: colors.ink),
          ),
        ),
      ),
    );
  }

  Widget _title(String text, FactColors colors) {
    return WholeWordText(
      text.toUpperCase(),
      textAlign: TextAlign.center,
      style: FactTypography.mono.copyWith(
        fontSize: 11,
        color: colors.ink2,
        letterSpacing: 0.25,
      ),
    );
  }
}

/// Die kleine Wortmarke der Kopfzeile, `screen-auth.jsx:172-176`.
///
/// **Nicht** die `sm`-Variante von `FactWordmark` aus `screen-auth.jsx:26-55`:
/// die hat 44 Pixel, einen Untertitel und andere Schatten. Die Kopfzeile baut
/// sich ihre eigene, kleinere Marke inline, und das ist die hier.
///
/// Folgt der Systemschriftgröße nicht, aus demselben Grund wie `FactWordmark`:
/// die Kachel hat eine feste Kantenlänge, ein daneben mitwachsender Schriftzug
/// ergäbe ein halb skaliertes Logo. CSS-`px` skaliert in der Quelle ebenfalls
/// nicht.
class AuthWordmarkSmall extends StatelessWidget {
  /// Erzeugt die kleine Wortmarke.
  const AuthWordmarkSmall({super.key});

  /// Kantenlänge der Kachel, `width/height: 26`.
  static const double tileSize = 26;

  /// `borderRadius: 8`.
  static const double tileRadius = 8;

  /// Abstand zwischen Kachel und Schriftzug, `gap: 6`.
  static const double gap = 6;

  /// `fontSize: 18` von "FACT".
  static const double letteringFontSize = 18;

  /// `fontSize: 14` des Ausrufezeichens.
  static const double glyphFontSize = 14;

  /// `linear-gradient(145deg,#FF6B3D,#E8380D)`, einmal gerechnet.
  static final ({Alignment begin, Alignment end}) _tileGradient =
      cssLinearGradientEnds(
        angleDegrees: 145,
        box: const Size.square(tileSize),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    return MediaQuery.withNoTextScaling(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _tile(colors),
          const SizedBox(width: gap),
          WholeWordText(
            'FACT',
            style: FactTypography.displayTitle.copyWith(
              fontSize: letteringFontSize,
              color: colors.ink,
              height: 1,
              // `letterSpacing: '-0.01em'`, also die Hälfte von `.display`.
              letterSpacing: letteringFontSize * -0.01,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(FactColors colors) {
    return Container(
      width: tileSize,
      height: tileSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: _tileGradient.begin,
          end: _tileGradient.end,
          // Die beiden Verlaufsfarben sind `--red-lt` und `--red`, hier über
          // die Tokens statt als Literal: anders als beim Startbildschirm
          // zeichnet diese Kopfzeile im Theme der App.
          colors: <Color>[colors.redLight, colors.red],
        ),
        borderRadius: const BorderRadius.all(Radius.circular(tileRadius)),
        // `boxShadow: '0 2px 0 #A82508'`, also `--red-dk`.
        boxShadow: <BoxShadow>[
          BoxShadow(color: colors.redDark, offset: const Offset(0, 2)),
        ],
      ),
      // `marginBottom: 1` am Glyphen.
      child: Padding(
        padding: const EdgeInsets.only(bottom: 1),
        child: Text(
          '!',
          style: FactTypography.emphasis.copyWith(
            fontSize: glyphFontSize,
            color: const Color(0xFFFFFFFF),
            height: 1,
          ),
        ),
      ),
    );
  }
}
