import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/open_appointment.dart';
import 'package:fact_app/features/rally/application/round_join.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/planned_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_reply.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/round_failure_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/route_ticket.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Einer Runde mit dem Code beitreten (R4): Code, nachsehen, Name.
class JoinRoundPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const JoinRoundPage({
    required this.cityName,
    required this.placeNear,
    required this.onClose,
    required this.onShowRound,
    required this.onShowAppointment,
    required this.onSignIn,
    this.initialCode,
    this.nameSuggestion,
    this.hasHuntWaiting = false,
    super.key,
  });

  /// Das Codefeld.
  static const Key codeKey = Key('round-join-code');

  /// „Mitmachen“.
  static const Key joinKey = Key('round-join-go');

  /// „Anderen Code eingeben“.
  static const Key otherCodeKey = Key('round-join-other');

  /// „Noch mal versuchen“ nach einer gescheiterten Suche.
  static const Key retryKey = Key('round-join-retry');

  /// Zurück zur Runde, in der man schon ist.
  static const Key existingKey = Key('round-join-existing');

  /// „Dort gehen und hier mitmachen“.
  static const Key switchKey = Key('round-join-switch');

  /// Wie die Stadt heißt, `null`, wenn die App sie nicht kennt.
  final String? Function(CityId city) cityName;

  /// Was am Startpunkt liegt, `null`, wenn die App nichts kennt.
  final String? Function(RoundPoint point) placeNear;

  /// Zurück.
  final VoidCallback onClose;

  /// Dabei, oder man war es schon.
  final VoidCallback onShowRound;

  /// Dabei bei einer geplanten Runde, die noch nicht die eigene ist (R16).
  final ValueChanged<RoundId> onShowAppointment;

  /// Der Server verlangt ein Konto.
  final VoidCallback onSignIn;

  /// Ein Code von außen. Er sucht, tritt aber nicht bei.
  final String? initialCode;

  /// Der eigene Name, zum Antippen.
  final String? nameSuggestion;

  /// Ruht gerade eine Schnitzeljagd oder ein Rundgang?
  final bool hasHuntWaiting;

  @override
  ConsumerState<JoinRoundPage> createState() => _JoinRoundPageState();
}

class _JoinRoundPageState extends ConsumerState<JoinRoundPage> {
  final TextEditingController _code = TextEditingController();

  RoundJoinNotifier get _form => ref.read(roundJoinProvider.notifier);

  @override
  void initState() {
    super.initState();
    _code.text = ref.read(roundJoinProvider).code;
    // Beim Aufbau darf kein Provider geschrieben werden.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _form.reopen(code: widget.initialCode);
      }
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join({bool leaveOther = false}) async {
    // Der Beitritt räumt das Formular ab.
    final RoundCodeReading code = RoundCode.read(
      ref.read(roundJoinProvider).code,
    );
    if (!await _form.join(leaveOther: leaveOther) || !mounted) {
      return;
    }
    final RoundSnapshot? meeting = ref.read(openAppointmentProvider).snapshot;
    if (meeting != null &&
        meeting.isAppointment &&
        code is RoundCodeRead &&
        code.code == meeting.code) {
      widget.onShowAppointment(meeting.id);
    } else {
      widget.onShowRound();
    }
  }

  void _lookUp() =>
      reportDetached(_form.lookUp(), origin: 'rally.join.look_up_again');

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundJoin form = ref.watch(roundJoinProvider);
    ref.listen<String>(roundJoinProvider.select((RoundJoin it) => it.code), (
      _,
      String code,
    ) {
      if (code != _code.text) {
        _code.text = code;
      }
    });
    final RoundPreview? preview = form.preview;
    return RoundPageFrame(
      title: strings.text('rally.play.join.title'),
      backLabel: strings.text('rally.play.back'),
      onBack: widget.onClose,
      children: preview == null
          ? _codeStep(strings, form)
          : _nameStep(strings, form, preview),
    );
  }

  List<Widget> _codeStep(AppStrings strings, RoundJoin form) {
    final FactColors colors = context.factColors;
    final RallyFailure? failure = form.failure;
    return <Widget>[
      RouteTicket(
        title: strings.text('round.join.title'),
        text: strings.text('round.join.body'),
        child: _CodeField(
          controller: _code,
          label: strings.text('round.join.code'),
          error: switch (form.codeProblem) {
            RoundCodeWrongCharacter(:final String character) => strings.text(
              'round.join.wrongCharacter',
              params: <String, String>{'char': character},
            ),
            RoundCodeTooLong() => strings.text('rally.play.join.err.length'),
            _ => null,
          },
          onChanged: _form.type,
        ),
      ),
      if (form.isOwnRound) ...<Widget>[
        RoundNotice(
          symbol: OutingSymbols.hand,
          tone: RoundTone.gold,
          isLive: true,
          text: strings.text('round.join.own'),
        ),
        RoundMainButton(
          key: JoinRoundPage.existingKey,
          label: strings.text('round.existing.back'),
          onPressed: widget.onShowRound,
        ),
      ] else if (form.looking == SendingPhase.sending)
        Semantics(
          liveRegion: true,
          child: WholeWordText(
            strings.text('rally.play.join.searching'),
            textAlign: TextAlign.center,
            style: roundText(colors, size: 15),
          ),
        )
      else if (failure != null) ...<Widget>[
        RoundNotice(
          symbol: failure is RallyOffline
              ? OutingSymbols.offline
              : BookSymbols.magnifier,
          tone: RoundTone.warning,
          isLive: true,
          text: failure is RallyOffline
              ? strings.text('round.join.offline')
              : roundFailureText(context, failure, strings),
        ),
        if (failure is RallyOffline || failure is RallyUnavailable)
          _retry(strings),
        if (failure is AccountRequired) _signIn(strings),
      ] else if (form.looking == SendingPhase.slow)
        _retry(strings),
    ];
  }

  Widget _retry(AppStrings strings) => RoundMainButton(
    key: JoinRoundPage.retryKey,
    label: strings.text('round.retry'),
    onPressed: _lookUp,
  );

  Widget _signIn(AppStrings strings) => RoundMainButton(
    label: strings.text('auth.signIn'),
    onPressed: widget.onSignIn,
  );

  List<Widget> _nameStep(
    AppStrings strings,
    RoundJoin form,
    RoundPreview preview,
  ) {
    final RallyFailure? failure = form.failure;
    final RoundSnapshot? other = ref.watch(currentRoundProvider).snapshot;
    // Verabreden kann man sich auch, während man etwas anderes spielt.
    final bool isMeeting =
        preview.planned != null && (!preview.isRunning || !form.needsName);
    final bool isElsewhere = !isMeeting && (other?.isActive ?? false);
    final bool isFull = preview.isFull || failure is RoundFull;
    // Damit ist der Beitritt vorbei, ein zweiter Druck änderte nichts.
    final bool isOver =
        failure is RoundNotFound ||
        failure is RoundHalfOver ||
        failure is RemovedFromRound;
    void join({bool leaveOther = false}) => reportDetached(
      _join(leaveOther: leaveOther),
      origin: 'rally.join.join',
    );
    final VoidCallback? onJoin = form.joining == SendingPhase.sending
        ? null
        : join;
    final String joinLabel = strings.text(switch (form.joining) {
      SendingPhase.idle =>
        failure is RallyOffline || failure is RallyUnavailable
            ? 'round.retry'
            : 'rally.play.join.cta',
      SendingPhase.sending => 'round.sending',
      SendingPhase.slow => 'round.retry',
    });
    return <Widget>[
      _Found(
        preview: preview,
        city: widget.cityName(preview.cityId),
        place: widget.placeNear(preview.startPoint),
        strings: strings,
      ),
      if (preview.isRunning)
        RoundNotice(
          symbol: AppSymbols.shoe,
          tone: RoundTone.gold,
          text: strings.text(
            !form.needsName
                ? 'rally.meet.late.body'
                : preview.teamCount == 1
                ? 'round.join.late'
                : 'rally.play.join.late',
          ),
        ),
      if (isMeeting && !preview.isRunning)
        RoundNotice(
          symbol: form.needsName ? BookSymbols.calendar : OutingSymbols.phone,
          tone: RoundTone.gold,
          text: strings.text(
            form.needsName ? 'rally.meet.join.people' : 'rally.meet.join.phone',
          ),
        ),
      if (failure != null && failure is! NameNotAllowed && !isFull)
        RoundNotice(
          symbol: failure is RallyOffline
              ? OutingSymbols.offline
              : OutingSymbols.warning,
          tone: RoundTone.warning,
          isLive: true,
          text: failure is RallyOffline
              ? strings.text('round.join.offline')
              : roundFailureText(context, failure, strings),
        ),
      if (isFull) ...<Widget>[
        RoundNotice(
          symbol: AppSymbols.team,
          tone: RoundTone.warning,
          isLive: true,
          text: roundFailureText(
            context,
            RoundFull(preview.maxPeople),
            strings,
          ),
        ),
        RoundMainButton(
          key: JoinRoundPage.retryKey,
          label: strings.text('round.retry'),
          onPressed: _lookUp,
        ),
      ] else if (failure is AccountRequired)
        _signIn(strings)
      else if (!isOver) ...<Widget>[
        if (form.needsName)
          RoundNameField(
            value: form.name,
            label: strings.text('rally.play.join.nameLabel'),
            hint: strings.text('rally.quick.nameHint'),
            placeholder: strings.text('rally.play.join.namePh'),
            error: roundNameErrorText(
              strings,
              problem: form.nameProblem,
              failure: failure,
            ),
            suggestion: widget.nameSuggestion,
            suggestionLabel: strings.text(
              'rally.play.join.suggest',
              params: <String, String>{'name': widget.nameSuggestion ?? ''},
            ),
            onChanged: _form.rename,
            onDone: () {},
          ),
        // Darunter kommt die Frage nach dem Alter, sobald J141 entschieden ist.
        // Kein leerer Platzhalter: Er zählt als Zeile und verdoppelt die Lücke.
        if (ref.watch(roundAccountProvider) == null)
          RoundNotice(
            symbol: AppSymbols.backpack,
            text: strings.text('round.join.guest'),
          ),
        if (widget.hasHuntWaiting && !isMeeting)
          RoundNotice(
            symbol: AppSymbols.target,
            text: strings.text('round.join.huntWaits'),
          ),
        if (isElsewhere) ...<Widget>[
          RoundNotice(
            symbol: OutingSymbols.hand,
            tone: RoundTone.gold,
            text: strings.text('round.join.other'),
          ),
          RoundMainButton(
            key: JoinRoundPage.existingKey,
            label: strings.text('round.existing.back'),
            onPressed: widget.onShowRound,
          ),
          RoundQuietButton(
            key: JoinRoundPage.switchKey,
            label: form.joining == SendingPhase.idle
                ? strings.text('round.join.switch')
                : joinLabel,
            onPressed: onJoin == null ? null : () => join(leaveOther: true),
          ),
        ] else
          RoundMainButton(
            key: JoinRoundPage.joinKey,
            label: joinLabel,
            onPressed: onJoin,
          ),
      ],
      RoundQuietButton(
        key: JoinRoundPage.otherCodeKey,
        label: strings.text('rally.play.join.otherCode'),
        onPressed: _form.otherCode,
      ),
    ];
  }
}

/// Was hinter dem Code steckt. Namen stehen hier nie.
class _Found extends StatelessWidget {
  const _Found({
    required this.preview,
    required this.city,
    required this.place,
    required this.strings,
  });

  final RoundPreview preview;
  final String? city;
  final String? place;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      container: true,
      liveRegion: true,
      child: RoundCard(
        isAccent: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: <Widget>[
            RoundKicker(strings.text('rally.play.join.found')),
            if (preview.planned case final PlannedPreview planned) ...<Widget>[
              WholeWordText(planned.title, style: roundHeading(colors, 24)),
              if (!preview.isRunning)
                WholeWordText(
                  appointmentText(context, strings, planned.appointment),
                  style: roundText(colors, size: 15, color: colors.ink),
                ),
              if (planned.place.isNotEmpty)
                WholeWordText(
                  strings.text(
                    'rally.meet.home.place',
                    params: <String, String>{'place': planned.place},
                  ),
                  style: roundText(colors, size: 15),
                ),
            ] else if (city case final String city)
              WholeWordText(
                strings.text(
                  'round.join.city',
                  params: <String, String>{'city': city},
                ),
                style: roundHeading(colors, 24),
              ),
            if (place case final String place when preview.planned == null)
              WholeWordText(
                strings.text(
                  'round.join.start',
                  params: <String, String>{'place': place},
                ),
                style: roundText(colors, size: 15),
              ),
            RoundFacts(<String>[
              if (preview.limit case final Duration limit)
                strings.text(
                  'round.join.minutes',
                  params: <String, String>{'n': '${limit.inMinutes}'},
                ),
              strings.text(
                'round.join.stations',
                params: <String, String>{'n': '${preview.stationCount}'},
              ),
              strings.plural('rally.play.join.teams', preview.teamCount),
              // Bei Teamhandys wären das Handys und keine Leute.
              if (preview.planned?.naming != RoundNaming.teams)
                strings.text(
                  'rally.play.join.players',
                  params: <String, String>{'n': '${preview.memberCount}'},
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _CodeField extends StatelessWidget {
  const _CodeField({
    required this.controller,
    required this.label,
    required this.error,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? error;
  final ValueChanged<String> onChanged;

  static const String _example = 'ABC23';

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: color, width: width),
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // Der Code bleibt in einer Zeile, notfalls kleiner.
        final TextStyle style = keepingWordsWhole(
          context,
          'WWWWW',
          FactTypography.mono.copyWith(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: 5,
            color: colors.ink,
          ),
          maxWidth: box.maxWidth - 40,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: <Widget>[
            Semantics(
              label: label,
              child: TextField(
                key: JoinRoundPage.codeKey,
                controller: controller,
                onChanged: onChanged,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                keyboardType: TextInputType.visiblePassword,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: <TextInputFormatter>[
                  TextInputFormatter.withFunction(
                    (_, TextEditingValue now) =>
                        now.copyWith(text: now.text.toUpperCase()),
                  ),
                ],
                style: style,
                decoration: InputDecoration(
                  hintText: _example,
                  hintStyle: style.copyWith(color: colors.ink3Text),
                  filled: true,
                  fillColor: colors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 16,
                  ),
                  enabledBorder: border(
                    error == null ? colors.border2 : colors.red,
                    1.5,
                  ),
                  focusedBorder: border(colors.red, 2),
                ),
              ),
            ),
            if (error case final String error)
              Semantics(
                liveRegion: true,
                child: WholeWordText(
                  error,
                  textAlign: TextAlign.center,
                  // Das Rot der App ist auf dem dunklen Kasten nicht lesbar.
                  style: roundText(colors, color: const Color(0xFFFFB9A3)),
                ),
              ),
          ],
        );
      },
    );
  }
}
