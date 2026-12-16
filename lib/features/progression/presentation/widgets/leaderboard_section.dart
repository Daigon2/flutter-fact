import 'dart:async';

import 'package:fact_app/app/localization/app_strings.dart';
import 'package:fact_app/app/localization/localization_providers.dart';
import 'package:fact_app/app/theme/fact_colors.dart';
import 'package:fact_app/app/theme/fact_typography.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/leaderboard.dart';
import 'package:fact_app/features/progression/presentation/widgets/player_card_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Inhalt des Bereichs „Rangliste“ im Profil, `RnkLeaderboard` in
/// `screen-profil.jsx:74-226` (P10).
///
/// Ohne die Filter nach Woche und Stadt: der Server kennt nur die eine Liste
/// (P24). Was sonst abweicht, steht in `docs/rebuild/p10-rangliste.md`.
class LeaderboardSection extends ConsumerWidget {
  /// Erzeugt den Bereich.
  const LeaderboardSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final AsyncValue<List<RankedPlayer>> top = ref.watch(
      leaderboardProvider(account),
    );
    final RankedPlayer? own = ref
        .watch(ownRankedPlayerProvider(account))
        .valueIfCurrent;
    final List<RankedPlayer>? players = top.value;
    final Leaderboard? board = players == null
        ? null
        : arrangeLeaderboard(top: players, own: own);
    final RankedPlayer? ownBelow = board?.ownBelow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: <Widget>[
        _note(
          '${strings.text('ranking.global')} · '
          '${strings.text('ranking.allTime')}',
          colors,
        ),
        if (top.hasError) ...<Widget>[
          _note(strings.text('ranking.failed'), colors),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => ref
                ..invalidate(leaderboardProvider(account))
                ..invalidate(ownRankedPlayerProvider(account)),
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
              strings: strings,
            ),
        if (ownBelow != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _PlayerRow(
              player: ownBelow,
              name: strings.text('ranking.myRank'),
              isOwn: true,
              strings: strings,
            ),
          ),
      ],
    );
  }

  static Widget _note(String text, FactColors colors) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      text,
      style: FactTypography.bodyText.copyWith(fontSize: 14, color: colors.ink2),
    ),
  );
}

/// Eine Zeile, `screen-profil.jsx:157-198`. Ein Tipp öffnet die Karte.
class _PlayerRow extends StatelessWidget {
  const _PlayerRow({
    required this.player,
    required this.name,
    required this.isOwn,
    required this.strings,
    super.key,
  });

  static const List<String> _podium = <String>['🥇', '🥈', '🥉'];

  final RankedPlayer player;
  final String name;
  final bool isOwn;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final String points = leaderboardPoints(strings, player.score);
    final bool onPodium = player.rank <= _podium.length;
    void open() => unawaited(showPlayerCardSheet(context, player));

    final Widget nameText = Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: FactTypography.heading.copyWith(fontSize: 14, color: colors.ink),
    );
    final Widget pointsText = Text(
      points,
      style: FactTypography.mono.copyWith(fontSize: 12, color: colors.ink2),
    );
    // Bei großer Schrift passen Name und Punkte nicht nebeneinander.
    final bool stacked = MediaQuery.textScalerOf(context).scale(14) > 19;

    return Semantics(
      container: true,
      button: true,
      label: <String>[
        strings.text(
          'ranking.cardRank',
          params: <String, String>{'n': '${player.rank}'},
        ),
        name,
        points,
      ].join(', '),
      hint: strings.text(
        'ranking.cardOpenAria',
        params: <String, String>{'name': player.username},
      ),
      excludeSemantics: true,
      onTap: open,
      child: GestureDetector(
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
                        children: <Widget>[nameText, pointsText],
                      )
                    : Row(
                        spacing: 10,
                        children: <Widget>[
                          Expanded(child: nameText),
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
