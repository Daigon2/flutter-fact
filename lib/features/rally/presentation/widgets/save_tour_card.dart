/// „Den Weg behalten“ unter dem Ergebnis einer schnellen Runde (T143).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/application/save_tour.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class SaveTourCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const SaveTourCard({
    required this.round,
    required this.strings,
    required this.onOpenPlan,
    required this.onCreateAccount,
    super.key,
  });

  /// „Speichern“.
  static const Key saveKey = Key('save-tour');

  /// „Ansehen“.
  static const Key openKey = Key('save-tour-open');

  /// Die beendete schnelle Runde.
  final RoundSnapshot round;

  /// Die Texte.
  final AppStrings strings;

  /// Öffnet den neuen Plan.
  final ValueChanged<PlanId> onOpenPlan;

  /// Führt einen Gast zum Konto.
  final VoidCallback onCreateAccount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SaveTour tour = ref.watch(saveTourProvider(round.id));
    final bool isGuest = ref.watch(roundAccountProvider) == null;
    if (tour.saved case final PlanId plan) {
      return RoundNotice(
        symbol: TextSymbols.check,
        tone: RoundTone.calm,
        isLive: true,
        title: strings.text('rally.save.doneTitle'),
        text: strings.text('rally.save.done'),
        child: RoundQuietButton(
          key: openKey,
          label: strings.text('rally.save.open'),
          onPressed: () => onOpenPlan(plan),
        ),
      );
    }
    final bool isSending = tour.phase == SendingPhase.sending;
    final String text = switch (tour.failure) {
      null => strings.text(isGuest ? 'rally.save.guest' : 'rally.save.body'),
      PlanLimit() => strings.text(
        'rally.save.full',
        params: const <String, String>{'n': '${PlanRules.maxPlans}'},
      ),
      final RallyFailure failure => roundFailureText(context, failure, strings),
    };
    return RoundNotice(
      symbol: AppSymbols.route,
      tone: tour.failure == null ? RoundTone.calm : RoundTone.warning,
      isLive: tour.failure != null,
      title: strings.text('rally.save.title'),
      text: text,
      child: RoundQuietButton(
        key: saveKey,
        label: strings.text(
          isGuest
              ? 'rally.play.end.signup'
              : isSending
              ? 'rally.plan.state.sending'
              : 'rally.save.save',
        ),
        onPressed: isSending
            ? null
            : isGuest
            ? onCreateAccount
            : () => reportDetached(
                ref
                    .read(saveTourProvider(round.id).notifier)
                    .save(
                      title: strings.text(
                        'rally.save.name',
                        params: <String, String>{
                          'date': MaterialLocalizations.of(context)
                              .formatShortMonthDay(
                                (round.startedAt ?? round.createdAt).toLocal(),
                              ),
                        },
                      ),
                      languageCode: strings.language.code,
                    ),
                origin: 'rally.save_tour',
              ),
      ),
    );
  }
}
