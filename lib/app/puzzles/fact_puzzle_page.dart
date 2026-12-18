import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein Rätsel aus der Fakt-Akte.
class FactPuzzlePage extends ConsumerWidget {
  /// Erzeugt die Seite.
  const FactPuzzlePage({
    required this.factId,
    required this.puzzleId,
    required this.number,
    required this.onClose,
    required this.onSignIn,
    super.key,
  });

  /// Schließt nach dem Ergebnis.
  static const Key doneKey = Key('fact-puzzle-done');

  /// Zu welchem Fakt.
  final int factId;

  /// Welches Rätsel.
  final String puzzleId;

  /// Seine Stelle in der Liste, ab 1.
  final int number;

  /// Zurück zur Akte.
  final VoidCallback onClose;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: PuzzleView(
      factId: factId,
      puzzleId: puzzleId,
      number: number,
      onClose: onClose,
      onSignIn: onSignIn,
      outcome: (BuildContext context, {required bool solved}) => PrimaryButton(
        key: doneKey,
        label: ref.watch(appStringsProvider).text('common.close'),
        onPressed: onClose,
      ),
    ),
  );
}
