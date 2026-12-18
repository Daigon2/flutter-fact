import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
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
    this.trailing,
    this.onTap,
    super.key,
  });

  /// Symbol links, reine Zierde.
  final String icon;

  /// Beschriftung.
  final String label;

  /// Eine Zeile Erklärung unter der Beschriftung, kleiner und blasser
  /// (`fontSize: 12.5`, `ink3`, `screen-profil.jsx:2013`).
  final String? subtitle;

  /// Bedienelemente rechts.
  final Widget? trailing;

  /// Macht die ganze Zeile zum Knopf, mit einem Pfeil rechts.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 28,
              child: ExcludeSemantics(
                child: Text(
                  icon,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontSize: 20, color: colors.ink),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: <Widget>[
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        style: FactTypography.heading.copyWith(
                          fontSize: 14,
                          color: colors.ink,
                        ),
                      ),
                      if (subtitle case final String sub) ...<Widget>[
                        const SizedBox(height: 1),
                        Text(
                          sub,
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 12.5,
                            color: colors.ink3Text,
                          ),
                        ),
                      ],
                    ],
                  ),
                  ?trailing,
                ],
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: action,
        child: row,
      ),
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
          _button(colors, option.key, option.value),
      ],
    );
  }

  Widget _button(FactColors colors, T value, String label) {
    final bool active = value == selected;
    return Semantics(
      button: true,
      selected: active,
      container: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(value),
        child: Padding(
          padding: const EdgeInsets.all(chipTapInset),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: active ? colors.redFill : null,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              border: Border.fromBorderSide(
                BorderSide(color: active ? colors.redFill : colors.border2),
              ),
              boxShadow: active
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
              child: Text(
                label,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 13,
                  color: active ? const Color(0xFFFFFFFF) : colors.ink2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
