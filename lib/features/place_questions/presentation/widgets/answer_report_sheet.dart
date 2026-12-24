import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/keyboard_scroll_padding.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/place_questions/application/place_question_desk.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Meldet die letzte Antwort. `true`, wenn die Meldung neu ankam.
Future<bool> showAnswerReportSheet(
  BuildContext context,
  PlaceQuestionKey questionKey,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.factColors.surface2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) =>
          AnswerReportSheet(questionKey: questionKey),
    ) ??
    false;

/// Grund wählen, wenn man will ein Satz dazu, absenden.
class AnswerReportSheet extends ConsumerStatefulWidget {
  /// Erzeugt das Blatt.
  const AnswerReportSheet({required this.questionKey, super.key});

  /// Das Feld für die Notiz.
  static const Key detailsKey = Key('answer-report-details');

  /// „Melden“.
  static const Key sendKey = Key('answer-report-send');

  /// Der Schlüssel zu einem Grund.
  static Key reasonKey(AnswerReportReason reason) =>
      Key('answer-report-${reason.wireName}');

  /// Konto und Geschichte.
  final PlaceQuestionKey questionKey;

  @override
  ConsumerState<AnswerReportSheet> createState() => _AnswerReportSheetState();
}

class _AnswerReportSheetState extends ConsumerState<AnswerReportSheet> {
  final TextEditingController _details = TextEditingController();
  AnswerReportReason? _reason;
  bool _isSending = false;
  bool _hasFailed = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  /// In Codepunkten und ohne Ränder, wie der Server zählt (E-447).
  int get _length => _details.text.trim().runes.length;

  bool get _isTooLong => _length > answerReportDetailsMaxLength;

  Future<void> _send(AnswerReportReason reason) async {
    setState(() {
      _isSending = true;
      _hasFailed = false;
    });
    final PlaceQuestionFailureKind? failure = await ref
        .read(placeQuestionDeskProvider(widget.questionKey).notifier)
        .report(reason, details: _details.text);
    if (!mounted) {
      return;
    }
    if (failure == null ||
        failure == PlaceQuestionFailureKind.alreadyReported) {
      context.pop(failure == null);
      return;
    }
    setState(() {
      _isSending = false;
      _hasFailed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Wer das Blatt offen hat, hält die Antwort dahinter wach.
    ref.watch(placeQuestionDeskProvider(widget.questionKey).select((_) => 0));
    final FactColors colors = context.factColors;
    final AnswerReportReason? reason = _reason;
    final bool canSend = reason != null && !_isSending && !_isTooLong;
    // Außen und nicht als Rand der Rolle: sonst reicht sie unter die Tastatur
    // und hält für sichtbar, was dort liegt (P121, E-694).
    return Padding(
      padding: MediaQuery.viewInsetsOf(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: WholeWordText(
                strings.text('placeQuestions.report'),
                style: FactTypography.emphasis.copyWith(
                  fontSize: 20,
                  color: colors.ink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.text('placeQuestions.reportIntro'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 14,
                color: colors.ink2,
              ),
            ),
            const SizedBox(height: 8),
            RadioGroup<AnswerReportReason>(
              groupValue: _reason,
              onChanged: (AnswerReportReason? value) =>
                  setState(() => _reason = value),
              child: Column(
                children: <Widget>[
                  for (final AnswerReportReason reason
                      in AnswerReportReason.values)
                    RadioListTile<AnswerReportReason>(
                      key: AnswerReportSheet.reasonKey(reason),
                      value: reason,
                      contentPadding: EdgeInsets.zero,
                      title: WholeWordText(
                        strings.text(
                          'placeQuestions.reportReason.${reason.wireName}',
                        ),
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 15,
                          color: colors.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: AnswerReportSheet.detailsKey,
              controller: _details,
              onChanged: (_) => setState(() {}),
              minLines: 2,
              maxLines: 4,
              scrollPadding: keyboardScrollPadding(context),
              style: FactTypography.bodyText.copyWith(color: colors.ink),
              decoration: InputDecoration(
                // Ein `labelText` bleibt einzeilig und wird bei großer Schrift
                // abgeschnitten.
                hintText: strings.text('moderation.detailsLabel'),
                hintMaxLines: 6,
                hintStyle: FactTypography.bodyText.copyWith(
                  color: colors.ink3Text,
                ),
                border: const OutlineInputBorder(),
                counterText: '$_length/$answerReportDetailsMaxLength',
                counterStyle: FactTypography.bodyText.copyWith(
                  fontSize: 12.5,
                  color: _isTooLong ? colors.redText : colors.ink2,
                ),
              ),
            ),
            if (_hasFailed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: PlaceNotice(
                  strings.text('placeQuestions.reportFailed'),
                  isProblem: true,
                ),
              ),
            const SizedBox(height: 12),
            // `PrimaryButton` sperrt nur, blass macht ihn der Aufrufer.
            Opacity(
              opacity: canSend ? 1 : 0.45,
              child: PlacePrimaryButton(
                key: AnswerReportSheet.sendKey,
                label: strings.text('moderation.send'),
                onPressed: canSend ? () => unawaited(_send(reason)) : null,
              ),
            ),
            TextButton(
              onPressed: _isSending ? null : () => context.pop(),
              style: TextButton.styleFrom(
                foregroundColor: colors.ink2,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(strings.text('common.cancel')),
            ),
          ],
        ),
      ),
    );
  }
}
