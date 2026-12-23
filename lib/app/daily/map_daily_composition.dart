/// Die Geschichte des Tages auf der Karte, zusammengesetzt (P54).
///
/// `discovery` fragt mit `mapDailyInviteProvider`, was es zeigen soll, und
/// kennt `daily` nicht. Hier, in der App-Komposition (Regel 10), sehen sich
/// beide: Feed und Gast-Einträge aus `daily`, Schalter und Starts am Gerät,
/// das Tutorial aus `lib/app/onboarding/`, die Sammlung aus `facts` und der
/// Stadtname aus `city`. Einen zweiten Weg zum Server gibt es nicht: gelesen
/// wird derselbe `dailyFeedProvider` wie in der Zeile im Reisebuch.
library;

import 'package:fact_app/app/daily/daily_city_links.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_map_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

DailyKey _keyOf(Ref ref) => (
  account: ref.watch(dailyAccountProvider),
  languageCode: ref.watch(appLanguageProvider).code,
);

/// Die Antwort auf `mapDailyInviteProvider`, eingesetzt in `bootstrap.dart`.
///
/// `null`, solange der Feed lädt, wenn er scheitert und wenn es heute keine
/// Geschichte gibt. Ein Fehler zeigt also keinen Ballon, statt eines
/// kaputten.
MapDailyInvite? mapDailyInviteOf(Ref ref) {
  final DailyKey key = _keyOf(ref);
  final AsyncValue<DailyFeed> loaded = ref.watch(dailyFeedProvider(key));
  if (loaded.hasError) {
    return null;
  }
  final DailyFeed? feed = loaded.value;
  if (feed == null) {
    return null;
  }
  final DailyWalk walk = DailyWalk.start(
    feed: feed,
    localRecords: ref.watch(dailyGuestRecordsProvider),
  );
  final DailyEntry? today = walk.today;
  if (today == null) {
    return null;
  }
  final bool done = walk.todayDone;
  final bool allRead =
      done &&
      feed.next.every(
        (DailyQuestion question) => walk.recordFor(question.storyId) != null,
      );
  final bool hidesCity = today.question.format == DailyFormat.city && !done;
  final DailyCityInfo? city = hidesCity
      ? null
      : _city(ref, today.question.cityId ?? today.reveal?.cityId);
  final DailyMapSettings settings = ref.watch(dailyMapSettingsProvider);
  return MapDailyInvite(
    headline: done
        ? (today.reveal?.title ?? today.question.teaser)
        : today.question.teaser,
    cityName: city?.nameIn(key.languageCode),
    hidesCity: hidesCity,
    answered: done,
    allRead: allRead,
    eligible: dailyBalloonEligible(
      balloonOn: settings.balloonOn,
      appStarts: settings.appStarts,
      tutorialShown: ref.watch(tutorialShownProvider),
      collectedCount: ref.watch(collectedFactsProvider).length,
    ),
    hiddenToday: settings.hiddenFor(feed.serverDay),
    duringTutorial: ref.watch(tutorialPendingProvider),
    day: feed.serverDay,
    pictureAsset: city?.pictureAsset,
    gradientStart: city?.gradientStart ?? 0xFF3B2A1E,
    gradientEnd: city?.gradientEnd ?? 0xFF8A6A4A,
  );
}

DailyCityInfo? _city(Ref ref, String? cityId) {
  for (final City city in ref.watch(citiesProvider).value ?? const <City>[]) {
    if (city.id.value == cityId) {
      return dailyCityInfoOf(city);
    }
  }
  return null;
}

/// „Für heute ausblenden“ an der Karte unten: merkt den Server-Tag des
/// geladenen Feeds. Ohne Feed gibt es keine Karte und nichts zu merken.
void hideDailyToday(WidgetRef ref) {
  final DailyKey key = (
    account: ref.read(dailyAccountProvider),
    languageCode: ref.read(appLanguageProvider).code,
  );
  final DailyFeed? feed = ref.read(dailyFeedProvider(key)).value;
  if (feed == null) {
    return;
  }
  reportDetached(
    ref.read(dailyMapSettingsProvider.notifier).hideOn(feed.serverDay),
    origin: 'app.daily.hide_today',
  );
}
