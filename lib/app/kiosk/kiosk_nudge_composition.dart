import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob auf der Karte unten der Hinweis auf den Kiosk stehen darf (P131e).
///
/// Nicht unter dem Tutorial und nicht mit der Standortkarte zusammen. Jagd,
/// Rundgang und ein Fakt in der Nähe gehen ihm auf der Karte selbst vor.
final Provider<bool> kioskNudgeOnMapProvider = Provider<bool>(
  (ref) =>
      ref.watch(kioskNudgeProvider) &&
      !ref.watch(tutorialPendingProvider) &&
      ref.watch(locationAccessProvider) != LocationPhase.primeCard,
);
