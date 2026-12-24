/// Was die Redaktionsseite aus anderen Features braucht (P141).
library;

import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/data/key_value_photo_work_store.dart';
import 'package:fact_app/features/editorial/data/key_value_story_work_store.dart';
import 'package:fact_app/features/editorial/data/supabase_editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/data/supabase_editorial_repository.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/services/supabase/supabase_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Für `bootstrap()`. Ohne sie zeigt das Profil nie einen Eintrag.
List<Override> editorialOverrides(KeyValueStore preferences) => <Override>[
  editorialRepositoryProvider.overrideWith(
    (ref) => SupabaseEditorialRepository(ref.watch(supabaseClientProvider)),
  ),
  editorialAccountProvider.overrideWith(
    (ref) => ref.watch(authSessionProvider).userId,
  ),
  storyWorkStoreProvider.overrideWithValue(KeyValueStoryWorkStore(preferences)),
  // P127, F11: ohne den Schalter bleibt der Adapter untätig.
  editorialPhotosAreOnProvider.overrideWith(
    (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.creatorPhoto),
  ),
  editorialPhotoRepositoryProvider.overrideWith(
    (ref) => ref.watch(editorialPhotosAreOnProvider)
        ? SupabaseEditorialPhotoRepository(ref.watch(supabaseClientProvider))
        : unavailableEditorialPhotoRepository,
  ),
  photoWorkStoreProvider.overrideWithValue(KeyValuePhotoWorkStore(preferences)),
];

/// Die Stelle einer eingereichten Geschichte, mit Nadel und Nachweis.
///
/// Sie steht still: die Nadel liegt fest über der Mitte und zeigte nach einem
/// Wischen auf den falschen Ort.
class EditorialMap extends StatefulWidget {
  /// Erzeugt die Karte.
  const EditorialMap({
    required this.latitude,
    required this.longitude,
    super.key,
  });

  /// Ihre Höhe.
  static const double height = 170;

  /// Breitengrad.
  final double latitude;

  /// Längengrad.
  final double longitude;

  @override
  State<EditorialMap> createState() => _EditorialMapState();
}

class _EditorialMapState extends State<EditorialMap> {
  late final MapSpotPicker _picker = MapSpotPicker(
    MapCameraView(
      center: MapPosition(
        latitude: widget.latitude,
        longitude: widget.longitude,
      ),
      zoom: 16,
      bearing: 0,
      pitch: 0,
    ),
  );

  @override
  Widget build(BuildContext context) {
    const double pin = 40;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExcludeSemantics(
          child: IgnorePointer(
            child: SizedBox(
              height: EditorialMap.height,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Positioned.fill(child: MapSpotSurface(picker: _picker)),
                  // Die Spitze der Nadel ist unten.
                  Transform.translate(
                    offset: const Offset(0, -pin / 2),
                    child: Icon(
                      Icons.place,
                      size: pin,
                      color: context.factColors.red,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ColoredBox(
          color: context.factColors.surface,
          child: const Align(
            alignment: AlignmentDirectional.centerStart,
            child: MapAttribution(),
          ),
        ),
      ],
    );
  }
}

/// Das Zeichen einer Kategorie auf ihrer Farbe, grau ohne.
class EditorialCategoryBadge extends StatelessWidget {
  /// Erzeugt es.
  const EditorialCategoryBadge({
    required this.categoryId,
    required this.size,
    super.key,
  });

  /// Welche, `null` wenn sie noch fehlt.
  final String? categoryId;

  /// Durchmesser.
  final double size;

  @override
  Widget build(BuildContext context) {
    final FactCategory look = FactCategory.ofId(categoryId);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: look.color),
      alignment: Alignment.center,
      child: SymbolIcon(
        categoryId == null ? AppSymbols.questionMark : look.symbol,
        size: size * symbolInBalloon,
        colors: look.symbolColors,
      ),
    );
  }
}

/// Titel und Text einer Geschichte, die schon auf der Karte steht.
class EditorialNearbyStory extends ConsumerWidget {
  /// Erzeugt sie.
  const EditorialNearbyStory({required this.factId, super.key});

  /// Welche.
  final int factId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<Fact?> fact = ref.watch(factByIdProvider(FactId(factId)));
    final FactText? text = fact.value?.contentFor(
      ref.watch(appLanguageProvider).code,
      fallbackLanguageCode: AppLanguage.fallback.code,
    );
    if (text == null) {
      return fact.isLoading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          : Text(
              strings.text('editorial.nearby.failed'),
              style: editorialText(context.factColors, 16),
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EditorialHeadline(text.title ?? '', size: 22),
        const SizedBox(height: 10),
        Text(
          <String>[
            ?text.body,
            ?text.bodyExtra,
            ?text.bodyBackground,
            ?text.bodyToday,
          ].join('\n\n'),
          style: editorialText(
            context.factColors,
            16,
          ).copyWith(color: context.factColors.ink),
        ),
      ],
    );
  }
}
