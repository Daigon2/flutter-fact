/// Texte, die mehrere Teile des Rundgangs brauchen.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/application/viewing_guide.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/tour_guide.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';

/// „90 Minuten“.
String tourMinutes(int minutes, AppStrings strings) =>
    strings.text('walk.minutes', params: <String, String>{'n': '$minutes'});

/// Wie ein Startpunkt heißt. [name] ist der gesuchte Ort, solange ihn das
/// Blatt noch weiß; gespeichert wird er nie.
String tourStartName(TourStart start, String? name, AppStrings strings) {
  final String? spot = switch (start.spotId) {
    null => null,
    final String id => tourStartSpotOf(id)?.nameIn(strings.language.code),
  };
  return spot ??
      name ??
      strings.text(
        start.kind == TourStartKind.own
            ? 'map.myLocation'
            : 'tour.start.mapPoint',
      );
}

/// „Natur, Mythos“.
String tourTopicNames(Set<FactTopic> topics, AppStrings strings) => <String>[
  for (final FactTopic topic in FactTopic.values)
    if (topics.contains(topic)) strings.text(topic.labelKey),
].join(', ');

/// Die Kategorie eines Stopps, nie sein Titel.
String tourStopCategory(Fact fact, AppStrings strings) {
  final String? label = unlistedCategoryLabel(
    fact,
    languageCode: strings.language.code,
    fallbackLanguageCode: AppLanguage.fallback.code,
  );
  return label ?? strings.text(FactCategory.ofId(fact.categoryId).nameKey);
}

/// Der Anreißer in der eigenen Sprache, sonst `null` (K2). Der Titel gehört
/// dem Sammeln.
String? tourStopHook(Fact fact, AppLanguage language) {
  final String? hook =
      (fact.translations[language.code]?.hook ??
              (language == AppLanguage.fallback ? fact.content.hook : null))
          ?.trim();
  return hook == null || hook.isEmpty ? null : hook;
}

/// „240 m, Richtung Nordosten“, ohne Richtung nur die Entfernung.
String tourWayText(TourWay way, AppStrings strings) {
  final String distance = distanceText(way.meters, strings.language);
  return switch (way.bearing) {
    null => distance,
    final double bearing => strings.text(
      'walk.direction',
      params: <String, String>{
        'distance': distance,
        'direction': strings.text('puzzle.compass.${compassPointOf(bearing)}'),
      },
    ),
  };
}

/// Die Zusammenfassung eines Vorschlags: Stopps, Kilometer, Minuten.
String tourSummary(TourPlan plan, AppStrings strings) {
  final String km = (plan.walkInMeters / 1000).toStringAsFixed(1);
  return strings.plural(
    'tour.plan.summary',
    plan.stops.length,
    params: <String, String>{
      'km': strings.language == AppLanguage.de ? km.replaceFirst('.', ',') : km,
      'min': '${plan.totalMinutes.round()}',
    },
  );
}
