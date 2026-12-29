/// Eine Zeile für einen Stopp: Nummer, Kategorie, Entfernung und Anreißer.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek. Der Titel des Fakts steht hier nie.
class TourStopLine extends ConsumerWidget {
  /// Erzeugt die Zeile.
  const TourStopLine({
    required this.mark,
    required this.fact,
    required this.distance,
    this.inks,
    this.isSealed = false,
    super.key,
  });

  /// Was vorn steht, meist eine [TourNumber].
  final Widget mark;

  /// Der Stopp, `null`, wenn es ihn nicht mehr gibt.
  final Fact? fact;

  /// Die Entfernung oder ein Wort zum Stand, leer ohne Standort.
  final String distance;

  /// Die Farben von Anreißer und Entfernung auf der grünen Karte. Sonst gelten
  /// die der Blätter.
  final ({Color hook, Color distance})? inks;

  /// Ein geschlossener Halt zeigt keinen Anreißer (P170).
  final bool isSealed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Fact? fact = this.fact;
    final String? hook = fact == null || isSealed
        ? null
        : tourStopHook(fact, strings.language);
    final TextStyle lineStyle =
        (hook == null
                ? tourHeading(colors, size: 14)
                : tourText(colors, size: 12))
            .copyWith(color: inks?.distance);
    final Widget line = WholeWordText(
      fact == null
          ? distance
          : '${tourStopCategory(fact, strings)}'
                '${distance.isEmpty ? '' : ' · $distance'}',
      style: lineStyle,
    );
    final double lineHeight = MediaQuery.textScalerOf(
      context,
    ).scale(lineStyle.fontSize!);
    final Widget text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (fact == null)
          line
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SymbolIcon(
                FactCategory.ofId(fact.categoryId).symbol,
                size: lineHeight * 1.4,
                colors: SymbolColors.ink(lineStyle.color ?? colors.ink),
              ),
              SizedBox(width: lineHeight * 0.4),
              Flexible(child: line),
            ],
          ),
        if (hook != null)
          Text(
            hook,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tourHeading(colors, size: 14).copyWith(color: inks?.hook),
          ),
      ],
    );
    return hasTourLargeText(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[mark, const SizedBox(height: 4), text],
          )
        : Row(
            children: <Widget>[
              mark,
              const SizedBox(width: 10),
              Expanded(child: text),
            ],
          );
  }
}

/// Die Nummer eines Stopps im roten Kreis, wie auf der Karte.
class TourNumber extends StatelessWidget {
  /// Erzeugt sie.
  const TourNumber({required this.number, this.color, this.icon, super.key});

  /// Die Nummer.
  final int number;

  /// Die Füllung, sonst das Rot der App.
  final Color? color;

  /// Ein Zeichen statt der Nummer.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final double size = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.6).scale(28);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color ?? context.factColors.redFill,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: icon == null
              ? Text(
                  '$number',
                  textScaler: TextScaler.noScaling,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: size * 0.46,
                    height: 1,
                    color: Colors.white,
                  ),
                )
              : Icon(icon, size: size * 0.62, color: Colors.white),
        ),
      ),
    );
  }
}
