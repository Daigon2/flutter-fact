import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/data/key_value_photo_work_store.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Redaktion prüft Fotos nur mit dem Schalter `creator-photo` (P127, F11).
void main() {
  ProviderContainer container([Set<NewFeature>? on]) {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        ...productionOverrides(
          preferences: InMemoryKeyValueStore(),
          passwordResetLinks: PasswordResetLinkInbox(),
        ),
        if (on != null) newFeaturesProvider.overrideWithValue(on),
        supabaseConfigProvider.overrideWithValue(
          const SupabaseConfig(url: '', publishableKey: ''),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('ab Werk aus: kein Adapter und keine Anfrage', () async {
    for (final ProviderContainer c in <ProviderContainer>[
      container(),
      container(<NewFeature>{
        for (final NewFeature feature in NewFeature.values)
          if (feature != NewFeature.creatorPhoto) feature,
      }),
    ]) {
      expect(c.read(editorialPhotosAreOnProvider), isFalse);
      expect(
        c.read(editorialPhotoRepositoryProvider),
        same(unavailableEditorialPhotoRepository),
      );
      final ProviderSubscription<Object?> kept = c.listen(
        reviewPhotosProvider('anna'),
        (_, _) {},
      );
      final ReviewPhotos open = await c.read(
        reviewPhotosProvider('anna').future,
      );
      expect(open.photos, isEmpty);
      expect(open.refusal, isNull);
      kept.close();
    }
  });

  test('mit dem Schalter der echte, und die Arbeit bleibt am Gerät', () {
    final ProviderContainer c = container(<NewFeature>{
      NewFeature.creatorPhoto,
    });
    expect(c.read(editorialPhotosAreOnProvider), isTrue);
    expect(c.read(photoWorkStoreProvider), isA<KeyValuePhotoWorkStore>());
    expect(
      () => c.read(editorialPhotoRepositoryProvider),
      // Es scheitert erst am fehlenden Projekt, nicht am untätigen Standard.
      throwsA(
        isA<Object>().having(
          (Object error) => '$error',
          'toString',
          contains('Supabase ist nicht konfiguriert'),
        ),
      ),
    );
  });
}
