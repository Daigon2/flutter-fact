import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/identity/fake_auth_repository.dart';

/// Ohne die App-Wurzel tut niemand etwas: beide Provider arbeiten nur,
/// solange sie jemand hört (E-555).
void main() {
  testWidgets('die App holt Namen und Heimatstadt nach, sobald jemand '
      'angemeldet ist', (tester) async {
    final FakeAuthRepository auth = FakeAuthRepository(
      initial: AuthSession.signedIn(userId: 'a'),
    );
    addTearDown(auth.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(auth.claimPendingUsernameCount, 1);
    expect(auth.claimPendingHomeCityCount, 1);
  });
}
