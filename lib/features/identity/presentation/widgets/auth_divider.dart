import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// Die Trennlinie mit "oder" in der Mitte,
/// `02_Frontend/app/screen-auth.jsx:123-131` (`AuthDivider`).
///
/// `screen-auth.jsx:127` schreibt `oder` direkt ins Markup, auch auf Englisch.
/// Das ist ein Defekt der Quelle (E-125). Der Text kommt hier deshalb aus der
/// Ergänzungsdatei, Schlüssel `auth.divider.or`.
///
/// Geteilter Baustein für Anmeldung und Registrierung.
class AuthDivider extends StatelessWidget {
  /// Erzeugt die Trennlinie.
  const AuthDivider({required this.label, super.key});

  /// `margin: '14px 0'`.
  static const double verticalSpacing = 14;

  /// `gap: 12`.
  static const double gap = 12;

  /// 11 statt der 9 der alten Quelle: kleiner steht nirgends Schrift.
  static const double fontSize = 11;

  /// Das Wort in der Mitte, hier in Großbuchstaben gesetzt.
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    final line = Expanded(
      child: SizedBox(height: 1, child: ColoredBox(color: colors.border2)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: verticalSpacing),
      child: Row(
        children: <Widget>[
          line,
          const SizedBox(width: gap),
          WholeWordText(
            label.toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontSize: fontSize,
              color: colors.ink3Text,
              letterSpacing: 0.25,
            ),
          ),
          const SizedBox(width: gap),
          line,
        ],
      ),
    );
  }
}
