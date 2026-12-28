import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/row_arrow.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';

/// Ein Eintrag über die ganze Breite: Art, Titel, Angabe. Ohne [onTap] weder
/// antippbar noch ein Knopf.
class DiscoverEntryRow extends StatelessWidget {
  /// Erzeugt den Eintrag.
  const DiscoverEntryRow({
    required this.title,
    this.kicker,
    this.meta,
    this.onTap,
    super.key,
  });

  /// Die Art über dem Titel.
  final String? kicker;

  /// Der Titel.
  final String title;

  /// Dauer, Anzahl oder ein Satz darunter.
  final String? meta;

  /// Was ein Tipp tut.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final TextStyle arrow = FactTypography.heading.copyWith(
      fontSize: 20,
      color: colors.ink3Text,
    );
    final Widget box = Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (kicker case final String kind)
                  WholeWordText(
                    kind.toUpperCase(),
                    style: FactTypography.mono.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      letterSpacing: 0.9,
                      color: colors.goldText,
                    ),
                  ),
                WholeWordText(
                  title,
                  style: FactTypography.heading.copyWith(
                    fontSize: 15,
                    height: 1.25,
                    color: colors.ink,
                  ),
                ),
                if (meta case final String text)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: WholeWordText(
                      text,
                      style: FactTypography.bodyText.copyWith(
                        fontSize: 13,
                        color: colors.ink3Text,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null) RowArrow(style: arrow),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: onTap == null
          ? MergeSemantics(child: box)
          : MergeSemantics(
              child: Semantics(
                button: true,
                child: TapArea(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: box,
                ),
              ),
            ),
    );
  }
}

/// Die Überschrift eines Abschnitts.
class DiscoverHeading extends StatelessWidget {
  /// Erzeugt sie.
  const DiscoverHeading(this.text, {super.key});

  /// Der Wortlaut.
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
    child: Semantics(
      header: true,
      child: WholeWordText(
        text,
        style: FactTypography.emphasis.copyWith(
          fontSize: 20,
          color: context.factColors.ink,
        ),
      ),
    ),
  );
}
