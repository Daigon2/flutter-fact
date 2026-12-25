import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/labelled_field.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/core/widgets/step_sheet_room.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_rules.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:fact_app/features/rally/presentation/plan_texts.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_questions.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was gerade gefragt wird.
enum _Ask { plan, phones, when, guests, teams, names }

/// Aus einem Plan eine Verabredung machen (R16), eine Frage nach der anderen.
/// Oben wächst mit, was schon feststeht.
class PlanRoundPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const PlanRoundPage({
    required this.onClose,
    required this.onCreated,
    this.plan,
    this.nameSuggestion,
    this.clock,
    super.key,
  });

  /// „Weiter“ oder „Rallye anlegen“.
  static const Key nextKey = Key('meet-next');

  /// Der Name der Rallye.
  static const Key titleKey = Key('meet-title');

  /// Der Name der Spielleitung.
  static const Key nameKey = Key('meet-name');

  /// Ein Plan zur Auswahl.
  static Key planKey(PlanId id) => Key('meet-plan-${id.value}');

  /// Zurück zu „Spielen“.
  final VoidCallback onClose;

  /// Die Runde ist angelegt.
  final ValueChanged<RoundId> onCreated;

  /// Kommt jemand vom Planer, steht der Plan schon fest. Sonst fragt die Seite.
  final PlanId? plan;

  /// Der eigene Name aus dem Konto.
  final String? nameSuggestion;

  /// Die Uhr, ohne Angabe die des Handys. Geht sie falsch, lehnt der Server
  /// einen vergangenen Termin ab.
  final DateTime Function()? clock;

  @override
  ConsumerState<PlanRoundPage> createState() => _PlanRoundPageState();
}

class _PlanRoundPageState extends ConsumerState<PlanRoundPage> {
  final TextEditingController _title = TextEditingController();
  late final TextEditingController _name = TextEditingController(
    text: widget.nameSuggestion ?? '',
  );
  final GlobalKey<GuestsQuestionState> _guests =
      GlobalKey<GuestsQuestionState>();
  final GlobalKey<WhenQuestionState> _when = GlobalKey<WhenQuestionState>();

  _Ask? _asked;

  /// Was noch zu fragen ist, sobald der Plan feststeht.
  List<_Ask>? _asks;
  double _sheet = 0;

  /// Was im Feld steht, nimmt „Weiter“ mit. Dann geht es nicht ohne Liste.
  bool _hasTypedGuest = false;

  RoundPlanningNotifier get _form => ref.read(roundPlanningProvider.notifier);

  @override
  void dispose() {
    _title.dispose();
    _name.dispose();
    super.dispose();
  }

  void _go(_Ask ask) => setState(() => _asked = ask);

  /// [isOnly] heißt: Nach dem Plan hat niemand gefragt.
  void _choosePlan(SavedPlan plan, {required bool isOnly}) {
    _form.choosePlan(plan);
    _title.text = plan.plan.title;
    final PlanSettings settings = plan.plan.settings;
    final bool isPast = settings.appointment?.isPast(_cityTime()) ?? false;
    _asks = <_Ask>[
      if (!isOnly) _Ask.plan,
      // Der Planer hat das schon gefragt. Nur ein vergangener Termin braucht
      // einen neuen.
      if (settings.people == null) ...<_Ask>[
        _Ask.phones,
        _Ask.when,
        _Ask.guests,
        _Ask.teams,
      ] else ...<_Ask>[if (isPast) _Ask.when, _Ask.guests],
      _Ask.names,
    ];
    _go(_asks![isOnly ? 0 : 1]);
  }

  /// Die Frage nach [ask], oder mit [by] -1 die davor.
  void _step(_Ask ask, [int by = 1]) => _go(_asks![_asks!.indexOf(ask) + by]);

  /// Was die Uhr am Treffpunkt zeigt.
  DateTime _cityTime() {
    final DateTime now = (widget.clock ?? DateTime.now)();
    final Duration? offset = ref.read(roundPlanningProvider).plan?.cityOffset;
    return offset == null ? now : now.toUtc().add(offset);
  }

  void _afterWhen() {
    if (_when.currentState?.confirm() ?? true) {
      _step(_Ask.when);
    }
  }

  /// Der Termin ist vorbei. Wer vom Planer kommt, wurde nach ihm noch nicht
  /// gefragt.
  void _askWhenAgain() {
    if (!_asks!.contains(_Ask.when)) {
      _asks!.insert(_asks!.indexOf(_Ask.guests), _Ask.when);
    }
    _go(_Ask.when);
  }

  void _afterGuests() {
    // Was noch im Feld steht, war auch gemeint.
    if (_guests.currentState?.addTyped() ?? true) {
      FocusScope.of(context).unfocus();
      _step(_Ask.guests);
    }
  }

  Future<void> _create() async {
    // Inzwischen kann die Uhrzeit verstrichen sein (E-869).
    if (ref.read(roundPlanningProvider).appointment?.isPast(_cityTime()) ??
        false) {
      _askWhenAgain();
      return;
    }
    _form
      ..retitle(_title.text)
      ..rename(_name.text);
    final RoundSnapshot? opened = await _form.create();
    if (!mounted) {
      return;
    }
    if (opened != null) {
      widget.onCreated(opened.id);
      return;
    }
    // Zurück zu der Frage, an der es liegt.
    final RallyFailure? failure = ref.read(roundPlanningProvider).failure;
    if (failure is AppointmentPast) {
      _askWhenAgain();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<List<SavedPlan>> plans = ref.watch(playablePlansProvider);
    final RoundPlanning form = ref.watch(roundPlanningProvider);
    // Wer vom Planer kommt, hat gerade gespeichert. Der alte Stand der Liste
    // hätte die falsche Fassung.
    final PlanId? wanted = widget.plan;
    final List<SavedPlan>? all = wanted == null || form.plan != null
        ? plans.value
        : plans.isLoading
        ? null
        : plans.value?.where((SavedPlan each) => each.id == wanted).toList();
    if (all == null || all.isEmpty) {
      return RoundPageFrame(
        title: strings.text('rally.meet.card.title'),
        backLabel: strings.text('rally.play.back'),
        onBack: widget.onClose,
        children: <Widget>[
          if (plans.error case final RallyFailure failure)
            RoundNotice(
              symbol: OutingSymbols.offline,
              tone: RoundTone.warning,
              isLive: true,
              text: roundFailureText(context, failure, strings),
              child: RoundQuietButton(
                label: strings.text('round.retry'),
                onPressed: () => ref.invalidate(allPlansProvider),
              ),
            )
          else
            RoundNotice(
              symbol: AppSymbols.route,
              isLive: true,
              text: strings.text(
                all == null ? 'round.sending' : 'rally.meet.plan.none',
              ),
            ),
        ],
      );
    }
    // Ein einziger Plan braucht keine Frage.
    final bool asksPlan = all.length > 1;
    if (form.plan == null && !asksPlan) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(roundPlanningProvider).plan == null) {
          _choosePlan(all.single, isOnly: true);
        }
      });
    }
    final _Ask ask =
        _asked ??
        (asksPlan
            ? _Ask.plan
            : all.first.plan.settings.people == null
            ? _Ask.phones
            : _Ask.guests);
    final List<_Ask> asks = _asks ?? _Ask.values;
    final bool isSending = form.phase == SendingPhase.sending;
    return Scaffold(
      backgroundColor: context.factColors.bg,
      body: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: _sheet,
            child: _SoFar(form: form, ask: ask, strings: strings),
          ),
          Positioned.fill(
            child: StepSheet(
              page: ask.index,
              step: asks.indexOf(ask) + 1,
              stepCount: asks.length,
              kind: StepSheetKind.list,
              onHeight: (double height) => setState(() => _sheet = height),
              title: strings.text(switch (ask) {
                _Ask.plan => 'rally.meet.plan.title',
                _Ask.phones => 'rally.meet.phones.title',
                _Ask.when => 'rally.meet.when.title',
                _Ask.guests => 'rally.meet.guests.title',
                _Ask.teams => 'rally.meet.teams.title',
                _Ask.names => 'rally.meet.name.title',
              }),
              onClose: widget.onClose,
              onBack: ask == asks.first ? null : () => _step(ask, -1),
              action: switch (ask) {
                _Ask.plan || _Ask.phones => null,
                _Ask.when => _next(strings, _afterWhen),
                _Ask.guests => _next(
                  strings,
                  _afterGuests,
                  key: form.guests.isEmpty && !_hasTypedGuest
                      ? 'rally.meet.guests.skip'
                      : null,
                ),
                _Ask.teams => _next(strings, () => _step(ask)),
                _Ask.names => PrimaryButton(
                  key: PlanRoundPage.nextKey,
                  label: strings.text(switch (form.phase) {
                    SendingPhase.idle => 'rally.meet.create',
                    SendingPhase.sending => 'round.sending',
                    SendingPhase.slow => 'round.retry',
                  }),
                  onPressed: isSending
                      ? null
                      : () => reportDetached(
                          _create(),
                          origin: 'rally.meet.create',
                        ),
                ),
              },
              children: <Widget>[
                if (form.failure case final RallyFailure failure
                    when ask == _Ask.names && failure is! AppointmentPast)
                  QuestionNote(
                    failure is NameNotAllowed
                        ? strings.text('rally.meet.name.bad')
                        : roundFailureText(context, failure, strings),
                    isProblem: true,
                  ),
                switch (ask) {
                  _Ask.plan => _PlanChoice(
                    plans: all,
                    chosen: form.plan?.id,
                    strings: strings,
                    onChoose: (SavedPlan plan) =>
                        _choosePlan(plan, isOnly: false),
                  ),
                  _Ask.phones => PhonesQuestion(
                    naming: form.naming,
                    strings: strings,
                    onChoose: (RoundNaming naming) {
                      _form.chooseNaming(naming);
                      _step(ask);
                    },
                  ),
                  _Ask.when => WhenQuestion(
                    key: _when,
                    appointment: form.appointment,
                    cityTime: _cityTime,
                    isRefused: form.failure is AppointmentPast,
                    strings: strings,
                    onChange: _form.chooseAppointment,
                  ),
                  _Ask.guests => GuestsQuestion(
                    key: _guests,
                    guests: form.guests,
                    body: strings.text(
                      guestsBodyKey(
                        form.naming,
                        hidesNames: switch (form.plan?.plan.audience) {
                          RallyAudience.kids || RallyAudience.school => true,
                          _ => false,
                        },
                      ),
                    ),
                    strings: strings,
                    onChange: _form.setGuests,
                    onTyped: (bool isTyped) =>
                        setState(() => _hasTypedGuest = isTyped),
                  ),
                  _Ask.teams => TeamsQuestion(
                    count: form.teamCount,
                    strings: strings,
                    onChoose: _form.chooseTeams,
                  ),
                  _Ask.names => _names(strings, form),
                },
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _next(AppStrings strings, VoidCallback onNext, {String? key}) =>
      PrimaryButton(
        key: PlanRoundPage.nextKey,
        label: strings.text(key ?? 'rally.meet.next'),
        onPressed: onNext,
      );

  Widget _names(AppStrings strings, RoundPlanning form) {
    // Erst nach dem ersten Versuch meckern. Dann steht der Text im Formular.
    final bool hasTried = form.title.isNotEmpty && form.name.isNotEmpty;
    final bool isTitleBad =
        RoundName.problemOf(_title.text, maxLength: PlanRules.maxTitle) != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LabelledField(
          label: strings.text('rally.meet.name.field'),
          field: MeetTextField(
            key: PlanRoundPage.titleKey,
            controller: _title,
            hasProblem: isTitleBad,
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 8),
        if (isTitleBad)
          QuestionNote(strings.text('rally.meet.name.bad'), isProblem: true),
        const SizedBox(height: 8),
        LabelledField(
          label: strings.text('rally.meet.name.mine'),
          field: MeetTextField(
            key: PlanRoundPage.nameKey,
            controller: _name,
            hasProblem: hasTried && RoundName.problemOf(_name.text) != null,
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 8),
        if (roundNameErrorText(
              strings,
              problem: _name.text.isEmpty
                  ? null
                  : RoundName.problemOf(_name.text),
            )
            case final String error)
          QuestionNote(error, isProblem: true)
        else
          QuestionNote(strings.text('rally.meet.name.mineHint')),
      ],
    );
  }
}

class _PlanChoice extends StatelessWidget {
  const _PlanChoice({
    required this.plans,
    required this.chosen,
    required this.strings,
    required this.onChoose,
  });

  final List<SavedPlan> plans;
  final PlanId? chosen;
  final AppStrings strings;
  final ValueChanged<SavedPlan> onChoose;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (final SavedPlan plan in plans)
        StepChoice(
          key: PlanRoundPage.planKey(plan.id),
          title: plan.plan.title,
          detail: planDetail(plan.plan, strings),
          leading: const InkSymbol(AppSymbols.route),
          isChosen: plan.id == chosen,
          onTap: () => onChoose(plan),
        ),
    ],
  );
}

/// Was schon feststeht, über dem Blatt.
class _SoFar extends StatelessWidget {
  const _SoFar({required this.form, required this.ask, required this.strings});

  final RoundPlanning form;
  final _Ask ask;
  final AppStrings strings;

  /// Darunter bliebe nur eine angeschnittene Zeile.
  static const double _worthShowing = 150;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final SavedPlan? plan = form.plan;
      final double top = MediaQuery.paddingOf(context).top;
      if (plan == null || box.maxHeight - top < _worthShowing) {
        return const SizedBox.shrink();
      }
      final FactColors colors = context.factColors;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, top + 20, 16, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: math.min(520, box.maxWidth)),
            child: RoundCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: <Widget>[
                  WholeWordText(
                    plan.plan.title,
                    style: roundHeading(colors, 22),
                  ),
                  _line(
                    colors,
                    AppSymbols.route,
                    planDetail(plan.plan, strings),
                  ),
                  if (ask.index > _Ask.phones.index)
                    _line(
                      colors,
                      OutingSymbols.phone,
                      strings.text(
                        form.naming == RoundNaming.teams
                            ? 'rally.meet.phones.team'
                            : 'rally.meet.phones.own',
                      ),
                    ),
                  if (ask.index > _Ask.when.index)
                    _line(
                      colors,
                      BookSymbols.calendar,
                      appointmentText(context, strings, form.appointment),
                    ),
                  if (ask.index > _Ask.guests.index)
                    _line(
                      colors,
                      OutingSymbols.guestList,
                      form.guests.isEmpty
                          ? strings.text('rally.meet.guests.none')
                          : strings.plural(
                              'rally.meet.guests.count',
                              form.guests.length,
                            ),
                    ),
                  if (ask.index > _Ask.teams.index)
                    _line(
                      colors,
                      OutingSymbols.flags,
                      strings.plural('rally.meet.teams.count', form.teamCount),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _line(FactColors colors, AppSymbol symbol, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: <Widget>[
      InkSymbol(symbol, size: 22, color: colors.ink2),
      Expanded(
        child: WholeWordText(
          text,
          style: roundText(colors, size: 15, color: colors.ink),
        ),
      ),
    ],
  );
}
