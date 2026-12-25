/// Eine Rallye planen (R14, J240): oben die Karte, unten eine Frage. Danach
/// steht ein Vorschlag, und man ändert nur, was stört.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/play_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_route.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plan_check.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_overview.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_station_step.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_station_view.dart';
import 'package:fact_app/features/rally/presentation/widgets/planner_stations.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Karte hinter dem Blatt. [sheetHeight] ist `null`, bis das Blatt weiß,
/// wie hoch es wird. Mit [picker] zeigt sie die Fahne zum Wählen.
typedef PlannerMap =
    Widget Function(double top, double? sheetHeight, MapSpotPicker? picker);

/// Die Suche nach einer Adresse, dieselbe wie im Rundgang.
typedef PlannerSearch =
    Widget Function(ValueChanged<OwnPlace> onChoose, VoidCallback onPin);

/// Der Knopf [label], der den Ort unter der Fahne nimmt.
typedef PlannerPinAction =
    Widget Function(
      MapSpotPicker picker,
      String label,
      ValueChanged<OwnPlace> onChoose,
    );

/// So nah zeigt die Fahne auf einen Ort.
const double _pinZoom = 16.5;

/// Siehe Bibliothek.
class RallyPlannerPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const RallyPlannerPage({
    required this.map,
    required this.search,
    required this.pinAction,
    required this.answerInput,
    required this.attribution,
    required this.onClose,
    required this.onInvite,
    required this.onSignIn,
    required this.onQuickRound,
    this.planKey,
    this.clock,
    super.key,
  });

  /// „Weiter“, „Fertig“, „Speichern“ oder „Gäste einladen“.
  static const Key nextKey = Key('plan-next');

  /// „Später“ nach dem Speichern.
  static const Key laterKey = Key('plan-later');

  /// Der Name der Rallye.
  static const Key titleKey = Key('plan-title');

  /// Welcher Plan oder Entwurf, ohne Angabe ein neuer.
  final String? planKey;

  /// Siehe [PlannerMap].
  final PlannerMap map;

  /// Siehe [PlannerSearch].
  final PlannerSearch search;

  /// Siehe [PlannerPinAction].
  final PlannerPinAction pinAction;

  /// Das Eingabefeld beim Spielen, für die Vorschau einer Station.
  final Widget Function(AnswerField field) answerInput;

  /// Der Kartennachweis.
  final Widget attribution;

  /// Zurück. Was schon beantwortet ist, bleibt liegen.
  final VoidCallback onClose;

  /// Aus dem Plan eine Verabredung machen.
  final ValueChanged<PlanId> onInvite;

  /// Zur Anmeldung.
  final VoidCallback onSignIn;

  /// Zur schnellen Runde, wenn es für Teams nicht reicht.
  final VoidCallback onQuickRound;

  /// Die Uhr, ohne Angabe die des Handys. Die am Treffpunkt kennt erst die
  /// Verabredung.
  final DateTime Function()? clock;

  @override
  ConsumerState<RallyPlannerPage> createState() => _RallyPlannerPageState();
}

class _RallyPlannerPageState extends ConsumerState<RallyPlannerPage> {
  final TextEditingController _title = TextEditingController();
  ({int page, double height})? _sheet;
  MapSpotPicker? _picker;
  final GlobalKey<WhenQuestionState> _when = GlobalKey<WhenQuestionState>();

  RallyPlannerNotifier get _planner => ref.read(rallyPlannerProvider.notifier);

  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<PlanFacts>>(planFactsProvider, (
      _,
      AsyncValue<PlanFacts> facts,
    ) {
      if (facts.hasValue && !ref.read(rallyPlannerProvider).isLoading) {
        _planner.refresh();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  void _open() {
    if (mounted) {
      reportDetached(_planner.open(widget.planKey), origin: 'rally.plan.open');
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _picker?.dispose();
    super.dispose();
  }

  void _close() {
    final DraftEntry? entry = ref
        .read(planDraftsProvider.notifier)
        .entryOf(ref.read(rallyPlannerProvider).key);
    if (entry != null && !entry.draft.isSaved && !entry.isLocal) {
      // Ohne eine einzige Antwort gibt es nichts aufzuheben.
      ref.read(planDraftsProvider.notifier).discard(entry.draft.key);
    } else if (entry != null) {
      ref.read(planDraftsProvider.notifier).flush(entry.draft.key);
    }
    widget.onClose();
  }

  /// Die Fahne gibt es nur, solange die Frage nach ihr offen ist.
  void _providePicker(
    RallyPlanner planner,
    RallyPlan plan,
    StationFacts facts,
  ) {
    final PlannerStep step = planner.step;
    if (step == PlannerStep.pin || step == PlannerStep.spot) {
      // Eine Station beginnt dort, wo sie jetzt ist, eine neue am Ende des
      // Wegs.
      final RoundPoint? from = step == PlannerStep.pin || plan.stations.isEmpty
          ? null
          : pointOfPlace(
              (planner.station == null
                      ? plan.stations.last
                      : plan.stations[planner.station! - 1])
                  .place,
              facts,
            );
      _picker ??= MapSpotPicker(
        MapCameraView(
          center: positionOf(from ?? plan.start.point),
          zoom: _pinZoom,
          bearing: 0,
          pitch: 0,
        ),
      );
    } else if (_picker case final MapSpotPicker old) {
      _picker = null;
      // Erst wenn niemand mehr zuhört.
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

  Future<void> _invite() async {
    final PlanId? id = await _planner.readyForGuests();
    if (mounted && id != null) {
      widget.onInvite(id);
    }
  }

  Future<void> _askAndChoosePlace(OwnPlace place) async {
    if (_planner.replacesSavedWay(place)) {
      final AppStrings strings = ref.read(appStringsProvider);
      final bool isSure = await confirmRound(
        context,
        title: strings.text('rally.plan.newWayTitle'),
        body: strings.text('rally.plan.newWayBody'),
        confirm: strings.text('rally.plan.newWay'),
        cancel: strings.text('common.cancel'),
      );
      if (!isSure || !mounted) {
        return;
      }
    }
    _planner.choosePlace(place);
  }

  void _choosePlace(OwnPlace place) =>
      reportDetached(_askAndChoosePlace(place), origin: 'rally.plan.place');

  void _retitle() {
    if (RoundName.problemOf(_title.text, maxLength: PlanRules.maxTitle) ==
        null) {
      FocusScope.of(context).unfocus();
      _planner.retitle(_title.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RallyPlanner planner = ref.watch(rallyPlannerProvider);
    final DraftEntry? entry = ref.watch(planDraftProvider(planner.key));
    ref.listen(rallyPlannerProvider.select((RallyPlanner p) => p.step), (
      _,
      PlannerStep step,
    ) {
      if (step == PlannerStep.title) {
        _title.text =
            ref.read(planDraftProvider(planner.key))?.draft.plan.title ?? '';
      }
    });
    if (planner.isLoading || planner.failure != null || entry == null) {
      return _Waiting(
        failure: planner.failure,
        strings: strings,
        onRetry: _open,
        onClose: widget.onClose,
      );
    }
    final RallyPlan plan = entry.draft.plan;
    final StationFacts facts = factsFor(
      entry.draft,
      ref.watch(planFactsProvider).value,
    );
    _providePicker(planner, plan, facts);
    final PlannerStep step = planner.step;
    final ({int page, double height})? sheet = _sheet;
    final double top = MediaQuery.paddingOf(context).top;
    final RallyPlanCheck check = RallyPlanCheck(plan, facts);
    final PlanRoute route = PlanRoute(plan, facts);
    return Scaffold(
      backgroundColor: context.factColors.bg,
      // Die Tastatur schiebt nur das Blatt hoch, die Karte bleibt stehen.
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          widget.map(
            top,
            sheet != null && sheet.page == step.index ? sheet.height : null,
            _picker,
          ),
          StepSheet(
            page: step.index,
            step: planner.isEditing ? null : _questionNo(step),
            stepCount: 5,
            kind: switch (step) {
              PlannerStep.search ||
              PlannerStep.stations ||
              PlannerStep.swap ||
              PlannerStep.add => StepSheetKind.list,
              PlannerStep.pin || PlannerStep.spot => StepSheetKind.pin,
              _ => StepSheetKind.question,
            },
            title: _titleOf(planner, plan, strings),
            above: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: widget.attribution,
            ),
            onHeight: (double height) =>
                setState(() => _sheet = (page: step.index, height: height)),
            onClose: _close,
            onBack: switch (step) {
              PlannerStep.occasion when !planner.isEditing => null,
              PlannerStep.overview || PlannerStep.done => null,
              _ => _planner.back,
            },
            action: _action(planner, entry, check, strings),
            children: _children(planner, entry, facts, check, route, strings),
          ),
        ],
      ),
    );
  }

  static int? _questionNo(PlannerStep step) => switch (step) {
    PlannerStep.occasion => 1,
    PlannerStep.people => 2,
    PlannerStep.place || PlannerStep.search || PlannerStep.pin => 3,
    PlannerStep.when => 4,
    PlannerStep.duration => 5,
    _ => null,
  };

  static String _titleOf(
    RallyPlanner planner,
    RallyPlan plan,
    AppStrings strings,
  ) => switch (planner.step) {
    PlannerStep.occasion => strings.text('rally.plan.occasion.title'),
    PlannerStep.people => strings.text('rally.plan.people.title'),
    PlannerStep.place => strings.text('rally.plan.place.title'),
    PlannerStep.search => strings.text('rally.plan.search.title'),
    PlannerStep.pin => strings.text('rally.plan.pin.title'),
    PlannerStep.when => strings.text('rally.meet.when.title'),
    PlannerStep.duration => strings.text('rally.plan.time.title'),
    PlannerStep.overview => plan.title,
    PlannerStep.title => strings.text('rally.meet.name.title'),
    PlannerStep.phones => strings.text('rally.meet.phones.title'),
    PlannerStep.stations => strings.text('rally.plan.row.stations'),
    PlannerStep.station => strings.text(
      'rally.plan.station.title',
      params: <String, String>{'n': '${planner.station}'},
    ),
    PlannerStep.swap => strings.text('rally.plan.swap.title'),
    PlannerStep.add => strings.text('rally.plan.add.title'),
    PlannerStep.spot => strings.text('rally.plan.spot.title'),
    PlannerStep.done => strings.text('rally.plan.done.title'),
    final PlannerStep step => stationWritingTitle(step, strings),
  };

  List<Widget> _children(
    RallyPlanner planner,
    DraftEntry entry,
    StationFacts facts,
    RallyPlanCheck check,
    PlanRoute route,
    AppStrings strings,
  ) {
    final RallyPlan plan = entry.draft.plan;
    return <Widget>[
      switch (planner.step) {
        PlannerStep.occasion => OccasionQuestion(plan: plan, strings: strings),
        PlannerStep.people => PeopleQuestion(
          plan: plan,
          isEditing: planner.isEditing,
          strings: strings,
          onQuickRound: widget.onQuickRound,
        ),
        PlannerStep.place => PlaceQuestion(
          plan: plan,
          hasStart: entry.draft.hasStart,
          refused: planner.refused,
          strings: strings,
          onChoose: _choosePlace,
        ),
        PlannerStep.search => widget.search(
          _choosePlace,
          () => _planner.show(PlannerStep.pin),
        ),
        PlannerStep.pin => PinQuestion(picker: _picker!, strings: strings),
        PlannerStep.when => WhenQuestion(
          key: _when,
          appointment: plan.settings.appointment,
          cityTime: widget.clock ?? DateTime.now,
          strings: strings,
          onChange: _planner.chooseAppointment,
        ),
        PlannerStep.duration => DurationQuestion(
          plan: plan,
          route: route,
          strings: strings,
        ),
        PlannerStep.overview => PlannerOverview(
          entry: entry,
          route: route,
          check: check,
          canUndo: planner.canUndo,
          strings: strings,
          onSignIn: widget.onSignIn,
          onClosed: widget.onClose,
        ),
        PlannerStep.title => _titleField(strings),
        PlannerStep.phones => PhonesQuestion(
          naming: plan.settings.naming,
          strings: strings,
          onChoose: _planner.chooseNaming,
        ),
        PlannerStep.stations => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            QuestionNote(planSummary(route, strings)),
            // Immer da: Käme er erst mit dem ersten Pfeil, rutschte die Liste
            // unter dem Finger weg, und der zweite Tipp träfe eine andere
            // Station (P146).
            RoundQuietButton(
              key: PlannerOverview.undoKey,
              symbol: BookSymbols.replay,
              label: strings.text('rally.plan.undo'),
              onPressed: planner.canUndo ? _planner.undo : null,
            ),
            const SizedBox(height: 6),
            StationsList(plan: plan, facts: facts, strings: strings),
          ],
        ),
        PlannerStep.station => StationView(
          no: planner.station!,
          plan: plan,
          facts: facts,
          canUndo: planner.canUndo,
          strings: strings,
        ),
        PlannerStep.spot => QuestionNote(strings.text('rally.plan.spot.body')),
        PlannerStep.swap || PlannerStep.add => StationChoices(
          plan: plan,
          facts: facts,
          swapped: planner.step == PlannerStep.swap ? planner.station : null,
          strings: strings,
        ),
        PlannerStep.done => _Done(plan: plan, route: route, strings: strings),
        final PlannerStep step => StationWriting(
          step: step,
          no: planner.station!,
          plan: plan,
          facts: facts,
          check: check,
          planner: _planner,
          strings: strings,
          answerInput: widget.answerInput,
        ),
      },
    ];
  }

  Widget _titleField(AppStrings strings) {
    final RoundNameProblem? problem = RoundName.problemOf(
      _title.text,
      maxLength: PlanRules.maxTitle,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LabelledField(
          label: strings.text('rally.meet.name.field'),
          field: MeetTextField(
            key: RallyPlannerPage.titleKey,
            controller: _title,
            hasProblem: problem != null,
            isSentence: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: _retitle,
          ),
        ),
        const SizedBox(height: 10),
        if (problem != null)
          QuestionNote(switch (problem) {
            RoundNameProblem.empty => strings.text('rally.plan.issue.title'),
            RoundNameProblem.tooLong => strings.text(
              'round.name.tooLong',
              params: <String, String>{'n': '${PlanRules.maxTitle}'},
            ),
            _ => strings.text('rally.meet.name.bad'),
          }, isProblem: true),
      ],
    );
  }

  Widget? _action(
    RallyPlanner planner,
    DraftEntry entry,
    RallyPlanCheck check,
    AppStrings strings,
  ) {
    final RallyPlan plan = entry.draft.plan;
    Widget button(String label, VoidCallback? onPressed) => PrimaryButton(
      key: RallyPlannerPage.nextKey,
      label: strings.text(label),
      onPressed: onPressed,
    );
    final String onward = planner.isEditing
        ? 'rally.meet.done'
        : 'rally.meet.next';
    void invite() => reportDetached(_invite(), origin: 'rally.plan.invite');
    return switch (planner.step) {
      PlannerStep.people => button(
        onward,
        (plan.settings.people ?? plannerPeople) < plannerFewestPeople
            ? null
            : _planner.next,
      ),
      PlannerStep.when => button(onward, () {
        if (_when.currentState?.confirm() ?? true) {
          _planner.next();
        }
      }),
      PlannerStep.duration => button(
        onward,
        plan.stations.isEmpty ? null : _planner.next,
      ),
      PlannerStep.pin => widget.pinAction(
        _picker!,
        strings.text('rally.plan.pin.here'),
        _choosePlace,
      ),
      PlannerStep.spot => widget.pinAction(
        _picker!,
        strings.text('rally.plan.spot.here'),
        _planner.chooseSpot,
      ),
      PlannerStep.title => button(
        'rally.meet.done',
        RoundName.problemOf(_title.text, maxLength: PlanRules.maxTitle) == null
            ? _retitle
            : null,
      ),
      PlannerStep.stations => button('rally.meet.done', _planner.back),
      PlannerStep.overview when entry.state == DraftState.sending => button(
        'rally.plan.state.sending',
        null,
      ),
      PlannerStep.overview when !entry.draft.isSaved => button(
        'rally.plan.save',
        () => reportDetached(_planner.save(), origin: 'rally.plan.save'),
      ),
      PlannerStep.overview => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!check.isPlayable)
            QuestionNote(strings.text('rally.plan.fixFirst')),
          button(
            'rally.plan.invite',
            check.isPlayable &&
                    switch (entry.state) {
                      DraftState.resting ||
                      DraftState.waiting ||
                      DraftState.refused => true,
                      _ => false,
                    }
                ? invite
                : null,
          ),
        ],
      ),
      PlannerStep.done => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: <Widget>[
          button('rally.plan.invite', check.isPlayable ? invite : null),
          RoundQuietButton(
            key: RallyPlannerPage.laterKey,
            label: strings.text('rally.plan.later'),
            onPressed: widget.onClose,
          ),
        ],
      ),
      final PlannerStep step when isStationWriting(step) =>
        stationWritingAction(
          step,
          key: RallyPlannerPage.nextKey,
          no: planner.station!,
          plan: plan,
          check: check,
          planner: _planner,
          strings: strings,
        ),
      _ => null,
    };
  }
}

/// Bis der Plan da ist, oder warum er nicht kommt.
class _Waiting extends StatelessWidget {
  const _Waiting({
    required this.failure,
    required this.strings,
    required this.onRetry,
    required this.onClose,
  });

  final RallyFailure? failure;
  final AppStrings strings;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => RoundPageFrame(
    title: strings.text('rally.plan.card.title'),
    backLabel: strings.text('rally.play.back'),
    onBack: onClose,
    children: <Widget>[
      switch (failure) {
        null => RoundNotice(
          symbol: AppSymbols.route,
          isLive: true,
          text: strings.text('round.sending'),
        ),
        PlanNotFound() => RoundNotice(
          symbol: OutingSymbols.warning,
          isLive: true,
          title: strings.text('rally.plan.goneTitle'),
          text: strings.text('rally.plan.gone'),
        ),
        final RallyFailure failure => RoundNotice(
          symbol: OutingSymbols.offline,
          tone: RoundTone.warning,
          isLive: true,
          text: roundFailureText(context, failure, strings),
          child: RoundQuietButton(
            label: strings.text('round.retry'),
            onPressed: onRetry,
          ),
        ),
      },
    ],
  );
}

/// Nach dem ersten Speichern.
class _Done extends StatelessWidget {
  const _Done({required this.plan, required this.route, required this.strings});

  final RallyPlan plan;
  final PlanRoute route;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: <Widget>[
      MeetRows(<Widget>[
        MeetRow(
          leading: const InkSymbol(PlaySymbols.finishFlag),
          title: plan.title,
          detail: <String>[
            if (plan.settings.appointment != null)
              appointmentText(context, strings, plan.settings.appointment),
            '${stationCount(plan.stations.length, strings)}, ${planSummary(route, strings)}',
          ].join('\n'),
        ),
      ]),
      QuestionNote(strings.text('rally.plan.done.body')),
    ],
  );
}
