import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/answer_report_sheet.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_pieces.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die letzte Frage und was die KI dazu sagte, `screen-wallet.jsx:1592-1605`.
/// Dazu, was die Quelle nicht hat: dass es eine KI war, woher es stammt, und
/// der Weg zum Melden.
class PlaceAnswerCard extends ConsumerStatefulWidget {
  /// Erzeugt die Karte.
  const PlaceAnswerCard({
    required this.questionKey,
    required this.answer,
    required this.isNew,
    required this.accent,
    super.key,
  });

  /// „Antwort melden“.
  static const Key reportKey = Key('place-answer-report');

  /// Konto und Geschichte.
  final PlaceQuestionKey questionKey;

  /// Die Antwort.
  final PlaceAnswer answer;

  /// Ob sie eben erst kam und deshalb angesagt wird.
  final bool isNew;

  /// Die Farbe der Kategorie oder der Stadt.
  final Color accent;

  @override
  ConsumerState<PlaceAnswerCard> createState() => _PlaceAnswerCardState();
}

class _PlaceAnswerCardState extends ConsumerState<PlaceAnswerCard> {
  bool _hasJustReported = false;
  bool _hasLinkFailed = false;

  Future<void> _open(Uri link) async {
    final bool isOpen = await ref.read(linkOpenerProvider).open(link);
    if (mounted) {
      setState(() => _hasLinkFailed = !isOpen);
    }
  }

  Future<void> _report() async {
    final bool isNew = await showAnswerReportSheet(context, widget.questionKey);
    if (mounted) {
      setState(() => _hasJustReported = isNew);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final PlaceAnswer answer = widget.answer;
    final Locale language = Locale(answer.languageCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          strings.language.code == 'de'
              ? '„${answer.question}“'
              : '“${answer.question}”',
          semanticsLabel: strings.text(
            'placeQuestions.yourQuestion',
            params: <String, String>{'question': answer.question},
          ),
          style: FactTypography.heading.copyWith(
            fontSize: 14,
            height: 1.4,
            color: colors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          decoration: BoxDecoration(
            color: widget.accent.withAlpha(0x14),
            border: Border.all(color: widget.accent.withAlpha(0x44)),
            borderRadius: const BorderRadius.all(Radius.circular(14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Zusammen, damit vor dem Text zu hören ist, wer hier spricht.
              MergeSemantics(
                child: Semantics(
                  liveRegion: widget.isNew,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        strings.text('placeQuestions.answer'),
                        style: FactTypography.heading.copyWith(
                          fontSize: 12,
                          color: colors.ink2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text.rich(
                        TextSpan(text: answer.text, locale: language),
                        style: FactTypography.bodyText.copyWith(
                          fontSize: 15,
                          height: 1.55,
                          color: colors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final AnswerSource source in answer.sources)
                _source(strings, colors, source),
              if (_hasLinkFailed)
                PlaceNotice(
                  strings.text('placeQuestions.linkFailed'),
                  isProblem: true,
                ),
              if (answer.isReported)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: PlaceNotice(
                    strings.text(
                      _hasJustReported
                          ? 'placeQuestions.reported'
                          : 'placeQuestions.alreadyReported',
                    ),
                  ),
                )
              else
                PlaceTextButton(
                  key: PlaceAnswerCard.reportKey,
                  label: strings.text('placeQuestions.report'),
                  icon: Icons.flag_outlined,
                  onPressed: () => unawaited(_report()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// „Aus: Ortsblatt, Bau des Turms“, darunter die Quelle, wenn es eine gibt.
  Widget _source(AppStrings strings, FactColors colors, AnswerSource source) {
    final TextStyle style = FactTypography.bodyText.copyWith(
      fontSize: 13,
      height: 1.45,
      color: colors.ink2,
    );
    // Der Abschnitt kann in einer anderen Sprache stehen als die App. Der
    // Vorleser braucht das genau dort, nicht für den ganzen Satz.
    const String gap = '\n';
    final List<String> around = strings
        .text(
          'placeQuestions.fromSheet',
          params: const <String, String>{'heading': gap},
        )
        .split(gap);
    final Uri? link = source.link;
    return Padding(
      padding: EdgeInsets.only(bottom: link == null ? 8 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (source.isSheet)
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: around.first),
                  TextSpan(
                    text: source.heading,
                    locale: Locale(source.languageCode),
                  ),
                  TextSpan(text: around.last),
                ],
              ),
              style: style,
            )
          else
            Text(strings.text('placeQuestions.fromStory'), style: style),
          if (link != null)
            MergeSemantics(
              child: Semantics(
                link: true,
                child: PlaceTextButton(
                  label: source.name ?? link.host,
                  icon: Icons.open_in_new_rounded,
                  onPressed: () => unawaited(_open(link)),
                ),
              ),
            )
          else if (source.name case final String name)
            Text(name, style: style),
        ],
      ),
    );
  }
}
