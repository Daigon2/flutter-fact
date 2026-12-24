/// Der fertige Vorschlag (R14): alles auf einen Blick, jede Zeile führt zu
/// ihrer Frage zurück.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_answer.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class PlannerOverview extends ConsumerWidget {
  /// Erzeugt sie.
  const PlannerOverview({
    required this.entry,
    required this.route,
    required this.check,
    required this.canUndo,
    required this.strings,
    required this.onSignIn,
    required this.onClosed,
    super.key,
  });

  /// Die Zeile zu [step].
  static Key rowKey(PlannerStep step) => Key('plan-row-${step.name}');

  /// Ein Hinweis aus der Prüfung.
  static Key issueKey(PlanIssue issue) =>
      Key('plan-issue-${issue.kind.name}-${issue.station ?? 0}');

  /// „Rückgängig“.
  static const Key undoKey = Key('plan-undo');

  /// „Kopieren“.
  static const Key copyKey = Key('plan-copy');

  /// „Rallye löschen“ oder „Entwurf verwerfen“.
  static const Key deleteKey = Key('plan-delete');

  /// Der Entwurf und wie es um ihn steht.
  final DraftEntry entry;

  /// Sein Weg.
  final PlanRoute route;

  /// Was an ihm auffällt.
  final RallyPlanCheck check;

  /// Lässt sich etwas zurücknehmen?
  final bool canUndo;

  /// Die Texte.
  final AppStrings strings;

  /// Zur Anmeldung.
  final VoidCallback onSignIn;

  /// Der Plan ist gelöscht.
  final VoidCallback onClosed;

  RallyPlan get _plan => entry.draft.plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final PlanSettings settings = _plan.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PlanStateNotice(
          entry: entry,
          strings: strings,
          onSignIn: onSignIn,
          onClosed: onClosed,
        ),
        if (_isArranged(ref))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: RoundNotice(
              symbol: BookSymbols.calendar,
              title: strings.text('rally.plan.arranged.title'),
              text: strings.text('rally.plan.arranged'),
            ),
          ),
        if (_plan.stations.isNotEmpty)
          QuestionNote(planSummary(route, strings)),
        for (final PlanIssue issue in check.issues)
          if (planIssueText(issue, _plan, strings) case final String text)
            _IssueRow(
              key: issueKey(issue),
              text: text,
              fix: strings.text(
                issue.kind == PlanIssueKind.noEstimate
                    ? 'rally.plan.issue.write'
                    : 'rally.plan.issue.fix',
              ),
              isError: issue.kind.level == PlanIssueLevel.error,
              onTap: () => _solve(issue, planner),
            ),
        if (canUndo)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: RoundQuietButton(
              key: undoKey,
              symbol: BookSymbols.replay,
              label: strings.text('rally.plan.undo'),
              onPressed: planner.undo,
            ),
          ),
        for (final (PlannerStep step, String label, String value)
            in <(PlannerStep, String, String)>[
              (
                PlannerStep.stations,
                'stations',
                stationsRowText(_plan, strings),
              ),
              (PlannerStep.place, 'place', placeText(_plan.start, strings)),
              (
                PlannerStep.when,
                'when',
                settings.appointment == null
                    ? strings.text('rally.meet.when.open')
                    : appointmentText(context, strings, settings.appointment),
              ),
              (PlannerStep.people, 'people', _people(settings)),
              (
                PlannerStep.duration,
                'time',
                strings.text(
                  'walk.minutes',
                  params: <String, String>{'n': '${_plan.duration.minutes}'},
                ),
              ),
              (
                PlannerStep.occasion,
                'occasion',
                switch (_plan.occasion) {
                  final occasion? => occasionName(occasion, strings),
                  null => strings.text('rally.plan.row.unset'),
                },
              ),
              (
                PlannerStep.phones,
                'phones',
                strings.text(
                  settings.naming == RoundNaming.teams
                      ? 'rally.meet.phones.team'
                      : 'rally.meet.phones.own',
                ),
              ),
              (PlannerStep.title, 'title', _plan.title),
            ])
          StepAnswer(
            key: rowKey(step),
            label: strings.text('rally.plan.row.$label'),
            value: value,
            onTap: () => planner.edit(step),
          ),
        const SizedBox(height: 16),
        RoundQuietButton(
          key: copyKey,
          symbol: BookSymbols.document,
          label: strings.text('rally.plan.copy'),
          onPressed: () => planner.copy(copyTitle(_plan.title, strings)),
        ),
        const SizedBox(height: 8),
        RoundQuietButton(
          key: deleteKey,
          symbol: TextSymbols.cross,
          label: strings.text(
            entry.draft.isSaved ? 'rally.plan.delete' : 'rally.plan.discard',
          ),
          onPressed: () => reportDetached(
            _delete(context, ref),
            origin: 'rally.plan.delete',
          ),
        ),
      ],
    );
  }

  /// Gibt es zu diesem Plan schon eine Verabredung? Die behält ihre Fragen.
  bool _isArranged(WidgetRef ref) {
    final PlanId? id = entry.draft.base?.id;
    return id != null &&
        (ref.watch(appointmentsProvider).value ?? const <RoundSnapshot>[]).any(
          (RoundSnapshot round) =>
              round.state == RoundState.open && round.planned?.plan == id,
        );
  }

  /// Dorthin, wo sich [issue] beheben lässt.
  void _solve(PlanIssue issue, RallyPlannerNotifier planner) {
    final PlannerStep step = issueStep(issue);
    switch (issue.station) {
      case null when issue.kind == PlanIssueKind.noEstimate:
        planner.writeEstimate();
      case null:
        planner.edit(step);
      case final int no:
        planner.showStation(no);
        if (step != PlannerStep.station) {
          planner.write(step);
        }
    }
  }

  String _people(PlanSettings settings) {
    final String teams = strings.plural(
      'rally.plan.teamCount',
      settings.teamCount,
    );
    return settings.people == null
        ? teams
        : strings.text(
            'rally.plan.row.peopleTeams',
            params: <String, String>{'n': '${settings.people}', 'teams': teams},
          );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) => askAndDeletePlan(
    context,
    ref,
    strings: strings,
    draftKey: entry.draft.key,
    saved: entry.draft.base?.id,
    onDone: onClosed,
  );
}

/// „3,6 km zu Fuß, rund 86 Minuten mit den Fragen“.
String planSummary(PlanRoute route, AppStrings strings) => strings.text(
  'rally.plan.sum',
  params: <String, String>{
    'distance': distanceText(route.meters.toDouble(), strings.language),
    'n': '${route.time.inMinutes}',
  },
);

/// „Annas Geburtstag (Kopie)“, höchstens so lang wie ein Titel sein darf.
String copyTitle(String title, AppStrings strings) {
  final int extra = strings
      .text('rally.plan.copyTitle', params: <String, String>{'title': ''})
      .runes
      .length;
  final Iterable<int> kept = title.runes.take(PlanRules.maxTitle - extra);
  return strings.text(
    'rally.plan.copyTitle',
    params: <String, String>{'title': String.fromCharCodes(kept).trimRight()},
  );
}

/// Fragt nach und löscht den Plan [saved] oder, ohne ihn, nur den Entwurf
/// [draftKey].
Future<void> askAndDeletePlan(
  BuildContext context,
  WidgetRef ref, {
  required AppStrings strings,
  required String? draftKey,
  required PlanId? saved,
  required VoidCallback onDone,
}) async {
  final PlanDraftsNotifier drafts = ref.read(planDraftsProvider.notifier);
  final String kind = saved == null ? 'discard' : 'delete';
  final bool isSure = await confirmRound(
    context,
    title: strings.text('rally.plan.${kind}Title'),
    body: strings.text('rally.plan.${kind}Body'),
    confirm: strings.text('rally.plan.$kind'),
    cancel: strings.text('common.cancel'),
  );
  if (!isSure) {
    return;
  }
  if (saved == null) {
    drafts.discard(draftKey!);
    onDone();
    return;
  }
  try {
    await drafts.delete(saved);
    onDone();
  } on RallyFailure catch (failure) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(roundFailureText(context, failure, strings))),
      );
    }
  }
}

/// Ein Satz aus der Prüfung. Antippen führt dorthin, wo er sich beheben lässt.
class _IssueRow extends StatelessWidget {
  const _IssueRow({
    required this.text,
    required this.fix,
    required this.isError,
    required this.onTap,
    super.key,
  });

  final String text;
  final String fix;
  final bool isError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      container: true,
      button: true,
      onTap: onTap,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: RoundNotice(
          symbol: isError ? OutingSymbols.warning : AppSymbols.lightBulb,
          tone: isError ? RoundTone.warning : RoundTone.gold,
          text: text,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: WholeWordText(
              fix,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.factColors.redText,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Wie es um das Speichern steht, wenn es etwas zu sagen gibt, samt dem Ausweg.
class PlanStateNotice extends ConsumerWidget {
  /// Erzeugt den Hinweis.
  const PlanStateNotice({
    required this.entry,
    required this.strings,
    required this.onSignIn,
    required this.onClosed,
    super.key,
  });

  /// „Anmelden“.
  static const Key signInKey = Key('plan-sign-in');

  /// „Diese als Kopie behalten“ oder „Als neue Rallye speichern“.
  static const Key keepKey = Key('plan-keep-mine');

  /// „Die andere nehmen“ oder „Auch hier löschen“.
  static const Key dropKey = Key('plan-drop-mine');

  /// Der Entwurf.
  final DraftEntry entry;

  /// Die Texte.
  final AppStrings strings;

  /// Zur Anmeldung.
  final VoidCallback onSignIn;

  /// Der Entwurf ist weg.
  final VoidCallback onClosed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlanDraftsNotifier drafts = ref.read(planDraftsProvider.notifier);
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final String key = entry.draft.key;
    String say(String name, {Map<String, String> params = const {}}) =>
        strings.text('rally.plan.state.$name', params: params);
    Widget choices(
      String keep,
      VoidCallback? onKeep,
      String drop,
      VoidCallback? onDrop,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: <Widget>[
        RoundQuietButton(key: keepKey, label: say(keep), onPressed: onKeep),
        RoundQuietButton(key: dropKey, label: say(drop), onPressed: onDrop),
      ],
    );
    final RoundNotice? notice = switch (entry.state) {
      DraftState.resting || DraftState.sending => null,
      // Der Server selbst antwortet, kann oder will aber gerade nicht.
      DraftState.waiting
          when entry.failure is! RallyOffline && entry.failure != null =>
        RoundNotice(
          symbol: OutingSymbols.offline,
          isLive: true,
          text: roundFailureText(context, entry.failure!, strings),
        ),
      DraftState.waiting => RoundNotice(
        symbol: OutingSymbols.offline,
        isLive: true,
        title: say('waitingTitle'),
        text: say('waiting'),
      ),
      DraftState.needsAccount => RoundNotice(
        symbol: OutingSymbols.key,
        isLive: true,
        title: say('accountTitle'),
        text: say('account'),
        child: RoundQuietButton(
          key: signInKey,
          label: strings.text('rally.plan.signIn'),
          onPressed: onSignIn,
        ),
      ),
      DraftState.conflict => RoundNotice(
        symbol: OutingSymbols.phone,
        tone: RoundTone.warning,
        isLive: true,
        title: say('conflictTitle'),
        text: say('conflict'),
        child: choices(
          'mine',
          () => planner.follow(
            drafts.keepAsNew(
              key,
              title: copyTitle(entry.draft.plan.title, strings),
            ),
          ),
          'theirs',
          // Ohne Netz ist die andere Fassung noch nicht da.
          entry.theirs == null ? null : () => drafts.takeTheirs(key),
        ),
      ),
      DraftState.gone => RoundNotice(
        symbol: OutingSymbols.warning,
        tone: RoundTone.warning,
        isLive: true,
        title: say('goneTitle'),
        text: say('gone'),
        child: choices(
          'goneKeep',
          () => planner.follow(drafts.keepAsNew(key)),
          'goneDrop',
          () {
            drafts.discard(key);
            onClosed();
          },
        ),
      ),
      DraftState.full => RoundNotice(
        symbol: OutingSymbols.warning,
        tone: RoundTone.warning,
        isLive: true,
        title: say('fullTitle'),
        text: say(
          'full',
          params: <String, String>{'n': '${PlanRules.maxPlans}'},
        ),
      ),
      DraftState.refused => RoundNotice(
        symbol: OutingSymbols.warning,
        tone: RoundTone.warning,
        isLive: true,
        title: say('refusedTitle'),
        text: switch (entry.failure) {
          final RallyFailure failure => roundFailureText(
            context,
            failure,
            strings,
          ),
          null => strings.text('round.fail.unavailable'),
        },
      ),
    };
    return notice == null
        ? const SizedBox.shrink()
        : Padding(padding: const EdgeInsets.only(bottom: 12), child: notice);
  }
}
