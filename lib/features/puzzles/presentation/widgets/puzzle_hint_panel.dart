import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/dashed_border_painter.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/puzzle_reward_rule.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_failure_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Tipps unter der Antwort, `puzzle-sheet.jsx:296-316`, mit den bis zu
/// drei Stufen und dem Preis des Servers (P15, J30).
class PuzzleHintPanel extends ConsumerStatefulWidget {
  /// Erzeugt die Anzeige.
  const PuzzleHintPanel({
    required this.puzzle,
    required this.session,
    required this.onShowNext,
    required this.onOpened,
    super.key,
  });

  /// Der Knopf zum nächsten Tipp.
  static const Key buttonKey = Key('puzzle-hint-button');

  /// Der Satz darunter, was ein Tipp an der Belohnung ändert (J78).
  static const Key rewardNoteKey = Key('puzzle-hint-reward-note');

  /// Das Rätsel.
  final Puzzle puzzle;

  /// Sein Stand.
  final PuzzleSession session;

  /// Deckt den nächsten Tipp auf oder holt die Liste.
  final VoidCallback onShowNext;

  /// Einmal, sobald die Anzeige steht: holt schon bezahlte Tipps zurück.
  final VoidCallback onOpened;

  @override
  ConsumerState<PuzzleHintPanel> createState() => _PuzzleHintPanelState();
}

class _PuzzleHintPanelState extends ConsumerState<PuzzleHintPanel> {
  @override
  void initState() {
    super.initState();
    // Nach dem Bild: ein Provider darf während des Aufbaus nicht schreiben.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onOpened();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Puzzle puzzle = widget.puzzle;
    final PuzzleSession session = widget.session;
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final List<PuzzleHint>? hints = session.hintsFor(puzzle);
    final PuzzleHint? next = session.nextHintFor(puzzle);
    final SymbolColors bulb = symbolTones(
      AppSymbols.lightBulb,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 15,
      height: 1.5,
      color: colors.ink,
    );
    final TextStyle buttonStyle = body.copyWith(color: colors.ink2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final PuzzleHint hint in hints ?? const <PuzzleHint>[])
          if (hint.isOpen)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color.fromRGBO(245, 197, 24, 0.10),
                border: Border.all(
                  color: const Color.fromRGBO(245, 197, 24, 0.30),
                ),
                borderRadius: const BorderRadius.all(Radius.circular(12)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SymbolText(
                    '${strings.text('puzzle.tip')} ${hint.number}',
                    symbol: AppSymbols.lightBulb,
                    colors: bulb,
                    style: body.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  WholeWordText(hint.text ?? '', style: body),
                ],
              ),
            ),
        if (hints != null && hints.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: WholeWordText(
              strings.text('puzzle.hint.none'),
              textAlign: TextAlign.center,
              style: body.copyWith(color: colors.ink2),
            ),
          ),
        if (session.hintFailure case final failure?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: WholeWordText(
                puzzleHintFailureText(failure, strings),
                textAlign: TextAlign.center,
                style: body.copyWith(color: colors.redText),
              ),
            ),
          ),
        if (hints == null || next != null) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 16),
            // `border: 1px dashed`, Radius 12.
            child: CustomPaint(
              foregroundPainter: DashedBorderPainter(
                color: colors.ink2,
                borderRadius: const BorderRadius.all(Radius.circular(12)),
              ),
              child: OutlinedButton(
                key: PuzzleHintPanel.buttonKey,
                onPressed: session.isLoadingHints ? null : widget.onShowNext,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.all(12),
                  foregroundColor: colors.ink2,
                  side: BorderSide.none,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                ),
                child: next != null && next.price > 0
                    ? _buyLabel(next.price, bulb, strings, buttonStyle)
                    : SymbolText(
                        strings.text(
                          next == null || next.number == 1
                              ? 'puzzle.hint.ask'
                              : 'puzzle.hint.next',
                        ),
                        symbol: AppSymbols.lightBulb,
                        colors: bulb,
                        textAlign: TextAlign.center,
                        style: buttonStyle,
                      ),
              ),
            ),
          ),
          // Wovon ein Tipp abzieht (E-636). Ist einer offen, ist es vorbei.
          if (next == null || next.number == 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                strings.text(
                  'puzzle.hint.fullReward',
                  params: const <String, String>{
                    'n': '${PuzzleRewardRule.baseCoins}',
                  },
                ),
                textAlign: TextAlign.center,
                style: body.copyWith(fontSize: 13, color: colors.ink2),
              ),
            ),
          // Nur solange er stimmt, siehe [PuzzleRewardRule.hintLowersReward].
          if (PuzzleRewardRule.hintLowersReward(next?.number ?? 1))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: WholeWordText(
                strings.text(
                  'puzzle.hint.lowersReward',
                  params: const <String, String>{
                    'n': '${PuzzleRewardRule.coinsPerHint}',
                  },
                ),
                key: PuzzleHintPanel.rewardNoteKey,
                textAlign: TextAlign.center,
                style: body.copyWith(fontSize: 13, color: colors.ink2),
              ),
            ),
        ],
      ],
    );
  }

  /// Der Knopf, wenn der Tipp etwas kostet: der Betrag, dahinter die Münze.
  /// Heute verlangt der Server keinen (J30), was ein Tipp trotzdem ändert, sagt
  /// der Satz darunter.
  static Widget _buyLabel(
    int price,
    SymbolColors bulb,
    AppStrings strings,
    TextStyle style,
  ) {
    final String label = strings.text(
      'puzzle.hint.buy',
      params: <String, String>{'price': '$price'},
    );
    return KeepWordsWhole(
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            symbolSpan(
              AppSymbols.lightBulb,
              fontSize: style.fontSize!,
              colors: bulb,
            ),
            TextSpan(text: ' $label '),
            coinSpan(fontSize: style.fontSize!),
          ],
        ),
        textAlign: TextAlign.center,
        style: style,
        semanticsLabel: '$label ${strings.text('fact.coinsLabel')}',
      ),
    );
  }
}
