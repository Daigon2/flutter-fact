import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_text.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/two_step_picture.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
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

  /// „Lieber aus einer Liste wählen“ bei einer Bildstelle.
  static const Key listKey = Key('puzzle-spot-list');

  /// Und zurück auf das Bild.
  static const Key pictureKey = Key('puzzle-spot-picture');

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
      child: _KeptDraft(
        key: attempt,
        puzzle: puzzle,
        child: _Answering(puzzle: puzzle, view: this),
      ),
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
          text: failed
              ? ref.watch(failedTextProvider('puzzle.loadFailed'))
              : strings.text('puzzle.notInLanguage'),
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

  /// Was gewählt, aber noch nicht abgeschickt ist: eine Stelle oder eine
  /// Antwort aus der Liste. Nur bei einer Bildstelle, und nur solange die
  /// Ansicht offen ist (I4).
  String _entry = '';

  /// Welchen Weg jemand selbst gewählt hat.
  SpotRoute? _wanted;

  bool get _asksForSpot => widget.puzzle.form == PuzzleForm.region;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _restoreSent();
  }

  /// Eine abgeschickte Antwort mit offenem Ausgang steht wieder da, sonst wäre
  /// die nächste ein zweiter Versuch.
  void _restoreSent() {
    final String? account = ref.read(progressionAccountProvider);
    if (!_asksForSpot || account == null) {
      return;
    }
    final PuzzleSession session = ref.read(
      puzzleSessionProvider((account: account, puzzleId: widget.puzzle.id)),
    );
    if (session.isSubmitting || session.failure is PuzzleUnavailable) {
      _entry = session.draft;
      _wanted = SpotRoute.of(session.draft);
    }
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
    if (account == null) {
      return _sheet(const PuzzleSession(), spot: null);
    }
    final PuzzleSessionKey key = (account: account, puzzleId: widget.puzzle.id);
    final PuzzleSession session = ref.watch(puzzleSessionProvider(key));
    if (!_asksForSpot) {
      return _sheet(session, spot: null);
    }
    // Eine ausgewertete Stelle bleibt nicht stehen, sonst schickte der nächste
    // Druck dieselbe falsche noch einmal.
    ref.listen(puzzleSessionProvider(key), (
      PuzzleSession? before,
      PuzzleSession now,
    ) {
      if ((before?.isSubmitting ?? false) &&
          !now.isSubmitting &&
          now.failure is! PuzzleUnavailable) {
        setState(() => _entry = '');
      }
    });
    final SpotRoute? only = session.spotRouteAt(
      ref.watch(puzzleClockProvider)(),
    );
    void change(VoidCallback apply) {
      // Ein alter Fehler gehört zur alten Wahl.
      ref.read(puzzleSessionProvider(key).notifier).setDraft('');
      setState(apply);
    }

    return _sheet(
      session,
      spot: _SpotEntry(
        entry: _entry,
        // Mit Bildschirmleser lässt sich keine Stelle antippen.
        route:
            only ??
            _wanted ??
            (MediaQuery.accessibleNavigationOf(context)
                ? SpotRoute.list
                : SpotRoute.picture),
        isRouteFixed: only != null,
        onEntry: (String entry) => change(() => _entry = entry),
        onRoute: (SpotRoute route) => change(() {
          _wanted = route;
          _entry = '';
        }),
      ),
    );
  }

  Widget _sheet(PuzzleSession session, {required _SpotEntry? spot}) {
    final bool isSolved = session.isSolved;
    final bool byPicture = spot?.route == SpotRoute.picture;
    final bool canPick =
        byPicture &&
        !isSolved &&
        !session.isSubmitting &&
        !session.isLockedAt(ref.watch(puzzleClockProvider)());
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
          picked: byPicture && !isSolved ? ImagePoint.tryParse(_entry) : null,
          onPick: canPick
              ? (ImagePoint point) => spot!.onEntry(point.wire)
              : null,
          solution: session.result?.region ?? const <List<ImagePoint>>[],
        ),
        child: _Answering(
          puzzle: widget.puzzle,
          view: widget.view,
          spot: spot,
          // Mit Bildschirmleser zählt die Beschreibung, und die ist schon da.
          // Antippen lässt sich nur, was zu sehen ist.
          canAnswer:
              _picture.shown != null ||
              (!byPicture && MediaQuery.accessibleNavigationOf(context)),
        ),
      ),
    );
  }
}

/// Die Wahl bei einer Bildstelle (F5).
final class _SpotEntry {
  const _SpotEntry({
    required this.entry,
    required this.route,
    required this.isRouteFixed,
    required this.onEntry,
    required this.onRoute,
  });

  /// Was gewählt ist, leer für nichts.
  final String entry;

  /// Bild oder Liste.
  final SpotRoute route;

  /// Ob der andere Weg gerade zu ist.
  final bool isRouteFixed;

  final ValueChanged<String> onEntry;
  final ValueChanged<SpotRoute> onRoute;
}

/// Hebt die angefangene Antwort auf, wenn Android die App aus dem Speicher
/// räumt (P121, E-726). Solange die App lebt, merkt sie sich
/// [puzzleSessionProvider].
class _KeptDraft extends ConsumerStatefulWidget {
  const _KeptDraft({required this.puzzle, required this.child, super.key});

  final Puzzle puzzle;
  final Widget child;

  @override
  ConsumerState<_KeptDraft> createState() => _KeptDraftState();
}

class _KeptDraftState extends ConsumerState<_KeptDraft> with RestorationMixin {
  final RestorableString _draft = RestorableString('');

  /// Mit wem und womit die Ansicht aufging. Beides steht im Schlüssel des
  /// Widgets und ändert sich nicht.
  late final String? _account = ref.read(progressionAccountProvider);

  /// Ein Textfeld liest den Entwurf nur beim Aufbau.
  bool _isRestored = false;

  @override
  String get restorationId => 'answer/$_account/${widget.puzzle.versionId}';

  PuzzleSessionKey get _key => (account: _account, puzzleId: widget.puzzle.id);

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_draft, 'draft');
    final String saved = _draft.value;
    // Danach, denn es schreibt in den Provider.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _account == null) {
        return;
      }
      final String current = ref.read(puzzleSessionProvider(_key)).draft;
      if (saved.isEmpty || current.isNotEmpty) {
        _draft.value = current;
        return;
      }
      ref.read(puzzleSessionProvider(_key).notifier).setDraft(saved);
      setState(() => _isRestored = true);
    });
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_account != null) {
      ref.listen(
        puzzleSessionProvider(_key).select((PuzzleSession s) => s.draft),
        (_, String draft) => _draft.value = draft,
      );
    }
    return KeyedSubtree(key: ValueKey<bool>(_isRestored), child: widget.child);
  }
}

class _Answering extends ConsumerWidget {
  const _Answering({
    required this.puzzle,
    required this.view,
    this.canAnswer = true,
    this.spot,
  });

  final Puzzle puzzle;
  final PuzzleView view;

  /// Nur bei einer Bildstelle.
  final _SpotEntry? spot;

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
            // P121, E-505: wer hier ohne Konto steht, hat meist keins.
            label: strings.text('auth.createAccount'),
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
    final _SpotEntry? spot = this.spot;
    final String draft = spot != null
        ? spot.entry
        : puzzle.form == PuzzleForm.choice &&
              !puzzle.choices.any((PuzzleChoice c) => c.id == session.draft)
        ? ''
        : session.draft;
    final bool canSubmit =
        canAnswer && !session.isSubmitting && draft.trim().isNotEmpty;
    void submit() {
      if (canSubmit) {
        FocusManager.instance.primaryFocus?.unfocus();
        notifier.setDraft(draft);
        reportDetached(notifier.submit(puzzle), origin: 'puzzles.submit');
      }
    }

    final bool byPicture = spot?.route == SpotRoute.picture;
    final String submitLabel = strings.text(
      byPicture
          ? 'puzzle.spot.confirm'
          : puzzle.form == PuzzleForm.counter
          ? 'puzzle.tapDone'
          : 'puzzle.answer',
    );
    final String? message = session.failure != null
        ? puzzleFailureText(
            session.failure!,
            strings,
            button: submitLabel,
            openRoute: spot?.route,
          )
        : (session.result?.attemptsLeft ?? 0) > 0
        ? strings.text('puzzle.tryAgain')
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Nach einem Neustart weiß nur der Server noch, dass einer verbraucht
        // ist (E-637). In derselben Sitzung sagt es `puzzle.tryAgain`.
        if (session.result == null && session.attemptsLeft == 1)
          _Note(strings.text('puzzle.oneTryLeft')),
        if (spot != null)
          _Note(
            strings.text(
              byPicture ? 'puzzle.spot.howTo' : 'puzzle.spot.listOnce',
            ),
          ),
        if (!byPicture)
          PuzzleAnswerInput(
            puzzle: puzzle,
            draft: draft,
            enabled: !session.isSubmitting,
            onChanged: spot?.onEntry ?? notifier.setDraft,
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
        if (spot != null)
          _OtherRoute(
            spot: spot,
            isSubmitting: session.isSubmitting,
            // Der Satz darüber sagt es schon.
            isExplained: session.failure is PuzzleOtherRouteChosen,
          ),
        PuzzleHintPanel(
          puzzle: puzzle,
          session: session,
          onOpened: () => reportDetached(
            notifier.restoreHints(puzzle),
            origin: 'puzzles.hints.restore',
          ),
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

/// Ein ruhiger Satz über oder unter der Eingabe.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: WholeWordText(
      text,
      style: FactTypography.bodyText.copyWith(
        fontSize: 15,
        height: 1.4,
        color: context.factColors.ink2,
      ),
    ),
  );
}

/// Der andere Weg zu einer Bildstelle, oder warum er gerade zu ist.
class _OtherRoute extends ConsumerWidget {
  const _OtherRoute({
    required this.spot,
    required this.isSubmitting,
    required this.isExplained,
  });

  final _SpotEntry spot;
  final bool isSubmitting;
  final bool isExplained;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool byPicture = spot.route == SpotRoute.picture;
    if (spot.isRouteFixed) {
      return byPicture && !isExplained
          ? Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Note(strings.text('puzzle.spot.listLater')),
            )
          : const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton(
        key: byPicture ? PuzzleView.listKey : PuzzleView.pictureKey,
        onPressed: isSubmitting
            ? null
            : () =>
                  spot.onRoute(byPicture ? SpotRoute.list : SpotRoute.picture),
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        child: WholeWordText(
          strings.text(
            byPicture ? 'puzzle.spot.useList' : 'puzzle.spot.usePicture',
          ),
          textAlign: TextAlign.center,
          style: FactTypography.bodyText.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: context.factColors.ink,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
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
          // „Richtig!“ steht ohne Haken.
          symbol: result == null ? TextSymbols.check : null,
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
        if (result?.region.isNotEmpty ?? false)
          _Note(strings.text('puzzle.spot.found')),
        if (result?.explanation case final String explanation)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: WholeWordText(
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
  const _Message({required this.text, this.symbol, this.isError = false});

  final String text;
  final AppSymbol? symbol;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final TextStyle style = FactTypography.bodyText.copyWith(
      fontSize: 16,
      height: 1.45,
      fontWeight: FontWeight.w700,
      color: colors.ink,
    );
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
        child: switch (symbol) {
          final AppSymbol symbol => SymbolText(
            text,
            symbol: symbol,
            textAlign: TextAlign.center,
            style: style,
          ),
          null => WholeWordText(
            text,
            textAlign: TextAlign.center,
            style: style,
          ),
        },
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
        child: WholeWordText(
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
