import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/two_step_picture.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_failure_text.dart';
import 'package:fact_app/features/puzzles/presentation/puzzle_sheet.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_hint_panel.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_picture.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie es nach der letzten möglichen Antwort weitergeht.
typedef PuzzleOutcomeBuilder =
    Widget Function(BuildContext context, {required bool solved});

/// Ein Rätsel zum Lösen: laden, antworten, Tipps, Ergebnis.
///
/// Dieselbe Ansicht an der Fakt-Akte und in der Schnitzeljagd. Was danach
/// kommt, unterscheidet sich und steht deshalb in [outcome].
class PuzzleView extends ConsumerWidget {
  /// Erzeugt die Ansicht.
  const PuzzleView({
    required this.factId,
    required this.puzzleId,
    required this.number,
    required this.onClose,
    required this.onSignIn,
    required this.outcome,
    this.stationNumber,
    this.onSkip,
    this.coinsSince,
    super.key,
  });

  /// Schickt die Antwort ab.
  static const Key submitKey = Key('puzzle-submit');

  /// Führt zur Anmeldung.
  static const Key signInKey = Key('puzzle-sign-in');

  /// Überspringt die Station.
  static const Key skipKey = Key('puzzle-skip');

  /// Lädt noch einmal.
  static const Key retryKey = Key('puzzle-retry-load');

  /// Das Ergebnis oder die Meldung zur letzten Antwort.
  static const Key messageKey = Key('puzzle-message');

  /// Zu welchem Fakt.
  final int factId;

  /// Welches Rätsel, `null`, wenn der Fakt keine Kennung mitbrachte.
  final String? puzzleId;

  /// Die Zahl in der Überschrift, ab 1.
  final int number;

  /// Die Station der Jagd, ab 1.
  final int? stationNumber;

  /// Schließt die Ansicht.
  final VoidCallback onClose;

  /// Öffnet die Anmeldung.
  final VoidCallback onSignIn;

  /// Überspringt die Station, `null` außerhalb einer Jagd.
  final VoidCallback? onSkip;

  /// Coins nur zeigen, wenn sie seit diesem Zeitpunkt kamen.
  ///
  /// Die Schnitzeljagd gibt ihren Beginn mit. Wer das Rätsel schon vorher an
  /// der Akte gelöst hat, sähe sonst Coins, die er in dieser Jagd nicht bekam.
  final DateTime? coinsSince;

  /// Was unter dem Ergebnis steht.
  final PuzzleOutcomeBuilder outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactPuzzlesKey key = (
      factId: factId,
      languageCode: strings.language.code,
    );
    AsyncValue<List<Puzzle>> loaded = ref.watch(factPuzzlesProvider(key));
    Puzzle? puzzle = _in(loaded);
    if (puzzle == null && loaded.hasValue) {
      loaded = ref.watch(factPicturePuzzlesProvider(key));
      puzzle = _in(loaded);
    }
    if (puzzle == null) {
      return PuzzleSheet(
        puzzle: null,
        number: number,
        stationNumber: stationNumber,
        onClose: onClose,
        child: _placeholder(context, ref, strings, loaded, key),
      );
    }
    // Ein anderes Konto oder eine andere Fassung fängt mit leerem Feld an,
    // siehe `puzzleSessionProvider`.
    final Key attempt = ValueKey<(String?, String)>((
      ref.watch(progressionAccountProvider),
      puzzle.versionId,
    ));
    if (puzzle.image case final PuzzleImage image) {
      return _PicturePuzzle(
        key: attempt,
        puzzle: puzzle,
        image: image,
        view: this,
      );
    }
    return PuzzleSheet(
      puzzle: puzzle,
      number: number,
      stationNumber: stationNumber,
      onClose: onClose,
      child: _Answering(key: attempt, puzzle: puzzle, view: this),
    );
  }

  Puzzle? _in(AsyncValue<List<Puzzle>> loaded) => loaded.value
      ?.where((Puzzle candidate) => candidate.id == puzzleId)
      .firstOrNull;

  Widget _placeholder(
    BuildContext context,
    WidgetRef ref,
    AppStrings strings,
    AsyncValue<List<Puzzle>> loaded,
    FactPuzzlesKey key,
  ) {
    if (loaded.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final bool failed = loaded.hasError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Message(
          text: strings.text(
            failed ? 'puzzle.loadFailed' : 'puzzle.notInLanguage',
          ),
        ),
        if (failed)
          PrimaryButton(
            key: retryKey,
            label: strings.text('creator.locationRetry'),
            onPressed: () => ref
              ..invalidate(factPuzzlesProvider(key))
              ..invalidate(factPicturePuzzlesProvider(key)),
          ),
        _SkipButton(onSkip: onSkip),
      ],
    );
  }
}

/// Ein Rätsel mit Bild: es lädt, bevor man antworten kann (F4).
class _PicturePuzzle extends ConsumerStatefulWidget {
  const _PicturePuzzle({
    required this.puzzle,
    required this.image,
    required this.view,
    super.key,
  });

  final Puzzle puzzle;
  final PuzzleImage image;
  final PuzzleView view;

  @override
  ConsumerState<_PicturePuzzle> createState() => _PicturePuzzleState();
}

class _PicturePuzzleState extends ConsumerState<_PicturePuzzle> {
  late final TwoStepPicture _picture = TwoStepPicture(
    small: widget.image.small,
    large: widget.image.large,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _picture.dispose();
    super.dispose();
  }

  void _load() {
    if (mounted) {
      reportDetached(_picture.load(context), origin: 'puzzles.picture');
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? account = ref.watch(progressionAccountProvider);
    final bool isSolved =
        account != null &&
        ref.watch(
          puzzleSessionProvider((
            account: account,
            puzzleId: widget.puzzle.id,
          )).select((PuzzleSession session) => session.isSolved),
        );
    return ListenableBuilder(
      listenable: _picture,
      builder: (BuildContext context, _) => PuzzleSheet(
        puzzle: widget.puzzle,
        number: widget.view.number,
        stationNumber: widget.view.stationNumber,
        onClose: widget.view.onClose,
        picture: PuzzlePicture(
          image: widget.image,
          shown: _picture.shown,
          failed: _picture.failed,
          onRetry: _load,
          needsSight: !isSolved && !widget.image.solvableWithoutPicture,
          holdsBackSource: !isSolved && widget.image.creditRevealsAnswer,
        ),
        child: _Answering(
          puzzle: widget.puzzle,
          view: widget.view,
          // Mit Bildschirmleser zählt die Beschreibung, und die ist schon da.
          canAnswer:
              _picture.shown != null ||
              MediaQuery.accessibleNavigationOf(context),
        ),
      ),
    );
  }
}

class _Answering extends ConsumerWidget {
  const _Answering({
    required this.puzzle,
    required this.view,
    this.canAnswer = true,
    super.key,
  });

  final Puzzle puzzle;
  final PuzzleView view;

  /// `false`, solange das Bild fehlt, nach dem gefragt wird.
  final bool canAnswer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Message(text: strings.text('puzzle.signInHint')),
          PrimaryButton(
            key: PuzzleView.signInKey,
            label: strings.text('auth.signIn'),
            onPressed: view.onSignIn,
          ),
          _SkipButton(onSkip: view.onSkip),
        ],
      );
    }

    final PuzzleSessionKey key = (account: account, puzzleId: puzzle.id);
    final PuzzleSession session = ref.watch(puzzleSessionProvider(key));
    final PuzzleSessionNotifier notifier = ref.read(
      puzzleSessionProvider(key).notifier,
    );
    final DateTime now = ref.watch(puzzleClockProvider)();

    if (session.isSolved) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Solved(
            result: session.wasSolvedBefore ? null : session.result,
            isEarlier:
                view.coinsSince != null &&
                (session.resultAt?.isBefore(view.coinsSince!) ?? false),
          ),
          view.outcome(context, solved: true),
        ],
      );
    }
    if (session.isLockedAt(now)) {
      final bool justFailed = session.result != null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Message(
            text: <String>[
              if (justFailed) strings.text('puzzle.wrongFinal'),
              puzzleLockText(session.lockedUntilUtc, strings, now: now),
            ].join('\n'),
            isError: justFailed,
          ),
          view.outcome(context, solved: false),
        ],
      );
    }

    // Eine Kennung aus einer überholten Fassung ist keine Antwort mehr.
    final String draft =
        puzzle.form == PuzzleForm.choice &&
            !puzzle.choices.any((PuzzleChoice c) => c.id == session.draft)
        ? ''
        : session.draft;
    final bool canSubmit =
        canAnswer && !session.isSubmitting && draft.trim().isNotEmpty;
    void submit() {
      if (canSubmit) {
        FocusManager.instance.primaryFocus?.unfocus();
        reportDetached(notifier.submit(puzzle), origin: 'puzzles.submit');
      }
    }

    final String submitLabel = strings.text(
      puzzle.form == PuzzleForm.counter ? 'puzzle.tapDone' : 'puzzle.answer',
    );
    final String? message = session.failure != null
        ? puzzleFailureText(session.failure!, strings, button: submitLabel)
        : (session.result?.attemptsLeft ?? 0) > 0
        ? strings.text('puzzle.tryAgain')
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PuzzleAnswerInput(
          puzzle: puzzle,
          draft: draft,
          enabled: !session.isSubmitting,
          onChanged: notifier.setDraft,
          onSubmitted: submit,
        ),
        if (canSubmit)
          PrimaryButton(
            key: PuzzleView.submitKey,
            label: submitLabel,
            onPressed: submit,
          )
        else
          _LockedSubmit(
            key: PuzzleView.submitKey,
            label: session.isSubmitting
                ? strings.text('puzzle.checking')
                : submitLabel,
          ),
        if (message != null) ...<Widget>[
          const SizedBox(height: 16),
          _Message(text: message, isError: true),
        ],
        PuzzleHintPanel(
          puzzle: puzzle,
          session: session,
          onShowNext: () => reportDetached(
            notifier.showNextHint(puzzle),
            origin: 'puzzles.hint',
          ),
        ),
        _SkipButton(onSkip: view.onSkip),
      ],
    );
  }
}

/// Der Knopf, solange es nichts abzugeben gibt, `submitDisabled`: grau und
/// ohne Schatten. Die Schrift ist dunkler als in der Quelle, dort hat sie 30
/// Prozent Deckkraft.
class _LockedSubmit extends StatelessWidget {
  const _LockedSubmit({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Color fill = Theme.of(context).brightness == Brightness.dark
        ? const Color.fromRGBO(255, 255, 255, 0.08)
        : const Color.fromRGBO(0, 0, 0, 0.08);
    return Semantics(
      button: true,
      enabled: false,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: const BorderRadius.all(
            Radius.circular(PrimaryButton.cornerRadius),
          ),
        ),
        child: WholeWordText(
          label,
          textAlign: TextAlign.center,
          style: FactTypography.emphasis.copyWith(
            fontSize: 16,
            color: readableInkOn(
              colors.ink3Text,
              grounds: <Color>[Color.alphaBlend(fill, colors.surface)],
            ),
          ),
        ),
      ),
    );
  }
}

/// „Richtig!“, die gebuchten Coins und die Erklärung.
///
/// Die Coins stehen nur da, wenn der Server sie in diesem Aufruf gebucht hat.
class _Solved extends ConsumerWidget {
  const _Solved({required this.result, required this.isEarlier});

  /// `null`, wenn die Lösung von früher ist und nur der Server sie kennt.
  final PuzzleAnswerResult? result;
  final bool isEarlier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final PuzzleAnswerResult? result = this.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Message(
          text: <String>[
            strings.text(
              result == null ? 'puzzle.solved' : 'puzzle.resultRight',
            ),
            if (result != null && result.creditedCoins > 0 && !isEarlier)
              strings.plural('hunt.coinsPlus', result.creditedCoins)
            else if (result == null || result.alreadySolved || isEarlier)
              strings.text('puzzle.alreadySolved'),
          ].join('\n'),
        ),
        if (result?.explanation case final String explanation)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Text(
              explanation,
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.6,
                color: colors.ink2,
              ),
            ),
          ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: PuzzleView.messageKey,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isError
              ? const Color.fromRGBO(232, 56, 13, 0.12)
              : const Color.fromRGBO(245, 197, 24, 0.16),
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 16,
            height: 1.45,
            fontWeight: FontWeight.w700,
            color: colors.ink,
          ),
        ),
      ),
    );
  }
}

class _SkipButton extends ConsumerWidget {
  const _SkipButton({required this.onSkip});

  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (onSkip == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextButton(
        key: PuzzleView.skipKey,
        onPressed: onSkip,
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        child: Text(
          ref.watch(appStringsProvider).text('puzzle.skip'),
          style: FactTypography.bodyText.copyWith(
            fontSize: 14,
            color: context.factColors.ink2,
          ),
        ),
      ),
    );
  }
}
