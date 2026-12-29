/// Schnitzeljagd oder Rundgang, nie beides (N5), und auch nie zwei Touren.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/presentation/tour_texts.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_ask_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ob eine Jagd beginnen darf. Läuft ein Rundgang, fragt erst ein Dialog. Bei
/// Ja ist der Rundgang gelöscht, bevor die Jagd etwas schreibt.
///
/// Andersherum gibt es nichts zu fragen: Während einer Jagd fehlt der
/// Umschalter, ein Rundgang lässt sich also gar nicht anfangen.
Future<bool> mayStartHunt(BuildContext context, WidgetRef ref) async {
  if (!ref.read(tourIsWalkingProvider)) {
    return true;
  }
  final AppStrings strings = ref.read(appStringsProvider);
  final bool ends =
      await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (BuildContext context) => TourAskDialog(
          question: tourEndQuestion(ref.read(activeTourProvider), strings),
          detail: strings.text('walk.huntAsk'),
          yes: strings.text('walk.end'),
          no: strings.text('walk.goOn'),
        ),
      ) ??
      false;
  if (!ends || !context.mounted) {
    return false;
  }
  ref.read(activeTourProvider.notifier).finish();
  return true;
}

/// Ob eine fertige Tour beginnen darf (P170). Läuft eine Jagd oder ein
/// Rundgang, fragt erst derselbe Dialog; bei Ja ist das Alte weg.
Future<bool> mayStartTour(BuildContext context, WidgetRef ref) async {
  final AppStrings strings = ref.read(appStringsProvider);
  Future<bool> asks({
    required String question,
    String? detail,
    required String yes,
    required String no,
  }) async =>
      await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (BuildContext context) => TourAskDialog(
          question: question,
          detail: detail == null ? null : strings.text(detail),
          yes: strings.text(yes),
          no: strings.text(no),
        ),
      ) ??
      false;

  if (ref.read(huntRunProvider) != null) {
    final bool ends = await asks(
      question: strings.text('hunt.abort.confirm'),
      yes: 'hunt.abort.yes',
      no: 'hunt.abort.no',
    );
    if (!ends || !context.mounted) {
      return false;
    }
    await ref.read(huntRunProvider.notifier).end();
    if (!context.mounted) {
      return false;
    }
  }
  if (ref.read(activeTourProvider.notifier).isBusy) {
    final bool ends = await asks(
      question: tourEndQuestion(ref.read(activeTourProvider), strings),
      detail: 'walk.oneAtATime',
      yes: 'walk.end',
      no: 'walk.goOn',
    );
    if (!ends || !context.mounted) {
      return false;
    }
    ref.read(activeTourProvider.notifier).finish();
  }
  return true;
}
