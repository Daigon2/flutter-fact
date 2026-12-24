/// Die Seiten des Planers (R14) mit Karte, Adresssuche und Fahne aus dem
/// Rundgang. Die Wege kommen aus `app_routes.dart`.
library;

import 'package:fact_app/app/rally/rally_planner_map.dart';
import 'package:fact_app/app/rally/rally_round_page.dart';
import 'package:fact_app/app/rally/rally_trial_strip.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_planner_page.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_plans_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_question.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Rallye planen oder ändern, `/rally/plans/new` und
/// `/rally/plans/:planId`.
class RallyPlannerScreen extends ConsumerWidget {
  /// Erzeugt die Seite.
  const RallyPlannerScreen({
    required this.planKey,
    required this.onClose,
    required this.onInvite,
    required this.onSignIn,
    required this.onQuickRound,
    super.key,
  });

  /// Der Plan oder Entwurf, `null` für einen neuen.
  final String? planKey;

  /// Zurück.
  final VoidCallback onClose;

  /// Aus dem Plan eine Verabredung machen.
  final ValueChanged<PlanId> onInvite;

  /// Zur Anmeldung.
  final VoidCallback onSignIn;

  /// Zur schnellen Runde.
  final VoidCallback onQuickRound;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RallyTrialStrip(
    child: RallyPlannerPage(
      planKey: planKey,
      map: (double top, double? sheet, MapSpotPicker? picker) =>
          RallyPlannerMap(top: top, sheetHeight: sheet, picker: picker),
      search: (ValueChanged<OwnPlace> onChoose, VoidCallback onPin) =>
          TourStartSearch(onChoose: _into(onChoose), onPin: onPin),
      pinAction:
          (
            MapSpotPicker picker,
            String label,
            ValueChanged<OwnPlace> onChoose,
          ) => TourPinAction(
            picker: picker,
            label: label,
            onChoose: _into(onChoose),
          ),
      answerInput: (AnswerField field) =>
          rallyAnswerInput(field, ref.watch(appLanguageProvider)),
      attribution: const MapAttribution(),
      onClose: onClose,
      onInvite: onInvite,
      onSignIn: onSignIn,
      onQuickRound: onQuickRound,
    ),
  );

  /// Der Rundgang nennt es Start, die Rallye Treffpunkt.
  static TourStartChosen _into(ValueChanged<OwnPlace> onChoose) =>
      (TourStart start, {String? name}) => onChoose(
        OwnPlace(RoundPoint(start.latitude, start.longitude), name: name ?? ''),
      );
}

/// Die eigenen Rallyes, `/rally/plans`.
class RallyPlansScreen extends StatelessWidget {
  /// Erzeugt die Seite.
  const RallyPlansScreen({
    required this.onClose,
    required this.onNew,
    required this.onOpen,
    super.key,
  });

  /// Zurück.
  final VoidCallback onClose;

  /// Eine neue planen.
  final VoidCallback onNew;

  /// Einen Plan oder Entwurf öffnen.
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => RallyTrialStrip(
    child: RallyPlansPage(onClose: onClose, onNew: onNew, onOpen: onOpen),
  );
}
