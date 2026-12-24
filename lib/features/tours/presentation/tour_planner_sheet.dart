/// Das Blatt, in dem jemand den Rundgang einrichtet, eine Frage je Schritt.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_start_choices.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_minutes_question.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_overview.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_question.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_wish_question.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was das Einrichten gerade zeigt.
final class TourPlannerView {
  /// Erzeugt es.
  const TourPlannerView({
    required this.wish,
    required this.proposal,
    required this.walk,
  });

  /// Die Antworten und das offene Blatt.
  final TourPlanning wish;

  /// Der gespeicherte Vorschlag.
  final TourProposed? proposal;

  /// Der echte Weg zum Vorschlag, wenn er bekannt ist und hier gilt.
  final TourWalk? walk;

  /// Die Route, die zu sehen ist: der Entwurf, sonst der Vorschlag. Reicht es
  /// für keine, dann auch keine.
  TourPlan? get plan => switch (wish.draft) {
    TourPlanned(:final TourPlan plan) => plan,
    TooFewStories() => null,
    null => proposal?.plan,
  };

  /// Welches Blatt des Ablaufs das ist. Was aus der Übersicht aufgeht, liegt
  /// hinter ihr, kommt also von rechts und geht dorthin zurück.
  int get page =>
      wish.step.index + (wish.isEditing ? TourStep.values.length : 0);
}

/// Siehe Bibliothek.
class TourPlannerSheet extends ConsumerWidget {
  /// Erzeugt das Blatt.
  const TourPlannerSheet({
    required this.view,
    required this.picker,
    required this.onClose,
    required this.onShowCities,
    required this.onAskLocation,
    required this.onHeight,
    required this.mapTop,
    required this.attribution,
    super.key,
  });

  /// Was es zeigt.
  final TourPlannerView view;

  /// Wohin die Nadel zeigt, solange es eine gibt.
  final MapSpotPicker? picker;

  /// Zurück zu „Entdecken“.
  final VoidCallback onClose;

  /// Eine andere Stadt wählen.
  final VoidCallback onShowCities;

  /// Fragt nach dem Standort oder öffnet die Einstellungen.
  final VoidCallback onAskLocation;

  /// Wie hoch das Blatt wird.
  final ValueChanged<double> onHeight;

  /// Bis wohin oben etwas über der Karte liegt.
  final double mapTop;

  /// Der Kartennachweis, er sitzt auf dem Blatt.
  final Widget attribution;

  static const int _questions = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final TourPlanningNotifier planning = ref.read(
      tourPlanningProvider.notifier,
    );
    // Schon bei der ersten Frage geladen, damit der Server geantwortet hat,
    // bevor die zweite ihre Zeilen festlegt.
    ref.listen(tourSpotsProvider, (_, _) {});
    final TourPlanning wish = view.wish;
    final TourStep step = wish.step;
    final MapSpotPicker? picker = this.picker;
    final TourProposed? proposal = view.proposal;
    final String next = strings.text(
      wish.isEditing ? 'tour.done.finish' : 'tour.v3.next',
    );
    return StepSheet(
      page: view.page,
      step: wish.isEditing
          ? null
          : switch (step) {
              TourStep.wish => 1,
              TourStep.start || TourStep.search || TourStep.pin => 2,
              TourStep.minutes => 3,
              TourStep.overview || TourStep.stops => null,
            },
      stepCount: _questions,
      kind: switch (step) {
        TourStep.search || TourStep.stops => StepSheetKind.list,
        TourStep.pin => StepSheetKind.pin,
        _ => StepSheetKind.question,
      },
      mapTop: mapTop,
      above: Align(
        alignment: AlignmentDirectional.bottomStart,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: attribution,
        ),
      ),
      onHeight: onHeight,
      title: strings.text(switch (step) {
        TourStep.wish => 'walk.wish.title',
        TourStep.start => 'walk.start.title',
        TourStep.search => 'walk.start.searchTitle',
        TourStep.pin => 'walk.start.pinTitle',
        TourStep.minutes => 'walk.time.title',
        TourStep.overview => 'walk.result.title',
        TourStep.stops => 'walk.overview.stops',
      }),
      onClose: onClose,
      onBack: step == TourStep.wish && !wish.isEditing ? null : planning.back,
      action: switch (step) {
        TourStep.wish => TourWishAction(label: next, onNext: planning.next),
        TourStep.start || TourStep.search => null,
        TourStep.pin =>
          picker == null
              ? null
              : TourPinAction(
                  key: ObjectKey(picker),
                  picker: picker,
                  label: strings.text('walk.start.useHere'),
                  onChoose: planning.choose,
                ),
        TourStep.minutes => PrimaryButton(
          label: next,
          onPressed: view.plan == null ? null : planning.next,
        ),
        TourStep.overview =>
          proposal == null
              ? null
              : TourGoAction(plan: proposal.plan, onAskLocation: onAskLocation),
        TourStep.stops => PrimaryButton(
          label: strings.text('tour.done.finish'),
          onPressed: planning.next,
        ),
      },
      children: <Widget>[
        switch (step) {
          TourStep.wish => TourWishQuestion(
            wish: wish,
            onElsewhere: onShowCities,
          ),
          TourStep.start => TourStartQuestion(
            wish: wish,
            onAskLocation: onAskLocation,
          ),
          TourStep.search => TourStartSearch(
            onChoose: planning.choose,
            onPin: planning.openPin,
          ),
          TourStep.pin =>
            picker == null
                ? const SizedBox.shrink()
                : TourPinQuestion(picker: picker),
          TourStep.minutes => TourMinutesQuestion(wish: wish, plan: view.plan),
          TourStep.overview =>
            proposal == null
                ? const SizedBox.shrink()
                : TourOverview(wish: wish, proposal: proposal, walk: view.walk),
          TourStep.stops =>
            proposal == null
                ? const SizedBox.shrink()
                : TourStopsQuestion(wish: wish, plan: proposal.plan),
        },
      ],
    );
  }
}
