/// GPS-Status-Pille und Standort-Erklärkarte (P36), `docs/rebuild/p36-gps.md`.
///
/// Beide bekommen fertige Texte und Rückrufe herein und lesen keinen
/// Provider; was gezeigt wird, entscheiden `gpsPillOf` und
/// `showsLocationPrimeCard` in `domain/location_status.dart`.
library;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Farben beider Flächen, hell und dunkel, aus `screen-map.jsx:5833-5863`.
@immutable
final class LocationStatusPalette {
  const LocationStatusPalette._({
    required this.pillBackground,
    required this.pillBorder,
    required this.cardBackground,
    required this.cardBorder,
    required this.cardShadowOpacity,
    required this.text,
    required this.bodyText,
    required this.laterText,
  });

  /// Für [dark] die Nachtfarben, sonst die Tagfarben.
  factory LocationStatusPalette.of({required bool dark}) =>
      dark ? _dark : _light;

  static const LocationStatusPalette _light = LocationStatusPalette._(
    pillBackground: Color.fromRGBO(255, 248, 238, 0.97),
    pillBorder: Color.fromRGBO(140, 100, 40, 0.22),
    cardBackground: Color.fromRGBO(255, 248, 238, 0.98),
    cardBorder: Color.fromRGBO(232, 56, 13, 0.2),
    cardShadowOpacity: 0.18,
    text: Color(0xFF1A1208),
    bodyText: Color.fromRGBO(26, 18, 8, 0.8),
    laterText: Color.fromRGBO(26, 18, 8, 0.7),
  );

  static const LocationStatusPalette _dark = LocationStatusPalette._(
    pillBackground: Color.fromRGBO(14, 10, 8, 0.94),
    pillBorder: Color.fromRGBO(255, 200, 120, 0.18),
    cardBackground: Color.fromRGBO(18, 14, 10, 0.97),
    cardBorder: Color.fromRGBO(232, 56, 13, 0.28),
    cardShadowOpacity: 0.55,
    text: Color(0xFFFDF5E8),
    bodyText: Color.fromRGBO(245, 240, 232, 0.82),
    laterText: Color.fromRGBO(245, 240, 232, 0.75),
  );

  /// Rand der Pille bei „Standort aus“, `rgba(232,56,13,0.45)` (`:5844`).
  static const Color alertBorder = Color.fromRGBO(232, 56, 13, 0.45);

  /// Der rote Knopf „Standort erlauben“, `#E8380D` (`:5878`).
  static const Color allowBackground = Color(0xFFE8380D);

  /// Hintergrund der Pille.
  final Color pillBackground;

  /// Rand der Pille.
  final Color pillBorder;

  /// Hintergrund der Karte.
  final Color cardBackground;

  /// Rand der Karte.
  final Color cardBorder;

  /// Deckkraft des Kartenschattens.
  final double cardShadowOpacity;

  /// Schrift und Titel.
  final Color text;

  /// Fließtext der Karte.
  final Color bodyText;

  /// Der flache Knopf „Später“.
  final Color laterText;
}

/// Die Pille oben, solange es keinen Standort gibt (`sm:5825-5853`).
///
/// Mit [onTap] ein Knopf, sonst eine Anzeige mit Rolle „Status“, die keinen
/// Tipp annimmt, wie `pointerEvents:'none'` der Quelle.
class GpsStatusPill extends StatelessWidget {
  /// Erzeugt die Pille.
  const GpsStatusPill({
    required this.text,
    required this.palette,
    this.alert = false,
    this.onTap,
    super.key,
  });

  /// Abstand von oben, `top:196` (`:5828`).
  static const double top = 196;

  /// Der Text.
  final String text;

  /// Die Farben.
  final LocationStatusPalette palette;

  /// Roter Rand, bei „Standort aus“.
  final bool alert;

  /// Antippen, oder `null`.
  final VoidCallback? onTap;

  static final TextStyle _style = FactTypography.bodyText.copyWith(
    fontSize: 14,
    height: 1.4,
  );

  @override
  Widget build(BuildContext context) {
    final Widget box = Container(
      constraints: BoxConstraints(
        maxWidth: 340,
        minHeight: onTap == null ? 0 : 44,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: palette.pillBackground,
        border: Border.all(
          color: alert ? LocationStatusPalette.alertBorder : palette.pillBorder,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.14),
            offset: Offset(0, 4),
            blurRadius: 16,
          ),
        ],
      ),
      // Ist die Höhe begrenzt, wächst die Schrift nur so weit wie der Platz.
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints room) => Text(
          text,
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          style: _style.copyWith(
            fontSize: fittingFontSize(
              context,
              text,
              _style,
              maxWidth: room.maxWidth,
              maxHeight: room.maxHeight,
            ),
            color: palette.text,
          ),
        ),
      ),
    );
    final VoidCallback? tap = onTap;
    if (tap == null) {
      return Semantics(liveRegion: true, child: IgnorePointer(child: box));
    }
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        child: box,
      ),
    );
  }
}

/// Die Erklärkarte vor der Systemabfrage (`sm:5855-5894`).
class LocationPrimeCard extends StatelessWidget {
  /// Erzeugt die Karte.
  const LocationPrimeCard({
    required this.title,
    required this.body,
    required this.detailsLabel,
    required this.allowLabel,
    required this.laterLabel,
    required this.onDetails,
    required this.onAllow,
    required this.onLater,
    required this.palette,
    super.key,
  });

  /// Kennung des Knopfs „Standort erlauben“, für Tests.
  static const Key allowKey = Key('location-prime-allow');

  /// Kennung des Knopfs „Später“, für Tests.
  static const Key laterKey = Key('location-prime-later');

  /// Abstand von unten über der Tab-Leiste,
  /// `calc(max(24px, env(safe-area-inset-bottom)) + 66px)` (`:5859`).
  static double bottomOffsetFor(double safeBottom) =>
      (safeBottom > 24 ? safeBottom : 24) + 66;

  /// `map.locPrime.title`.
  final String title;

  /// `map.locPrime.short`, nicht der Satz der PWA (E-85).
  final String body;

  /// `map.locPrime.detailsLink`, der Link zum langen Text (J173).
  final String detailsLabel;

  /// `map.locPrime.allow`.
  final String allowLabel;

  /// `map.locPrime.later`.
  final String laterLabel;

  /// Öffnet den langen Text.
  final VoidCallback onDetails;

  /// „Standort erlauben“.
  final VoidCallback onAllow;

  /// „Später“.
  final VoidCallback onLater;

  /// Die Farben.
  final LocationStatusPalette palette;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
        decoration: BoxDecoration(
          color: palette.cardBackground,
          border: Border.all(color: palette.cardBorder),
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, palette.cardShadowOpacity),
              offset: const Offset(0, -8),
              blurRadius: 40,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Bei großer Schrift rollt nur der Text. Die Knöpfe bleiben stehen.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Icon(
                        Icons.place,
                        size: 30,
                        color: context.factColors.red,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      header: true,
                      child: WholeWordText(
                        title,
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 20,
                          height: 1.2,
                          color: palette.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    WholeWordText(
                      body,
                      style: FactTypography.bodyEmphasis.copyWith(
                        fontSize: 16,
                        height: 1.5,
                        color: palette.bodyText,
                      ),
                    ),
                    TextButton(
                      onPressed: onDetails,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                        foregroundColor: palette.text,
                        textStyle: FactTypography.bodyEmphasis.copyWith(
                          fontSize: 16,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      child: Text(detailsLabel),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _CardButton(
              key: allowKey,
              label: allowLabel,
              onTap: onAllow,
              minHeight: 50,
              background: LocationStatusPalette.allowBackground,
              style: FactTypography.emphasis.copyWith(
                fontSize: 16,
                color: const Color(0xFFFFFFFF),
              ),
              shadow: const BoxShadow(
                color: Color.fromRGBO(232, 56, 13, 0.3),
                offset: Offset(0, 4),
                blurRadius: 16,
              ),
            ),
            const SizedBox(height: 8),
            _CardButton(
              key: laterKey,
              label: laterLabel,
              onTap: onLater,
              minHeight: 48,
              style: FactTypography.bodyText.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: palette.laterText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zeigt, was mit dem Standort passiert, als Blatt über der Karte (J173).
///
/// Vor der Entscheidung, ohne Konto und ohne Netz: der Text steht in der App.
/// Nach dem Schließen ist die Erklärkarte unverändert da.
Future<void> showLocationDetails(
  BuildContext context, {
  required String title,
  required List<String> paragraphs,
  required String closeLabel,
}) => showModalBottomSheet<void>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          24,
          20,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: WholeWordText(
                title,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  height: 1.2,
                  color: colors.ink,
                ),
              ),
            ),
            for (final String paragraph in paragraphs) ...<Widget>[
              const SizedBox(height: 12),
              WholeWordText(
                paragraph,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 16,
                  height: 1.5,
                  color: colors.ink,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.pop(),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: colors.ink,
                  textStyle: FactTypography.heading.copyWith(fontSize: 16),
                ),
                child: Text(closeLabel),
              ),
            ),
          ],
        ),
      ),
    );
  },
);

class _CardButton extends StatelessWidget {
  const _CardButton({
    required this.label,
    required this.onTap,
    required this.minHeight,
    required this.style,
    this.background,
    this.shadow,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final double minHeight;
  final TextStyle style;
  final Color? background;
  final BoxShadow? shadow;

  @override
  Widget build(BuildContext context) {
    final BoxShadow? glow = shadow;
    return Semantics(
      container: true,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            boxShadow: glow == null ? null : <BoxShadow>[glow],
          ),
          // Höchstens doppelt: noch größer verdrängten die beiden Knöpfe den
          // Text, über den sie entscheiden lassen (J173).
          child: Text(
            label,
            textAlign: TextAlign.center,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 2),
            style: style,
          ),
        ),
      ),
    );
  }
}
