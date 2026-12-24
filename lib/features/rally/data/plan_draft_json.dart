/// Ein Entwurf als JSON, nur für den Gerätespeicher. Der Server bekommt seine
/// eigene Form (`nv1-rallye.md` 5.6).
library;

import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/kernel/city_id.dart';

typedef _Json = Map<String, Object?>;

/// Schreibt [draft].
Map<String, Object?> planDraftToJson(PlanDraft draft) => <String, Object?>{
  'key': draft.key,
  'plan': _planToJson(draft.plan),
  'hasStart': draft.hasStart,
  if (draft.base case (
    :final PlanId id,
    :final int version,
    :final RallyPlan plan,
  ))
    'base': <String, Object?>{
      'id': id.value,
      'version': version,
      'plan': _planToJson(plan),
    },
  if (draft.pending case (:final String operationId, :final RallyPlan plan))
    'pending': <String, Object?>{
      'operation': operationId,
      'plan': _planToJson(plan),
    },
};

/// Liest einen Entwurf. Wirft, wenn [json] keiner ist.
PlanDraft planDraftFromJson(Map<String, Object?> json) => PlanDraft(
  key: json['key']! as String,
  plan: _planFromJson(json['plan']! as _Json),
  hasStart: json['hasStart']! as bool,
  base: switch (json['base']) {
    final _Json base => (
      id: PlanId(base['id']! as String),
      version: base['version']! as int,
      plan: _planFromJson(base['plan']! as _Json),
    ),
    _ => null,
  },
  pending: switch (json['pending']) {
    final _Json pending => (
      operationId: pending['operation']! as String,
      plan: _planFromJson(pending['plan']! as _Json),
    ),
    _ => null,
  },
);

_Json _planToJson(RallyPlan plan) => <String, Object?>{
  'city': plan.cityId.value,
  'language': plan.languageCode,
  'start': _placeToJson(plan.start),
  if (plan.finish case final OwnPlace finish) 'finish': _placeToJson(finish),
  'title': plan.title,
  'occasion': plan.occasion?.name,
  'audience': plan.audience.name,
  'duration': plan.duration.name,
  'stations': <Object?>[
    for (final PlanStation station in plan.stations)
      <String, Object?>{
        'place': _placeToJson(station.place),
        if (station.question case final PlanQuestion question)
          'question': _questionToJson(question),
        'text': station.text,
        'note': station.playerNote,
      },
  ],
  'teams': plan.settings.teamCount,
  'limit': plan.settings.limit?.inMinutes,
  'speed': plan.settings.speed.name,
  'onSite': plan.settings.opensOnSite,
  'people': plan.settings.people,
  if (plan.settings.appointment case final RoundAppointment on)
    'appointment': <String, Object?>{
      'day': on.day.toIso8601String(),
      'minute': on.minuteOfDay,
    },
  'naming': plan.settings.naming.name,
};

RallyPlan _planFromJson(_Json json) => RallyPlan(
  cityId: CityId(json['city']! as String),
  languageCode: json['language']! as String,
  start: _placeFromJson(json['start']! as _Json) as OwnPlace,
  finish: switch (json['finish']) {
    final _Json finish => _placeFromJson(finish) as OwnPlace,
    _ => null,
  },
  title: json['title']! as String,
  occasion: switch (json['occasion']) {
    final String name => PlanOccasion.values.byName(name),
    _ => null,
  },
  audience: RallyAudience.values.byName(json['audience']! as String),
  duration: PlanDuration.values.byName(json['duration']! as String),
  stations: <PlanStation>[
    for (final _Json station in (json['stations']! as List<Object?>).cast())
      PlanStation(
        place: _placeFromJson(station['place']! as _Json),
        question: switch (station['question']) {
          final _Json question => _questionFromJson(question),
          _ => null,
        },
        text: station['text']! as String,
        playerNote: station['note']! as String,
      ),
  ],
  settings: PlanSettings(
    teamCount: json['teams']! as int,
    limit: switch (json['limit']) {
      final int minutes => Duration(minutes: minutes),
      _ => null,
    },
    speed: SpeedBonus.values.byName(json['speed']! as String),
    opensOnSite: json['onSite']! as bool,
    people: json['people'] as int?,
    appointment: switch (json['appointment']) {
      final _Json on => RoundAppointment(
        DateTime.parse(on['day']! as String),
        minuteOfDay: on['minute'] as int?,
      ),
      _ => null,
    },
    naming: RoundNaming.values.byName(json['naming']! as String),
  ),
);

_Json _placeToJson(PlanPlace place) => switch (place) {
  FactPlace(:final int factId) => <String, Object?>{'fact': factId},
  OwnPlace(:final RoundPoint point, :final String name) => <String, Object?>{
    'latitude': point.latitude,
    'longitude': point.longitude,
    'name': name,
  },
};

PlanPlace _placeFromJson(_Json json) => switch (json['fact']) {
  final int fact => FactPlace(fact),
  _ => OwnPlace(
    RoundPoint(
      (json['latitude']! as num).toDouble(),
      (json['longitude']! as num).toDouble(),
    ),
    name: json['name']! as String,
  ),
};

_Json _questionToJson(PlanQuestion question) => switch (question) {
  FactQuestion(:final String puzzleId) => <String, Object?>{'puzzle': puzzleId},
  OwnQuestion() => <String, Object?>{
    'question': question.question,
    'hint': question.hint,
    'explanation': question.explanation,
    ...switch (question.solution) {
      TextSolution(:final List<String> accepted) => <String, Object?>{
        'kind': 'text',
        'accepted': accepted,
      },
      ChoiceSolution(:final List<String> choices, :final int? correct) =>
        <String, Object?>{
          'kind': 'choice',
          'choices': choices,
          'correct': correct,
        },
      NumberSolution(:final PlanNumber? value, :final PlanNumber? tolerance) =>
        <String, Object?>{
          'kind': 'number',
          'value': value?.thousandths,
          'tolerance': tolerance?.thousandths,
        },
      EstimateSolution(:final PlanNumber? value) => <String, Object?>{
        'kind': 'estimate',
        'value': value?.thousandths,
      },
    },
  },
};

PlanQuestion _questionFromJson(_Json json) {
  if (json['puzzle'] case final String puzzle) {
    return FactQuestion(puzzle);
  }
  PlanNumber? number(String field) => switch (json[field]) {
    final int thousandths => PlanNumber.thousandths(thousandths),
    _ => null,
  };
  List<String> texts(String field) =>
      (json[field]! as List<Object?>).cast<String>();
  return OwnQuestion(
    question: json['question']! as String,
    hint: json['hint']! as String,
    explanation: json['explanation']! as String,
    solution: switch (json['kind']) {
      'text' => TextSolution(texts('accepted')),
      'choice' => ChoiceSolution(
        texts('choices'),
        correct: json['correct'] as int?,
      ),
      'number' => NumberSolution(
        number('value'),
        tolerance: number('tolerance'),
      ),
      'estimate' => EstimateSolution(number('value')),
      _ => throw FormatException('question kind', json['kind']),
    },
  );
}
