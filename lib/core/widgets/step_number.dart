import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:flutter/material.dart';

/// Eine Antwort in einem [StepSheet], die eine Zahl ist: groß geschrieben, mit
/// Regler und höchstens einem Satz darunter.
class StepNumber extends StatelessWidget {
  /// Erzeugt sie.
  const StepNumber({
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.step,
    required this.spoken,
    required this.sentence,
    required this.onChanged,
    this.onChangeEnd,
    this.aside,
    this.isSettled = true,
    this.sliderKey,
    super.key,
  });

  /// Die Zahl.
  final int value;

  /// Was sie zählt.
  final String unit;

  /// Die kleinste.
  final int min;

  /// Die größte.
  final int max;

  /// Von einer zur nächsten.
  final int step;

  /// Wie der Vorleser eine Zahl spricht, samt [aside].
  final String Function(int value) spoken;

  /// Der Satz, oder keiner.
  final String? sentence;

  /// Unter dem Finger.
  final ValueChanged<int> onChanged;

  /// Losgelassen.
  final VoidCallback? onChangeEnd;

  /// Zwei Zeilen daneben, was aus der Zahl wird. Leer bleibt ihr Platz stehen,
  /// sonst hüpfte der Regler.
  final (String, String)? aside;

  /// Liegt gerade kein Finger auf dem Regler? Erst dann liest der Vorleser
  /// [sentence].
  final bool isSettled;

  /// Der Regler.
  final Key? sliderKey;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = StepSheet.roomOf(context).isLargeText;
    final bool isDense = StepSheet.roomOf(context).isDense;
    final TextStyle heading = FactTypography.heading.copyWith(
      fontSize: 16,
      height: 1.25,
      color: colors.ink,
    );
    final TextStyle text = FactTypography.bodyText.copyWith(
      fontSize: 14,
      height: 1.4,
      color: colors.ink2,
    );
    // Der Regler sagt beides, sonst läse eine Vorlesehilfe alles doppelt (F4).
    final Widget number = ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 7,
        children: <Widget>[
          Text(
            '$value',
            style: FactTypography.emphasis.copyWith(
              fontSize: isLarge
                  ? 34
                  : isDense
                  ? 46
                  : 54,
              height: 1,
              color: colors.ink,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          Text(unit, style: heading),
        ],
      ),
    );
    final Widget? beside = switch (aside) {
      (final String first, final String second) => ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: isLarge
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.end,
          children: <Widget>[
            Text(first, style: heading),
            Text(second, style: text),
          ],
        ),
      ),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (isLarge)
          KeepWordsWhole(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[number, ?beside],
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(child: FittedBox(child: number)),
              ?beside,
            ],
          ),
        SizedBox(height: isDense ? 6 : 12),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 8,
            activeTrackColor: colors.redFill,
            inactiveTrackColor: colors.surfaceEdge,
            thumbColor: colors.redFill,
            overlayColor: colors.redSoft,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 14),
            // Zwanzig Striche auf der Schiene helfen niemandem.
            tickMarkShape: SliderTickMarkShape.noTickMark,
            showValueIndicator: ShowValueIndicator.never,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          ),
          child: Slider(
            key: sliderKey,
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: (max - min) ~/ step,
            onChanged: (double value) => onChanged(value.round()),
            onChangeEnd: (_) => onChangeEnd?.call(),
            semanticFormatterCallback: (double value) => spoken(value.round()),
          ),
        ),
        const SizedBox(height: 8),
        // Platz für zwei Zeilen, damit das Blatt beim Ziehen nicht atmet.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(14) * 1.4 * 2,
          ),
          child: Semantics(
            container: true,
            liveRegion: isSettled,
            child: WholeWordText(
              sentence ?? '',
              style: text.copyWith(color: colors.ink),
            ),
          ),
        ),
      ],
    );
  }
}
