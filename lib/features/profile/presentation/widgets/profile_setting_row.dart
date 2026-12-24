import 'dart:math' as math;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';

/// Eine Zeile der Einstellungen, `rowStyle` und `rowLabel`
/// (`screen-profil.jsx:1490-1494`), P40.
///
/// [trailing] rutscht unter die Beschriftung, wenn beides nebeneinander nicht
/// passt. Bei „Groß“ auf einem schmalen Telefon ist das der Normalfall.
class ProfileSettingRow extends StatelessWidget {
  /// Erzeugt die Zeile.
  const ProfileSettingRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.value,
    this.valueColor,
    this.valueSemantics,
    this.labelTrailing,
    this.trailing,
    this.isTrailingBeside = false,
    this.onTap,
    super.key,
  });

  /// Schlüssel der Beschriftung, für Tests.
  static const Key labelKey = Key('profile-setting-label');

  /// Symbol links, reine Zierde.
  final AppSymbol icon;

  /// Beschriftung.
  final String label;

  /// Eine Zeile Erklärung unter der Beschriftung, kleiner und blasser
  /// (`fontSize: 12.5`, `ink3`, `screen-profil.jsx:2013`).
  final String? subtitle;

  /// Ein Wert unter der Beschriftung in Schreibmaschinenschrift, etwa der
  /// Benutzername (`screen-profil.jsx:1857-1863`, P123).
  final String? value;

  /// Farbe von [value], ohne Angabe die leise Textfarbe.
  final Color? valueColor;

  /// Was ein Screenreader statt [value] sagt, etwa bei einem Strich.
  final String? valueSemantics;

  /// Etwas gleich neben der Beschriftung, etwa die Farbe des Shirts.
  final Widget? labelTrailing;

  /// Bedienelemente rechts.
  final Widget? trailing;

  /// Ob [trailing] ein Schalter ist, der rechts neben dem Text bleibt, auch
  /// wenn der Text dafür umbricht (`flex: 1` der Quelle).
  final bool isTrailingBeside;

  /// Macht die ganze Zeile zum Knopf, mit einem Pfeil rechts.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        // `padding: 14px 16px`. Wahlknöpfe sind hier 44 statt 40 Pixel hoch
        // und haben einen unsichtbaren Rand (J46), zusammen 8 mehr: mit 10
        // bleibt die Zeile so hoch wie in der Quelle.
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: trailing is ProfileChoice ? 10 : 14,
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 28,
              child: Center(child: TonedSymbol(icon, size: 26)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) =>
                    isTrailingBeside && _fitsBeside(context, constraints)
                    ? Row(
                        spacing: 12,
                        children: <Widget>[
                          Expanded(child: _texts(colors)),
                          ?trailing,
                        ],
                      )
                    : Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: <Widget>[_texts(colors), ?trailing],
                      ),
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right, size: 20, color: colors.ink3Text),
          ],
        ),
      ),
    );
    final VoidCallback? action = onTap;
    if (action == null) {
      return row;
    }
    return Semantics(
      button: true,
      container: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: action,
        child: row,
      ),
    );
  }

  /// Ob neben einem Schalter noch das längste Wort Platz hat. Bei doppelter
  /// Schrift auf 320 Pixeln bräche „Geschichte“ sonst mitten im Wort.
  bool _fitsBeside(BuildContext context, BoxConstraints constraints) =>
      constraints.maxWidth - 12 - _switchWidth >=
      math.max(
        longestWordWidth(context, label, _labelStyle),
        longestWordWidth(context, subtitle ?? '', _subtitleStyle),
      );

  /// So breit nimmt sich ein `Switch` in Material 3 Platz, samt Rand.
  static const double _switchWidth = 60;

  static final TextStyle _labelStyle = FactTypography.heading.copyWith(
    fontSize: 14,
  );
  static final TextStyle _subtitleStyle = FactTypography.bodyText.copyWith(
    fontSize: 12.5,
  );

  Widget _texts(FactColors colors) {
    final Widget title = WholeWordText(
      label,
      key: labelKey,
      style: _labelStyle.copyWith(color: colors.ink),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (labelTrailing case final Widget beside)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[title, beside],
          )
        else
          title,
        if (value case final String shown) ...<Widget>[
          const SizedBox(height: 2),
          KeepWordsWhole(
            child: Text(
              shown,
              semanticsLabel: valueSemantics,
              style: FactTypography.mono.copyWith(
                fontSize: 13,
                color: valueColor ?? colors.ink3Text,
              ),
            ),
          ),
        ],
        if (subtitle case final String sub) ...<Widget>[
          const SizedBox(height: 1),
          WholeWordText(
            sub,
            style: _subtitleStyle.copyWith(color: colors.ink3Text),
          ),
        ],
      ],
    );
  }
}

/// Eine Auswahl nebeneinander liegender Knöpfe, `segBtn`
/// (`screen-profil.jsx:1495-1503`).
class ProfileChoice<T> extends StatelessWidget {
  /// Erzeugt die Auswahl.
  const ProfileChoice({
    required this.options,
    required this.selected,
    required this.onSelected,
    this.icons = const <Never, AppSymbol>{},
    this.fontSizes = const <Never, double>{},
    this.selectedFill,
    this.selectedInk,
    this.hasShadow = true,
    super.key,
  });

  /// Sichtbarer Abstand zwischen zwei Knöpfen, `gap: 6`.
  static const double chipGap = 6;

  /// Unsichtbarer Rand um jeden Knopf (J46): sichtbar bleibt er 44 Pixel
  /// groß, als Tippfläche misst er 48, wie Android verlangt. Der Wrap-Abstand
  /// wird um denselben Rand kleiner, der sichtbare Abstand bleibt 6.
  static const double chipTapInset = 2;

  /// Werte mit ihrer Beschriftung, in der Reihenfolge der Anzeige.
  final Map<T, String> options;

  /// Der gewählte Wert.
  final T selected;

  /// Ein Zeichen vor der Beschriftung, je Wert (P123). Reine Zierde: ein
  /// Screenreader liest es nicht vor.
  final Map<T, AppSymbol> icons;

  /// Eine andere Schriftgröße als 13, je Wert. „Groß“ steht größer da.
  final Map<T, double> fontSizes;

  /// Grund des gewählten Knopfs, ohne Angabe Rot.
  final Color? selectedFill;

  /// Schrift auf [selectedFill], ohne Angabe Weiß.
  final Color? selectedInk;

  /// Ob der gewählte Knopf die Kante aus `0 2px 0` hat.
  final bool hasShadow;

  /// Ein Tipp auf einen Wert.
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Wrap(
      spacing: chipGap - 2 * chipTapInset,
      runSpacing: chipGap - 2 * chipTapInset,
      children: <Widget>[
        for (final MapEntry<T, String> option in options.entries)
          _button(context, colors, option.key, option.value),
      ],
    );
  }

  Widget _button(
    BuildContext context,
    FactColors colors,
    T value,
    String label,
  ) {
    final bool active = value == selected;
    final Color fill = selectedFill ?? colors.redFill;
    final TextStyle style = FactTypography.emphasis.copyWith(
      fontSize: fontSizes[value] ?? 13,
      color: active ? selectedInk ?? const Color(0xFFFFFFFF) : colors.ink3Text,
    );
    return Semantics(
      button: true,
      selected: active,
      container: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(value),
        child: Padding(
          padding: const EdgeInsets.all(chipTapInset),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: active ? fill : null,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              border: Border.fromBorderSide(
                BorderSide(color: active ? fill : colors.border2),
              ),
              boxShadow: active && hasShadow
                  ? <BoxShadow>[
                      BoxShadow(
                        color: colors.redDark,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: switch (icons[value]) {
                null => WholeWordText(label, style: style),
                final AppSymbol icon => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: <Widget>[
                    TonedSymbol(
                      icon,
                      size: MediaQuery.textScalerOf(
                        context,
                      ).scale(style.fontSize! * 1.35),
                    ),
                    Flexible(child: WholeWordText(label, style: style)),
                  ],
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}
