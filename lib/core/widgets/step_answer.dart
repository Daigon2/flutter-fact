import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:flutter/material.dart';

/// Eine Zeile in der Übersicht eines [StepSheet]: links die Frage, rechts die
/// Antwort. Antippen führt zurück zu ihr.
class StepAnswer extends StatelessWidget {
  /// Erzeugt die Zeile.
  const StepAnswer({
    required this.label,
    required this.value,
    required this.onTap,
    super.key,
  });

  /// Worum es geht.
  final String label;

  /// Was dort gerade gilt.
  final String value;

  /// Zur Frage.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isLarge = StepSheet.roomOf(context).isLargeText;
    final Widget question = WholeWordText(
      label,
      style: FactTypography.bodyText.copyWith(
        fontSize: 14,
        height: 1.4,
        color: colors.ink2,
      ),
    );
    final Widget answer = WholeWordText(
      value,
      style: FactTypography.heading.copyWith(
        fontSize: 15,
        height: 1.25,
        color: colors.ink,
      ),
      textAlign: isLarge ? TextAlign.start : TextAlign.end,
    );
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: colors.border)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                spacing: 8,
                children: <Widget>[
                  if (isLarge)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[question, answer],
                      ),
                    )
                  else ...<Widget>[
                    question,
                    const SizedBox(width: 8),
                    Expanded(child: answer),
                  ],
                  Icon(Icons.chevron_right, size: 20, color: colors.ink2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
