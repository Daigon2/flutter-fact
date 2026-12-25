/// Was die Leitung mitteilt, in Worten (R17): Nachricht, mehr Zeit, geschlossene
/// Station, geänderte Punkte. Die Teams lesen es oben auf ihrer Seite.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/symbols/outing_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/application/news_reading.dart';
import 'package:fact_app/features/rally/domain/entities/round_lead.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/meet_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/tap_pause.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein fertiger Satz der Leitung in der Sprache dieses Handys.
String leadPhraseText(AppStrings strings, LeadPhrase phrase) =>
    strings.text('rally.lead.phrase.${phrase.name}');

/// Was in [message] steht.
String leadMessageText(AppStrings strings, LeadMessage message) =>
    message.text ??
    switch (message.phrase) {
      final LeadPhrase phrase => leadPhraseText(strings, phrase),
      null => strings.text('rally.lead.phrase.unknown'),
    };

/// „50 Punkte dazu“ oder „50 Punkte weg“.
String pointsText(AppStrings strings, int points) => strings.plural(
  points < 0 ? 'rally.lead.points.minus' : 'rally.lead.points.plus',
  points.abs(),
);

/// Wann es ist, auf der Uhr der Stadt.
String cityClockText(BuildContext context, RoundSnapshot round, DateTime at) {
  final DateTime there = at.toUtc().add(round.planned!.cityOffset);
  return clockText(context, there.hour * 60 + there.minute);
}

/// Eine Karte mit Zeichen, Überschrift und Satz.
class RallyNote extends StatelessWidget {
  /// Erzeugt sie.
  const RallyNote({
    required this.symbol,
    required this.title,
    this.text,
    this.isGold = false,
    this.isLive = false,
    this.child,
    super.key,
  });

  /// Das Zeichen. Es ist stumm.
  final AppSymbol symbol;

  /// Die Überschrift.
  final String title;

  /// Der Satz darunter.
  final String? text;

  /// Auf goldenem Grund, wenn jemand etwas tun oder wissen soll.
  final bool isGold;

  /// Liest der Vorleser sie vor, sobald sie erscheint?
  final bool isLive;

  /// Darunter, meist ein Knopf.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isGold ? colors.goldSoft : colors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(
          color: isGold ? colors.gold.withValues(alpha: 0.45) : colors.border,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: <Widget>[
            Semantics(
              container: true,
              liveRegion: isLive,
              child: NoteLine(symbol: symbol, title: title, text: text),
            ),
            ?child,
          ],
        ),
      ),
    );
  }
}

/// Zeichen links, Überschrift und Satz daneben.
class NoteLine extends StatelessWidget {
  /// Erzeugt die Zeile.
  const NoteLine({
    required this.symbol,
    required this.title,
    this.text,
    super.key,
  });

  /// Das Zeichen.
  final AppSymbol symbol;

  /// Die Überschrift.
  final String title;

  /// Der Satz.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 3,
      children: <Widget>[
        WholeWordText(title, style: roundHeading(colors, 16)),
        if (text case final String text)
          WholeWordText(
            text,
            style: roundText(colors, size: 15, color: colors.ink),
          ),
      ],
    );
    // Bei großer Schrift nähme das Zeichen dem Text zu viel Breite.
    if (MediaQuery.textScalerOf(context).scale(10) > 20) {
      return words;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: <Widget>[
        TonedSymbol(symbol, size: 24),
        Expanded(child: words),
      ],
    );
  }
}

/// Alles Neue, das diese Person noch nicht weggetippt hat. Ein Knopf für alles:
/// Wer eine Stunde ohne Netz war, soll nicht zehn Karten schließen.
class RoundNewsCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const RoundNewsCard({required this.round, required this.unread, super.key});

  /// „Gelesen“.
  static const Key readKey = Key('round-news-read');

  /// Die Karte zu [round], leer ohne etwas Neues.
  static List<Widget> of(WidgetRef ref, RoundSnapshot round) {
    final List<RoundNews> unread = unreadNews(
      round,
      ref.watch(newsReadingProvider),
    );
    return <Widget>[
      if (unread.isNotEmpty) RoundNewsCard(round: round, unread: unread),
    ];
  }

  /// Die laufende geplante Runde.
  final RoundSnapshot round;

  /// Was noch niemand gelesen hat, mindestens eins.
  final List<RoundNews> unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final TimeExtended? newestTime = unread
        .whereType<TimeExtended>()
        .lastOrNull;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.goldSoft,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(
          color: colors.gold.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: <Widget>[
            for (final RoundNews news in unread)
              // Von zwei Verlängerungen zählt nur das letzte Ende.
              if (news is! TimeExtended || identical(news, newestTime))
                Semantics(
                  key: ValueKey<int>(news.no),
                  container: true,
                  liveRegion: true,
                  child: _line(context, strings, news),
                ),
            RoundQuietButton(
              key: readKey,
              label: strings.text('rally.news.read'),
              ground: colors.surface,
              onPressed: () {
                // Gleich rückt alles darunter nach oben.
                TapPause.startAround(context);
                ref
                    .read(newsReadingProvider.notifier)
                    .read(round.id, unread.last.no);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, AppStrings strings, RoundNews news) {
    String text(String key, [Map<String, String> params = const {}]) =>
        strings.text(key, params: params);
    // Eine zweite Leitung liest auch, was ein anderes Team betrifft.
    String forTeam(int team, String own, String other) =>
        team == round.myTeam ? own : '${teamName(strings, team)}: $other';
    switch (news) {
      case LeadMessage():
        final String? name = round.memberOf(news.by)?.name;
        return NoteLine(
          symbol: AppSymbols.speechBubble,
          title: name == null
              ? text('rally.news.messageLead')
              : text('rally.news.message', <String, String>{'name': name}),
          text: leadMessageText(strings, news),
        );
      case TimeExtended(:final DateTime endsAt):
        return NoteLine(
          symbol: OutingSymbols.clock,
          title: text('rally.news.time'),
          text: text('rally.lead.time.added', <String, String>{
            'time': cityClockText(context, round, endsAt),
          }),
        );
      case StationWasClosed(:final String place):
        return NoteLine(
          symbol: BookSymbols.lock,
          title: text('rally.news.closed'),
          text: text('rally.news.closedBody', <String, String>{'place': place}),
        );
      case PointsAdjusted(:final int team, :final PointsAdjustment adjustment):
        final String points = pointsText(strings, adjustment.points);
        return NoteLine(
          symbol: BookSymbols.pencil,
          title: forTeam(team, points, points),
          text: adjustment.reason,
        );
      case ScoringChanged(:final int team, isExcluded: true):
        return NoteLine(
          symbol: AppSymbols.medal,
          title: forTeam(
            team,
            text('rally.news.excluded'),
            text('rally.lead.excluded'),
          ),
          text: team == round.myTeam ? text('rally.news.excludedBody') : null,
        );
      case ScoringChanged(:final int team):
        return NoteLine(
          symbol: AppSymbols.medal,
          title: forTeam(
            team,
            text('rally.news.readmitted'),
            text('rally.news.back'),
          ),
          text: team == round.myTeam ? text('rally.news.readmittedBody') : null,
        );
    }
  }
}
