/// Was die Komposition der Karte über die Geschichte des Tages sagt (P54).
///
/// Dasselbe Muster wie `locationPrimeHeldProvider`: hier steht nur die
/// Frage, `bootstrap.dart` beantwortet sie aus `lib/app/daily/`. So sieht
/// `discovery` das Feature `daily` nie.
library;

import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_activity_store.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Geschichte von heute, wie die Karte sie zeigt, oder `null`.
///
/// Der Standard `null` heißt: kein Ballon, keine Karte. So bleibt jede Karte
/// ohne Komposition (Tests, ein Fehler im Feed) still statt halb.
final mapDailyInviteProvider = Provider<MapDailyInvite?>((ref) => null);

/// Wann die App zuletzt im Vordergrund war. Flüchtig, bis `bootstrap()` den
/// Gerätespeicher einsetzt.
final mapDailyActivityStoreProvider = Provider<MapDailyActivityStore>(
  (ref) => InMemoryMapDailyActivityStore(),
);

/// Was der Ballon schon gesagt hat (P56). Flüchtig, bis `bootstrap()` den
/// Gerätespeicher einsetzt.
final mapDailySpeechStoreProvider = Provider<MapDailySpeechStore>(
  (ref) => InMemoryMapDailySpeechStore(),
);

/// Die Uhr des Ballons, in Tests fest.
final mapDailyClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
