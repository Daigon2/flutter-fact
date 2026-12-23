/// Die Wahl eines anderen Startpunkts (RG5).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Siehe Bibliothek. Zurück behält den alten Startpunkt (B10).
class TourStartSheet extends ConsumerWidget {
  /// Erzeugt das Blatt.
  const TourStartSheet({
    required this.onClose,
    required this.onPickOnMap,
    super.key,
  });

  /// Zurück zu „Entdecken“.
  final VoidCallback onClose;

  /// Startpunkt auf der Karte zeigen.
  final PickTourStart onPickOnMap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return TourSheet(
      maxHeightShare: 0.78,
      header: TourSheetTitle(
        back: TourRoundButton(
          icon: Icons.arrow_back_ios_new,
          label: strings.text('common.back'),
          onPressed: ref.read(tourPlanningProvider.notifier).back,
        ),
        title: strings.text('walk.start.title'),
        closeLabel: strings.text('common.close'),
        onClose: onClose,
      ),
      body: <Widget>[TourStartOptions(onPickOnMap: onPickOnMap)],
      footer: const <Widget>[],
    );
  }
}
