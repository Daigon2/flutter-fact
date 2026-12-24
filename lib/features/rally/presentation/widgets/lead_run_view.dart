/// Die geplante Rallye unterwegs, aus der Sicht der Spielleitung (R17,
/// `nv1-rallye.md` 6.11): Wie viel Zeit bleibt, wie weit ist wer, und die drei
/// Dinge, die man unterwegs wirklich braucht. Alles Seltene liegt hinter „Mehr“
/// oder hinter dem Team.
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/lead_forecast.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/presentation/widgets/lead_run_sheet.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_news_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Minuten, die von [left] noch zu sehen sind. Aufgerundet: „1 Min.“ heißt nie
/// „schon vorbei“.
int minutesOf(Duration left) => (left.inSeconds / 60).ceil();

/// Die Seite.
class LeadRunView extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const LeadRunView({
    required this.round,
    required this.clock,
    required this.isLive,
    required this.notices,
    required this.backLabel,
    required this.onRun,
    required this.onClose,
    this.invite,
    super.key,
  });

  /// „Nachricht“.
  static const Key messageKey = Key('lead-message');

  /// „Station schließen“.
  static const Key stationsKey = Key('lead-stations');

  /// „Zeit“.
  static const Key timeKey = Key('lead-time');

  /// „Was kann ich tun?“
  static const Key shortKey = Key('lead-short');

  /// „Mehr“.
  static const Key moreKey = Key('lead-more');

  /// Ein Team.
  static Key teamKey(int no) => Key('lead-team-$no');

  /// Die laufende Runde. Die Person leitet sie.
  final RoundSnapshot round;

  /// Die Uhr des Servers.
  final RoundClock clock;

  /// Kommt gerade etwas vom Server an? Ohne Netz hört man von allen nichts, das
  /// liegt dann nicht an den Teams.
  final bool isLive;

  /// Was gerade nicht geht.
  final List<Widget> notices;

  /// Wohin es zurückgeht.
  final String backLabel;

  /// Führt etwas aus und sagt, warum es nicht ging.
  final Future<RallyFailure?> Function(RoundAction action) onRun;

  /// Zurück.
  final VoidCallback onClose;

  /// Womit ein Ersatzhandy dazukommt.
  final RoundInvite? invite;

  @override
  ConsumerState<LeadRunView> createState() => _LeadRunViewState();
}

class _LeadRunViewState extends ConsumerState<LeadRunView> {
  /// Die offenen Blätter, das oberste zuletzt.
  final List<LeadTask> _tasks = <LeadTask>[];
  bool _isBusy = false;
  RallyFailure? _failure;

  /// Die Minuten laufen auch, wenn niemand etwas tut.
  late final Timer _tick;

  RoundSnapshot get _round => widget.round;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  void _ask(LeadTask task) => setState(() {
    _failure = null;
    _tasks.add(task);
  });

  void _back() => setState(() {
    _failure = null;
    _tasks.removeLast();
  });

  void _closeAll() => setState(() {
    _failure = null;
    _tasks.clear();
  });

  Future<bool> _run(RoundAction action, {String? said}) async {
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    final RallyFailure? failure = await widget.onRun(action);
    if (!mounted) {
      return failure == null;
    }
    setState(() {
      _isBusy = false;
      _failure = failure;
    });
    if (failure == null && said != null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(said)));
    }
    return failure == null;
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final LeadSight? lead = _round.planned?.lead;
    final DateTime now = widget.clock.now;
    final DateTime? endsAt = _round.endsAt;
    final Duration? left = endsAt == null
        ? null
        : widget.clock.remaining(endsAt);
    final List<int> short = lead == null || left == null
        ? const <int>[]
        : teamsShortOf(lead, left);
    final LeadTask? task = lead == null ? null : _tasks.lastOrNull;
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        // Das Blatt nimmt die Geste selbst.
        if (!didPop && task == null) {
          widget.onClose();
        }
      },
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: task != null,
              child: RoundPageFrame(
                title: strings.text('rally.meet.run.title'),
                backLabel: widget.backLabel,
                onBack: widget.onClose,
                children: <Widget>[
                  ...widget.notices,
                  ...RoundNewsCard.of(ref, _round),
                  _TimeCard(
                    round: _round,
                    left: left,
                    strings: strings,
                    onAsk: lead == null
                        ? null
                        : (LeadQuestion ask) => _ask(leadTask(ask)),
                  ),
                  if (short.isNotEmpty && left! > Duration.zero)
                    RallyNote(
                      symbol: OutingSymbols.clock,
                      title: strings.text('rally.lead.short'),
                      text: strings.text(
                        'rally.lead.shortBody',
                        params: <String, String>{
                          'teams': joinedNames(strings, <String>[
                            for (final int no in short) teamName(strings, no),
                          ]),
                        },
                      ),
                      isGold: true,
                      child: RoundQuietButton(
                        key: LeadRunView.shortKey,
                        label: strings.text('rally.lead.shortHelp'),
                        ground: context.factColors.surface,
                        onPressed: () => _ask(leadTask(LeadQuestion.time)),
                      ),
                    ),
                  if (lead?.message case final SentMessage message)
                    _sent(strings, message),
                  if (lead != null)
                    _teams(
                      strings,
                      lead,
                      widget.isLive ? now : _round.serverNow,
                    ),
                  WholeWordText(
                    strings.text('rally.lead.noMap'),
                    style: roundText(context.factColors),
                  ),
                  RoundQuietButton(
                    key: LeadRunView.moreKey,
                    label: strings.text('rally.lead.more'),
                    onPressed: () => _ask(leadTask(LeadQuestion.more)),
                  ),
                ],
              ),
            ),
          ),
          if (task != null) ...<Widget>[
            const Positioned.fill(
              child: ModalBarrier(dismissible: false, color: Color(0x66000000)),
            ),
            Positioned.fill(
              child: LeadRunSheet(
                key: ValueKey<LeadTask>(task),
                task: task,
                round: _round,
                lead: lead!,
                now: widget.isLive ? now : _round.serverNow,
                left: left,
                short: short,
                invite: widget.invite,
                strings: strings,
                failure: _failure,
                isBusy: _isBusy,
                onRun: _run,
                onAsk: _ask,
                onBack: _tasks.length > 1 ? _back : null,
                onDone: _tasks.length > 1 ? _back : _closeAll,
                onClose: _closeAll,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sent(AppStrings strings, SentMessage sent) {
    final int read = sent.readBy.length;
    final int total = _round.teams.length;
    return RallyNote(
      symbol: AppSymbols.speechBubble,
      title: strings.text(
        'rally.lead.message.quote',
        params: <String, String>{
          'text': leadMessageText(strings, sent.message),
        },
      ),
      text: strings.text(
        read == 0
            ? 'rally.lead.read.none'
            : read >= total
            ? 'rally.lead.read.all'
            : 'rally.lead.read.some',
        params: <String, String>{'n': '$read', 'total': '$total'},
      ),
    );
  }

  Widget _teams(AppStrings strings, LeadSight lead, DateTime now) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: <Widget>[
      Semantics(
        header: true,
        child: WholeWordText(
          strings.text('rally.lead.teams'),
          style: roundHeading(context.factColors, 20),
        ),
      ),
      MeetRows(<Widget>[
        for (final RoundTeam team in _round.teams)
          if (lead.team(team.no) case final LeadTeam seen)
            _TeamRow(
              key: LeadRunView.teamKey(team.no),
              team: team,
              seen: seen,
              next: seen.open.isEmpty
                  ? null
                  : lead.station(seen.open.first)?.place,
              hasPhone: _round.phoneOf(team.no) != null,
              now: now,
              strings: strings,
              onTap: () => _ask(leadTask(LeadQuestion.team, team: team.no)),
            ),
      ]),
    ],
  );
}

/// Restzeit, Balken und die drei Knöpfe.
class _TimeCard extends StatelessWidget {
  const _TimeCard({
    required this.round,
    required this.left,
    required this.strings,
    required this.onAsk,
  });

  /// Darunter wird die Zahl rot.
  static const int _fewMinutes = 20;

  final RoundSnapshot round;
  final Duration? left;
  final AppStrings strings;
  final ValueChanged<LeadQuestion>? onAsk;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Duration? left = this.left;
    final int minutes = left == null ? 0 : minutesOf(left);
    final bool isUp = left == Duration.zero;
    final (String title, String text) = left == null
        ? (
            strings.text('rally.lead.noLimit'),
            strings.text('rally.lead.noLimitBody'),
          )
        : isUp
        ? (strings.text('rally.lead.timeUp'), strings.text('rally.last.body'))
        : (
            strings.text(
              'rally.lead.minutes',
              params: <String, String>{'n': '$minutes'},
            ),
            strings.text(
              'rally.lead.endsAt',
              params: <String, String>{
                'time': cityClockText(context, round, round.endsAt!),
              },
            ),
          );
    final Duration? limit = round.limit;
    return RoundCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          Semantics(
            container: true,
            header: true,
            label: left == null || isUp
                ? null
                : '${strings.plural('rally.lead.minutesLeft', minutes)}, $text',
            excludeSemantics: left != null && !isUp,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 2,
              children: <Widget>[
                WholeWordText(
                  title,
                  style: roundHeading(
                    colors,
                    left == null || isUp ? 22 : 32,
                    color: left != null && minutes <= _fewMinutes
                        ? colors.redText
                        : null,
                  ),
                ),
                WholeWordText(text, style: roundText(colors, size: 15)),
              ],
            ),
          ),
          if (left != null && limit != null)
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(4)),
                child: LinearProgressIndicator(
                  value: 1 - left.inSeconds / limit.inSeconds,
                  minHeight: 8,
                  color: colors.red,
                  backgroundColor: colors.surface3,
                ),
              ),
            ),
          _buttons(context),
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context) {
    final List<Widget> buttons = <Widget>[
      for (final (Key key, LeadQuestion ask, AppSymbol symbol, String label)
          in <(Key, LeadQuestion, AppSymbol, String)>[
            (
              LeadRunView.messageKey,
              LeadQuestion.message,
              AppSymbols.speechBubble,
              'rally.lead.message',
            ),
            (
              LeadRunView.stationsKey,
              LeadQuestion.stations,
              BookSymbols.lock,
              'rally.lead.close',
            ),
            (
              LeadRunView.timeKey,
              LeadQuestion.time,
              OutingSymbols.clock,
              'rally.lead.time',
            ),
          ])
        _TaskButton(
          key: key,
          symbol: symbol,
          label: strings.text(label),
          onTap: onAsk == null ? null : () => onAsk!(ask),
        ),
    ];
    if (MediaQuery.textScalerOf(context).scale(10) > 13) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: buttons,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          for (final Widget button in buttons) Expanded(child: button),
        ],
      ),
    );
  }
}

/// Ein Knopf mit Zeichen über dem Wort.
class _TaskButton extends StatelessWidget {
  const _TaskButton({
    required this.symbol,
    required this.label,
    required this.onTap,
    super.key,
  });

  final AppSymbol symbol;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: colors.ink,
        backgroundColor: colors.surface2,
        minimumSize: const Size(48, 64),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        side: BorderSide(color: colors.border2, width: 1.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: <Widget>[
          TonedSymbol(symbol, size: 24),
          WholeWordText(
            label,
            textAlign: TextAlign.center,
            style: FactTypography.heading.copyWith(
              fontSize: 13.5,
              height: 1.2,
              color: colors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Wie weit ein Team ist und wann man zuletzt von ihm gehört hat.
class _TeamRow extends StatelessWidget {
  const _TeamRow({
    required this.team,
    required this.seen,
    required this.next,
    required this.hasPhone,
    required this.now,
    required this.strings,
    required this.onTap,
    super.key,
  });

  final RoundTeam team;
  final LeadTeam seen;
  final String? next;
  final bool hasPhone;
  final DateTime now;
  final AppStrings strings;
  final VoidCallback onTap;

  /// Wie es dem Team geht, in höchstens zwei Sätzen.
  String _state() {
    if (team.isFinished) {
      return strings.text('rally.meet.run.finished');
    }
    final String progress = strings.text(
      'rally.meet.run.progress',
      params: <String, String>{
        'done': '${team.done}',
        'total': '${team.total}',
      },
    );
    final String way = next == null
        ? progress
        : strings.text(
            'rally.lead.next',
            params: <String, String>{'progress': progress, 'place': next!},
          );
    final DateTime? lastSeen = seen.lastSeen;
    if (!hasPhone || lastSeen == null) {
      return '$way. ${strings.text('rally.meet.run.noPhone')}';
    }
    if (seen.isSilentAt(now)) {
      return way;
    }
    final int minutes = now.difference(lastSeen).inMinutes;
    return '$way. ${minutes < 1 ? strings.text('rally.lead.sign.now') : strings.plural('rally.lead.sign', minutes)}';
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final bool isSilent = hasPhone && seen.isSilentAt(now);
    // Bei großer Schrift braucht der Text die ganze Breite.
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 20;
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: <Widget>[
        if (isLarge)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TeamFlag(team.no, strings: strings),
          ),
        WholeWordText(
          teamName(strings, team.no),
          style: FactTypography.heading.copyWith(
            fontSize: 17,
            height: 1.25,
            color: colors.ink,
          ),
        ),
        ExcludeSemantics(
          child: _Steps(
            done: team.done,
            total: team.total,
            color: TeamFlag.colorOf(team.no),
          ),
        ),
        if (isSilent)
          WholeWordText(
            strings.text(
              'rally.lead.silent',
              params: <String, String>{
                'n': '${now.difference(seen.lastSeen!).inMinutes}',
              },
            ),
            style: roundHeading(colors, 14.5),
          ),
        WholeWordText(_state(), style: roundText(colors)),
        if (seen.isExcluded)
          WholeWordText(
            strings.text('rally.lead.excluded'),
            style: roundHeading(colors, 14.5),
          ),
      ],
    );
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        onTap: onTap,
        child: Material(
          color: isSilent
              ? Color.alphaBlend(colors.goldSoft, colors.surface)
              : Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                spacing: 12,
                children: <Widget>[
                  if (!isLarge) TeamFlag(team.no, strings: strings),
                  Expanded(child: words),
                  if (!isLarge)
                    Icon(Icons.chevron_right, size: 20, color: colors.ink3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ein Strich je Station.
class _Steps extends StatelessWidget {
  const _Steps({required this.done, required this.total, required this.color});

  final int done;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    spacing: total > 12 ? 2 : 4,
    children: <Widget>[
      for (int i = 0; i < total; i++)
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: i < done ? color : context.factColors.surface3,
              borderRadius: const BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ),
    ],
  );
}
