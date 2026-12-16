import 'dart:ui' as ui;

import 'package:fact_app/app/theme/fact_typography.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/widgets.dart';

/// Der durchscheinende Knopf „Ohne Konto erkunden“ unter dem Hauptknopf,
/// `screen-auth.jsx:488-498` und `.splash-guest` in `styles.css:203,214`.
///
/// ## Seit P34b nur noch einer
///
/// Bis P34b gab es zwei Fassungen: „Anmelden“ als zweiten Knopf und „Ohne
/// Konto erkunden“ blasser darunter. Die Quelle hat im Oktober die Reihenfolge
/// getauscht: „Ohne Konto erkunden“ ist jetzt der sichtbar zweite Weg, mit
/// kräftigerem Rahmen und einem Hinweis darunter, und die Anmeldung ist eine
/// Textzeile ([SplashLoginLink]).
///
/// Kein `:active`-Zustand in der Quelle, anders als `.btn`. Hier sinkt deshalb
/// nichts ein.
class SplashGhostButton extends StatelessWidget {
  /// Erzeugt den Knopf. [verticalPadding] ist `.splash-guest { padding }`,
  /// 14 auf hohen und 11 auf flachen Bildschirmen.
  const SplashGhostButton({
    required this.label,
    required this.onPressed,
    this.verticalPadding = 14,
    super.key,
  });

  /// Rahmenstärke, `border: 1.5px solid rgba(255,255,255,0.4)`.
  static const double borderWidth = 1.5;

  /// `backdropFilter: 'blur(8px)'`.
  static const double backdropBlurSigma = 8;

  /// `minHeight: 48`.
  static const double minHeight = 48;

  /// `borderRadius: 16`.
  static const double cornerRadius = 16;

  /// Die Beschriftung.
  final String label;

  /// Was beim Tippen passiert.
  final VoidCallback onPressed;

  /// Innenabstand oben und unten; seitlich gilt derselbe Wert, wie bei
  /// `padding: 14px` in CSS.
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(cornerRadius));
    return SplashPressable(
      onPressed: onPressed,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: backdropBlurSigma,
            sigmaY: backdropBlurSigma,
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: minHeight),
            alignment: Alignment.center,
            padding: EdgeInsets.all(verticalPadding),
            decoration: const BoxDecoration(
              color: Color.fromRGBO(255, 255, 255, 0.14),
              borderRadius: radius,
              border: Border.fromBorderSide(
                BorderSide(
                  color: Color.fromRGBO(255, 255, 255, 0.4),
                  width: borderWidth,
                ),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: FactTypography.heading.copyWith(
                fontSize: 16,
                color: const Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// „Schon ein Konto? **Anmelden**“ als Textzeile, `screen-auth.jsx:503-512`
/// und `.splash-login` in `styles.css:204,215`.
///
/// Die ganze Zeile ist der Knopf (`<button>` um beide Teile), mindestens 44
/// hoch. Für Screenreader ist sie ein Knopf mit dem ganzen Satz als Namen.
class SplashLoginLink extends StatelessWidget {
  /// Erzeugt die Zeile aus der Frage [question] (`splash.haveAccount`) und
  /// dem unterstrichenen Wort [action] (`auth.signIn`).
  const SplashLoginLink({
    required this.question,
    required this.action,
    required this.onPressed,
    super.key,
  });

  /// `minHeight: 44`.
  static const double minHeight = 44;

  /// „Schon ein Konto?“.
  final String question;

  /// „Anmelden“, unterstrichen.
  final String action;

  /// Was beim Tippen passiert.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SplashPressable(
      onPressed: onPressed,
      semanticLabel: '$question $action',
      child: Container(
        constraints: const BoxConstraints(minHeight: minHeight),
        alignment: Alignment.center,
        // `padding: '10px'`.
        padding: const EdgeInsets.all(10),
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: '$question '),
              // `fontFamily: 'Nunito', fontWeight: 800, color: '#fff'`,
              // unterstrichen. `textUnderlineOffset: 3` hat in Flutter kein
              // Gegenstück; die Linie sitzt etwas enger am Wort.
              TextSpan(
                text: action,
                style: FactTypography.heading.copyWith(
                  fontSize: 14,
                  color: const Color(0xFFFFFFFF),
                  decoration: TextDecoration.underline,
                  decorationColor: const Color(0xFFFFFFFF),
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          // `fontFamily: 'DM Sans', fontSize: 14`,
          // `color: 'rgba(255,255,255,0.8)'`.
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            color: const Color.fromRGBO(255, 255, 255, 0.8),
          ),
        ),
      ),
    );
  }
}
