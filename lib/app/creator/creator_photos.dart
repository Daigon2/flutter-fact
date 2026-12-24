/// Eigene Fotos im Creator (P127), hinter dem Schalter
/// [NewFeature.creatorPhoto].
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/data/supabase_submission_photo_repository.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/photos/device_photo_files.dart';
import 'package:fact_app/services/photos/engine_photo_preparer.dart';
import 'package:fact_app/services/photos/image_picker_photo_source.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Was der Creator für Fotos braucht.
///
/// Ablage und Server stehen auch bei ausgeschaltetem Schalter bereit. Sonst
/// blieben Dateien von vorher für immer am Handy, und ein schon hochgeladenes
/// Foto ließe sich nicht mehr entfernen. Ohne ein Foto von vorher geht keine
/// Anfrage hinaus.
List<Override> creatorPhotoOverrides() {
  final DevicePhotoFiles files = DevicePhotoFiles();
  return <Override>[
    creatorPhotosAreOnProvider.overrideWith(
      (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.creatorPhoto),
    ),
    submissionPhotoRepositoryProvider.overrideWith(
      (ref) =>
          SupabaseSubmissionPhotoRepository(ref.watch(supabaseClientProvider)),
    ),
    photoFilesProvider.overrideWithValue(files),
    photoSourceProvider.overrideWith((ref) => ImagePickerPhotoSource(files)),
    photoPreparerProvider.overrideWithValue(const EnginePhotoPreparer()),
    // Dieselbe Seite wie beim Standort: die Einstellungen der App.
    creatorPhotoSettingsProvider.overrideWith(
      (ref) =>
          () => ref
              .read(locationPermissionServiceProvider)
              .openSettings(DeviceLocationAccess.denied),
    ),
  ];
}
