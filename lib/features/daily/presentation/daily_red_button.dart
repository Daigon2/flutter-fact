import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:flutter/material.dart';

/// Der rote Knopf des Vollbilds mit der harten Kante darunter,
/// `boxShadow: 0 3px 0 #A82508` (`daily-story.jsx:783`, `:1009`, `:1031`).
/// Gesperrt halb durchsichtig und ohne Kante.
class DailyRedButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const DailyRedButton({
    required this.child,
    required this.onPressed,
    this.minHeight = 52,
    this.radius = 14,
    this.fontSize = 17,
    super.key,
  });

  /// Die Beschriftung.
  final Widget child;

  /// Was beim Tippen passiert, `null` sperrt.
  final VoidCallback? onPressed;

  /// Mindesthöhe.
  final double minHeight;

  /// Eckenradius.
  final double radius;

  /// Schriftgröße der Beschriftung.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool enabled = onPressed != null;
    final BorderRadius corners = BorderRadius.circular(radius);
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: <BoxShadow>[
            if (enabled)
              BoxShadow(color: colors.redDark, offset: const Offset(0, 3)),
          ],
        ),
        child: FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: Size(double.infinity, minHeight),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: colors.redFill,
            foregroundColor: Colors.white,
            disabledBackgroundColor: colors.redFill,
            disabledForegroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: corners),
            textStyle: FactTypography.emphasis.copyWith(fontSize: fontSize),
          ),
          onPressed: onPressed,
          child: child,
        ),
      ),
    );
  }
}
