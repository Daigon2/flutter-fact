import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Eingabe zu einem Rätsel, `puzzle-sheet.jsx:334-590`.
///
/// Sie sammelt nur ein, was der Server bekommt: die Kennung der Antwort, den
/// Code der Himmelsrichtung oder den getippten Text. Ob es stimmt, weiß sie
/// nicht.
class PuzzleAnswerInput extends ConsumerWidget {
  /// Erzeugt die Eingabe.
  const PuzzleAnswerInput({
    required this.puzzle,
    required this.draft,
    required this.enabled,
    required this.onChanged,
    required this.onSubmitted,
    super.key,
  });

  /// Das Textfeld.
  static const Key fieldKey = Key('puzzle-answer-field');

  /// Der runde Zählknopf.
  static const Key tapKey = Key('puzzle-answer-tap');

  /// Der Knopf, der einen Tipp zurücknimmt.
  static const Key tapUndoKey = Key('puzzle-answer-tap-undo');

  /// Die Auswahl mit der Kennung oder dem Code [value].
  static Key optionKey(String value) => Key('puzzle-answer-option-$value');

  /// Die Codes der acht Richtungen, `:40`. Der Server versteht sie in jeder
  /// Sprache.
  static const List<String> compassCodes = <String>[
    'N',
    'NE',
    'E',
    'SE',
    'S',
    'SW',
    'W',
    'NW',
  ];

  /// Das Rätsel.
  final Puzzle puzzle;

  /// Die bisherige Eingabe.
  final String draft;

  /// Nimmt sie gerade etwas an?
  final bool enabled;

  /// Meldet jede Änderung.
  final ValueChanged<String> onChanged;

  /// Meldet „Fertig“ auf der Tastatur.
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return switch (puzzle.form) {
      PuzzleForm.choice || PuzzleForm.region => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final PuzzleChoice choice in puzzle.choices)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _option(context, value: choice.id, label: choice.label),
            ),
        ],
      ),
      PuzzleForm.compass => _compass(context, strings),
      PuzzleForm.counter => _counter(context, strings),
      PuzzleForm.text => _AnswerField(
        draft: draft,
        enabled: enabled,
        hint: strings.text('puzzle.yourAnswer'),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
      ),
    };
  }

  Widget _option(
    BuildContext context, {
    required String value,
    required String label,
  }) {
    final FactColors colors = context.factColors;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool selected = draft == value;
    return Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      child: TapArea(
        key: optionKey(value),
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged(value) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? colors.red
                : (isDark
                      ? const Color.fromRGBO(255, 255, 255, 0.05)
                      : const Color.fromRGBO(0, 0, 0, 0.04)),
            borderRadius: const BorderRadius.all(Radius.circular(12)),
          ),
          child: WholeWordText(
            label,
            style: FactTypography.bodyText.copyWith(
              fontSize: 15,
              color: selected ? Colors.white : colors.ink,
            ),
          ),
        ),
      ),
    );
  }

  /// Zwei Spalten, `:536-546`. `Wrap` mit Mindestbreite statt eines Gitters:
  /// bei großer Schrift passt „Nordosten“ nicht mehr neben „Osten“.
  Widget _compass(BuildContext context, AppStrings strings) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final bool narrow = MediaQuery.textScalerOf(context).scale(15) > 22;
      final double width = narrow ? box.maxWidth : (box.maxWidth - 8) / 2;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String code in compassCodes)
              SizedBox(
                width: width,
                child: _option(
                  context,
                  value: code,
                  label: strings.text('puzzle.compass.$code'),
                ),
              ),
          ],
        ),
      );
    },
  );

  /// `PszTapCounter`, `:553-590`. Null ist keine Antwort, bevor jemand
  /// getippt hat, deshalb bleibt die Eingabe bis dahin leer.
  Widget _counter(BuildContext context, AppStrings strings) {
    final FactColors colors = context.factColors;
    final int count = int.tryParse(draft) ?? 0;
    return Column(
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: WholeWordText(
            '$count',
            style: FactTypography.emphasis.copyWith(
              fontSize: 72,
              height: 1,
              color: colors.redText,
            ),
          ),
        ),
        const SizedBox(height: 8),
        WholeWordText(
          strings.text('puzzle.tapEachTime'),
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            color: colors.ink2,
          ),
        ),
        const SizedBox(height: 20),
        Semantics(
          container: true,
          button: true,
          enabled: enabled,
          child: TapArea(
            key: tapKey,
            onTap: enabled ? () => onChanged('${count + 1}') : null,
            child: Container(
              width: 140,
              height: 140,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.red,
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[
                  BoxShadow(color: colors.redDark, offset: const Offset(0, 6)),
                ],
              ),
              child: WholeWordText(
                '+1',
                style: FactTypography.emphasis.copyWith(
                  fontSize: 28,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          key: tapUndoKey,
          onPressed: enabled && count > 0
              ? () => onChanged('${count - 1}')
              : null,
          child: Text(strings.text('puzzle.tapUndo')),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _AnswerField extends StatefulWidget {
  const _AnswerField({
    required this.draft,
    required this.enabled,
    required this.hint,
    required this.onChanged,
    required this.onSubmitted,
  });

  final String draft;
  final bool enabled;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;

  @override
  State<_AnswerField> createState() => _AnswerFieldState();
}

class _AnswerFieldState extends State<_AnswerField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.draft,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    final Color line = isDark
        ? const Color.fromRGBO(255, 255, 255, 0.1)
        : const Color.fromRGBO(0, 0, 0, 0.1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: PuzzleAnswerInput.fieldKey,
        controller: _controller,
        enabled: widget.enabled,
        onChanged: widget.onChanged,
        onSubmitted: (_) => widget.onSubmitted(),
        textInputAction: TextInputAction.send,
        // Die Tastatur schiebt das Feld hoch, mit Platz für den Knopf darunter.
        scrollPadding: const EdgeInsets.only(top: 20, bottom: 110),
        // Der Server nimmt höchstens 1000 Byte an (P13).
        maxLength: 200,
        style: FactTypography.bodyText.copyWith(
          fontSize: 17,
          color: colors.ink,
        ),
        decoration: InputDecoration(
          // Ein `labelText` endete bei großer Schrift mit „…“ (E-770).
          label: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.hint)),
          counterText: '',
          filled: true,
          fillColor: isDark
              ? const Color.fromRGBO(255, 255, 255, 0.06)
              : Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: border(line),
          enabledBorder: border(line),
          disabledBorder: border(line),
          focusedBorder: border(colors.red),
        ),
      ),
    );
  }
}
