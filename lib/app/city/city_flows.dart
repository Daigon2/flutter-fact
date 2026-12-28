/// Was aus einer Wahl im Städte-Blatt oder im Stadt-Intro wird (P42, P43).
///
/// Kompositions-Adapter nach Regel 10: Blatt und Intro gehören `city`, der
/// Flug gehört `discovery`.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/city/presentation/widgets/city_overview_sheet.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Öffnet das Städte-Blatt und führt die Wahl aus. Gibt zurück, ob ein Flug
/// zur Karte bestellt ist; wer nicht auf der Karte steht, wechselt dann (E20).
Future<bool> openCityOverview(BuildContext context, WidgetRef ref) async {
  // Vor dem Warten gelesen: danach ist `ref` vielleicht nicht mehr gültig.
  final MapFlightRequestNotifier flights = ref.read(
    mapFlightRequestProvider.notifier,
  );
  final CityOverviewChoice? choice = await showCityOverviewSheet(context);
  switch (choice) {
    case null:
      return false;
    case CityFlightChoice(:final City city):
      return flyToCity(flights, city);
    case CityIntroChoice(:final City city):
      if (context.mounted) {
        return openCityIntro(context, ref, city);
      }
      return false;
  }
}

/// Bestellt den Flug zur Mitte von [city]. `false`, wenn keine gepflegt ist.
bool flyToCity(MapFlightRequestNotifier flights, City city) {
  final CityPoint? center = city.center;
  if (center != null) {
    flights.toPlace(
      MapPosition(latitude: center.latitude, longitude: center.longitude),
    );
  }
  return center != null;
}

/// Öffnet das Stadt-Intro und fliegt danach zum gewählten Fakt.
///
/// Auch ein Intro aus dem Städte-Blatt zählt als gesehen (`app.jsx:836-847`):
/// wer es kennt, braucht keine Einladung mehr.
///
/// Gibt zurück, ob ein Flug zur Karte bestellt ist. Wer das Intro aus dem
/// Reisebuch öffnet (P63), muss dann noch auf die Karte wechseln.
///
/// [lastCardAction] reicht `showCityIntro` durch (P64, aus der Geschichte des
/// Tages).
Future<bool> openCityIntro(
  BuildContext context,
  WidgetRef ref,
  City city, {
  CityIntroActionBuilder? lastCardAction,
}) async {
  final MapFlightRequestNotifier flights = ref.read(
    mapFlightRequestProvider.notifier,
  );
  final CityIntroSeenNotifier seen = ref.read(cityIntroSeenProvider.notifier);
  final CityIntroTarget? target = await showCityIntro(
    context,
    city,
    lastCardAction: lastCardAction,
  );
  reportDetached(seen.markSeen(city.slug), origin: 'app.city.intro_seen');
  if (target == null) {
    return false;
  }
  flights.toFact(
    factId: '${target.factId.value}',
    position: MapPosition(
      latitude: target.latitude,
      longitude: target.longitude,
    ),
  );
  return true;
}
