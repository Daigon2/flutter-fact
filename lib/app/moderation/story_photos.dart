/// Das Nutzerfoto an einer Geschichte (P127, F14), hinter dem Schalter
/// [NewFeature.creatorPhoto].
///
/// Das Foto gehört `facts`, das Melden `moderation`. Nur `lib/app/` darf beide
/// sehen.
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/features/facts/application/user_photo_providers.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/presentation/photo_report_button.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Für `bootstrap()`. Ohne den Schalter bleibt der Adapter untätig.
List<Override> storyPhotoOverrides() => <Override>[
  userPhotosAreOnProvider.overrideWith(
    (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.creatorPhoto),
  ),
  userPhotoRepositoryProvider.overrideWith(
    (ref) => ref.watch(userPhotosAreOnProvider)
        ? SupabaseUserPhotoRepository(ref.watch(supabaseClientProvider))
        : unavailableUserPhotoRepository,
  ),
  moderationPhotoGoneProvider.overrideWith(
    (ref) =>
        (String photoId) =>
            ref.read(hiddenUserPhotosProvider.notifier).hide(photoId),
  ),
];

/// Der Knopf auf dem Foto. Am eigenen steht keiner: der Server lehnt die
/// Meldung ab.
Widget? storyPhotoReport(
  Fact fact,
  String photoId, {
  required String? account,
  required VoidCallback onSignIn,
}) => fact.isOwnStoryOf(account)
    ? null
    : PhotoReportButton(photoId: photoId, onSignIn: onSignIn);
