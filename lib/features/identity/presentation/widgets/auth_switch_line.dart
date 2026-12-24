import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/widgets.dart';

/// Der Wechsel zwischen Anmeldung und Registrierung unter dem Hauptknopf:
/// „Noch kein Konto? Konto erstellen“ (`screen-auth.jsx:641-648`) und
/// „Bereits Mitglied? Anmelden“ (`:896-903`).
///
/// Zwischen Text und Link steht in der Quelle ein Leerzeichen, hier eine Lücke
/// von 4 Pixeln, und beide Teile dürfen umbrechen. Der Link trägt oben und
/// unten [linkTapInset] als durchsichtige Tippfläche und misst so 48 Pixel
/// (J46, P20, E-155).
///
/// `textUnderlineOffset: 3` hat in Flutter keine Entsprechung und fehlt
/// deshalb. Die Unterstreichungsfarbe `rgba(232,56,13,0.4)` gibt es.
class AuthSwitchLine extends StatelessWidget {
  /// Erzeugt die Zeile.
  const AuthSwitchLine({
    required this.question,
    required this.action,
    required this.onPressed,
    super.key,
  });

  /// Unsichtbarer Rand über und unter dem Link.
  static const double linkTapInset = 15;

  /// Der Text davor.
  final String question;

  /// Der Link.
  final String action;

  /// Was der Link tut.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: <Widget>[
        WholeWordText(
          question,
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            color: colors.ink2,
          ),
        ),
        SplashPressable(
          onPressed: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: linkTapInset),
            child: WholeWordText(
              action,
              style: FactTypography.heading.copyWith(
                fontSize: 14,
                color: colors.redText,
                decoration: TextDecoration.underline,
                decorationColor: const Color.fromRGBO(232, 56, 13, 0.4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
