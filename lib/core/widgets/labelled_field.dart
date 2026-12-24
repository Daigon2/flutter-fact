import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/material.dart';

/// Ein Textfeld mit seinem Namen darüber.
///
/// Ein `labelText` im Feld bleibt auf einer Zeile und endet bei großer Schrift
/// mit „…“ (E-770). Darüber bricht der Name um und bleibt beim Tippen stehen.
class LabelledField extends StatelessWidget {
  /// Erzeugt es.
  const LabelledField({required this.label, required this.field, super.key});

  /// Was hineingehört.
  final String label;

  /// Das Feld, ohne eigenen `labelText`.
  final Widget field;

  @override
  // Ein Vorleser nennt Namen und Feld zusammen.
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        WholeWordText(
          label,
          style: FactTypography.heading.copyWith(
            fontSize: 14,
            color: context.factColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        field,
      ],
    ),
  );
}
