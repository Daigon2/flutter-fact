/// Was die Leitung für eine Station geschrieben hat, so wie die Teams es sehen
/// (R15). Alles ist reiner Text, auch eine Adresse lässt sich nicht antippen:
/// Kein fremder Link soll aus einer Rallye herausführen.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Text zu einer Station.
class StationWords extends StatelessWidget {
  /// Zeigt [text].
  const StationWords(this.text, {super.key});

  /// Der Text.
  final String text;

  @override
  Widget build(BuildContext context) => WholeWordText(
    text,
    style: FactTypography.bodyText.copyWith(
      fontSize: 17,
      height: 1.45,
      color: context.factColors.ink,
    ),
  );
}

/// Die Nachricht, die erst nach der Station kommt (T114).
class StationNote extends StatelessWidget {
  /// Zeigt [note].
  const StationNote(this.note, {required this.strings, super.key});

  /// Die Nachricht.
  final String note;

  /// Die Texte.
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => RoundNotice(
    symbol: BookSymbols.envelope,
    title: strings.text('rally.own.note'),
    text: note,
    tone: RoundTone.gold,
  );
}

/// Unter eigenen Texten: in welcher Sprache sie sind, wenn es nicht die der App
/// ist (T111), und der Weg, sie zu melden.
class OwnTextsFooter extends StatelessWidget {
  /// Erzeugt die Zeilen.
  const OwnTextsFooter({
    required this.station,
    required this.strings,
    required this.onReport,
    super.key,
  });

  /// „Text melden“.
  static const Key reportKey = Key('station-report');

  /// Die Station.
  final RoundStation station;

  /// Die Texte.
  final AppStrings strings;

  /// Meldet sie. `null`: Es gibt keinen Weg dorthin.
  final ValueChanged<RoundStation>? onReport;

  @override
  Widget build(BuildContext context) {
    final String? note = writtenInText(station.writtenIn, strings);
    final ValueChanged<RoundStation>? report = station.hasOwnTexts
        ? onReport
        : null;
    if (note == null && report == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: PlayText(note, textAlign: TextAlign.center),
          ),
        if (report != null)
          Center(
            child: TextButton(
              key: reportKey,
              onPressed: () => report(station),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: context.factColors.ink3Text,
              ),
              child: WholeWordText(
                strings.text('rally.own.report'),
                textAlign: TextAlign.center,
                style: FactTypography.bodyText.copyWith(fontSize: 13.5),
              ),
            ),
          ),
      ],
    );
  }
}

/// „Auf Deutsch geschrieben“, `null`, wenn die Texte in der Sprache der App
/// sind oder in einer, die sie nicht kennt.
String? writtenInText(String? languageCode, AppStrings strings) =>
    languageCode == null || languageCode == strings.language.code
    ? null
    : switch (AppLanguage.fromCode(languageCode)) {
        AppLanguage.de => strings.text('rally.own.writtenInGerman'),
        AppLanguage.en => strings.text('rally.own.writtenInEnglish'),
        null => null,
      };

/// Eine Station ohne Frage. Der Text bleibt stehen, bis die Person weitergeht
/// (T112).
class VisitCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const VisitCard({
    required this.round,
    required this.station,
    required this.nextLabel,
    required this.onNext,
    this.fact,
    this.onReport,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Die Station.
  final RoundStation station;

  /// Was der Knopf sagt.
  final String nextLabel;

  /// Geht weiter.
  final VoidCallback onNext;

  /// Die Geschichte dieses Orts, `null` ohne eine.
  final Widget? fact;

  /// Meldet die Texte.
  final ValueChanged<RoundStation>? onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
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
        const SizedBox(height: 6),
        PlayTitle(station.place, size: 20),
        const SizedBox(height: 12),
        if (station.text.isNotEmpty) ...<Widget>[
          StationWords(station.text),
          const SizedBox(height: 12),
        ],
        Semantics(
          liveRegion: true,
          child: PlayText(
            strings.text(
              station.text.isEmpty ? 'rally.visit.empty' : 'rally.visit.body',
            ),
          ),
        ),
        if (station.note case final String note) ...<Widget>[
          const SizedBox(height: 14),
          StationNote(note, strings: strings),
        ],
        if (fact case final Widget fact) ...<Widget>[
          const SizedBox(height: 14),
          fact,
        ],
        const SizedBox(height: 16),
        PlayMainButton(nextLabel, key: RoundPageKeys.next, onPressed: onNext),
        OwnTextsFooter(station: station, strings: strings, onReport: onReport),
      ],
    );
  }
}
