import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/reveal_in_row.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/leaderboard.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:fact_app/features/progression/presentation/widgets/player_card_sheet.dart';
import 'package:fact_app/features/progression/presentation/widgets/ranked_medal_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Inhalt des Bereichs „Rangliste“ im Profil, `RnkLeaderboard` in
/// `screen-profil.jsx:74-226` (P10, Filter P24).
///
/// Oben Woche oder Gesamt und die Städte, darunter die Liste und, wenn man
/// nicht darin steht, der eigene Platz in genau dieser Liste. Was abweicht,
/// steht in `docs/rebuild/p10-rangliste.md` und `p24-rangliste.md`.
class LeaderboardSection extends ConsumerWidget {
  /// Erzeugt den Bereich.
  const LeaderboardSection({
    this.cities = const <RankingCity>[],
    this.playerActions,
    super.key,
  });

  /// Die Städte für die Filter, in dieser Reihenfolge nach „Global“. Die App
  /// reicht die freigeschalteten Städte herein (Regel 8).
  final List<RankingCity> cities;

  /// Melden und Blockieren auf der Spielerkarte eines anderen (P84). Die App
  /// reicht sie herein, weil sie `moderation` gehören (Regel 8). Die eigene
  /// Karte bekommt sie nicht.
  final PlayerCardActions? playerActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final LeaderboardFilter filter = ref.watch(leaderboardFilterProvider);
    final LeaderboardKey key = (account: account, filter: filter);
    final AsyncValue<List<RankedPlayer>> top = ref.watch(
      leaderboardProvider(key),
    );
    final RankedPlayer? own = ref
        .watch(ownRankedPlayerProvider(key))
        .valueIfCurrent;
    final List<RankedPlayer>? players = top.value;
    // Beim Wechsel des Filters steht die alte Liste nicht unter dem neuen
    // Knopf: ein anderer Schlüssel ist ein neuer Stand, also „Lädt …“.
    final Leaderboard? board = players == null
        ? null
        : arrangeLeaderboard(top: players, own: own);
    final RankedPlayer? ownBelow = board?.ownBelow;
    final String? ownTitle = kioskTitleOf(
      strings,
      ref.watch(equippedItemKeysProvider)['title'],
    );
    final LeaderboardFilterNotifier select = ref.read(
      leaderboardFilterProvider.notifier,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: <Widget>[
        Wrap(
          spacing: 6,
          children: <Widget>[
            for (final RankingPeriod period in RankingPeriod.values)
              _FilterButton(
                label: strings.text(switch (period) {
                  RankingPeriod.week => 'ranking.weekly',
                  RankingPeriod.allTime => 'ranking.allTime',
                }),
                selected: filter.period == period,
                onTap: () => select.selectPeriod(period),
              ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Row(
            spacing: 6,
            children: <Widget>[
              _FilterButton(
                label: strings.text('ranking.global'),
                selected: filter.city == null,
                onTap: () => select.selectCity(null),
                round: true,
              ),
              for (final RankingCity city in cities)
                _FilterButton(
                  label: city.name,
                  selected: filter.city == city.id,
                  onTap: () => select.selectCity(city.id),
                  round: true,
                ),
            ],
          ),
        ),
        // Wofür es Punkte gibt, stand nirgends (P121, E-636).
        _note(
          <String>[
            strings.text(
              'ranking.pointsNote',
              params: const <String, String>{'n': '$scorePerStory'},
            ),
            if (filter.period == RankingPeriod.week)
              strings.text('ranking.weekNote'),
          ].join(' '),
          colors,
        ),
        if (top.hasError) ...<Widget>[
          _note(ref.watch(failedTextProvider('ranking.failed')), colors),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => ref
                ..invalidate(leaderboardProvider(key))
                ..invalidate(ownRankedPlayerProvider(key)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.border2),
                textStyle: FactTypography.heading.copyWith(fontSize: 14),
              ),
              child: Text(strings.text('rally.ui.retry')),
            ),
          ),
        ] else if (board == null)
          _note(strings.text('rally.ui.loading'), colors)
        else if (board.isEmpty)
          _note(strings.text('ranking.noData'), colors),
        if (board != null)
          for (final LeaderboardRow row in board.rows)
            _PlayerRow(
              // Die Kennung und nicht der Platz: den teilen sich mehrere.
              key: ValueKey<String>(row.player.handle),
              player: row.player,
              name: row.isOwn
                  ? '${row.player.username} (${strings.text('ranking.youLabel')})'
                  : row.player.username,
              isOwn: row.isOwn,
              title: row.isOwn ? ownTitle : null,
              strings: strings,
              actions: row.isOwn ? null : playerActions,
            ),
        if (ownBelow != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _PlayerRow(
              player: ownBelow,
              name: strings.text('ranking.myRank'),
              isOwn: true,
              title: ownTitle,
              strings: strings,
            ),
          ),
      ],
    );
  }

  static Widget _note(String text, FactColors colors) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: WholeWordText(
      text,
      style: FactTypography.bodyText.copyWith(fontSize: 14, color: colors.ink2),
    ),
  );
}

/// Ein Knopf der Auswahl, `screen-profil.jsx:118-147`: Woche und Gesamt
/// eckig, Städte rund. 48 Punkte hoch statt 36 der PWA, damit er sich
/// treffen lässt.
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.round = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Steht in der Reihe, die seitlich rollt.
  final bool round;

  @override
  Widget build(BuildContext context) {
    void choose() {
      if (round) {
        revealInRow(context);
      }
      onTap();
    }

    final FactColors colors = context.factColors;
    final Color accent = round ? colors.red : colors.goldDark;
    final Color tint = accent.withValues(alpha: 0.15);
    // P67, E-186: `goldText` und `redText` sind gegen die Flächen des Themes
    // gemessen, nicht gegen den getönten Grund des gewählten Knopfs. Darauf
    // kamen sie auf 4,05 bis 4,45 : 1. Die Schrift wird gerade so weit
    // nachgedunkelt (dunkel: aufgehellt), bis sie auf dem Schleier über jeder
    // Fläche besteht, auf der die Rangliste stehen kann.
    final Color selectedInk = readableInkOn(
      round ? colors.redText : colors.goldText,
      grounds: <Color>[
        for (final Color surface in <Color>[
          colors.bg,
          colors.surface,
          colors.surface2,
        ])
          Color.alphaBlend(tint, surface),
      ],
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: choose,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: choose,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(horizontal: round ? 14 : 12),
          decoration: BoxDecoration(
            color: selected ? tint : null,
            borderRadius: BorderRadius.all(Radius.circular(round ? 24 : 8)),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.5)
                  : const Color(0x4D808080),
            ),
          ),
          // `widthFactor`, sonst nimmt der Knopf im `Wrap` die ganze Breite
          // und „Gesamt“ rutscht unter „Woche“ (E-269).
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              style: FactTypography.heading.copyWith(
                fontSize: 13,
                color: selected ? selectedInk : colors.ink2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Zeile, `screen-profil.jsx:157-198`. Ein Tipp öffnet die Karte.
class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.name,
    required this.isOwn,
    required this.strings,
    this.title,
    this.actions,
    super.key,
  });

  /// Melden und Blockieren auf der Karte, `null` für die eigene.
  final PlayerCardActions? actions;

  static const List<String> _podium = <String>['🥇', '🥈', '🥉'];

  final RankedPlayer player;
  final String name;
  final bool isOwn;
  final AppStrings strings;

  /// Der gekaufte Titel, nur in der eigenen Zeile (P44c). Die Titel der
  /// anderen liefert keine Funktion des Servers (D31). Die PWA zeigt den
  /// eigenen Titel auf der Spielerkarte (`screen-profil.jsx:21-38`); hier in
  /// der eigenen, als „Du“ markierten Zeile, weil die Karte zeigt, was andere
  /// sehen (P10). In `ink2` statt des Golds `#C99A00` der PWA, das auf Creme
  /// nur etwa 2,3 : 1 erreicht (J61).
  final String? title;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String points = leaderboardPoints(strings, player.score);
    final bool onPodium = player.rank <= _podium.length;
    void open() => unawaited(
      showPlayerCardSheet(
        context,
        player,
        actions: isOwn ? null : actions,
        isOwn: isOwn,
      ),
    );

    final String? title = this.title;
    final Widget nameLine = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FactTypography.heading.copyWith(fontSize: 14, color: colors.ink),
    );
    final Widget nameText = title == null
        ? nameLine
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              nameLine,
              Text(
                title,
                key: Key('ranked-title-${player.handle}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 13,
                  color: colors.ink2,
                ),
              ),
            ],
          );
    final Widget pointsText = WholeWordText(
      points,
      style: FactTypography.mono.copyWith(fontSize: 12, color: colors.ink2),
    );
    // Bei großer Schrift passen Name und Punkte nicht nebeneinander.
    final bool stacked = MediaQuery.textScalerOf(context).scale(14) > 19;
    // P62: die kleine Vitrine neben dem Namen (`screen-profil.jsx:184-194`).
    // Die PWA las dort `id` statt `key` und zeigte sie darum nie (E-162).
    final List<RankedMedal> shown = player.medals.take(3).toList();
    final Widget? showcase = shown.isEmpty
        ? null
        : Row(
            key: Key('ranked-medals-${player.handle}'),
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: <Widget>[
              for (final RankedMedal medal in shown)
                RankedMedalBadge(medalKey: medal.key),
            ],
          );

    return Semantics(
      container: true,
      button: true,
      label: <String>[
        strings.text(
          'ranking.cardRank',
          params: <String, String>{'n': '${player.rank}'},
        ),
        name,
        ?title,
        points,
        if (shown.isNotEmpty)
          '${strings.text('showcase.title')}: ${shown.map((RankedMedal m) => MedalLook.nameOf(strings, m.key, m.title)).join(', ')}',
      ].join(', '),
      hint: strings.text(
        'ranking.cardOpenAria',
        params: <String, String>{'name': player.username},
      ),
      excludeSemantics: true,
      onTap: open,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isOwn ? const Color(0x14E8380D) : const Color(0x0F808080),
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            border: Border.all(
              color: isOwn ? const Color(0x40E8380D) : const Color(0x00000000),
            ),
          ),
          child: Row(
            spacing: 10,
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(
                  onPodium ? _podium[player.rank - 1] : '${player.rank}',
                  textAlign: TextAlign.center,
                  textScaler: onPodium ? TextScaler.noScaling : null,
                  style: FactTypography.emphasis.copyWith(
                    fontSize: onPodium ? 20 : 13,
                    color: colors.ink2,
                  ),
                ),
              ),
              Expanded(
                child: stacked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[nameText, ?showcase, pointsText],
                      )
                    : Row(
                        spacing: 10,
                        children: <Widget>[
                          Expanded(child: nameText),
                          ?showcase,
                          pointsText,
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
