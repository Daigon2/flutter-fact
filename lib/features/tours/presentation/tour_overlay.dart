/// Alles, was der Rundgang über die Karte legt: Planungsblatt, Vorschau und
/// die Karte unterwegs. Immer nur eines davon.
library;

import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_route_sheet.dart';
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
    required this.onPlanAgain,
    this.map = const TourMapLink(),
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

  /// Wählt „Rundgang“ und öffnet das Planungsblatt.
  final VoidCallback onPlanAgain;

  /// Was die übrige Karte unterwegs beiträgt.
  final TourMapLink map;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(tourUnderwayProvider)) {
      return TourUnderway(
        map: map,
        onPlanAgain: onPlanAgain,
        onAskLocation: onAskLocation,
      );
    }
    if (!isPlanning) {
      return const SizedBox.shrink();
    }
    final TourStep step = ref.watch(
      tourPlanningProvider.select((TourPlanning wish) => wish.step),
    );
    final ActiveTour? tour = ref.watch(tourOnMapProvider);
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
      child: switch (step) {
        TourStep.route when tour is TourProposed => _Preview(
          proposal: tour,
          onClose: onClose,
          onAskLocation: onAskLocation,
        ),
        TourStep.start => Align(
          alignment: Alignment.bottomCenter,
          child: TourStartSheet(onClose: onClose, onPickOnMap: onPickOnMap),
        ),
        // Auch, wenn der Vorschlag inzwischen weg ist.
        TourStep.wish || TourStep.route => Align(
          alignment: Alignment.bottomCenter,
          child: TourWishSheet(
            onClose: onClose,
            onPickOnMap: onPickOnMap,
            onAskLocation: onAskLocation,
          ),
        ),
      },
    );
  }
}

/// Die Route auf der Karte und das Blatt dazu.
class _Preview extends StatefulWidget {
  const _Preview({
    required this.proposal,
    required this.onClose,
    required this.onAskLocation,
  });

  final TourProposed proposal;
  final VoidCallback onClose;
  final VoidCallback onAskLocation;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  /// Ob das Blatt zugeschoben ist.
  bool _isPeeking = false;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        TourPreviewOnMap(
          plan: widget.proposal.plan,
          sheetHeight:
              media.padding.bottom +
              media.size.height *
                  (_isPeeking ? 0.24 : TourRouteSheet.heightShare),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: TourRouteSheet(
            proposal: widget.proposal,
            isPeeking: _isPeeking,
            onPeek: (bool isPeeking) => setState(() => _isPeeking = isPeeking),
            onClose: widget.onClose,
            onAskLocation: widget.onAskLocation,
          ),
        ),
      ],
    );
  }
}
