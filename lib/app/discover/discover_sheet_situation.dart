/// Was auf der Karte neben dem Blatt „Entdecken“ los ist (P173, S4).
///
/// Nur `lib/app` sieht Karte, Rundgang, Jagd und Tutorial zugleich. Was daraus
/// folgt, steht in `sheet_rules.dart`.
library;

import 'package:fact_app/app/discover/discover_sheet_stage.dart';
import 'package:fact_app/app/kiosk/kiosk_nudge_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discover_home/domain/sheet_rules.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_bottom_card_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Stufe, in der das Blatt zu sehen ist, `null`, wenn es weg ist.
///
/// `autoDispose`: Weg und Karte unten gehören dem Kartenbildschirm und dürfen
/// ihn nicht überleben.
final Provider<SheetStage?>
discoverSheetVisibleProvider = Provider.autoDispose<SheetStage?>(
  (Ref ref) =>
      visibleSheetStage(ref.watch(discoverSheetStageProvider), <MapSituation>{
        if (ref.watch(mapBottomCardProvider)) MapSituation.bottomCard,
        if (ref.watch(mapIsPlanningTourProvider)) MapSituation.planning,
        if (ref.watch(tourUnderwayProvider)) MapSituation.tour,
        if (ref.watch(huntRunningProvider)) MapSituation.hunt,
        if (ref.watch(groupRoundRunningProvider)) MapSituation.friendsRound,
        if (ref.watch(factWayProvider) != null) MapSituation.route,
        if (ref.watch(kioskNudgeOnMapProvider)) MapSituation.hint,
        if (ref.watch(tutorialDueProvider)) MapSituation.tutorial,
      }),
);

/// Ob das Blatt die Einladung zur Stadt gerade zurückhält. Ohne Schalter nie.
final Provider<bool> discoverSheetBlocksCityInviteProvider = Provider<bool>(
  (Ref ref) =>
      ref.watch(newFeaturesProvider).isOn(NewFeature.discover) &&
      !allowsCityInvite(ref.watch(discoverSheetStageProvider)),
);
