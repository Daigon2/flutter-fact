import 'package:fact_app/app/kiosk/kiosk_nudge_composition.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wann der Kiosk-Hinweis auf der Karte stehen darf (P131e).
void main() {
  bool shown({
    bool due = true,
    bool tour = false,
    LocationPhase phase = LocationPhase.active,
  }) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        kioskNudgeProvider.overrideWithBuild((_, _) => due),
        tutorialPendingProvider.overrideWithValue(tour),
        locationAccessProvider.overrideWithBuild((_, _) => phase),
      ],
    );
    addTearDown(container.dispose);
    return container.read(kioskNudgeOnMapProvider);
  }

  test('steht, wenn er ansteht und sonst nichts will', () {
    expect(shown(), isTrue);
    expect(shown(due: false), isFalse);
  });

  test('wartet auf das Tutorial', () => expect(shown(tour: true), isFalse));

  test('wartet auf die Antwort zur Standortkarte', () {
    expect(shown(phase: LocationPhase.primeCard), isFalse);
  });
}
