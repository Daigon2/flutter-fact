import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/place_questions/application/place_question_desk.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wohin die Frage geht, und das Ja dazu. Steht da, bevor die erste Frage das
/// Gerät verlässt.
class PlaceConsentCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const PlaceConsentCard({
    required this.questionKey,
    required this.status,
    super.key,
  });

  /// „Einverstanden“.
  static const Key agreeKey = Key('place-consent-agree');

  /// „Lieber nicht“.
  static const Key declineKey = Key('place-consent-decline');

  /// Konto und Geschichte.
  final PlaceQuestionKey questionKey;

  /// Der Stand, `null`, solange er unbekannt ist.
  final PlaceQuestionStatus? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final PlaceQuestionDesk desk = ref.watch(
      placeQuestionDeskProvider(questionKey),
    );
    final PlaceQuestionDeskNotifier notifier = ref.read(
      placeQuestionDeskProvider(questionKey).notifier,
    );
    final PlaceQuestionStatus? status = this.status;
    // Nur wer den geltenden Text gelesen hat, kann ihm zustimmen.
    final bool isKnown =
        status == null || status.consentVersion == knownConsentVersion;
    final int purchased = status?.extraLeft ?? 0;
    final bool hasFailed =
        desk.failure != null &&
        desk.failure!.kind != PlaceQuestionFailureKind.consentRequired;
    return PlaceBox(
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: WholeWordText(
            strings.text(
              isKnown ? placeConsentTextKey : 'placeQuestions.newVersion',
            ),
            style: FactTypography.bodyText.copyWith(
              fontSize: 15,
              height: 1.5,
              color: context.factColors.ink,
            ),
          ),
        ),
        if (purchased > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PlaceNotice(
              strings.plural('placeQuestions.purchased', purchased),
            ),
          ),
        if (hasFailed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PlaceNotice(
              strings.text('placeQuestions.consentFailed'),
              isProblem: true,
            ),
          ),
        if (isKnown) ...<Widget>[
          const SizedBox(height: 14),
          Opacity(
            opacity: desk.isAgreeing ? 0.45 : 1,
            child: PlacePrimaryButton(
              key: agreeKey,
              label: strings.text('placeQuestions.agree'),
              onPressed: desk.isAgreeing || status == null
                  ? null
                  : () => unawaited(notifier.agree()),
            ),
          ),
        ],
        const SizedBox(height: 6),
        PlaceTextButton(
          key: declineKey,
          label: strings.text(
            isKnown ? 'placeQuestions.decline' : 'common.close',
          ),
          onPressed: desk.isAgreeing ? null : notifier.declineConsent,
        ),
      ],
    );
  }
}
