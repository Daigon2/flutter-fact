/// Die Frage einer Station und die Antwort, die auf Netz wartet,
/// `RallyPlayQuestion` im Prototyp (`rally-play.jsx:1519-1720`).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/station_step.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was das Eingabefeld braucht.
final class AnswerField {
  /// Erzeugt den Wert.
  const AnswerField({
    required this.station,
    required this.draft,
    required this.enabled,
    required this.onChanged,
    required this.onSubmitted,
  });

  /// Die Station mit ihrer Frage.
  final RoundStation station;

  /// Die bisherige Eingabe, bei einer Auswahl die Kennung.
  final String draft;

  /// Nimmt das Feld gerade etwas an?
  final bool enabled;

  /// Meldet jede Änderung.
  final ValueChanged<String> onChanged;

  /// Meldet „Fertig“ auf der Tastatur.
  final VoidCallback onSubmitted;
}

/// Die Frage mit Hinweis, Eingabe und Knopf.
class QuestionCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const QuestionCard({
    required this.round,
    required this.station,
    required this.isSecondTry,
    required this.isSending,
    required this.hintNeedsNet,
    required this.canSend,
    required this.input,
    required this.onSend,
    required this.onHint,
    required this.onSkip,
    this.onShowPlace,
    this.onReport,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Station.
  final RoundStation station;

  /// Bleibt nur noch der zweite Versuch?
  final bool isSecondTry;

  /// Ist die Antwort gerade unterwegs?
  final bool isSending;

  /// Kam der Hinweis eben nicht durch?
  final bool hintNeedsNet;

  /// Steht etwas da, das hinaus darf?
  final bool canSend;

  /// Das Eingabefeld.
  final Widget input;

  /// Schickt die Antwort ab.
  final VoidCallback onSend;

  /// Deckt den Hinweis auf.
  final VoidCallback? onHint;

  /// Lässt aus oder verzichtet auf den zweiten Versuch.
  final VoidCallback? onSkip;

  /// Zeigt den Ort in der Karten-App. Nur, wenn man ihn für die Frage nicht
  /// erreicht haben muss.
  final VoidCallback? onShowPlace;

  /// Meldet, was die Leitung geschrieben hat.
  final ValueChanged<RoundStation>? onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundQuestion? question = station.question;
    final TeamAnswer? wrong = isSecondTry ? station.answers.lastOrNull : null;
    final String? hint = question?.hint;
    return PlayCard(
      accent: context.factColors.red,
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
        const SizedBox(height: 6),
        PlayTitle(station.place, size: 20),
        const SizedBox(height: 4),
        if (onShowPlace case final VoidCallback onShowPlace)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PlayLink(
              strings.text('rally.play.way.maps'),
              key: RoundPageKeys.maps,
              onPressed: onShowPlace,
            ),
          )
        else
          Semantics(
            liveRegion: true,
            child: PlayText(strings.text('rally.play.q.arrived')),
          ),
        const SizedBox(height: 14),
        if (station.text.isNotEmpty) ...<Widget>[
          StationWords(station.text),
          const SizedBox(height: 14),
        ],
        PlayText(question?.text ?? '', isStrong: true),
        const SizedBox(height: 14),
        if (wrong != null) ...<Widget>[
          PlayNotice(
            strings.text(
              isFromMate(round, wrong.by)
                  ? 'rally.answer.mateWrong'
                  : 'rally.answer.wrong',
              params: <String, String>{
                'answer': answerText(strings, question, wrong.value),
                'name': memberName(strings, round, wrong.by),
              },
            ),
          ),
          const SizedBox(height: 10),
          PlayKicker(strings.text('rally.play.q.retryBadge')),
          const SizedBox(height: 4),
          PlayText(strings.text('rally.play.q.retryBody')),
          const SizedBox(height: 14),
        ],
        if (hint != null) ...<Widget>[
          PlayKicker(strings.text('rally.play.q.hintTitle')),
          const SizedBox(height: 4),
          PlayText(hint),
          const SizedBox(height: 14),
        ],
        input,
        const SizedBox(height: 4),
        PlayMainButton(
          strings.text(
            isSending ? 'rally.play.q.sending' : 'rally.play.q.submit',
          ),
          key: RoundPageKeys.send,
          onPressed: canSend ? onSend : null,
        ),
        const SizedBox(height: 8),
        PlayText(
          strings.text(
            question?.isEstimate ?? false
                ? 'rally.guess.rule'
                : 'rally.play.q.teamRule',
          ),
          textAlign: TextAlign.center,
        ),
        if (hintNeedsNet) ...<Widget>[
          const SizedBox(height: 8),
          PlayNotice(strings.text('rally.hint.offline')),
        ],
        if (hint == null && (question?.hasHint ?? false))
          PlayLink(
            strings.text('rally.play.q.hint'),
            key: RoundPageKeys.hint,
            onPressed: onHint,
          ),
        PlayLink(
          strings.text(isSecondTry ? 'rally.answer.giveUp' : 'rally.way.skip'),
          key: isSecondTry ? RoundPageKeys.giveUp : RoundPageKeys.skip,
          onPressed: onSkip,
        ),
        OwnTextsFooter(station: station, strings: strings, onReport: onReport),
      ],
    );
  }
}

/// Die Antwort wartet auf Netz. Das Team darf weitergehen.
class SentCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const SentCard({
    required this.round,
    required this.station,
    required this.onNext,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Station.
  final RoundStation station;

  /// Geht weiter.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final RoundQuestion? question = station.question;
    final bool isLast = round.stations.last.no == station.no;
    return PlayCard(
      accent: context.factColors.gold,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: PlayTitle(strings.text('rally.sent.title'), size: 20),
        ),
        const SizedBox(height: 8),
        PlayText(strings.text('rally.sent.body')),
        // Beim ersten Versuch einer Frage, die zwei hat.
        if (!isLast &&
            question != null &&
            allowsSecondTry(question) &&
            station.answers.isEmpty) ...<Widget>[
          const SizedBox(height: 8),
          PlayText(strings.text('rally.sent.secondTry')),
        ],
        const SizedBox(height: 16),
        PlayMainButton(
          strings.text(isLast ? 'rally.play.q.infoNext' : 'rally.play.r.next'),
          key: RoundPageKeys.next,
          onPressed: onNext,
        ),
      ],
    );
  }
}
