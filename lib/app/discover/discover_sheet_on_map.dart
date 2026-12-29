/// Das Blatt „Entdecken“ über der Karte, zusammengesetzt (P173, S3).
library;

import 'dart:async';

import 'package:fact_app/app/discover/discover_composition.dart';
import 'package:fact_app/app/discover/discover_sheet_situation.dart';
import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_content_view.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_sheet.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gibt [DiscoverSheet] die Stufe und denselben Inhalt wie dem Reiter.
class DiscoverSheetOnMap extends ConsumerWidget {
  /// Erzeugt es.
  const DiscoverSheetOnMap({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SheetStage stage = ref.watch(discoverSheetStageProvider);
    final City? city = ref.watch(currentCityProvider);
    final String language = ref.watch(appLanguageProvider).code;
    final SheetStage? visible = ref.watch(discoverSheetVisibleProvider);
    // Ein verdeckter Reiter hält seine Ticker an.
    final bool isShown =
        TickerMode.valuesOf(context).enabled &&
        visible != null &&
        visible != SheetStage.small;
    // Weg heißt nur unsichtbar: Höhe und Rollstelle bleiben.
    return Visibility(
      visible: visible != null,
      maintainState: true,
      child: DiscoverSheet(
        stage: visible ?? stage,
        surfaceAnchor: DiscoveryAnchors.sheet,
        pillAnchor: DiscoveryAnchors.sheetPill,
        onStage: ref.read(discoverSheetStageProvider.notifier).show,
        content: (_, ScrollController scroll) => DiscoverContentView(
          scrollController: scroll,
          isShown: isShown,
          citySlug: city?.slug,
          cityName: city?.nameIn(language),
          onOpenCities: () => unawaited(openCitiesFromDiscover(context, ref)),
          onOpen: (DiscoverTarget target) =>
              openDiscoverTarget(context, ref, target),
          pictureOf: discoverPictureOf,
          hasGames: ref.watch(playIsOnProvider),
          onRetry: () => retryDiscoverLive(ref),
          blockedNews: blockedDiscoverNews(ref.watch(newFeaturesProvider)),
        ),
      ),
    );
  }
}
