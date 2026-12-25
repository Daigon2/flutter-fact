/// Eine Schätzfrage an ihrer Station: das Zahlenfeld und die Karte danach.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_reveal.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/typed_number.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/question_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/reveal_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/station_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ein Feld für eine Zahl. Was keine wird, steht gleich darunter: Sie geht nur
/// einmal hinaus.
class GuessField extends StatelessWidget {
  /// Erzeugt es.
  const GuessField({required this.field, required this.strings, super.key});

  /// Das Eingabefeld.
  static const Key inputKey = Key('rally-guess');

  /// Länger ist keine erlaubte Zahl.
  static const int _maxLength = 20;

  /// Was die Seite damit macht.
  final AnswerField field;

  /// Die Texte.
  final AppStrings strings;

  /// Lässt sich [draft] abschicken?
  static bool isReadable(String draft, AppStrings strings) =>
      readGuess(draft, strings.language.code) != null;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String draft = field.draft.trim();
    final bool isBad = !isHalfNumber(draft) && !isReadable(draft, strings);
    OutlineInputBorder border(Color color, [double width = 1.5]) =>
        OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PlayText(strings.text('rally.guess.label'), isStrong: true),
        const SizedBox(height: 6),
        Semantics(
          label: strings.text('rally.guess.label'),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 2,
            child: TextFormField(
              key: inputKey,
              initialValue: field.draft,
              enabled: field.enabled,
              onChanged: field.onChanged,
              onFieldSubmitted: (_) => field.onSubmitted(),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              textInputAction: TextInputAction.done,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp('[0-9.,+-]')),
                LengthLimitingTextInputFormatter(_maxLength),
              ],
              style: FactTypography.mono.copyWith(
                fontSize: 24,
                color: colors.ink,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: colors.surface2,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                disabledBorder: border(colors.border),
                enabledBorder: border(isBad ? colors.red : colors.border2),
                focusedBorder: border(colors.red, 2),
              ),
            ),
          ),
        ),
        if (isBad) ...<Widget>[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: WholeWordText(
              strings.text('rally.guess.unreadable'),
              style: FactTypography.bodyEmphasis.copyWith(
                fontSize: 14,
                height: 1.4,
                color: colors.redText,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Der Tipp steht. Wie nah er war, zeigt erst das Finale.
class GuessCard extends StatelessWidget {
  /// Erzeugt die Karte.
  const GuessCard({
    required this.round,
    required this.station,
    required this.strings,
    required this.nextLabel,
    required this.onNext,
    this.onReport,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Station mit dem Tipp.
  final RoundStation station;

  /// Die Texte.
  final AppStrings strings;

  /// Was der Knopf sagt.
  final String nextLabel;

  /// Geht weiter.
  final VoidCallback onNext;

  /// Meldet, was die Leitung geschrieben hat.
  final ValueChanged<RoundStation>? onReport;

  @override
  Widget build(BuildContext context) {
    final TeamAnswer? answer = station.answers.lastOrNull;
    final EstimateResult? result = round.planned?.summary
        .where((StationSummary each) => each.no == station.no)
        .firstOrNull
        ?.estimate;
    final TeamGuess? guess = result?.guesses
        .where((TeamGuess each) => each.team == round.myTeam)
        .firstOrNull;
    return PlayCard(
      accent: context.factColors.gold,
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
        const SizedBox(height: 14),
        const ExcludeSemantics(
          child: Center(child: TonedSymbol(AppSymbols.target, size: 64)),
        ),
        const SizedBox(height: 10),
        MergeSemantics(
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: <Widget>[
                PlayTitle(
                  strings.text('rally.guess.done'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                PlayText(
                  strings.text(
                    result == null ? 'rally.guess.later' : 'rally.own.solution',
                    params: <String, String>{
                      if (result?.value != null)
                        'answer': planNumberText(
                          result!.value!,
                          strings.language,
                        ),
                    },
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        PlayText(station.question?.text ?? '', isStrong: true),
        const SizedBox(height: 10),
        if (answer != null) ...<Widget>[
          PlayKicker(strings.text('rally.guess.yours')),
          const SizedBox(height: 2),
          PlayText(answer.value, isStrong: true),
          if (result != null && guess != null)
            PlayText(
              '${offByText(strings, result, guess)}, '
              '${strings.plural('rally.play.end.points', station.points)}',
            ),
          const SizedBox(height: 14),
        ],
        if (station.explanation case final String text
            when text.isNotEmpty) ...<Widget>[
          PlayText(text),
          const SizedBox(height: 14),
        ],
        if (station.note case final String note) ...<Widget>[
          StationNote(note, strings: strings),
          const SizedBox(height: 14),
        ],
        PlayMainButton(nextLabel, key: RoundPageKeys.next, onPressed: onNext),
        OwnTextsFooter(station: station, strings: strings, onReport: onReport),
      ],
    );
  }
}
