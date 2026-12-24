import 'package:fact_app/app/bootstrap.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:fact_app/services/photos/device_photo_files.dart';
import 'package:fact_app/services/photos/engine_photo_preparer.dart';
import 'package:fact_app/services/photos/image_picker_photo_source.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/supabase/supabase_config.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ohne diese Overrides ginge kein Foto, und nichts sagte es (P127).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  test('ab Werk aus, und nur der eigene Schalter schaltet ein', () {
    expect(container().read(creatorPhotosAreOnProvider), isFalse);
    expect(
      container(<NewFeature>{
        for (final NewFeature feature in NewFeature.values)
          if (feature != NewFeature.creatorPhoto) feature,
      }).read(creatorPhotosAreOnProvider),
      isFalse,
    );
    expect(
      container(<NewFeature>{
        NewFeature.creatorPhoto,
      }).read(creatorPhotosAreOnProvider),
      isTrue,
    );
  });

  test('Kamera, Aufbereitung und Ablage sind die echten', () {
    final ProviderContainer c = container();
    expect(c.read(photoSourceProvider), isA<ImagePickerPhotoSource>());
    expect(c.read(photoPreparerProvider), isA<EnginePhotoPreparer>());
    expect(c.read(photoFilesProvider), isA<DevicePhotoFiles>());
  });

  test('der Weg zum Server steht auch ohne Schalter: Entfernen muss gehen', () {
    final ProviderContainer c = container();
    expect(
      () => c.read(submissionPhotoRepositoryProvider),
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
