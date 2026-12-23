/// Alles, was der Rundgang über die Karte legt: Planungsblatt, Vorschau und
/// die Karte unterwegs. Immer nur eines davon.
library;

import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_wish_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek.
class TourOverlay extends ConsumerWidget {
  /// Erzeugt die Ebene.
  const TourOverlay({
    required this.isPlanning,
    required this.onClose,
    required this.onPickOnMap,
    required this.onAskLocation,
    super.key,
  });

  /// Ob auf der Karte „Rundgang“ gewählt ist.
  final bool isPlanning;

  /// Zurück zu „Entdecken“.
  final VoidCallback onClose;

  /// Startpunkt auf der Karte zeigen.
  final PickTourStart onPickOnMap;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isPlanning) {
      return const SizedBox.shrink();
    }
    final TourStep step = ref.watch(
      tourPlanningProvider.select((TourPlanning wish) => wish.step),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (didPop) {
          return;
        }
        if (step == TourStep.wish) {
          onClose();
        } else {
          ref.read(tourPlanningProvider.notifier).back();
        }
      },
      child: Align(
        alignment: Alignment.bottomCenter,
        child: switch (step) {
          TourStep.start => TourStartSheet(
            onClose: onClose,
            onPickOnMap: onPickOnMap,
          ),
          TourStep.wish || TourStep.route => TourWishSheet(
            onClose: onClose,
            onPickOnMap: onPickOnMap,
            onAskLocation: onAskLocation,
          ),
        },
      ),
    );
  }
}
