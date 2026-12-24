/// Ein Textfeld des Planers, das selbst weiß, was es noch annimmt.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Höchstens [most] Zeichen, gezählt wie der Server. Ein zu langer Text aus der
/// Zwischenablage wird gekürzt: Ein Feld, in dem beim Einfügen nichts passiert,
/// wirkt kaputt.
TextInputFormatter runeLimit(int most) => TextInputFormatter.withFunction((
  TextEditingValue before,
  TextEditingValue after,
) {
  if (after.text.runes.length <= most) {
    return after;
  }
  if (before.text.runes.length >= most) {
    return before;
  }
  final String kept = String.fromCharCodes(after.text.runes.take(most));
  return TextEditingValue(
    text: kept,
    selection: TextSelection.collapsed(offset: kept.length),
  );
});

/// Siehe Bibliothek. Der Text gehört dem Feld, [onChanged] bekommt jede
/// Änderung.
class PlannerField extends StatefulWidget {
  /// Erzeugt es.
  const PlannerField({
    required this.fieldKey,
    required this.label,
    required this.initial,
    required this.most,
    required this.strings,
    required this.onChanged,
    this.hint,
    this.problem,
    this.lines = 1,
    this.isNumber = false,
    super.key,
  });

  /// Das Eingabefeld.
  final Key fieldKey;

  /// Was hineingehört.
  final String label;

  /// Was schon dasteht.
  final String initial;

  /// So viele Zeichen.
  final int most;

  /// Die Texte.
  final AppStrings strings;

  /// Meldet jede Änderung.
  final ValueChanged<String> onChanged;

  /// Im leeren Feld.
  final String? hint;

  /// Was an der Eingabe nicht stimmt.
  final String? problem;

  /// So viele Zeilen wächst es.
  final int lines;

  /// Nur Ziffern, Komma und Punkt.
  final bool isNumber;

  @override
  State<PlannerField> createState() => _PlannerFieldState();
}

class _PlannerFieldState extends State<PlannerField> {
  /// Ab so wenig freien Zeichen sagt das Feld, wie viele es noch sind.
  static const int _tight = 20;

  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int left = widget.most - _text.text.runes.length;
    final String? note =
        widget.problem ??
        (widget.isNumber || left > _tight || left >= widget.most
            ? null
            : widget.strings.plural('rally.own.left', left));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LabelledField(
          label: widget.label,
          field: MeetTextField(
            key: widget.fieldKey,
            controller: _text,
            hint: widget.hint,
            hasProblem: widget.problem != null,
            maxLines: widget.lines,
            isSentence: !widget.isNumber,
            keyboardType: widget.isNumber
                ? const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  )
                : null,
            formatters: <TextInputFormatter>[
              if (widget.isNumber)
                FilteringTextInputFormatter.allow(RegExp('[0-9.,+-]')),
              runeLimit(widget.most),
            ],
            onChanged: (String text) {
              setState(() {});
              widget.onChanged(text);
            },
          ),
        ),
        const SizedBox(height: 8),
        if (note != null)
          QuestionNote(note, isProblem: widget.problem != null, isLive: true),
      ],
    );
  }
}
