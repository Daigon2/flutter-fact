/// Die Fragen des Planers (R14, J240): Anlass, Leute, Treffpunkt und Dauer.
/// „Wann trefft ihr euch?“ stellt schon `meet_questions.dart`.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/widgets/step_number.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Was ist der Anlass?“
class OccasionQuestion extends ConsumerWidget {
  /// Erzeugt die Frage.
  const OccasionQuestion({
    required this.plan,
    required this.strings,
    super.key,
  });

  /// Eine Antwort.
  static Key keyOf(PlanOccasion occasion) =>
      Key('plan-occasion-${occasion.name}');

  /// Der Plan bisher.
  final RallyPlan plan;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final PlanOccasion occasion in PlanOccasion.values)
        StepChoice(
          key: keyOf(occasion),
          leading: InkSymbol(occasionSymbol(occasion)),
          title: occasionName(occasion, strings),
          detail: strings.text('rally.plan.occasion.${occasion.name}Body'),
          isChosen: plan.occasion == occasion,
          onTap: () => ref
              .read(rallyPlannerProvider.notifier)
              .chooseOccasion(
                occasion,
                titleOf: (PlanOccasion each) => occasionTitle(each, strings),
              ),
        ),
    ],
  );
}

/// „Wie viele kommen?“ Aus der Übersicht auch, wie viele Teams.
class PeopleQuestion extends ConsumerWidget {
  /// Erzeugt die Frage.
  const PeopleQuestion({
    required this.plan,
    required this.isEditing,
    required this.strings,
    required this.onQuickRound,
    super.key,
  });

  /// Der Regler.
  static const Key sliderKey = Key('plan-people');

  /// „Gleich losspielen“, wenn es für Teams nicht reicht.
  static const Key quickKey = Key('plan-people-quick');

  /// Der Plan bisher.
  final RallyPlan plan;

  /// Kommt die Frage aus der Übersicht?
  final bool isEditing;

  /// Die Texte.
  final AppStrings strings;

  /// Zur schnellen Runde.
  final VoidCallback onQuickRound;

  static const int _least = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int people = plan.settings.people ?? plannerPeople;
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final bool isFew = people < plannerFewestPeople;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        StepNumber(
          sliderKey: sliderKey,
          value: people,
          unit: strings.text('rally.plan.people.unit'),
          min: _least,
          max: PlanRules.maxPeople,
          step: 1,
          spoken: (int value) =>
              strings.plural('rally.plan.peopleCount', value),
          sentence: isFew
              ? strings.text('rally.plan.people.few')
              : <String>[
                  teamSizes(
                    people,
                    // Vor dem ersten Tipp gelten noch die Teams von vorher.
                    plan.settings.people == null
                        ? teamsFor(people)
                        : plan.settings.teamCount,
                    strings,
                  ),
                  if (people == PlanRules.maxPeople)
                    strings.text(
                      'rally.plan.people.most',
                      params: <String, String>{'n': '${PlanRules.maxPeople}'},
                    )
                  else
                    strings.text('rally.plan.people.roughly'),
                ].join(' '),
          onChanged: planner.setPeople,
        ),
        if (isFew) ...<Widget>[
          const SizedBox(height: 10),
          RoundQuietButton(
            key: quickKey,
            symbol: AppSymbols.team,
            label: strings.text('rally.plan.people.quick'),
            onPressed: onQuickRound,
          ),
        ] else if (isEditing) ...<Widget>[
          const SizedBox(height: 14),
          TeamsQuestion(
            count: plan.settings.teamCount,
            strings: strings,
            onChoose: planner.setTeams,
          ),
        ],
      ],
    );
  }
}

/// „Wo trefft ihr euch?“ Bekannte Orte, und der Weg zu jedem anderen.
class PlaceQuestion extends ConsumerWidget {
  /// Erzeugt die Frage.
  const PlaceQuestion({
    required this.plan,
    required this.hasStart,
    required this.refused,
    required this.strings,
    required this.onChoose,
    super.key,
  });

  /// „Woanders“.
  static const Key elsewhereKey = Key('plan-place-elsewhere');

  /// Ein bekannter Ort.
  static Key keyOf(OwnPlace place) => Key('plan-place-${place.name}');

  /// Der Plan bisher.
  final RallyPlan plan;

  /// Ist die Frage schon einmal beantwortet?
  final bool hasStart;

  /// Ein Ort, um den es zu wenig gibt.
  final ({OwnPlace place, int stations})? refused;

  /// Die Texte.
  final AppStrings strings;

  /// Dort treffen sich alle.
  final ValueChanged<OwnPlace> onChoose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<OwnPlace> places = ref.watch(planPlacesProvider);
    final AsyncValue<PlanFacts> facts = ref.watch(planFactsProvider);
    final PlanHome home = ref.watch(planHomeProvider);
    final RallyPlannerNotifier planner = ref.read(
      rallyPlannerProvider.notifier,
    );
    final bool isKnown = places.any(
      (OwnPlace p) => p.point == plan.start.point,
    );
    final bool isElsewhere = hasStart && !isKnown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (refused case (:final OwnPlace place, :final int stations))
          _note(
            title: strings.text('rally.plan.place.fewTitle'),
            text: _fewText(
              place.name.isEmpty
                  ? strings.text('rally.plan.place.there')
                  : place.name,
              stations,
            ),
          )
        else if (facts.value == null)
          _note(
            text: strings.text(
              facts.hasError ? 'rally.plan.loadFailed' : 'rally.plan.load',
            ),
          )
        else if (places.isEmpty)
          _note(
            title: strings.text('rally.plan.place.emptyTitle'),
            text: home.name == null
                ? strings.text('rally.plan.place.emptyHere')
                : strings.text(
                    'rally.plan.place.empty',
                    params: <String, String>{'city': home.name!},
                  ),
          ),
        for (final OwnPlace place in places)
          StepChoice(
            key: keyOf(place),
            leading: const InkSymbol(AppSymbols.pin),
            title: place.name,
            isChosen: hasStart && place.point == plan.start.point,
            onTap: () => onChoose(place),
          ),
        StepChoice(
          key: elsewhereKey,
          leading: const InkSymbol(BookSymbols.magnifier),
          title: strings.text('walk.elsewhere'),
          detail: isElsewhere
              ? placeText(plan.start, strings)
              : strings.text('rally.plan.place.elsewhereBody'),
          isChosen: isElsewhere,
          onTap: () => planner.show(PlannerStep.search),
        ),
      ],
    );
  }

  String _fewText(String place, int stations) => stations == 0
      ? strings.text(
          'rally.plan.place.few.none',
          params: <String, String>{'place': place},
        )
      : strings.plural(
          'rally.plan.place.few',
          stations,
          params: <String, String>{'place': place},
        );

  static Widget _note({required String text, String? title}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: RoundNotice(
      symbol: OutingSymbols.warning,
      title: title,
      text: text,
      tone: title == null ? RoundTone.calm : RoundTone.warning,
      isLive: true,
    ),
  );
}

/// Sagt schon beim Schieben, ob es ringsum genug gibt.
class PinQuestion extends ConsumerWidget {
  /// Erzeugt den Satz.
  const PinQuestion({required this.picker, required this.strings, super.key});

  /// Wohin die Fahne zeigt.
  final MapSpotPicker picker;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool hasFacts = ref.watch(planFactsProvider).value != null;
    return StreamBuilder<MapCameraView>(
      stream: picker.settled,
      builder: (BuildContext context, _) {
        final MapCameraView view = picker.view;
        final bool isEnough =
            hasFacts &&
            ref
                    .read(rallyPlannerProvider.notifier)
                    .stationsAt(
                      RoundPoint(view.center.latitude, view.center.longitude),
                    ) >=
                PlanRules.fewStations;
        return QuestionNote(
          strings.text(
            !hasFacts
                ? 'rally.plan.pin.move'
                : isEnough
                ? 'rally.plan.pin.good'
                : 'rally.plan.pin.few',
          ),
          isLive: true,
        );
      },
    );
  }
}

/// „Wie lange soll es dauern?“ Daneben steht gleich, was daraus wird.
class DurationQuestion extends ConsumerStatefulWidget {
  /// Erzeugt die Frage.
  const DurationQuestion({
    required this.plan,
    required this.route,
    required this.strings,
    super.key,
  });

  /// Der Regler.
  static const Key sliderKey = Key('plan-duration');

  /// So lange dauert es, bis alle da sind und die Teams stehen.
  static const int gatheringMinutes = 15;

  /// Der Plan bisher.
  final RallyPlan plan;

  /// Sein Weg.
  final PlanRoute route;

  /// Die Texte.
  final AppStrings strings;

  @override
  ConsumerState<DurationQuestion> createState() => _DurationQuestionState();
}

class _DurationQuestionState extends ConsumerState<DurationQuestion> {
  bool _isDragging = false;

  RallyPlan get _plan => widget.plan;
  AppStrings get _strings => widget.strings;

  @override
  Widget build(BuildContext context) {
    final int minutes = _plan.duration.minutes;
    final int count = _plan.stations.length;
    final String stations = stationCount(count, _strings);
    final String distance = distanceText(
      widget.route.meters.toDouble(),
      _strings.language,
    );
    final int step =
        PlanDuration.values[1].minutes - PlanDuration.values[0].minutes;
    return StepNumber(
      sliderKey: DurationQuestion.sliderKey,
      value: minutes,
      unit: _strings.text('walk.time.unit'),
      min: PlanDuration.values.first.minutes,
      max: PlanDuration.values.last.minutes,
      step: step,
      aside: count == 0
          ? ('', '')
          : (
              stations,
              _strings.text(
                'rally.plan.time.onFoot',
                params: <String, String>{'distance': distance},
              ),
            ),
      sentence: _sentence(context),
      isSettled: !_isDragging,
      spoken: (int value) {
        final String spoken = _strings.text(
          'walk.minutes',
          params: <String, String>{'n': '$value'},
        );
        return value == minutes && count > 0
            ? _strings.text(
                'rally.plan.time.spoken',
                params: <String, String>{
                  'minutes': spoken,
                  'stations': stations,
                  'distance': distance,
                },
              )
            : spoken;
      },
      onChanged: (int value) {
        setState(() => _isDragging = true);
        ref
            .read(rallyPlannerProvider.notifier)
            .setDuration(
              PlanDuration.values.firstWhere(
                (PlanDuration each) => each.minutes >= value,
              ),
            );
      },
      onChangeEnd: () => setState(() => _isDragging = false),
    );
  }

  String _sentence(BuildContext context) {
    final AsyncValue<PlanFacts> facts = ref.watch(planFactsProvider);
    final int count = _plan.stations.length;
    if (count == 0) {
      return _strings.text(
        facts.value != null
            ? 'rally.plan.time.none'
            : facts.hasError
            ? 'rally.plan.loadFailed'
            : 'rally.plan.load',
      );
    }
    final int? meet = _plan.settings.appointment?.minuteOfDay;
    String clock(int after) => clockText(context, (meet! + after) % (24 * 60));
    return <String>[
      if (meet == null)
        _strings.text('rally.plan.time.open')
      else
        _strings.text(
          'rally.plan.time.clock',
          params: <String, String>{
            'meet': clock(0),
            'start': clock(DurationQuestion.gatheringMinutes),
            'end': clock(
              DurationQuestion.gatheringMinutes + _plan.duration.minutes,
            ),
          },
        ),
      if (count < _plan.audience.suggestedStations(_plan.duration) &&
          widget.route.time < _plan.duration.asTime * 0.75)
        _strings.text('rally.plan.time.fewer'),
    ].join(' ');
  }
}

extension on PlanDuration {
  Duration get asTime => Duration(minutes: minutes);
}

/// Wie ein Treffpunkt in der App steht, auch ohne Namen.
String placeText(OwnPlace place, AppStrings strings) =>
    place.name.isEmpty ? strings.text('rally.plan.row.unnamed') : place.name;
