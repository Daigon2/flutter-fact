import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/fact_catalog_stats.dart';
import 'package:flutter/widgets.dart';

/// Der Kennzahlen-Streifen des Startbildschirms, `screen-auth.jsx:416-432`.
///
/// ## Die Zahlen kommen aus den Daten (P34)
///
/// Bis P34 standen hier `950+` und `4`, hart wie in der PWA vor `f1265cf`.
/// Seitdem rechnet die Quelle beide aus den geladenen Fakten
/// (`authComputeStats`, `screen-auth.jsx:321-342`), und dieser Streifen zeigt
/// [FactCatalogStats] aus `features/facts`. Drei Regeln der Quelle:
///
/// - **Fakten werden auf Zehner abgerundet** und tragen dann ein Plus:
///   957 wird `950+`, 10 wird `10+`, darunter steht die Zahl selbst
///   ([factsLabel]).
/// - **Ohne Fakten gibt es keinen Streifen** (`stats.facts > 0 && …`). Das
///   gilt auch, solange die Fakten laden oder ihr Abruf scheitert: eine
///   falsche Null wäre schlechter als keine Zahl. [isShown] sagt das dem
///   Bildschirm, damit auch der Abstand darüber entfällt.
/// - **Ohne Stadt keine Städte-Zelle**, und die Beschriftung folgt der Zahl:
///   „1 Stadt“, „2 Städte“ (`tn('splash.citiesWord', n)`).
///
/// Die Beschriftungen werden per `text-transform: uppercase` großgeschrieben.
/// Wie beim Untertitel der Wortmarke steht die Umwandlung im Code, damit die
/// Sprachdateien den Text so tragen wie die PWA.
class SplashStatsStrip extends StatelessWidget {
  /// Erzeugt den Streifen. [strings] liefert die Beschriftungen, [stats] die
  /// Zahlen; `null` heißt, sie stehen noch nicht fest.
  const SplashStatsStrip({
    required this.strings,
    required this.stats,
    this.verticalPadding = 12,
    super.key,
  });

  /// Texte der aktiven Sprache.
  final AppStrings strings;

  /// Die Zahlen, oder `null` solange sie laden oder fehlen.
  final FactCatalogStats? stats;

  /// Innenabstand oben und unten, `.splash-stats { padding: 12px 8px }`,
  /// auf flachen Bildschirmen `9px 8px` (`styles.css:199,210`).
  final double verticalPadding;

  /// Ob der Streifen etwas zu zeigen hat.
  static bool isShown(FactCatalogStats? stats) =>
      stats != null && stats.factCount > 0;

  /// Die Fakten-Zahl, wie die Quelle sie schreibt:
  /// `n >= 10 ? (Math.floor(n / 10) * 10) + '+' : String(n)`.
  static String factsLabel(int count) =>
      count >= 10 ? '${count ~/ 10 * 10}+' : '$count';

  @override
  Widget build(BuildContext context) {
    final FactCatalogStats? current = stats;
    if (current == null || !isShown(current)) {
      return const SizedBox.shrink();
    }
    final int cities = current.cityCount;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      child: BackdropFilter(
        // `backdropFilter: 'blur(12px)'`: der CSS-Parameter ist die
        // Standardabweichung der Gaußfunktion und geht damit unverändert als
        // Sigma weiter.
        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        // `Container` und nicht `DecoratedBox` plus `Padding`: nur `Container`
        // schlägt die Rahmenstärke als zusätzlichen Innenabstand auf, und CSS
        // rechnet hier mit `box-sizing: border-box`.
        child: Container(
          decoration: const BoxDecoration(
            color: Color.fromRGBO(0, 0, 0, 0.35),
            borderRadius: BorderRadius.all(Radius.circular(18)),
            border: Border.fromBorderSide(
              BorderSide(color: Color.fromRGBO(255, 255, 255, 0.08)),
            ),
          ),
          // `padding: '12px 8px'`, flach `9px 8px`.
          padding: EdgeInsets.symmetric(
            horizontal: 8,
            vertical: verticalPadding,
          ),
          // `IntrinsicHeight`, damit der Trenner die volle Höhe bekommt: CSS
          // streckt Flex-Kinder standardmäßig, Flutters `Row` zentriert sie.
          // `CrossAxisAlignment.stretch` allein genügt nicht, es braucht eine
          // begrenzte Höhe, und die hat die Zeile in einer Spalte nicht.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              // `gap: 8` gilt in CSS zwischen **allen** Kindern, also auch
              // zwischen Zelle und Trenner.
              spacing: 8,
              children: <Widget>[
                _cell(
                  factsLabel(current.factCount),
                  strings.text('splash.statsFacts'),
                ),
                if (cities > 0) ...<Widget>[
                  const SizedBox(
                    width: 1,
                    child: ColoredBox(
                      color: Color.fromRGBO(255, 255, 255, 0.1),
                    ),
                  ),
                  _cell(
                    '$cities',
                    // `window.tn` der Quelle: `.one` bei genau 1, sonst
                    // `.other` (`translations.jsx:2871-2876`).
                    strings.text(
                      cities == 1
                          ? 'splash.citiesWord.one'
                          : 'splash.citiesWord.other',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(String value, String label) {
    return Expanded(
      child: MergeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            WholeWordText(
              value,
              textAlign: TextAlign.center,
              style: FactTypography.emphasis.copyWith(
                fontSize: 20,
                height: 1,
                color: const Color(0xFFFFFFFF),
              ),
            ),
            const SizedBox(height: 4),
            WholeWordText(
              label.toUpperCase(),
              textAlign: TextAlign.center,
              style: FactTypography.mono.copyWith(
                // Seit Oktober 11 statt 8 Punkt und 65 statt 45 Prozent
                // Deckkraft (`screen-auth.jsx:424`), lesbarer.
                fontSize: 11,
                color: const Color.fromRGBO(255, 255, 255, 0.65),
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
