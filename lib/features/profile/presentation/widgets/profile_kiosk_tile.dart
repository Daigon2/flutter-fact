import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Der Eingang zum Kiosk im Profil, `screen-profil.jsx:1765-1780` (P44b):
/// Symbol, Titel, Untertitel, Kontostand und Pfeil.
///
/// Der goldene Grund ist in der Quelle halb durchsichtig (Gold 20, Rot 10
/// Prozent); hier ist er mit dem Seitengrund verrechnet. Das sieht gleich aus,
/// und die Schrift darauf lässt sich messen (P123).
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
    final List<Color> ground = <Color>[
      Color.alphaBlend(const Color(0x33F5C518), colors.bg),
      Color.alphaBlend(const Color(0x1AE8380D), colors.bg),
    ];
    final TextStyle titleStyle = FactTypography.emphasis.copyWith(
      fontSize: 15,
      height: 1.2,
      color: colors.ink,
    );
    final TextStyle subStyle = FactTypography.bodyText.copyWith(
      fontSize: 13,
      height: 1.4,
      color: readableInkOn(colors.ink3Text, grounds: ground),
    );
    final TextStyle coinStyle = FactTypography.emphasis.copyWith(
      fontSize: 14,
      color: readableInkOn(colors.goldText, grounds: ground),
    );
    final String title = strings.text('kiosk.title');
    final String sub = strings.text('profil.kioskTileSub');
    return Semantics(
      container: true,
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: _radius,
          border: Border.all(color: const Color(0x8CF5C518), width: 1.5),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: ground,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: _radius,
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final String amount = switch (coins) {
                    final int n => strings.number(n),
                    null => '',
                  };
                  final Widget? balance = coins == null
                      ? null
                      : SymbolText.coin(amount, style: coinStyle);
                  // Bei großer Schrift auf einem schmalen Telefon bliebe neben
                  // dem Kontostand so wenig Platz, dass „Kiosk“ mitten im Wort
                  // bräche. Dann steht er unter dem Text.
                  final double taken =
                      _iconSize +
                      2 * _gap +
                      longestWordWidth(context, '›', _arrowStyle) +
                      (coins == null
                          ? 0
                          : _gap +
                                MediaQuery.textScalerOf(
                                  context,
                                ).scale(coinStyle.fontSize! * 1.2) +
                                longestWordWidth(
                                  context,
                                  '\u00A0$amount',
                                  coinStyle,
                                ));
                  final bool isBeside =
                      constraints.maxWidth - taken >=
                      math.max(
                        longestWordWidth(context, title, titleStyle),
                        longestWordWidth(context, sub, subStyle),
                      );
                  return Row(
                    spacing: _gap,
                    children: <Widget>[
                      const _Bag(),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            WholeWordText(title, style: titleStyle),
                            const SizedBox(height: 3),
                            WholeWordText(sub, style: subStyle),
                            if (!isBeside && balance != null) ...<Widget>[
                              const SizedBox(height: 6),
                              balance,
                            ],
                          ],
                        ),
                      ),
                      if (isBeside) ?balance,
                      ExcludeSemantics(
                        child: Text(
                          '›',
                          style: _arrowStyle.copyWith(color: colors.redText),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const BorderRadius _radius = BorderRadius.all(Radius.circular(18));
  static const double _iconSize = 44;
  static const double _gap = 12;
  static final TextStyle _arrowStyle = FactTypography.emphasis.copyWith(
    fontSize: 18,
  );
}

/// Das goldene Zeichen links, `:1772-1776`.
class _Bag extends StatelessWidget {
  const _Bag();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: ProfileKioskTile._iconSize,
      height: ProfileKioskTile._iconSize,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(13)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFFFE066), Color(0xFFF5C518)],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Color(0xFFB8900A), offset: Offset(0, 2)),
        ],
      ),
      child: const SymbolIcon(AppSymbols.shop, size: 29, colors: symbolOnGold),
    ),
  );
}
