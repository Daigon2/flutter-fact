import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';

/// „Mit Konto geht noch mehr“ für Gäste, `screen-profil.jsx:1738-1748`
/// (P123).
///
/// Der Satz darunter ist ein eigener: der der PWA verspricht gemeinsames
/// Spielen und Kommentare, die es in der ersten Fassung nicht gibt (E3,
/// E-365).
class ProfileGuestBox extends StatelessWidget {
  /// Erzeugt den Kasten.
  const ProfileGuestBox({
    required this.strings,
    required this.onCreateAccount,
    super.key,
  });

  /// Schlüssel des Kastens, für Tests.
  static const Key surfaceKey = Key('profile-guest-box');

  /// Die Texte in der gewählten Sprache.
  final AppStrings strings;

  /// Zur Registrierung (P121). Die Quelle verspricht hier nur etwas und lässt
  /// einen den Knopf ganz unten suchen.
  final VoidCallback onCreateAccount;

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(18));

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return CustomPaint(
      key: surfaceKey,
      foregroundPainter: DashedBorderPainter(
        color: colors.border2,
        borderRadius: _radius,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: _radius,
        ),
        child: Column(
          children: <Widget>[
            const ExcludeSemantics(
              child: Text(
                '🗺️',
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontSize: 36),
              ),
            ),
            const SizedBox(height: 6),
            WholeWordText(
              strings.text('profil.guestSigninTitle'),
              textAlign: TextAlign.center,
              style: FactTypography.emphasis.copyWith(
                fontSize: 16,
                height: 1.3,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 4),
            WholeWordText(
              strings.text('profil.guestBenefits'),
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                height: 1.45,
                color: colors.ink3Text,
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: strings.text('auth.createAccount'),
              onPressed: onCreateAccount,
            ),
          ],
        ),
      ),
    );
  }
}
