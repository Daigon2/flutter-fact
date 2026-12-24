import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:fact_app/features/progression/presentation/widgets/ranked_medal_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// „30 Punkte“. Punkte und nicht Geschichten: eine Geschichte bringt zehn.
String leaderboardPoints(AppStrings strings, int score) => strings.text(
  score == 1 ? 'ranking.points.one' : 'ranking.points.other',
  params: <String, String>{'n': strings.number(score)},
);

/// Was die App unter eine fremde Spielerkarte stellt, Melden und Blockieren
/// (P84). [context] ist der des Blatts, damit ein Block es schließen kann.
typedef PlayerCardActions =
    Widget Function(BuildContext context, RankedPlayer player);

/// Öffnet die Spielerkarte zu [player] als Blatt von unten.
Future<void> showPlayerCardSheet(
  BuildContext context,
  RankedPlayer player, {
  PlayerCardActions? actions,
  bool isOwn = false,
}) => showModalBottomSheet<void>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface2,
  barrierColor: const Color(0x8C000000),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (context) =>
      PlayerCardSheet(player: player, actions: actions, isOwn: isOwn),
);

/// Die Spielerkarte, `RnkPlayerCard` in `screen-profil.jsx:17-72` (P10).
///
/// Für alle gleich, auch für einen selbst: sie zeigt, was andere sehen. Zahl
/// der Geschichten und Titel fehlen, weil der Server sie nicht liefert (D8).
class PlayerCardSheet extends ConsumerWidget {
  /// Erzeugt die Karte.
  const PlayerCardSheet({
    required this.player,
    this.actions,
    this.isOwn = false,
    super.key,
  });

  /// Der Eintrag der angetippten Zeile. Er steht sofort da, die frische
  /// Antwort ersetzt Name und Vitrine.
  final RankedPlayer player;

  /// Melden und Blockieren (P84), nur auf einer fremden Karte.
  final PlayerCardActions? actions;

  /// Die eigene Karte sagt dazu, wo man Vitrine und Titel einstellt
  /// (P131e, `screen-profil.jsx:60-62`).
  final bool isOwn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    ref
      ..listen<String?>(progressionAccountProvider, (_, _) {
        // Das Abmelden führt auf eine andere Seite und nimmt das Blatt dabei
        // oft schon mit; `isCurrent` verhindert ein zweites Schließen.
        if (route?.isCurrent ?? false) {
          context.pop();
        }
      })
      ..listen<AsyncValue<RankedPlayer?>>(playerCardProvider(player.handle), (
        _,
        AsyncValue<RankedPlayer?> card,
      ) {
        if (ref.read(progressionAccountProvider) != null && _isGone(card)) {
          ref.invalidate(leaderboardProvider);
        }
      });
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final AsyncValue<RankedPlayer?> card = ref.watch(
      playerCardProvider(player.handle),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: <Widget>[
          if (_isGone(card))
            Text(
              strings.text('ranking.cardGone'),
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                color: colors.ink,
              ),
            )
          else ...<Widget>[
            ..._details(_shown(player, card.value), strings, colors),
            if (isOwn)
              Text(
                strings.text('ranking.cardMeHint'),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 13,
                  height: 1.45,
                  color: colors.ink2,
                ),
              ),
            ?actions?.call(context, _shown(player, card.value)),
          ],
          OutlinedButton(
            onPressed: () => context.pop(),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: colors.ink,
              side: BorderSide(color: colors.border2),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              textStyle: FactTypography.heading.copyWith(fontSize: 15),
            ),
            child: Text(strings.text('common.close')),
          ),
        ],
      ),
    );
  }

  /// Der Server kennt die Person nicht mehr, etwa weil sie sich ausgeblendet
  /// hat.
  static bool _isGone(AsyncValue<RankedPlayer?> card) =>
      card.hasValue && card.value == null;

  /// Platz und Punkte bleiben die der Zeile: sie gehören zur gewählten
  /// Liste, etwa Berlin in dieser Woche, `get_player_card` kennt nur global
  /// und gesamt (P24). Name und Vitrine kommen frisch vom Server.
  static RankedPlayer _shown(RankedPlayer row, RankedPlayer? fresh) =>
      fresh == null
      ? row
      : RankedPlayer(
          handle: row.handle,
          username: fresh.username,
          score: row.score,
          rank: row.rank,
          medals: fresh.medals,
        );

  static List<Widget> _details(
    RankedPlayer shown,
    AppStrings strings,
    FactColors colors,
  ) {
    final String rank = strings.text(
      'ranking.cardRank',
      params: <String, String>{'n': '${shown.rank}'},
    );
    return <Widget>[
      Row(
        spacing: 14,
        children: <Widget>[
          ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.circular(20)),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF2A3548), Color(0xFF1B2230)],
                ),
                border: _podiumBorder(shown.rank),
              ),
              child: const TonedSymbol(
                AppSymbols.compass,
                size: 40,
                isDark: true,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    shown.username,
                    style: FactTypography.emphasis.copyWith(
                      fontSize: 21,
                      height: 1.15,
                      color: colors.ink,
                    ),
                  ),
                ),
                Text(
                  '$rank · ${leaderboardPoints(strings, shown.score)}',
                  style: FactTypography.bodyText.copyWith(
                    fontSize: 14,
                    color: colors.ink2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      if (shown.medals.isNotEmpty) _showcase(shown.medals, strings, colors),
    ];
  }

  /// Die Vitrine, `screen-profil.jsx:44-56`: Symbol und Name je Medaille,
  /// der Name in der App-Sprache (P62).
  static Widget _showcase(
    List<RankedMedal> medals,
    AppStrings strings,
    FactColors colors,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(
          strings.text('showcase.title'),
          style: FactTypography.emphasis.copyWith(
            fontSize: 15,
            color: colors.ink,
          ),
        ),
      ),
      for (final RankedMedal medal in medals)
        Row(
          spacing: 10,
          children: <Widget>[
            RankedMedalBadge(medalKey: medal.key, size: 36),
            Expanded(
              child: Text(
                MedalLook.nameOf(strings, medal.key, medal.title),
                style: FactTypography.bodyText.copyWith(
                  fontSize: 14,
                  color: colors.ink,
                ),
              ),
            ),
          ],
        ),
    ],
  );

  /// Gold, Silber, Bronze um die Figur (`screen-profil.jsx:33`).
  static Border? _podiumBorder(int rank) => switch (rank) {
    1 => Border.all(color: const Color(0xFFF5C518), width: 3),
    2 => Border.all(color: const Color(0xFFA8A8A8), width: 3),
    3 => Border.all(color: const Color(0xFFCD7F32), width: 3),
    _ => null,
  };
}
