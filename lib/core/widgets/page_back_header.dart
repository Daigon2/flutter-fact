import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';

/// Die Kopfzeile einer Leseseite: Zurück-Knopf und Titel, im Aufbau wie die
/// Kopfzeile des Kiosks.
///
/// Passt der Titel bei großer Schrift nicht neben den Knopf, rückt er in eine
/// eigene Zeile, statt mitten im Wort umzubrechen.
class PageBackHeader extends StatelessWidget {
  /// Erzeugt die Kopfzeile.
  const PageBackHeader({
    required this.title,
    required this.backLabel,
    required this.onClose,
    super.key,
  });

  /// Titel der Seite.
  final String title;

  /// Beschriftung des Knopfs, etwa „‹ Profil“.
  final String backLabel;

  /// Schließt die Seite.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Semantics(
              container: true,
              button: true,
              excludeSemantics: true,
              label: backLabel,
              onTap: onClose,
              child: TapArea(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: 48,
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.all(
                          Radius.circular(999),
                        ),
                        border: Border.all(color: colors.border2),
                      ),
                      child: WholeWordText(
                        '‹ $backLabel',
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 13,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Semantics(
              header: true,
              child: WholeWordText(
                title,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
