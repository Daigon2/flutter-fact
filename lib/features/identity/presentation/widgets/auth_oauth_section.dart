import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_divider.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_oauth_row.dart';
import 'package:flutter/widgets.dart';

/// Der Platz für die Anmeldung mit Apple und Google, auf Anmeldung und
/// Registrierung derselbe (P123).
///
/// **Heute steht dort nichts.** Die PWA zeigt die beiden Knöpfe seit Oktober
/// nicht mehr, und dahinter gab es nie etwas: sie waren abgeschaltet und grau.
/// Kommt die Anmeldung eines Tages, wird [offered] zu `true`. Trenner, Texte
/// in beiden Sprachen und Knöpfe sind gebaut und geprüft; [AuthOAuthRow] muss
/// dann noch lernen, was ein Tipp tut.
class AuthOAuthSection extends StatelessWidget {
  /// Erzeugt den Abschnitt. [isOffered] setzt nur ein Test.
  const AuthOAuthSection({
    required this.strings,
    this.isOffered = offered,
    super.key,
  });

  /// Der eine Schalter für beide Seiten.
  static const bool offered = false;

  /// Ob die Knöpfe zu sehen sind.
  final bool isOffered;

  /// Die Texte in der gewählten Sprache.
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    if (!isOffered) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AuthDivider(label: strings.text('auth.divider.or')),
        AuthOAuthRow(
          appleLabel: strings.text('auth.appleSoon'),
          googleLabel: strings.text('auth.googleSoon'),
          comingSoonHint: strings.text('auth.comingSoon'),
        ),
      ],
    );
  }
}
