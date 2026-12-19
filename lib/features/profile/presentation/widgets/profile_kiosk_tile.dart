import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:flutter/material.dart';

/// Der Eingang zum Kiosk im Profil, `screen-profil.jsx:1765-1780` (P44b):
/// Symbol, Titel, Untertitel, Kontostand und Pfeil.
///
/// Der Kiosk gehört `progression`; die Route reicht das Ziel herein.
class ProfileKioskTile extends StatelessWidget {
  /// Erzeugt den Eingang.
  const ProfileKioskTile({
    required this.strings,
    required this.coins,
    required this.onOpen,
    super.key,
  });

  /// Texte der aktiven Sprache.
  final AppStrings strings;

  /// Kontostand, `null` für Gäste: die haben keine Münzen.
  final int? coins;

  /// Öffnet den Kiosk.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final int? coins = this.coins;
    return Semantics(
      button: true,
      child: Material(
        color: colors.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: colors.border2, width: 1.5),
        ),
        child: InkWell(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              spacing: 12,
              children: <Widget>[
                ExcludeSemantics(
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(13)),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[Color(0xFFFFE066), Color(0xFFF5C518)],
                      ),
                    ),
                    child: const Text(
                      '🛍',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 22),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        strings.text('kiosk.title'),
                        style: FactTypography.heading.copyWith(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          height: 1.2,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        strings.text('profil.kioskTileSub'),
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 13,
                          height: 1.4,
                          color: colors.ink2,
                        ),
                      ),
                    ],
                  ),
                ),
                if (coins != null)
                  Text(
                    '🪙 $coins',
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 14,
                      color: colors.goldText,
                    ),
                  ),
                ExcludeSemantics(
                  child: Text(
                    '›',
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 18,
                      color: colors.redText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
