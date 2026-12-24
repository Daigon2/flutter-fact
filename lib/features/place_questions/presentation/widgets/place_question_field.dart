import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/place_questions/application/place_question_desk.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/domain/place_question_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Feld mit dem Pfeil, `screen-wallet.jsx:1614-1648`.
class PlaceQuestionField extends ConsumerStatefulWidget {
  /// Erzeugt das Feld.
  const PlaceQuestionField({
    required this.questionKey,
    required this.canAsk,
    required this.onSignIn,
    super.key,
  });

  /// Das Eingabefeld.
  static const Key inputKey = Key('place-question-input');

  /// Der Pfeil.
  static const Key sendKey = Key('place-question-send');

  /// Der Zähler kurz vor der Grenze.
  static const Key counterKey = Key('place-question-counter');

  /// Konto und Geschichte.
  final PlaceQuestionKey questionKey;

  /// Ob gerade eine Frage hinausgehen darf. Tippen geht immer.
  final bool canAsk;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  @override
  ConsumerState<PlaceQuestionField> createState() => _PlaceQuestionFieldState();
}

class _PlaceQuestionFieldState extends ConsumerState<PlaceQuestionField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final PlaceQuestionDesk desk = ref.read(
      placeQuestionDeskProvider(widget.questionKey),
    );
    if (!widget.canAsk || desk.isLocked || !canAskPlaceQuestion(desk.text)) {
      return;
    }
    if (widget.questionKey.account == null) {
      widget.onSignIn();
      return;
    }
    unawaited(
      ref.read(placeQuestionDeskProvider(widget.questionKey).notifier).send(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final PlaceQuestionDesk desk = ref.watch(
      placeQuestionDeskProvider(widget.questionKey),
    );
    if (_controller.text != desk.text) {
      _controller.text = desk.text;
    }
    final FactColors colors = context.factColors;
    final int length = placeQuestionLength(desk.text);
    final bool canSend =
        widget.canAsk && !desk.isLocked && canAskPlaceQuestion(desk.text);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: color, width: 1.5),
    );
    final TextStyle hintStyle = FactTypography.bodyText.copyWith(
      fontSize: 16,
      color: colors.ink3Text,
    );
    final String hint = strings.text('wallet.askPlaceholder');
    final Widget input = TextField(
      key: PlaceQuestionField.inputKey,
      controller: _controller,
      enabled: !desk.isLocked,
      minLines: 1,
      maxLines: 6,
      // Mit `multiline` gäbe es auf Android keine Taste zum Senden.
      keyboardType: TextInputType.text,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.send,
      // Pfeil und Satz darunter sollen nicht hinter der Tastatur
      // liegen.
      scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      onChanged: (String text) => unawaited(
        ref
            .read(placeQuestionDeskProvider(widget.questionKey).notifier)
            .write(text),
      ),
      // Sonst schließt die Tastatur bei einem Text, der so nicht
      // geht.
      onEditingComplete: () {},
      onSubmitted: (_) => _send(),
      style: FactTypography.bodyText.copyWith(
        fontSize: 16,
        color: desk.isLocked ? colors.ink2 : colors.ink,
      ),
      decoration: InputDecoration(
        hintText: hint,
        // Bei Schrift 3.0 braucht er fünf Zeilen.
        hintMaxLines: 6,
        hintStyle: hintStyle,
        filled: true,
        fillColor: colors.surface2,
        isDense: true,
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: border(colors.border2),
        disabledBorder: border(colors.border),
        focusedBorder: border(colors.red),
      ),
    );
    final Widget arrow = _SendButton(
      key: PlaceQuestionField.sendKey,
      label: strings.text('wallet.askSend'),
      isSending: desk.isSending || desk.isWaiting,
      onTap: canSend ? _send : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // 56 für den Pfeil, 32 für Rand und Innenabstand des Felds.
            final double beside = constraints.maxWidth - 56 - 32;
            return longestWordWidth(context, hint, hintStyle) <= beside
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(child: input),
                      const SizedBox(width: 8),
                      arrow,
                    ],
                  )
                // Bei sehr großer Schrift rückt der Pfeil unter das Feld,
                // sonst bräche der Hinweis mitten im Wort.
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[input, const SizedBox(height: 8), arrow],
                  );
          },
        ),
        if (length >= placeQuestionCounterFrom)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 56),
            child: Text(
              '$length/$placeQuestionMaxLength',
              key: PlaceQuestionField.counterKey,
              textAlign: TextAlign.right,
              semanticsLabel: strings.text(
                'placeQuestions.counterAria',
                params: <String, String>{
                  'n': '$length',
                  'max': '$placeQuestionMaxLength',
                },
              ),
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                color: length > placeQuestionMaxLength
                    ? colors.redText
                    : colors.ink3Text,
              ),
            ),
          ),
      ],
    );
  }
}

/// Der rote Pfeil, so groß wie der am Kommentarfeld.
class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.label,
    required this.isSending,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool isSending;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isOff = onTap == null && !isSending;
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: isOff ? colors.surface3 : colors.redFill,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: isSending
                  ? SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                        // Ohne Bewegung ein stehender Bogen.
                        value: MediaQuery.disableAnimationsOf(context)
                            ? 0.7
                            : null,
                      ),
                    )
                  : Icon(
                      Icons.arrow_upward_rounded,
                      size: 24,
                      color: isOff ? colors.ink3Text : Colors.white,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
