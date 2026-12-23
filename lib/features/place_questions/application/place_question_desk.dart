import 'dart:async';

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_consent.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/application/place_question_status.dart';
import 'package:fact_app/features/place_questions/domain/place_question.dart';
import 'package:fact_app/features/place_questions/domain/place_question_failure.dart';
import 'package:fact_app/features/place_questions/domain/place_question_store.dart';
import 'package:fact_app/features/place_questions/domain/place_question_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

/// Feld, Einwilligung und letzte Antwort zu einer Geschichte.
final class PlaceQuestionDesk {
  /// Erzeugt den Stand.
  const PlaceQuestionDesk({
    this.text = '',
    this.sent,
    this.isSending = false,
    this.isWaiting = false,
    this.failure,
    this.resumesAt,
    this.hasFoundNothing = false,
    this.asksConsent = false,
    this.isAgreeing = false,
    this.answer,
    this.isNewAnswer = false,
  });

  /// Der Text im Feld.
  final String text;

  /// Die Frage, die hinausging, solange ihr Ausgang offen ist.
  final PlaceQuestion? sent;

  /// Ob gerade eine Anfrage läuft.
  final bool isSending;

  /// Ob der Server noch rechnet und die App gleich selbst nachfragt.
  final bool isWaiting;

  /// Warum es zuletzt nicht ging. Weg, sobald jemand weiterschreibt.
  final PlaceQuestionFailure? failure;

  /// Wann es nach zu vielen Versuchen weitergeht, nach der Uhr des Geräts.
  final DateTime? resumesAt;

  /// Ob in unseren Texten nichts dazu stand.
  final bool hasFoundNothing;

  /// Ob die Einwilligung auf ein Ja wartet.
  final bool asksConsent;

  /// Ob das Ja gerade gespeichert wird.
  final bool isAgreeing;

  /// Die letzte Antwort, auch von einem früheren Start.
  final PlaceAnswer? answer;

  /// Ob [answer] eben erst kam.
  final bool isNewAnswer;

  /// Ob erst geklärt sein muss, was aus der Frage wurde.
  bool get isOpen => sent != null && !isSending && !isWaiting;

  /// Ob der Text gerade nicht zu ändern ist.
  bool get isLocked => sent != null || isSending || isAgreeing;

  /// Text und Antwort bleiben, alles andere ist weg, wenn es hier nicht steht.
  PlaceQuestionDesk _next({
    String? text,
    PlaceQuestion? sent,
    bool isSending = false,
    bool isWaiting = false,
    PlaceQuestionFailure? failure,
    DateTime? resumesAt,
    bool hasFoundNothing = false,
    bool asksConsent = false,
    bool isAgreeing = false,
    PlaceAnswer? answer,
    bool? isNewAnswer,
  }) => PlaceQuestionDesk(
    text: text ?? this.text,
    sent: sent,
    isSending: isSending,
    isWaiting: isWaiting,
    failure: failure,
    resumesAt: resumesAt,
    hasFoundNothing: hasFoundNothing,
    asksConsent: asksConsent,
    isAgreeing: isAgreeing,
    answer: answer ?? this.answer,
    isNewAnswer: isNewAnswer ?? this.isNewAnswer,
  );
}

/// Die Ortsfragen zu einer Geschichte, je Konto. `null` als Konto ist der Gast.
final placeQuestionDeskProvider = NotifierProvider.autoDispose
    .family<PlaceQuestionDeskNotifier, PlaceQuestionDesk, PlaceQuestionKey>(
      PlaceQuestionDeskNotifier.new,
    );

/// Siehe [placeQuestionDeskProvider].
class PlaceQuestionDeskNotifier extends Notifier<PlaceQuestionDesk> {
  /// Erzeugt den Notifier.
  PlaceQuestionDeskNotifier(this.key);

  /// Konto und Geschichte.
  final PlaceQuestionKey key;

  Timer? _wait;

  /// Für welche Frage die App schon einmal selbst nachgefragt hat.
  String? _waitedFor;

  /// Die Kennung einer Meldung, deren Ausgang offen ist.
  String? _reportOperation;

  PlaceQuestionStore get _store => ref.read(placeQuestionStoreProvider);

  /// Ob die Sitzung noch [key] gehört. Nach einem Wechsel geht nichts mehr
  /// hinaus und nichts mehr ans Gerät (E-159).
  bool get _isCurrent =>
      ref.mounted && ref.read(placeQuestionAccountProvider) == key.account;

  @override
  PlaceQuestionDesk build() {
    ref
      ..onDispose(() => _wait?.cancel())
      // Solange jemand fragt, bleibt auch der Stand wach.
      ..listen(_status, (_, _) {});
    final String? account = key.account;
    final StoredPlaceQuestion? own = _questionOf(account);
    final PlaceAnswer? answer = account == null
        ? null
        : _store
              .readAnswers(account)
              .where((PlaceAnswer a) => a.factId == key.factId)
              .firstOrNull;
    if (account != null &&
        ref.read(placeQuestionSignInProvider) == key.factId &&
        own?.sent == null) {
      final StoredPlaceQuestion? guest = _questionOf(null);
      if (guest != null) {
        // Erst nach dem Aufbau: der Speicher ist keine Sache dieses Bildes.
        unawaited(Future<void>.microtask(() => _takeOver(guest.text)));
        return PlaceQuestionDesk(text: guest.text, answer: answer);
      }
    }
    return PlaceQuestionDesk(
      text: own?.text ?? '',
      sent: own?.sent,
      answer: answer,
    );
  }

  NotifierProvider<PlaceQuestionStatusNotifier, PlaceQuestionStatusView>
  get _status =>
      placeQuestionStatusProvider((account: key.account, factId: key.factId));

  StoredPlaceQuestion? _questionOf(String? account) => _store
      .readQuestions(account)
      .where((StoredPlaceQuestion q) => q.factId == key.factId)
      .firstOrNull;

  Future<void> _takeOver(String text) async {
    if (!_isCurrent) {
      return;
    }
    ref.read(placeQuestionSignInProvider.notifier).done();
    await _keep(text);
    await _keepFor(null, '');
  }

  Future<void> _keep(String text, {PlaceQuestion? sent}) =>
      _keepFor(key.account, text, sent: sent);

  Future<void> _keepFor(String? account, String text, {PlaceQuestion? sent}) =>
      _store.writeQuestions(
        account,
        withPlaceQuestion(
          _store.readQuestions(account),
          StoredPlaceQuestion(factId: key.factId, text: text, sent: sent),
        ),
      );

  Future<void> _keepAnswer(PlaceAnswer answer) => _store.writeAnswers(
    key.account!,
    withPlaceAnswer(_store.readAnswers(key.account!), answer),
  );

  /// Übernimmt, was jemand tippt.
  Future<void> write(String text) async {
    if (state.isLocked || text == state.text) {
      return;
    }
    state = state._next(text: text, asksConsent: state.asksConsent);
    await _keep(text);
  }

  /// Schickt die Frage ab, oder holt eine offene noch einmal. Ohne
  /// Einwilligung erscheint zuerst die Karte.
  Future<void> send() async {
    if (state.isSending ||
        state.isAgreeing ||
        !_isCurrent ||
        key.account == null) {
      return;
    }
    if (state.sent case final PlaceQuestion open) {
      return _ask(open, isFirst: false);
    }
    if (!canAskPlaceQuestion(state.text)) {
      return;
    }
    if (ref.read(_status).status == null) {
      state = state._next(isSending: true);
      await ref.read(_status.notifier).reload();
      if (!_isCurrent) {
        return;
      }
    }
    final PlaceQuestionStatusView view = ref.read(_status);
    final PlaceQuestionStatus? status = view.status;
    if (status == null) {
      // Ohne Stand weiß die App nicht, ob es ein Ja gibt.
      state = state._next(
        failure: PlaceQuestionFailure(
          view.failure ?? PlaceQuestionFailureKind.unexpected,
        ),
      );
    } else if (status.hasConsent) {
      await _ask(_question(), isFirst: true);
    } else {
      state = state._next(asksConsent: true);
    }
  }

  /// Stimmt zu und schickt die Frage dann ab.
  Future<void> agree() async {
    final int? version = ref.read(_status).status?.consentVersion;
    if (!state.asksConsent ||
        state.isAgreeing ||
        !_isCurrent ||
        version != knownConsentVersion) {
      return;
    }
    final PlaceQuestion? open = state.sent;
    final KeepAliveLink link = ref.keepAlive();
    try {
      state = state._next(sent: open, asksConsent: true, isAgreeing: true);
      await savePlaceQuestionConsent(ref, knownConsentVersion, given: true);
      if (!_isCurrent) {
        return;
      }
      state = state._next(sent: open);
      if (open != null) {
        await _ask(open, isFirst: false);
      } else if (canAskPlaceQuestion(state.text)) {
        await _ask(_question(), isFirst: true);
      }
    } on PlaceQuestionFailure catch (failure) {
      if (_isCurrent) {
        state = state._next(sent: open, asksConsent: true, failure: failure);
        _reloadStatusAfter(failure.kind);
      }
    } finally {
      link.close();
    }
  }

  /// „Lieber nicht“. Die Karte kommt beim nächsten Senden wieder.
  void declineConsent() {
    if (!state.isAgreeing) {
      state = state._next(sent: state.sent);
    }
  }

  /// Gibt eine offene Frage auf.
  Future<void> discard() async {
    if (state.isSending || state.isAgreeing) {
      return;
    }
    _wait?.cancel();
    state = state._next(text: '');
    await _keep('');
  }

  PlaceQuestion _question() {
    final PlaceAnswer? last = state.answer;
    return PlaceQuestion(
      factId: key.factId,
      text: cleanPlaceQuestion(state.text),
      languageCode: ref.read(appLanguageProvider).code,
      operationId: ref.read(placeQuestionOperationIdProvider)(),
      previous: last == null
          ? null
          : (
              question: last.question,
              answer: String.fromCharCodes(
                last.text.runes.take(previousAnswerMaxLength),
              ),
            ),
    );
  }

  Future<void> _ask(PlaceQuestion question, {required bool isFirst}) async {
    _wait?.cancel();
    // Wer die Seite schließt, soll die Antwort trotzdem noch bekommen.
    final KeepAliveLink link = ref.keepAlive();
    try {
      state = state._next(sent: question, isSending: true, isNewAnswer: false);
      // Vor dem Senden: stürzt die App jetzt ab, weiß sie beim nächsten Mal,
      // dass der Ausgang offen ist.
      await _keep(state.text, sent: question);
      if (!_isCurrent) {
        return;
      }
      final PlaceQuestionResult result = await ref
          .read(placeQuestionRepositoryProvider)
          .ask(question);
      if (_isCurrent) {
        await _take(result);
      }
    } on PlaceQuestionFailure catch (failure) {
      if (_isCurrent) {
        await _fail(question, failure, isFirst: isFirst);
      }
    } finally {
      link.close();
    }
  }

  Future<void> _take(PlaceQuestionResult result) async {
    final PlaceQuestionStatus? status = result.status;
    if (status == null) {
      unawaited(ref.read(_status.notifier).reload());
    } else {
      ref.read(_status.notifier).apply(status);
    }
    final PlaceAnswer? answer = result.answer;
    state = state._next(
      text: answer == null ? null : '',
      hasFoundNothing: answer == null,
      // In der Zwischenzeit widerrufen: die nächste Frage braucht ein neues Ja.
      asksConsent: ref.read(_status).status?.hasConsent == false,
      answer: answer,
      isNewAnswer: answer != null,
    );
    // Zuerst die Antwort: bricht es dazwischen ab, ist die Frage noch offen.
    if (answer != null) {
      await _keepAnswer(answer);
    }
    if (_isCurrent) {
      await _keep(state.text);
    }
  }

  Future<void> _fail(
    PlaceQuestion question,
    PlaceQuestionFailure failure, {
    required bool isFirst,
  }) async {
    final PlaceQuestionFailureKind kind = failure.kind;
    final bool isStillOpen = isFirst ? _opens(kind) : !_settles(kind);
    final bool waits =
        kind == PlaceQuestionFailureKind.stillRunning &&
        _waitedFor != question.operationId;
    if (waits) {
      _waitedFor = question.operationId;
      _wait = Timer(placeQuestionWait, () => unawaited(send()));
    }
    state = state._next(
      sent: isStillOpen ? question : null,
      isWaiting: waits,
      failure: failure,
      resumesAt: switch (failure.retryAfter) {
        final Duration time => ref.read(placeQuestionClockProvider)().add(time),
        null => null,
      },
      asksConsent: kind == PlaceQuestionFailureKind.consentRequired,
    );
    _reloadStatusAfter(kind);
    if (!isStillOpen) {
      await _keep(state.text);
    }
  }

  /// Ob nach [kind] beim ersten Versuch offen ist, was aus der Frage wurde.
  static bool _opens(PlaceQuestionFailureKind kind) =>
      kind == PlaceQuestionFailureKind.unclear ||
      kind == PlaceQuestionFailureKind.stillRunning;

  /// Ob es sich nach [kind] nicht mehr lohnt, eine offene Frage zu holen.
  static bool _settles(PlaceQuestionFailureKind kind) => switch (kind) {
    PlaceQuestionFailureKind.noSheet ||
    PlaceQuestionFailureKind.notCollected ||
    PlaceQuestionFailureKind.noQuestionsLeft ||
    PlaceQuestionFailureKind.alreadyAnswered ||
    PlaceQuestionFailureKind.invalid => true,
    _ => false,
  };

  /// Diese Gründe stehen auch im Stand.
  void _reloadStatusAfter(PlaceQuestionFailureKind kind) {
    if (kind == PlaceQuestionFailureKind.consentRequired ||
        kind == PlaceQuestionFailureKind.noSheet ||
        kind == PlaceQuestionFailureKind.notCollected ||
        kind == PlaceQuestionFailureKind.noQuestionsLeft ||
        kind == PlaceQuestionFailureKind.paused) {
      unawaited(ref.read(_status.notifier).reload());
    }
  }

  /// Meldet die letzte Antwort. Liefert, warum es nicht ging, sonst `null`.
  Future<PlaceQuestionFailureKind?> report(
    AnswerReportReason reason, {
    String? details,
  }) async {
    final PlaceAnswer? answer = state.answer;
    if (answer == null || !_isCurrent) {
      return PlaceQuestionFailureKind.unexpected;
    }
    final String operationId = _reportOperation ??= ref.read(
      placeQuestionOperationIdProvider,
    )();
    final String note = details?.trim() ?? '';
    final KeepAliveLink link = ref.keepAlive();
    try {
      await ref
          .read(placeQuestionRepositoryProvider)
          .report(
            answer,
            reason,
            operationId: operationId,
            details: note.isEmpty ? null : note,
          );
      await _markReported(answer);
      return null;
    } on PlaceQuestionFailure catch (failure) {
      if (failure.kind == PlaceQuestionFailureKind.alreadyReported) {
        await _markReported(answer);
      } else if (failure.kind != PlaceQuestionFailureKind.unclear &&
          failure.kind != PlaceQuestionFailureKind.offline) {
        _reportOperation = null;
      }
      return failure.kind;
    } finally {
      link.close();
    }
  }

  Future<void> _markReported(PlaceAnswer answer) async {
    _reportOperation = null;
    // Währenddessen kann schon die nächste Antwort dastehen.
    if (_isCurrent && state.answer?.questionId == answer.questionId) {
      state = PlaceQuestionDesk(
        text: state.text,
        sent: state.sent,
        isSending: state.isSending,
        isWaiting: state.isWaiting,
        failure: state.failure,
        resumesAt: state.resumesAt,
        hasFoundNothing: state.hasFoundNothing,
        asksConsent: state.asksConsent,
        isAgreeing: state.isAgreeing,
        answer: answer.reported(),
      );
      await _keepAnswer(answer.reported());
    }
  }
}
