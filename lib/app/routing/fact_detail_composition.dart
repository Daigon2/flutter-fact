/// Was die Akte von `city`, `discovery` und `progression` braucht, übersetzt in ihre
/// eigenen Typen (P38).
///
/// Ein Kompositions-Adapter nach Regel 10 der `dependency-rules.md`: die
/// Akte gehört `facts`, die Sammelregel und die Buchung gehören `discovery`,
/// der Lohn der Ökonomie, das Stadtbild `city`. Nur `lib/app/` darf alle sehen.
/// Verdrahtet wird in `FactRoute` (`app_routes.dart`); hier stehen die Teile,
/// die einen eigenen Test verdienen.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_head.dart';
import 'package:fact_app/features/progression/domain/level.dart';

/// Der Lohn, den der Sammelknopf der Akte verspricht.
///
/// Dieselben zwei Zahlen wie Münzflug und Level-Blase, beide per Test an die
/// zuletzt konfigurierte Regel `discover` gebunden. „Ehrliche Münzanzeige“
/// heißt: was der Knopf sagt, bucht `collect_fact` beim ersten Sammeln.
const FactCollectReward factDetailCollectReward = FactCollectReward(
  coins: MapPage.collectCoinAmount,
  xp: xpPerStory,
);

/// Das Bild der Stadt für den Kopf einer Geschichte ohne eigenes Bild (J172),
/// `null`, wenn die App keines hat.
///
/// Das Bild der Willkommenskarte. Es liegt in der App und braucht weder Netz
/// noch die Liste der Städte.
FactCityPicture? factCityPictureOf(Fact fact, AppStrings strings) {
  final CityIntroCard? welcome = switch (fact.city) {
    final FactCity city => cityIntroOf(city.slug)?.welcome,
    null => null,
  };
  final CityPicture? picture = welcome == null ? null : cityPictureOf(welcome);
  if (welcome == null || picture == null) {
    return null;
  }
  return FactCityPicture(
    image: cityPictureProvider(picture),
    caption: strings.text(
      picture.showsWholeCity ? 'fact.head.viewOver' : 'fact.head.photoOf',
      params: <String, String>{
        'city': welcome.title.inLanguage(strings.language.code),
      },
    ),
    credit: cityPictureCreditOf(picture, strings, tint: CityPictureTint.none),
  );
}

/// Die Entscheidung der Karte als Lage der Akte.
///
/// Dieselbe Regel, damit Karte und Akte sich nie widersprechen: wer auf der
/// Karte „Einsammeln“ sieht, sieht es auch hier.
FactCollectGate factCollectGateOf(FactTapDecision decision) {
  if (decision.collects) {
    return FactCollectGate.collectable;
  }
  if (decision.gpsTooInaccurate) {
    return FactCollectGate.gpsTooInaccurate;
  }
  if (decision.tooFast) {
    return FactCollectGate.tooFast;
  }
  return decision.distanceInMeters == null
      ? FactCollectGate.noLocation
      : FactCollectGate.tooFar;
}
