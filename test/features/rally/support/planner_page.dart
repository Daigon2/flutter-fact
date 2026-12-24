/// Die Seite des Planers im Widget-Test, mit gespielter Karte und Suche.
library;

import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/rally_planner_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_overview.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planner_phone.dart';
import 'plans.dart';
import 'rally_page.dart';

/// Der Ort, den die gespielte Suche findet.
final OwnPlace foundPlace = OwnPlace(
  metersOff(-150, 100),
  name: 'Sendlinger Straße 8',
);

/// Siehe Bibliothek.
final class PlannerOnScreen {
  PlannerOnScreen._(this._tester, this.phone);

  /// Öffnet den Planer, bei [planKey] mit diesem Plan.
  static Future<PlannerOnScreen> open(
    WidgetTester tester,
    PlannerPhone phone, {
    String? planKey,
    PhoneLook look = const PhoneLook(),
  }) async {
    final PlannerOnScreen screen = PlannerOnScreen._(tester, phone);
    screen.app = await showRallyWidget(
      tester,
      RallyPlannerPage(
        planKey: planKey,
        clock: () => DateTime(2027, 5, 10, 9),
        map: (double top, double? sheet, MapSpotPicker? picker) {
          screen
            ..sheet = sheet
            ..picker = picker;
          return const ColoredBox(color: Color(0xFFD9D2C3));
        },
        search: (ValueChanged<OwnPlace> onChoose, VoidCallback onPin) => Column(
          children: <Widget>[
            StepChoice(
              key: searchHitKey,
              title: foundPlace.name,
              onTap: () => onChoose(foundPlace),
            ),
            StepChoice(key: pinRowKey, title: 'Karte', onTap: onPin),
          ],
        ),
        pinAction:
            (
              MapSpotPicker picker,
              String label,
              ValueChanged<OwnPlace> onChoose,
            ) => TextButton(
              key: pinHereKey,
              onPressed: () {
                final MapPosition at = picker.view.center;
                onChoose(OwnPlace(RoundPoint(at.latitude, at.longitude)));
              },
              child: WholeWordText(label, style: const TextStyle(fontSize: 16)),
            ),
        answerInput: (AnswerField field) => Column(
          children: <Widget>[
            for (final RoundChoice choice
                in field.station.question?.choices ?? const <RoundChoice>[])
              Text(choice.label),
          ],
        ),
        attribution: const SizedBox(height: 20),
        onClose: () => screen.closed++,
        onInvite: screen.invited.add,
        onSignIn: () => screen.signIns++,
        onQuickRound: () => screen.quickRounds++,
      ),
      look: look,
      overrides: phone.overrides,
    );
    return screen;
  }

  /// Ein Treffer der Suche.
  static const Key searchHitKey = Key('test-search-hit');

  /// „Auf der Karte wählen“.
  static const Key pinRowKey = Key('test-pin-row');

  /// Der Knopf unter der Fahne.
  static const Key pinHereKey = Key('test-pin-here');

  final WidgetTester _tester;

  /// Das Handy.
  final PlannerPhone phone;

  /// Der Container.
  late final ProviderContainer app;

  /// Was die Karte zuletzt bekam.
  double? sheet;

  /// Die Fahne, solange es sie gibt.
  MapSpotPicker? picker;

  /// Wie oft die Seite zuging.
  int closed = 0;

  /// Wie oft es zur Anmeldung ging.
  int signIns = 0;

  /// Wie oft es zur schnellen Runde ging.
  int quickRounds = 0;

  /// Mit welchen Plänen es zur Verabredung ging.
  final List<PlanId> invited = <PlanId>[];

  /// Wo der Planer steht.
  RallyPlanner get planner => app.read(rallyPlannerProvider);

  /// Der Entwurf.
  PlanDraft get draft => app.read(planDraftProvider(planner.key))!.draft;

  /// Die Stationen, als Fakten.
  List<int> get stations => <int>[
    for (final PlanStation station in draft.plan.stations)
      (station.place as FactPlace).factId,
  ];

  /// Tippt.
  Future<void> tap(Key key) => tapRound(_tester, find.byKey(key));

  /// Tippt auf den roten Knopf.
  Future<void> next() => tap(RallyPlannerPage.nextKey);

  /// Beantwortet alle Fragen bis zur Übersicht.
  Future<void> answerAll({
    PlanOccasion occasion = PlanOccasion.birthday,
    String place = 'Marienplatz',
  }) async {
    await tap(OccasionQuestion.keyOf(occasion));
    await next();
    await tap(PlaceQuestion.keyOf(OwnPlace(planStart, name: place)));
    await tap(WhenQuestion.dayKey(1));
    await next();
    await next();
  }

  /// Zu einer Zeile der Übersicht.
  Future<void> edit(PlannerStep step) => tap(PlannerOverview.rowKey(step));
}
