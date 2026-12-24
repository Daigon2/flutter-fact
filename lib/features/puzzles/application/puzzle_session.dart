import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wem ein Rätselstand gehört.
typedef PuzzleSessionKey = ({String? account, String puzzleId});

/// Wie eine Bildstelle beantwortet wird (F5).
enum SpotRoute {
  /// Auf dem Bild angetippt, zwei Versuche.
  picture,

  /// Aus der Liste gewählt, ein Versuch.
  list;

  /// Der Weg, zu dem [answer] gehört. Der Server unterscheidet genauso.
  static SpotRoute of(String answer) =>
      ImagePoint.tryParse(answer) == null ? list : picture;

  /// So lange gilt ein gewählter Weg nach dem letzten Versuch.
  static const Duration lifetime = Duration(hours: 24);
}

/// Der Stand eines Rätsels für ein Konto, solange die App läuft.
///
/// **Nach Konto getrennt (E-100).** Ein Wechsel zeigt den Stand des anderen
/// Kontos, nie den eigenen unter fremdem Namen, und eine Antwort, die erst nach
/// dem Wechsel eintrifft, landet bei dem Konto, das gefragt hat.
///
/// Gelöst und gesperrt kommen auch aus [puzzleProgressProvider], also vom Server.
/// Antwortet der nicht, sieht das Rätsel offen aus und lässt sich spielen.
final puzzleSessionProvider =
    NotifierProvider.family<
      PuzzleSessionNotifier,
      PuzzleSession,
      PuzzleSessionKey
    >(PuzzleSessionNotifier.new);

/// Was der Bildschirm eines Rätsels zeigt.
final class PuzzleSession {
  /// Erzeugt einen Stand.
  const PuzzleSession({
    this.draft = '',
    this.isSubmitting = false,
    this.wasSolvedBefore = false,
    this.result,
    this.resultAt,
    this.failure,
    this.lockedUntilUtc,
    this.attemptsLeft,
    this.spotRoute,
    this.spotRouteUntilUtc,
    this.hints,
    this.hintsLanguageCode,
    this.isLoadingHints = false,
    this.hintFailure,
  });

  /// Die Eingabe: getippter Text, Kennung einer Antwort oder Richtung.
  final String draft;

  /// Läuft gerade eine Auswertung?
  final bool isSubmitting;

  /// War es schon gelöst, bevor die App gestartet ist oder auf einem anderen
  /// Gerät? Dann gibt es hier kein [result] und keine Erklärung.
  final bool wasSolvedBefore;

  /// Die letzte Auswertung des Servers.
  final PuzzleAnswerResult? result;

  /// Wann [result] eintraf, nach der Uhr des Geräts.
  ///
  /// Die Schnitzeljagd erkennt daran, ob eine Gutschrift zu ihr gehört oder
  /// schon vorher an der Fakt-Akte kam.
  final DateTime? resultAt;

  /// Warum die letzte Antwort nicht ausgewertet wurde.
  final PuzzleFailure? failure;

  /// Bis wann keine Antwort mehr angenommen wird.
  final DateTime? lockedUntilUtc;

  /// Wie viele Versuche noch frei sind, soweit der Server es gesagt hat.
  final int? attemptsLeft;

  /// Auf welchem Weg die Bildstelle schon beantwortet wurde.
  final SpotRoute? spotRoute;

  /// Wann die Wahl wieder frei ist.
  final DateTime? spotRouteUntilUtc;

  /// Die Tipps, `null` solange niemand gefragt hat.
  final List<PuzzleHint>? hints;

  /// In welcher Sprache [hints] stehen.
  final String? hintsLanguageCode;

  /// Wird gerade ein Tipp geholt?
  final bool isLoadingHints;

  /// Warum das nicht ging.
  final PuzzleFailure? hintFailure;

  /// Hat der Server eine richtige Antwort bestätigt?
  bool get isSolved => wasSolvedBefore || (result?.correct ?? false);

  /// Nimmt der Server gerade keine Antwort an?
  bool isLockedAt(DateTime now) =>
      !isSolved && (lockedUntilUtc?.isAfter(now) ?? false);

  /// Der einzige Weg, der gerade offen ist, `null` bei freier Wahl.
  SpotRoute? spotRouteAt(DateTime now) =>
      spotRouteUntilUtc?.isAfter(now) ?? false ? spotRoute : null;

  /// Die Tipps in der Sprache von [puzzle], `null`, wenn sie noch fehlen.
  List<PuzzleHint>? hintsFor(Puzzle puzzle) =>
      hintsLanguageCode == puzzle.languageCode ? hints : null;

  /// Der nächste verdeckte Tipp, `null`, wenn alle offen sind.
  PuzzleHint? nextHintFor(Puzzle puzzle) {
    for (final PuzzleHint hint in hintsFor(puzzle) ?? const <PuzzleHint>[]) {
      if (!hint.isOpen) {
        return hint;
      }
    }
    return null;
  }
}

/// Eine abgeschickte Antwort, deren Ausgang noch offen ist.
typedef _OpenAttempt = ({
  String versionId,
  String languageCode,
  String answer,
  String operationId,
});

typedef _OpenPurchase = ({
  String versionId,
  String languageCode,
  int number,
  int price,
  String operationId,
});

/// Schickt Antworten ab und deckt Tipps auf.
class PuzzleSessionNotifier extends Notifier<PuzzleSession> {
  /// Erzeugt den Notifier für [key].
  PuzzleSessionNotifier(this.key);

  /// Konto und Rätsel.
  final PuzzleSessionKey key;

  _OpenAttempt? _openAttempt;
  _OpenPurchase? _openPurchase;

  @override
  PuzzleSession build() {
    final String? account = key.account;
    if (account == null) {
      return const PuzzleSession();
    }
    ref.listen<PuzzleProgress?>(
      puzzleProgressProvider(
        account,
      ).select((PuzzleProgressBook book) => book.byPuzzleId[key.puzzleId]),
      (_, PuzzleProgress? next) {
        if (next != null) {
          _emit(
            wasSolvedBefore: next.isSolved && !(state.result?.correct ?? false),
            lockedUntilUtc: next.lockedUntilUtc,
            attemptsLeft: next.attemptsLeft,
          );
        }
      },
    );
    final PuzzleProgress? start = ref
        .read(puzzleProgressProvider(account))
        .byPuzzleId[key.puzzleId];
    return PuzzleSession(
      wasSolvedBefore: start?.isSolved ?? false,
      lockedUntilUtc: start?.lockedUntilUtc,
      attemptsLeft: start?.attemptsLeft,
    );
  }

  /// Auch die Schnitzeljagd soll wissen, was diese Antwort ergeben hat.
  void _remember({required bool isSolved, DateTime? lockedUntilUtc}) => ref
      .read(puzzleProgressProvider(key.account).notifier)
      .record(
        PuzzleProgress(
          puzzleId: key.puzzleId,
          isSolved: isSolved,
          lockedUntilUtc: lockedUntilUtc,
        ),
      );

  /// Merkt sich die Eingabe. Sie übersteht Funkloch und Schließen.
  void setDraft(String draft) {
    if (state.isSubmitting || draft == state.draft) {
      return;
    }
    _emit(draft: draft, clearFailure: true);
  }

  /// Lässt die Eingabe auf dem Server auswerten.
  ///
  /// Solange eine Auswertung läuft, tut ein zweiter Tipp nichts. Bleibt die
  /// Antwort des Servers aus, trägt die Wiederholung **derselben** Eingabe
  /// dieselbe Kennung: kam die erste doch an, zählt sie nur einmal. Eine andere
  /// Eingabe ist ein neuer Versuch und bekommt eine neue.
  Future<void> submit(Puzzle puzzle) async {
    final String answer = state.draft.trim();
    if (state.isSubmitting || state.isSolved || answer.isEmpty) {
      return;
    }
    if (key.account == null) {
      _emit(failure: const PuzzleSignInRequired());
      return;
    }
    final _OpenAttempt? open = _openAttempt;
    final _OpenAttempt attempt =
        open != null &&
            open.versionId == puzzle.versionId &&
            open.languageCode == puzzle.languageCode &&
            open.answer == answer
        ? open
        : (
            versionId: puzzle.versionId,
            languageCode: puzzle.languageCode,
            answer: answer,
            operationId: newOperationId(),
          );
    _openAttempt = attempt;
    _emit(isSubmitting: true, clearFailure: true, clearResult: true);
    final Object standing = ref
        .read(progressProvider(key.account).notifier)
        .standing;
    try {
      final Future<PuzzleAnswerResult> sent = ref
          .read(puzzleRepositoryProvider)
          .submitAnswer(
            versionId: attempt.versionId,
            languageCode: attempt.languageCode,
            answer: attempt.answer,
            operationId: attempt.operationId,
          );
      ref.read(loadRecoveryProvider).holdDuring(sent);
      final PuzzleAnswerResult result = await sent;
      _openAttempt = null;
      if (!ref.mounted) {
        return;
      }
      ref
          .read(progressProvider(key.account).notifier)
          .applyServerTotals(
            coinBalance: result.coinBalance,
            xp: result.xp,
            score: result.score,
            sentAt: standing,
          );
      final bool usedAttempt = !result.correct && !result.alreadySolved;
      _emit(
        result: result,
        lockedUntilUtc: result.lockedUntilUtc,
        attemptsLeft: result.attemptsLeft,
        spotRoute: puzzle.form == PuzzleForm.region && usedAttempt
            ? SpotRoute.of(answer)
            : null,
      );
      _remember(
        isSolved: result.correct || result.alreadySolved,
        lockedUntilUtc: result.lockedUntilUtc,
      );
    } on PuzzleFailure catch (failure) {
      if (failure is! PuzzleUnavailable) {
        _openAttempt = null;
      }
      if (!ref.mounted) {
        return;
      }
      if (failure is PuzzleOutdated) {
        _reloadPuzzles();
      }
      _emit(
        failure: failure,
        lockedUntilUtc: failure is PuzzleAttemptsExhausted
            ? failure.lockedUntilUtc
            : null,
        spotRoute: failure is PuzzleOtherRouteChosen
            ? switch (SpotRoute.of(answer)) {
                SpotRoute.picture => SpotRoute.list,
                SpotRoute.list => SpotRoute.picture,
              }
            : null,
        spotRouteUntilUtc: failure is PuzzleOtherRouteChosen
            ? failure.freeAtUtc
            : null,
      );
      if (failure is PuzzleAttemptsExhausted) {
        _remember(isSolved: false, lockedUntilUtc: failure.lockedUntilUtc);
      }
    } finally {
      if (ref.mounted && state.isSubmitting) {
        _emit(isSubmitting: false);
      }
    }
  }

  /// Zeigt den nächsten Tipp, soweit das ohne Rückfrage geht.
  ///
  /// Beim ersten Mal kommt die Liste. Kostet der nächste nichts, wird er gleich
  /// aufgedeckt. Kostet er etwas, steht danach der Preis auf dem Knopf, und
  /// erst der nächste Tipp darauf kauft. Bringt die Liste schon geholte Tipps
  /// mit, bleibt es bei denen: ein weiterer senkt die Belohnung und braucht
  /// deshalb einen eigenen Druck (P121, E-512).
  Future<void> showNextHint(Puzzle puzzle) async {
    if (state.isLoadingHints || key.account == null) {
      return;
    }
    final bool priceWasVisible = state.hintsFor(puzzle) != null;
    _emit(isLoadingHints: true, clearHintFailure: true);
    try {
      if (!priceWasVisible) {
        await _loadHints(puzzle);
      }
      if (!ref.mounted) {
        return;
      }
      final bool bringsOpenOnes =
          !priceWasVisible &&
          (state.hintsFor(puzzle)?.any((PuzzleHint h) => h.isOpen) ?? false);
      final PuzzleHint? next = state.nextHintFor(puzzle);
      if (next != null &&
          !bringsOpenOnes &&
          (priceWasVisible || next.price == 0)) {
        await _reveal(puzzle, next);
      }
    } on PuzzleFailure catch (failure) {
      if (failure is! PuzzleUnavailable) {
        _openPurchase = null;
      }
      if (!ref.mounted) {
        return;
      }
      if (failure is PuzzleOutdated) {
        _reloadPuzzles();
      }
      // Ein anderer Preis heißt: die alte Liste ist falsch. Mit der neuen steht
      // der richtige da, gekauft wird erst beim nächsten Tippen.
      if (failure is PuzzleHintPriceChanged) {
        try {
          await _loadHints(puzzle);
        } on PuzzleFailure {
          if (ref.mounted) {
            _emit(clearHints: true);
          }
        }
      }
      if (ref.mounted) {
        _emit(hintFailure: failure);
      }
    } finally {
      if (ref.mounted && state.isLoadingHints) {
        _emit(isLoadingHints: false);
      }
    }
  }

  /// Zeigt beim Öffnen die Tipps, die das Konto schon hat, etwa von gestern
  /// (P121, E-512). Deckt nichts auf und kostet nichts.
  ///
  /// Scheitert das Laden, fehlen sie wie vorher; der Knopf holt sie dann.
  Future<void> restoreHints(Puzzle puzzle) async {
    if (key.account == null || state.hintsFor(puzzle) != null) {
      return;
    }
    final List<PuzzleHint> hints;
    try {
      hints = await ref
          .read(puzzleRepositoryProvider)
          .hints(
            versionId: puzzle.versionId,
            languageCode: puzzle.languageCode,
          );
    } on PuzzleFailure {
      return;
    }
    // Inzwischen kann der Knopf selbst geladen und aufgedeckt haben. Diese
    // Antwort ist dann die ältere.
    if (!ref.mounted ||
        state.isLoadingHints ||
        state.hintsFor(puzzle) != null ||
        !hints.any((PuzzleHint hint) => hint.isOpen)) {
      return;
    }
    _emit(hints: hints, hintsLanguageCode: puzzle.languageCode);
  }

  void _reloadPuzzles() => ref
    ..invalidate(factPuzzlesProvider)
    ..invalidate(factPicturePuzzlesProvider);

  Future<void> _loadHints(Puzzle puzzle) async {
    final List<PuzzleHint> hints = await ref
        .read(puzzleRepositoryProvider)
        .hints(versionId: puzzle.versionId, languageCode: puzzle.languageCode);
    if (ref.mounted) {
      _emit(hints: hints, hintsLanguageCode: puzzle.languageCode);
    }
  }

  Future<void> _reveal(Puzzle puzzle, PuzzleHint hint) async {
    final _OpenPurchase? open = _openPurchase;
    final _OpenPurchase purchase =
        open != null &&
            open.versionId == puzzle.versionId &&
            open.languageCode == puzzle.languageCode &&
            open.number == hint.number &&
            open.price == hint.price
        ? open
        : (
            versionId: puzzle.versionId,
            languageCode: puzzle.languageCode,
            number: hint.number,
            price: hint.price,
            operationId: newOperationId(),
          );
    _openPurchase = purchase;
    final Future<PuzzleHintPurchase> sent = ref
        .read(puzzleRepositoryProvider)
        .revealHint(
          versionId: purchase.versionId,
          languageCode: purchase.languageCode,
          number: purchase.number,
          shownPrice: purchase.price,
          operationId: purchase.operationId,
        );
    ref.read(loadRecoveryProvider).holdDuring(sent);
    final PuzzleHintPurchase bought = await sent;
    _openPurchase = null;
    if (!ref.mounted) {
      return;
    }
    if (bought.paidCoins > 0) {
      _applyBalance(bought.coinBalance);
    }
    _emit(
      hints: <PuzzleHint>[
        for (final PuzzleHint known in state.hints ?? const <PuzzleHint>[])
          if (known.number == bought.number)
            PuzzleHint(
              number: known.number,
              price: known.price,
              isOpen: true,
              text: bought.text,
            )
          else
            known,
      ],
    );
  }

  /// Der Kauf meldet nur die Coins. XP und Punkte ändert er nicht.
  void _applyBalance(int coinBalance) {
    final ProgressSnapshot? known = ref
        .read(progressProvider(key.account))
        .value;
    if (known == null) {
      ref.invalidate(progressProvider(key.account));
      return;
    }
    ref
        .read(progressProvider(key.account).notifier)
        .applyServerTotals(
          coinBalance: coinBalance,
          xp: known.xp,
          score: known.score,
        );
  }

  /// Schreibt den Stand mit den genannten Änderungen.
  ///
  /// Ergebnis, Fehler und beide Ladezeichen beenden einander: kommt eines, ist
  /// die Auswertung vorbei.
  void _emit({
    String? draft,
    bool? isSubmitting,
    bool? wasSolvedBefore,
    PuzzleAnswerResult? result,
    PuzzleFailure? failure,
    DateTime? lockedUntilUtc,
    int? attemptsLeft,
    SpotRoute? spotRoute,
    DateTime? spotRouteUntilUtc,
    List<PuzzleHint>? hints,
    String? hintsLanguageCode,
    bool? isLoadingHints,
    PuzzleFailure? hintFailure,
    bool clearResult = false,
    bool clearFailure = false,
    bool clearHints = false,
    bool clearHintFailure = false,
  }) {
    state = PuzzleSession(
      draft: draft ?? state.draft,
      isSubmitting:
          isSubmitting ??
          (state.isSubmitting && result == null && failure == null),
      wasSolvedBefore: wasSolvedBefore ?? state.wasSolvedBefore,
      result: result ?? (clearResult ? null : state.result),
      resultAt: result != null
          ? ref.read(puzzleClockProvider)()
          : (clearResult ? null : state.resultAt),
      failure: failure ?? (clearFailure ? null : state.failure),
      lockedUntilUtc: lockedUntilUtc ?? state.lockedUntilUtc,
      attemptsLeft: attemptsLeft ?? state.attemptsLeft,
      spotRoute: spotRoute ?? state.spotRoute,
      spotRouteUntilUtc: spotRoute == null
          ? state.spotRouteUntilUtc
          : spotRouteUntilUtc ??
                ref.read(puzzleClockProvider)().add(SpotRoute.lifetime),
      hints: clearHints ? null : (hints ?? state.hints),
      hintsLanguageCode: hintsLanguageCode ?? state.hintsLanguageCode,
      isLoadingHints: isLoadingHints ?? state.isLoadingHints,
      hintFailure: hintFailure ?? (clearHintFailure ? null : state.hintFailure),
    );
  }
}
