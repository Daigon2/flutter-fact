import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/supabase_rally_rounds.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/in_memory_pkce_storage.dart';

/// Wer hinter der Rallye steht, je nach Schalter und Konto (P126).
void main() {
  late String? account;
  final Provider<String?> signedIn = Provider<String?>((_) => account);

  ProviderContainer app(Set<NewFeature> on) {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        newFeaturesProvider.overrideWithValue(on),
        supabaseClientProvider.overrideWithValue(
          SupabaseClient(
            'https://projekt.test',
            'sb_publishable_test',
            authOptions: AuthClientOptions(
              autoRefreshToken: false,
              pkceAsyncStorage: InMemoryPkceStorage(),
            ),
          ),
        ),
        ...rallyOverrides(),
        rallyAccountProvider.overrideWith((ref) => ref.watch(signedIn)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => account = 'lea');

  test('ohne Schalter bleibt der untätige Standard stehen', () {
    expect(
      app(<NewFeature>{}).read(rallyRoundsProvider),
      same(unavailableRallyRounds),
    );
  });

  test('mit Schalter spricht die App mit dem Server, je Konto neu', () {
    final ProviderContainer container = app(<NewFeature>{NewFeature.rally});
    final RallyRounds leas = container.read(rallyRoundsProvider);
    expect(leas, isA<SupabaseRallyRounds>());
    expect(container.read(rallyRoundsProvider), same(leas));

    account = 'mia';
    container.invalidate(signedIn);

    expect(container.read(rallyRoundsProvider), isNot(same(leas)));
  });
}
