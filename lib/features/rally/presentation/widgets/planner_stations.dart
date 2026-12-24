/// Die Stationen im Planer (R14): umsortieren, tauschen, dazunehmen.
///
/// Titel stehen hier nirgends, sie verraten manchmal die Lösung (J260). Es
/// gibt den Ort, den Anreißer und die Kategorie.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_replacements.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/plan_suggester.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// So viele Orte stehen zur Auswahl.
const int _mostChoices = 8;

/// Was zum Tauschen von Station [no] in Frage kommt, das nächste zuerst.
List<StationFact> plannerSwaps(
  int no,
  RallyPlan plan,
  StationFacts facts,
  PlanFacts? all,
) => replacementsFor(
  no,
  plan: plan,
  facts: facts,
  candidates: all?.inCity(plan.cityId) ?? const <StationFact>[],
  most: _mostChoices,
);

/// Was sich dazunehmen lässt, der kleinste Umweg zuerst.
List<StationFact> plannerAdditions(
  RallyPlan plan,
  StationFacts facts,
  PlanFacts? all,
) => additionsFor(
  plan,
  facts,
  all?.inCity(plan.cityId) ?? const <StationFact>[],
  most: _mostChoices,
);

/// Wie Station [station] heißt: ihr Ort, oder dass es sie nicht mehr gibt.
String stationName(
  PlanStation station,
  StationFacts facts,
  AppStrings strings,
) {
  switch (station.place) {
    case OwnPlace(:final String name):
      return name;
    case FactPlace(:final int factId):
      final StationFact? fact = facts(factId);
      return fact == null || fact.isArchived
          ? strings.text('rally.plan.station.goneShort')
          : fact.place;
  }
}

/// Ist die Geschichte der Station weg?
bool stationIsGone(PlanStation station, StationFacts facts) =>
    switch (station.place) {
      OwnPlace() => false,
      FactPlace(:final int factId) => facts(factId)?.isArchived ?? true,
    };

/// Alle Stationen in ihrer Reihenfolge, mit Knöpfen zum Umsortieren.
class StationsList extends ConsumerWidget {
  /// Erzeugt die Liste.
  const StationsList({
    required this.plan,
    required this.facts,
    required this.strings,
    super.key,
  });

  /// Station [no].
  static Key rowKey(int no) => Key('plan-station-$no');

  /// Sie eine Stelle früher oder später.
  static Key moveKey(int no, {required bool isEarlier}) =>
      Key('plan-station-$no-${isEarlier ? 'up' : 'down'}');

  /// „Station dazunehmen“.
  static const Key addKey = Key('plan-station-add');

  /// Der Plan.
  final RallyPlan plan;

  /// Seine Fakten.
  final StationFacts facts;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PlanFacts? all = ref.watch(planFactsProvider).value;
    final bool isFull = plan.stations.length >= PlanRules.maxStations;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (int i, PlanStation station) in plan.stations.indexed)
          _StationRow(
            key: rowKey(i + 1),
            no: i + 1,
            count: plan.stations.length,
            name: stationName(station, facts, strings),
            hint: switch (station.place) {
              FactPlace(:final int factId) => all?.of(factId)?.category,
              OwnPlace() => null,
            },
            isGone: stationIsGone(station, facts),
            strings: strings,
          ),
        if (isFull)
          QuestionNote(
            strings.text(
              'rally.plan.add.full',
              params: <String, String>{'n': '${PlanRules.maxStations}'},
            ),
          ),
        StepChoice(
          key: addKey,
          leading: const _Plus(),
          title: strings.text('rally.plan.station.add'),
          onTap: isFull
              ? null
              : () => ref
                    .read(rallyPlannerProvider.notifier)
                    .show(PlannerStep.add),
        ),
      ],
    );
  }
}

class _Plus extends StatelessWidget {
  const _Plus();

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.add, size: 24, color: IconTheme.of(context).color);
}

class _StationRow extends ConsumerWidget {
  const _StationRow({
    required this.no,
    required this.count,
    required this.name,
    required this.hint,
    required this.isGone,
    required this.strings,
    super.key,
  });

  final int no;
  final int count;
  final String name;
  final String? hint;
  final bool isGone;
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final bool isLarge = StepSheet.roomOf(context).isLargeText;
    String say(String key) => strings.text(
      'rally.plan.station.$key',
      params: <String, String>{'n': '$no'},
    );
    void move({required bool isEarlier}) {
      planner.moveStation(no, isEarlier: isEarlier);
      // Die Zeile selbst bleibt stehen, ihr Inhalt wandert. Ohne den Satz
      // merkte eine Vorlesehilfe davon nichts.
      reportDetached(
        SemanticsService.sendAnnouncement(
          View.of(context),
          strings.text(
            'rally.plan.station.moved',
            params: <String, String>{'n': '${isEarlier ? no - 1 : no + 1}'},
          ),
          Directionality.of(context),
        ),
        origin: 'rally.plan.moved',
      );
    }

    final VoidCallback? earlier = no > 1 ? () => move(isEarlier: true) : null;
    final VoidCallback? later = no < count
        ? () => move(isEarlier: false)
        : null;
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        WholeWordText(
          name,
          style: roundHeading(
            colors,
            16,
          ).copyWith(color: isGone ? colors.redText : null),
        ),
        if (hint != null && !isGone)
          WholeWordText(hint!, style: roundText(colors, size: 13)),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              excludeSemantics: true,
              label: <String>[
                strings.text(
                  'rally.plan.station.title',
                  params: <String, String>{'n': '$no'},
                ),
                name,
                if (!isGone) ?hint,
              ].join(', '),
              onTap: () => planner.showStation(no),
              customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
                CustomSemanticsAction(
                  label: strings.text('rally.plan.station.earlier'),
                ): ?earlier,
                CustomSemanticsAction(
                  label: strings.text('rally.plan.station.later'),
                ): ?later,
              },
              child: InkWell(
                onTap: () => planner.showStation(no),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: isLarge
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 4,
                            children: <Widget>[
                              StationNumber(no, isGone: isGone),
                              words,
                            ],
                          )
                        : Row(
                            spacing: 12,
                            children: <Widget>[
                              StationNumber(no, isGone: isGone),
                              Expanded(child: words),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
          for (final (AppSymbol symbol, String label, bool isEarlier)
              in <(AppSymbol, String, bool)>[
                (TextSymbols.chevronUp, say('earlierOf'), true),
                (TextSymbols.chevronDown, say('laterOf'), false),
              ])
            IconButton(
              key: StationsList.moveKey(no, isEarlier: isEarlier),
              tooltip: label,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
              padding: EdgeInsets.zero,
              color: colors.ink2,
              disabledColor: colors.ink2.withValues(alpha: 0.25),
              onPressed: isEarlier ? earlier : later,
              icon: InkSymbol(symbol, size: 22),
            ),
        ],
      ),
    );
  }
}

/// Die Nummer einer Station, wie auf der Karte.
class StationNumber extends StatelessWidget {
  /// Erzeugt sie.
  const StationNumber(this.no, {this.isGone = false, super.key});

  /// Die wievielte.
  final int no;

  /// Ist sie weg? Dann nur umrandet.
  final bool isGone;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final double size = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.6).scale(30);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isGone ? null : colors.redFill,
        border: isGone ? Border.all(color: colors.redText, width: 2) : null,
      ),
      child: Text(
        '$no',
        textScaler: TextScaler.noScaling,
        style: roundHeading(
          colors,
          size * 0.46,
        ).copyWith(color: isGone ? colors.redText : Colors.white, height: 1),
      ),
    );
  }
}

/// Eine Station: ihre Frage und was sich mit ihr machen lässt.
///
/// R15 hängt hier die eigene Frage ein, neben „Anderen Ort nehmen“.
class StationView extends ConsumerWidget {
  /// Erzeugt sie.
  const StationView({
    required this.no,
    required this.plan,
    required this.facts,
    required this.strings,
    super.key,
  });

  /// „Anderen Ort nehmen“.
  static const Key swapKey = Key('plan-station-swap');

  /// „Station entfernen“.
  static const Key removeKey = Key('plan-station-remove');

  /// „Früher dran“ und „Später dran“.
  static Key moveKey({required bool isEarlier}) =>
      Key('plan-station-${isEarlier ? 'earlier' : 'later'}');

  /// Die wievielte.
  final int no;

  /// Der Plan.
  final RallyPlan plan;

  /// Seine Fakten.
  final StationFacts facts;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final PlanStation station = plan.stations[no - 1];
    final String? question = switch ((station.place, station.question)) {
      (FactPlace(:final int factId), FactQuestion(:final String puzzleId)) =>
        facts(factId)?.puzzle(puzzleId)?.question,
      _ => null,
    };
    Widget choice(Key key, Widget symbol, String text, VoidCallback? onTap) =>
        StepChoice(
          key: key,
          leading: symbol,
          title: strings.text('rally.plan.station.$text'),
          onTap: onTap,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (stationIsGone(station, facts))
          RoundNotice(
            symbol: OutingSymbols.warning,
            tone: RoundTone.warning,
            text: strings.text('rally.plan.station.gone'),
          )
        else ...<Widget>[
          WholeWordText(
            stationName(station, facts, strings),
            style: roundHeading(colors, 18),
          ),
          if (question != null) ...<Widget>[
            const SizedBox(height: 10),
            RoundNotice(
              symbol: AppSymbols.questionMark,
              title: strings.text('rally.plan.station.from'),
              text: question,
            ),
            const SizedBox(height: 8),
            QuestionNote(strings.text('rally.plan.station.secret')),
          ],
        ],
        choice(
          swapKey,
          const InkSymbol(BookSymbols.replay),
          'swap',
          () => planner.show(PlannerStep.swap),
        ),
        choice(
          moveKey(isEarlier: true),
          const InkSymbol(TextSymbols.chevronUp),
          'earlier',
          no > 1 ? () => planner.moveStation(no, isEarlier: true) : null,
        ),
        choice(
          moveKey(isEarlier: false),
          const InkSymbol(TextSymbols.chevronDown),
          'later',
          no < plan.stations.length
              ? () => planner.moveStation(no, isEarlier: false)
              : null,
        ),
        choice(
          removeKey,
          const InkSymbol(TextSymbols.cross),
          'remove',
          () => planner.removeStation(no),
        ),
      ],
    );
  }
}

/// Orte zur Auswahl, zum Tauschen von Station [swapped] oder zum Dazunehmen.
class StationChoices extends ConsumerWidget {
  /// Erzeugt sie.
  const StationChoices({
    required this.plan,
    required this.facts,
    required this.swapped,
    required this.strings,
    super.key,
  });

  /// Ein Ort zur Auswahl.
  static Key keyOf(int factId) => Key('plan-choice-$factId');

  /// Der Plan.
  final RallyPlan plan;

  /// Seine Fakten.
  final StationFacts facts;

  /// Welche Station getauscht wird, `null` beim Dazunehmen.
  final int? swapped;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<PlanFacts> loaded = ref.watch(planFactsProvider);
    final PlanFacts? all = loaded.value;
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final int? no = swapped;
    final List<StationFact> choices = no == null
        ? plannerAdditions(plan, facts, all)
        : plannerSwaps(no, plan, facts, all);
    if (choices.isEmpty) {
      return RoundNotice(
        symbol: OutingSymbols.warning,
        isLive: true,
        text: strings.text(
          all != null
              ? 'rally.plan.add.none'
              : loaded.hasError
              ? 'rally.plan.loadFailed'
              : 'rally.plan.load',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final StationFact fact in choices)
          StepChoice(
            key: keyOf(fact.factId),
            leading: const InkSymbol(AppSymbols.pin),
            // Der Anreißer macht neugierig, der Ort sagt, wo es ist.
            title: all!.of(fact.factId)!.hook ?? fact.place,
            detail: strings.text(
              no == null ? 'rally.plan.add.away' : 'rally.plan.swap.away',
              params: <String, String>{
                'category': all.of(fact.factId)!.category,
                'distance': distanceText(_away(fact), strings.language),
              },
            ),
            onTap: () => no == null
                ? planner.addStation(fact)
                : planner.swapStation(no, fact),
          ),
      ],
    );
  }

  /// Zum nächsten Punkt des Wegs, beim Tauschen zur alten Stelle.
  double _away(StationFact fact) {
    if (swapped case final int no) {
      final PlanStation station = plan.stations[no - 1];
      return (pointOfPlace(station.place, facts) ?? plan.start.point).metersTo(
        fact.point,
      );
    }
    return <double>[
      plan.start.point.metersTo(fact.point),
      for (final PlanStation station in plan.stations)
        ?pointOfPlace(station.place, facts)?.metersTo(fact.point),
    ].reduce((double a, double b) => a < b ? a : b);
  }
}
