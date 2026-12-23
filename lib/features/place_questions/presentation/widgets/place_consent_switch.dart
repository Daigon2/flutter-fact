import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/place_questions/application/place_question_consent.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_status.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_pieces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Der Schalter „Ortsfragen an die KI erlauben“ in den Einstellungen (P130a).
///
/// Einschalten zeigt erst den Text der Einwilligung, ausschalten geht sofort.
/// Ohne bekannten Stand gibt es keinen Schalter: jede Stellung wäre eine
/// Behauptung.
class PlaceConsentSwitch extends ConsumerWidget {
  /// Erzeugt den Schalter.
  const PlaceConsentSwitch({super.key});

  /// „Noch einmal“ nach einem gescheiterten Laden.
  static const Key retryKey = Key('place-consent-retry');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(placeQuestionAccountProvider);
    if (account == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final PlaceQuestionConsent consent = ref.watch(
      placeQuestionConsentProvider(account),
    );
    if (consent.status == null) {
      return consent.failure == null
          ? PlaceNotice(strings.text('rally.ui.loading'))
          : PlaceTextButton(
              key: retryKey,
              label: strings.text('placeQuestions.retry'),
              isStrong: true,
              onPressed: () => reportDetached(
                ref
                    .read(
                      placeQuestionStatusProvider((
                        account: account,
                        factId: null,
                      )).notifier,
                    )
                    .reload(),
                origin: 'place_questions.consent_reload',
              ),
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        MergeSemantics(
          child: Semantics(
            label: strings.text('placeQuestions.setting'),
            child: Switch(
              value: consent.isGiven,
              activeTrackColor: context.factColors.red,
              onChanged: consent.isSaving
                  ? null
                  : (bool given) => reportDetached(
                      _change(context, ref, account, given: given),
                      origin: 'place_questions.consent_switch',
                    ),
            ),
          ),
        ),
        if (consent.failure != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: PlaceNotice(
              strings.text('placeQuestions.consentFailed'),
              isProblem: true,
            ),
          ),
      ],
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    String account, {
    required bool given,
  }) async {
    if (given) {
      final bool isKnown = ref
          .read(placeQuestionConsentProvider(account))
          .isKnownVersion;
      final bool hasAgreed =
          await showDialog<bool>(
            context: context,
            useRootNavigator: true,
            builder: (BuildContext context) =>
                PlaceConsentDialog(isKnownVersion: isKnown),
          ) ??
          false;
      if (!hasAgreed || !context.mounted) {
        return;
      }
    }
    await ref
        .read(placeQuestionConsentProvider(account).notifier)
        .change(given: given);
  }
}

/// Der Text der Einwilligung als Dialog, `true` für „Einverstanden“.
class PlaceConsentDialog extends ConsumerWidget {
  /// Erzeugt den Dialog.
  const PlaceConsentDialog({required this.isKnownVersion, super.key});

  /// „Einverstanden“.
  static const Key agreeKey = Key('place-consent-dialog-agree');

  /// Ob diese App den geltenden Text kennt.
  final bool isKnownVersion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    return Dialog(
      backgroundColor: colors.surface2,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        side: BorderSide(color: colors.border2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WholeWordText(
                strings.text(
                  isKnownVersion
                      ? placeConsentTextKey
                      : 'placeQuestions.newVersion',
                ),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  height: 1.5,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 18),
              if (isKnownVersion)
                PlacePrimaryButton(
                  key: agreeKey,
                  label: strings.text('placeQuestions.agree'),
                  onPressed: () => context.pop(true),
                ),
              TextButton(
                onPressed: () => context.pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: colors.ink2,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  strings.text(
                    isKnownVersion ? 'placeQuestions.decline' : 'common.close',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
