import 'package:fact_app/app/creator/place_search_choice.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/creator/data/photon_place_search.dart';
import 'package:fact_app/features/creator/data/server_place_search.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/in_memory_pkce_storage.dart';

/// Welcher Dienst Adressen sucht, und dass der Satz unter dem Feld genau ihn
/// nennt (P109).
void main() {
  (PlaceSearch?, String) chosen(String choice) {
    final SupabaseClient client = SupabaseClient(
      'https://projekt.test',
      'sb_publishable_test',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryPkceStorage(),
      ),
    );
    addTearDown(client.dispose);
    final ProviderContainer container = ProviderContainer(
      overrides: [supabaseClientProvider.overrideWithValue(client)],
    );
    addTearDown(container.dispose);
    return (
      container.read(
        Provider<PlaceSearch?>((ref) => placeSearchOf(ref, choice: choice)),
      ),
      container.read(
        Provider<String>((ref) => placeSearchCreditOf(ref, choice: choice)),
      ),
    );
  }

  test('ohne Angabe beim Bauen sucht Photon', () {
    expect(placeSearchChoice, 'photon');
  });

  test('photon: komoot sucht und wird genannt', () {
    final (PlaceSearch? search, String credit) = chosen('photon');
    expect(search, isA<PhotonPlaceSearch>());
    for (final AppLanguage language in AppLanguage.values) {
      final String text = AppStrings.of(language).text(credit);
      expect(text, contains('komoot'));
      expect(text, isNot(contains('HeiGIT')));
    }
  });

  test('ors: der eigene Server sucht, genannt wird openrouteservice', () {
    final (PlaceSearch? search, String credit) = chosen('ors');
    expect(search, isA<ServerPlaceSearch>());
    for (final AppLanguage language in AppLanguage.values) {
      final String text = AppStrings.of(language).text(credit);
      expect(text, contains('© openrouteservice by HeiGIT'));
      expect(text, contains('OpenStreetMap'));
      expect(text, isNot(contains('komoot')));
    }
  });

  test('alles andere heißt ohne Suche', () {
    expect(chosen('off').$1, isNull);
    expect(chosen('').$1, isNull);
  });
}
