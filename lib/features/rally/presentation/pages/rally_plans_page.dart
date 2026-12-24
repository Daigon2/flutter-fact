import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die eigenen Rallyes (R14): Entwürfe von diesem Handy und alles, was auf dem
/// Konto liegt.
class RallyPlansPage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyPlansPage({
    required this.onClose,
    required this.onNew,
    required this.onOpen,
    super.key,
  });

  /// „Neue Rallye planen“.
  static const Key newKey = Key('plans-new');

  /// Ein Plan oder Entwurf.
  static Key rowKey(String key) => Key('plans-$key');

  /// Zurück.
  final VoidCallback onClose;

  /// Eine neue planen.
  final VoidCallback onNew;

  /// Den Plan oder Entwurf mit dieser Kennung öffnen.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<List<SavedPlan>> plans = ref.watch(allPlansProvider);
    final List<DraftEntry> entries = ref.watch(planDraftsProvider);
    final Map<String, DraftEntry> changed = <String, DraftEntry>{
      for (final DraftEntry entry in entries)
        if (entry.isLocal && entry.draft.isSaved)
          entry.draft.base!.id.value: entry,
    };
    final List<SavedPlan> saved = plans.value ?? const <SavedPlan>[];
    final List<Widget> drafts = <Widget>[
      for (final DraftEntry entry in entries)
        if (entry.isLocal && !entry.draft.isSaved)
          _row(
            strings,
            entry.draft.key,
            entry.draft.plan,
            detail: entry.draft.isComplete
                ? null
                : strings.text('rally.plan.list.unfinished'),
          ),
    ];
    final List<Widget> kept = <Widget>[
      for (final SavedPlan plan in saved)
        if (changed.remove(plan.id.value) case final DraftEntry entry)
          _changedRow(strings, entry)
        else
          _row(strings, plan.id.value, plan.plan),
      // Ohne Netz kommt die Liste nicht, die Änderungen liegen trotzdem hier.
      for (final DraftEntry entry in changed.values)
        _changedRow(strings, entry),
    ];
    final bool isFull = saved.length >= PlanRules.maxPlans;
    return RoundPageFrame(
      title: strings.text('rally.plan.list.title'),
      backLabel: strings.text('rally.play.back'),
      onBack: onClose,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Sagt es, bevor jemand fünf Fragen beantwortet hat.
            QuestionNote(
              isFull
                  ? strings.text(
                      'rally.plan.list.full',
                      params: <String, String>{'n': '${PlanRules.maxPlans}'},
                    )
                  : strings.text('rally.plan.list.newBody'),
            ),
            RoundMainButton(
              key: newKey,
              label: strings.text('rally.plan.list.new'),
              onPressed: isFull ? null : onNew,
            ),
          ],
        ),
        if (plans.error case final RallyFailure failure)
          RoundNotice(
            symbol: OutingSymbols.offline,
            isLive: true,
            text: failure is RallyOffline
                ? strings.text('rally.plan.list.offline')
                : roundFailureText(context, failure, strings),
            child: RoundQuietButton(
              label: strings.text('round.retry'),
              onPressed: () => ref.invalidate(allPlansProvider),
            ),
          )
        else if (!plans.hasValue)
          RoundNotice(
            symbol: AppSymbols.route,
            isLive: true,
            text: strings.text('round.sending'),
          ),
        for (final (String title, List<Widget> rows)
            in <(String, List<Widget>)>[
              ('rally.plan.list.drafts', drafts),
              ('rally.plan.list.saved', kept),
            ])
          if (rows.isNotEmpty)
            RoundQuestionBlock(
              question: strings.text(title),
              child: MeetRows(rows),
            ),
      ],
    );
  }

  Widget _changedRow(AppStrings strings, DraftEntry entry) => _row(
    strings,
    entry.draft.key,
    entry.draft.plan,
    detail: strings.text('rally.plan.list.changed'),
  );

  Widget _row(
    AppStrings strings,
    String key,
    RallyPlan plan, {
    String? detail,
  }) => MeetRow(
    key: rowKey(key),
    leading: InkSymbol(switch (plan.occasion) {
      final occasion? => occasionSymbol(occasion),
      null => BookSymbols.document,
    }),
    title: plan.title,
    detail: detail ?? planDetail(plan, strings),
    onTap: () => onOpen(key),
  );
}
