/// Das Ergebnis einer Station und die Karte nach der letzten,
/// `RallyPlayResult` und `RallyPlayAtFinish` im Prototyp
/// (`rally-play.jsx:1722-1914`).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/station_step.dart';
import 'package:fact_app/features/rally/presentation/own_question_text.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Richtig oder falsch, Punkte, Erklärung und der Fakt.
///
/// Die Lösung eines FACT-Rätsels steht bei einer falschen Antwort nirgends
/// (E-440, J165), die einer eigenen Frage erst nach dem Ende.
class StationResultCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const StationResultCard({
    required this.round,
    required this.station,
    required this.onNext,
    this.fact,
    this.onReport,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Die erledigte Station.
  final RoundStation station;

  /// Der Fakt dazu, `null` an einem eigenen Ort.
  final Widget? fact;

  /// Meldet, was die Leitung geschrieben hat.
  final ValueChanged<RoundStation>? onReport;

  /// Geht weiter.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool isRight = station.state == StationState.right;
    final bool isSkipped = station.state == StationState.skipped;
    final RoundQuestion? question = station.question;
    final TeamAnswer? answer = station.answers.lastOrNull;
    final OwnQuestion? own = round.planned?.summary
        .where((StationSummary each) => each.no == station.no)
        .firstOrNull
        ?.own;
    final String explanation = station.explanation ?? own?.explanation ?? '';
    final String? about = explanation.isNotEmpty
        ? explanation
        : !(question?.isOwn ?? false)
        ? strings.text('rally.answer.inFact')
        : isRight || own != null
        ? null
        : strings.text('rally.own.later');
    final Color color = isRight ? colors.catGeo : colors.ink3;
    return PlayCard(
      accent: color,
      children: <Widget>[
        PlayKicker(
          strings.text(
            'rally.play.q.kicker',
            params: <String, String>{
              'n': '${placeInRoute(round, station)}',
              'total': '${round.stationCount}',
            },
          ),
        ),
        const SizedBox(height: 4),
        PlayText(station.place, isStrong: true),
        const SizedBox(height: 16),
        ExcludeSemantics(
          child: Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(
                isRight ? Icons.check_rounded : Icons.close_rounded,
                size: 44,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Ein Satz zum Vorlesen, nicht zwei.
        MergeSemantics(
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: <Widget>[
                PlayTitle(
                  strings.text(
                    isSkipped
                        ? 'rally.score.skipped'
                        : isRight
                        ? 'rally.play.r.correct'
                        : 'rally.play.r.wrong',
                  ),
                  size: 26,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                PlayText(
                  strings.text(
                    station.points == 0
                        ? 'rally.play.r.noPoints'
                        : answer?.attempt == 2
                        ? 'rally.play.r.pointsRetry'
                        : question?.hint != null
                        ? 'rally.play.r.pointsHint'
                        : 'rally.play.r.points',
                    params: <String, String>{'n': '${station.points}'},
                  ),
                  isStrong: true,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (answer != null) ...<Widget>[
          if (isFromMate(round, answer.by)) ...<Widget>[
            PlayText(
              strings.text(
                'rally.play.r.byMate',
                params: <String, String>{
                  'name': memberName(strings, round, answer.by),
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
          PlayKicker(strings.text('rally.play.r.yours')),
          const SizedBox(height: 2),
          PlayText(answerText(strings, question, answer.value), isStrong: true),
          const SizedBox(height: 12),
        ],
        // Aufgegeben, weitergegangen oder die Zeit war um.
        if (!isRight &&
            !isSkipped &&
            question != null &&
            allowsSecondTry(question) &&
            station.answers.length == 1) ...<Widget>[
          PlayText(strings.text('rally.answer.lapsed')),
          const SizedBox(height: 12),
        ],
        if (own != null && !isRight)
          if (solutionLine(own, strings) case final String line) ...<Widget>[
            PlayText(line, isStrong: true),
            const SizedBox(height: 12),
          ],
        if (about != null) ...<Widget>[
          PlayText(about),
          const SizedBox(height: 14),
        ],
        if (station.note case final String note) ...<Widget>[
          StationNote(note, strings: strings),
          const SizedBox(height: 14),
        ],
        ?fact,
        const SizedBox(height: 16),
        PlayMainButton(
          nextLabelOf(strings, round),
          key: RoundPageKeys.next,
          onPressed: onNext,
        ),
        OwnTextsFooter(station: station, strings: strings, onReport: onReport),
      ],
    );
  }
}

/// Wohin es nach einem Stationsergebnis geht.
String nextLabelOf(AppStrings strings, RoundSnapshot round) => strings.text(
  round.currentStation != null && round.state == RoundState.running
      ? 'rally.play.r.next'
      : round.isActive
      ? 'rally.play.q.infoNext'
      : 'rally.answer.toResult',
);

/// Alle Stationen erledigt, die Runde läuft noch.
class TeamDoneCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const TeamDoneCard({
    required this.round,
    required this.isWaiting,
    required this.onShowStart,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Sind noch Antworten nicht beim Server?
  final bool isWaiting;

  /// Zeigt den Startpunkt in der Karten-App.
  final VoidCallback onShowStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return PlayCard(
      accent: context.factColors.red,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: PlayTitle(strings.text('rally.done.title')),
        ),
        const SizedBox(height: 8),
        PlayText(
          strings.text(switch ((round.planned != null, isWaiting)) {
            (true, true) => 'rally.done.plannedWaiting',
            (true, false) => 'rally.done.planned',
            (false, true) => 'rally.done.waiting',
            (false, false) => 'rally.done.body',
          }),
        ),
        if (round.teams.length > 1) ...<Widget>[
          const SizedBox(height: 16),
          PlayKicker(strings.text('rally.play.fin.teams')),
          for (final RoundTeam team in round.teams)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PlayText(
                '${teamLabel(strings, team.no).emoji} '
                '${teamLabel(strings, team.no).name}: '
                '${team.isFinished ? strings.text('rally.done.finished') : strings.text('rally.play.fin.onWay', params: <String, String>{'done': '${team.done}', 'total': '${team.total}'})}',
              ),
            ),
        ],
        const SizedBox(height: 16),
        PlayOutlineButton(
          strings.text('rally.quick.backToStart'),
          onPressed: onShowStart,
        ),
      ],
    );
  }
}
