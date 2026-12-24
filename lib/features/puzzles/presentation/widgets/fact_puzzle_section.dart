import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_failure_text.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_type_look.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Rätsel eines Fakts, unten in seiner Akte (J39).
///
/// Nennt Art und Stufe, nicht die Frage. Ohne Rätsel in der Sprache der App
/// steht hier nichts, statt einer Ankündigung ohne Inhalt.
class FactPuzzleSection extends ConsumerWidget {
  /// Erzeugt den Abschnitt.
  const FactPuzzleSection({
    required this.factId,
    required this.onOpen,
    super.key,
  });

  /// Die Zeile zu einem Rätsel.
  static Key rowKey(String puzzleId) => Key('fact-puzzle-row-$puzzleId');

  /// Lädt noch einmal.
  static const Key retryKey = Key('fact-puzzle-retry');

  static const Map<PuzzleDifficulty, String> _difficultyKeys =
      <PuzzleDifficulty, String>{
        PuzzleDifficulty.leicht: 'challenge.huntPause.difficulty.leicht',
        PuzzleDifficulty.mittel: 'challenge.huntPause.difficulty.mittel',
        PuzzleDifficulty.schwer: 'challenge.huntPause.difficulty.schwer',
      };

  /// Zu welchem Fakt.
  final int factId;

  /// Öffnet ein Rätsel. [number] ist seine Stelle in der Liste, ab 1.
  final void Function(Puzzle puzzle, {required int number}) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final FactPuzzlesKey key = (
      factId: factId,
      languageCode: strings.language.code,
    );
    final AsyncValue<List<Puzzle>> loaded = ref.watch(factPuzzlesProvider(key));
    // Scheitern nur die Bildrätsel, fehlen sie ohne Meldung: ob es hier welche
    // gibt, weiß die App dann nicht (F4).
    final List<Puzzle> known = <Puzzle>[
      ...?loaded.value,
      ...?ref.watch(factPicturePuzzlesProvider(key)).value,
    ];
    // Von leicht nach schwer, ohne Stufe zuletzt. Der Server sagt keine
    // Reihenfolge zu.
    final List<Puzzle> puzzles = <Puzzle>[
      for (final PuzzleDifficulty? level in <PuzzleDifficulty?>[
        ...PuzzleDifficulty.values,
        null,
      ])
        ...known.where((Puzzle puzzle) => puzzle.difficulty == level),
    ];
    final bool failed = loaded.hasError && !loaded.isLoading;
    if (puzzles.isEmpty && !failed) {
      return const SizedBox.shrink();
    }
    final bool signedIn = ref.watch(progressionAccountProvider) != null;
    final TextStyle body = FactTypography.bodyText.copyWith(
      fontSize: 14,
      height: 1.45,
      color: colors.ink2,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SymbolText(
            strings.text('puzzle.section.title'),
            symbol: AppSymbols.puzzlePiece,
            colors: symbolTones(
              AppSymbols.puzzlePiece,
              isDark: Theme.of(context).brightness == Brightness.dark,
            ),
            style: FactTypography.heading.copyWith(
              fontSize: 17,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (failed) ...<Widget>[
            WholeWordText(
              ref.watch(failedTextProvider('puzzle.loadFailed')),
              style: body,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: retryKey,
                onPressed: () => ref
                  ..invalidate(factPuzzlesProvider(key))
                  ..invalidate(factPicturePuzzlesProvider(key)),
                child: Text(strings.text('creator.locationRetry')),
              ),
            ),
          ] else if (!signedIn)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: WholeWordText(
                strings.text('puzzle.signInHint'),
                style: body,
              ),
            ),
          for (final (int index, Puzzle puzzle) in puzzles.indexed)
            _row(context, ref, strings, puzzle, index + 1),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    Puzzle puzzle,
    int number,
  ) {
    final FactColors colors = context.factColors;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String? account = ref.watch(progressionAccountProvider);
    final bool solved =
        account != null &&
        ref.watch(
          puzzleSessionProvider((
            account: account,
            puzzleId: puzzle.id,
          )).select((PuzzleSession session) => session.isSolved),
        );
    // Gesperrt sah es hier aus wie offen (P121, E-638).
    final DateTime now = ref.watch(puzzleClockProvider)();
    final DateTime? lockedUntil = account == null
        ? null
        : ref.watch(
            puzzleSessionProvider((
              account: account,
              puzzleId: puzzle.id,
            )).select(
              (PuzzleSession session) =>
                  session.isLockedAt(now) ? session.lockedUntilUtc : null,
            ),
          );
    final ({AppSymbol symbol, String label}) look = puzzleTypeMetaOf(
      puzzle.type,
      strings,
    );
    final String? difficulty = _difficultyKeys[puzzle.difficulty];
    // Bei großer Schrift nähme „Gelöst!“ dem Namen daneben den Platz (E-620).
    final bool solvedBelow =
        solved && MediaQuery.textScalerOf(context).scale(10) > 14;
    final Widget state = solved
        ? SymbolText(
            strings.text('puzzle.solved'),
            symbol: TextSymbols.check,
            style: FactTypography.heading.copyWith(
              fontSize: 13,
              color: colors.ink2,
            ),
          )
        : WholeWordText(
            '›',
            style: FactTypography.heading.copyWith(
              fontSize: 22,
              color: colors.redText,
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        button: true,
        child: TapArea(
          key: rowKey(puzzle.id),
          behavior: HitTestBehavior.opaque,
          onTap: () => onOpen(puzzle, number: number),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color.fromRGBO(255, 255, 255, 0.05)
                  : const Color.fromRGBO(0, 0, 0, 0.04),
              borderRadius: const BorderRadius.all(Radius.circular(14)),
            ),
            child: Row(
              children: <Widget>[
                TonedSymbol(
                  look.symbol,
                  // Wächst mit der Schrift, lässt dem Namen aber den Platz.
                  size: math.min(
                    MediaQuery.textScalerOf(context).scale(26),
                    44,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      WholeWordText(
                        look.label,
                        style: FactTypography.heading.copyWith(
                          fontSize: 15,
                          color: colors.ink,
                        ),
                      ),
                      if (difficulty != null)
                        WholeWordText(
                          strings.text(difficulty),
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 13,
                            color: colors.ink2,
                          ),
                        ),
                      if (lockedUntil != null)
                        WholeWordText(
                          puzzleLockText(lockedUntil, strings, now: now),
                          style: FactTypography.bodyText.copyWith(
                            fontSize: 13,
                            color: colors.ink2,
                          ),
                        ),
                      if (solvedBelow) state,
                    ],
                  ),
                ),
                if (!solvedBelow) ...<Widget>[const SizedBox(width: 8), state],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
