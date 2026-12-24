/// Der Kopf unterwegs: Team, Punkte, Restzeit, Fortschritt
/// (`rally-play.jsx:1172-1430`).
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Kopf.
class RoundStatusCard extends ConsumerWidget {
  /// Erzeugt den Kopf.
  const RoundStatusCard({
    required this.round,
    required this.clock,
    required this.isOld,
    required this.onShowScore,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Uhr des Servers.
  final RoundClock clock;

  /// Wird der Stand gerade neu gelesen?
  final bool isOld;

  /// Öffnet die Punkte.
  final VoidCallback onShowScore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final int done = round.countingStations
        .where((RoundStation station) => station.state.isSettled)
        .length;
    final int? team = round.teamCount > 1 ? round.myTeam : null;
    final DateTime? endsAt = round.state == RoundState.running
        ? round.endsAt
        : null;
    return PlayCard(
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            if (team != null)
              PlayText(
                '${teamLabel(strings, team).emoji} '
                '${teamLabel(strings, team).name}',
                isStrong: true,
              ),
            if (endsAt != null) _TimeLeft(clock: clock, endsAt: endsAt),
            PlayLink(
              strings.text('rally.quick.score.button'),
              key: RoundPageKeys.score,
              onPressed: onShowScore,
            ),
          ],
        ),
        const SizedBox(height: 6),
        PlayText(
          <String>[
            strings.text(
              'rally.play.status.progress',
              params: <String, String>{
                'done': '$done',
                'total': '${round.stationCount}',
              },
            ),
            if (isOld) strings.text('rally.sync.refreshing'),
          ].join(' · '),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(4)),
            child: LinearProgressIndicator(
              value: round.stationCount == 0 ? 0 : done / round.stationCount,
              minHeight: 8,
              color: colors.red,
              backgroundColor: colors.surface3,
            ),
          ),
        ),
      ],
    );
  }
}

/// Die Restzeit. Sie zählt für sich, damit nicht die ganze Seite jede Sekunde
/// neu gebaut wird.
class _TimeLeft extends ConsumerStatefulWidget {
  const _TimeLeft({required this.clock, required this.endsAt});

  final RoundClock clock;
  final DateTime endsAt;

  @override
  ConsumerState<_TimeLeft> createState() => _TimeLeftState();
}

class _TimeLeftState extends ConsumerState<_TimeLeft> {
  late final Timer _tick = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _tick;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final Duration left = widget.clock.remaining(widget.endsAt);
    // Aufgerundet: „noch 1 Min.“ heißt nie „schon vorbei“.
    final int minutes = (left.inSeconds / 60).ceil();
    final bool isShort = minutes <= 5;
    final String inMinutes = strings.text(
      'rally.time.left',
      params: <String, String>{'n': '$minutes'},
    );
    final Color ground = isShort ? colors.redFill : colors.surface3;
    return Semantics(
      // Vorgelesen wird es einmal, beim Eintritt in die letzten fünf Minuten.
      liveRegion: minutes == 5,
      container: true,
      excludeSemantics: true,
      label: minutes == 5 ? strings.text('rally.time.five') : inMinutes,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: ground,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Text(
          isShort
              ? strings.text(
                  'rally.time.seconds',
                  params: <String, String>{
                    'time':
                        '${left.inMinutes}:'
                        '${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                  },
                )
              : inMinutes,
          style: FactTypography.heading.copyWith(
            fontSize: 14,
            color: readableInkOn(
              isShort ? Colors.white : colors.ink,
              grounds: <Color>[ground],
            ),
          ),
        ),
      ),
    );
  }
}
