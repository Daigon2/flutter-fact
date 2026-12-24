import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_read_providers.dart';
import 'package:fact_app/features/daily/domain/daily_resume.dart';
import 'package:fact_app/features/daily/domain/daily_stats.dart';
import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

/// Wo das Vollbild steht.
enum DailyPhase {
  /// Der Feed kommt.
  loading,

  /// Der Feed kam nicht. Ein Knopf lädt neu.
  failed,

  /// Es gibt eine Karte oder das Ende.
  ready,
}

/// Ein Tipp, der noch nicht beim Server angekommen ist. Er bleibt stehen, bis
/// er ankommt, und trägt bei jeder Wiederholung dieselbe Kennung.
final class DailyPendingAction {
  /// Erzeugt den Tipp.
  const DailyPendingAction({
    required this.storyId,
    required this.versionId,
    required this.action,
    required this.operationId,
    required this.recordedAt,
    this.choiceId,
    this.number,
  });

  /// Die Geschichte.
  final String storyId;

  /// Die Fassung.
  final String versionId;

  /// Was getan wurde.
  final DailyAction action;

  /// Die Kennung für den Server.
  final String operationId;

  /// Wann getippt wurde.
  final DateTime recordedAt;

  /// Gewählte Möglichkeit.
  final String? choiceId;

  /// Geschätzter Wert.
  final num? number;
}

/// Der Zustand des Vollbilds.
final class DailySessionState {
  /// Erzeugt den Zustand.
  const DailySessionState({
    this.phase = DailyPhase.loading,
    this.walk,
    this.loadFailure,
    this.reveals = const <String, DailyReveal>{},
    this.busy = false,
    this.pending,
    this.actionFailure,
    this.stampFor,
    this.storyGone = false,
  });

  /// Laden, Fehler oder bereit.
  final DailyPhase phase;

  /// Der Weg durch heute und den Feed, ab [DailyPhase.ready].
  final DailyWalk? walk;

  /// Warum der Feed nicht kam.
  final DailyFailure? loadFailure;

  /// Die Auflösungen dieser Sitzung je Geschichte, in der Sprache der Seite.
  final Map<String, DailyReveal> reveals;

  /// Ein Tipp ist unterwegs.
  final bool busy;

  /// Der Tipp, der noch nicht angekommen ist.
  final DailyPendingAction? pending;

  /// Warum er nicht angekommen ist.
  final DailyFailure? actionFailure;

  /// Der Stempel erscheint nur direkt nach dem Tippen (`stampFor`, PWA).
  final String? stampFor;

  /// Die vorige Geschichte gab es nicht mehr, deshalb geht es weiter.
  final bool storyGone;

  /// Die Statistik aus allem, was bekannt ist.
  DailyStats? get stats {
    final DailyWalk? current = walk;
    return current == null
        ? null
        : dailyStats(current.records, today: current.serverDay);
  }

  DailySessionState _copy({
    DailyPhase? phase,
    DailyWalk? walk,
    DailyFailure? loadFailure,
    Map<String, DailyReveal>? reveals,
    bool? busy,
    DailyPendingAction? pending,
    bool clearPending = false,
    DailyFailure? actionFailure,
    bool clearActionFailure = false,
    String? stampFor,
    bool clearStamp = false,
    bool? storyGone,
  }) => DailySessionState(
    phase: phase ?? this.phase,
    walk: walk ?? this.walk,
    loadFailure: loadFailure ?? this.loadFailure,
    reveals: reveals ?? this.reveals,
    busy: busy ?? this.busy,
    pending: clearPending ? null : (pending ?? this.pending),
    actionFailure: clearActionFailure
        ? null
        : (actionFailure ?? this.actionFailure),
    stampFor: clearStamp ? null : (stampFor ?? this.stampFor),
    storyGone: storyGone ?? this.storyGone,
  );
}

/// Das Vollbild der Geschichte des Tages, je Konto und Sprache (E-100).
final dailySessionProvider = NotifierProvider.autoDispose
    .family<DailySession, DailySessionState, DailyKey>(DailySession.new);

/// Besitzer von [dailySessionProvider].
///
/// Ein Gast rät über `reveal_daily_guess` und behält den Eintrag am Gerät,
/// ein Konto gibt über `submit_daily_action` ab. Eine Lese-Karte zählt als
/// gelesen, sobald sie offen ist, wie in der PWA (`daily-story.jsx:574-582`),
/// und zeigt die Geschichte erst, wenn der Server sie geschickt hat.
class DailySession extends Notifier<DailySessionState> {
  /// Erzeugt den Besitzer für [key].
  DailySession(this.key);

  /// Konto und Sprache.
  final DailyKey key;

  late LoadRecovery _recovery;

  @override
  DailySessionState build() {
    // Beim Schließen merken, wann man zuletzt drin war (`:571`). Vorher
    // gelesen: nach dem Abbau darf `ref` nicht mehr lesen.
    final DailyResumeMemory resume = ref.read(dailyResumeProvider.notifier);
    final DateTime Function() clock = ref.read(dailyClockProvider);
    // Riverpod verbietet, im Abbau einen anderen Provider zu ändern; die
    // Zeit wird jetzt genommen und gleich danach eingetragen.
    ref.onDispose(() {
      final DateTime closed = clock();
      scheduleMicrotask(() => resume.closedAt(closed));
    });
    _recovery = ref.read(loadRecoveryProvider);
    ref.onDispose(() => _recovery.forget(this));
    unawaited(Future<void>.microtask(_load));
    return const DailySessionState();
  }

  /// „Mehr aus einer Stadt“ (P64): die nächste Karte kommt aus [cityId].
  /// Erst nach der Auflösung, wie „Nächste Geschichte“.
  Future<void> pickCity(String cityId) async {
    final DailyWalk? walk = state.walk;
    if (walk == null || !walk.canAdvance || state.busy) {
      return;
    }
    await _show(walk.pickCity(cityId));
  }

  /// „Alle Städte“.
  void clearCity() {
    final DailyWalk? walk = state.walk;
    if (walk == null) {
      return;
    }
    state = state._copy(walk: walk.clearCity());
    _remember();
  }

  /// Merkt die offene Karte für das Fortsetzen (`dailySaveResume`, `:567`).
  void _remember() {
    final DailyWalk? walk = state.walk;
    final DailyCard? card = walk?.card;
    if (walk == null || card == null || !ref.mounted) {
      return;
    }
    ref
        .read(dailyResumeProvider.notifier)
        .save(
          DailyResume(
            account: key.account,
            languageCode: key.languageCode,
            card: card,
            serverDay: walk.serverDay,
            feedCount: walk.feedCount,
            cityFilter: walk.cityFilter,
            at: ref.read(dailyClockProvider)().toUtc(),
            record: walk.recordFor(card.question.storyId),
            reveal: state.reveals[card.question.storyId],
          ),
        );
  }

  /// Lädt den Feed noch einmal. Ein Tipp darauf holt auch alles andere nach,
  /// was ohne Netz liegen blieb.
  Future<void> reload() {
    _recovery
      ..forget(this)
      ..retryNow();
    return _load();
  }

  /// Tippt auf eine Möglichkeit.
  Future<void> choose(String choiceId) =>
      _act(DailyAction.answer, choiceId: choiceId);

  /// Gibt einen geschätzten Wert ab.
  Future<void> estimate(num value) => _act(DailyAction.answer, number: value);

  /// „Direkt lesen“ ohne Tipp.
  Future<void> skip() => _act(DailyAction.skip);

  /// Schickt den Tipp, der nicht angekommen ist, noch einmal.
  Future<void> retry() async {
    final DailyPendingAction? pending = state.pending;
    if (pending == null) {
      return;
    }
    await _act(
      pending.action,
      choiceId: pending.choiceId,
      number: pending.number,
    );
  }

  /// „Nächste Geschichte“.
  Future<void> next() async {
    final DailyWalk? walk = state.walk;
    if (walk == null || !walk.canAdvance || state.busy) {
      return;
    }
    await _show(walk.advance());
  }

  Future<void> _load() async {
    if (!ref.mounted) {
      return;
    }
    state = const DailySessionState();
    final DailyFeed feed;
    try {
      if (key.account != null) {
        // Liegt noch etwas vom Gast da, war die Übergabe ohne Netz. Beim
        // Öffnen ein neuer Versuch, mit denselben Kennungen.
        if (ref.read(dailyGuestRecordsProvider).isNotEmpty) {
          ref.invalidate(dailyHandoverProvider);
        }
        await ref.read(dailyHandoverProvider.future);
      }
      final List<DailyRecord> guest = ref.read(dailyGuestRecordsProvider);
      feed = await loadDailyFeed(
        ref,
        key,
        exclude: <String>{for (final DailyRecord r in guest) r.storyId},
      );
    } on DailyFailure catch (failure) {
      if (ref.mounted) {
        state = DailySessionState(
          phase: DailyPhase.failed,
          loadFailure: failure,
        );
        _recovery.waitFor(this, () => unawaited(_load()));
      }
      return;
    }
    if (!ref.mounted) {
      return;
    }
    final List<DailyRecord> local = ref.read(dailyGuestRecordsProvider);
    // Ist heute offen? Erst ohne Fortsetzen gerechnet, die Regel braucht es.
    final DailyWalk fresh = DailyWalk.start(feed: feed, localRecords: local);
    final DailyResume? resume = ref.read(dailyResumeProvider);
    final DailyResumeKind kind = dailyResumeKind(
      resume: resume,
      account: key.account,
      languageCode: key.languageCode,
      serverDay: feed.serverDay,
      now: ref.read(dailyClockProvider)(),
      openTodayStoryId: fresh.today != null && !fresh.todayDone
          ? fresh.today!.question.storyId
          : null,
    );
    final DailyWalk walk = kind == DailyResumeKind.none
        ? fresh
        : DailyWalk.start(
            feed: feed,
            localRecords: local,
            resume: resume,
            resumeKind: kind,
          );
    final DailyEntry? today = feed.today;
    final DailyReveal? resumedReveal = kind == DailyResumeKind.sameCard
        ? resume?.reveal
        : null;
    state = DailySessionState(
      phase: DailyPhase.ready,
      reveals: <String, DailyReveal>{
        if (today != null && today.reveal != null)
          today.question.storyId: today.reveal!,
        ?resume?.card.question.storyId: ?resumedReveal,
      },
    );
    await _show(walk);
  }

  Future<void> _show(DailyWalk walk) async {
    state = state._copy(
      walk: walk,
      clearPending: true,
      clearActionFailure: true,
      clearStamp: true,
      storyGone: false,
    );
    _remember();
    final DailyCard? card = walk.card;
    if (card != null &&
        card.isReadCard &&
        walk.recordFor(card.question.storyId) == null) {
      await _act(DailyAction.read);
    }
  }

  Future<void> _act(DailyAction action, {String? choiceId, num? number}) async {
    final DailyWalk? walk = state.walk;
    final DailyCard? card = walk?.card;
    if (walk == null || card == null || state.busy) {
      return;
    }
    if (walk.recordFor(card.question.storyId) != null) {
      return;
    }
    final DailyPendingAction? previous = state.pending;
    final DailyPendingAction pending =
        previous != null &&
            previous.storyId == card.question.storyId &&
            previous.action == action &&
            previous.choiceId == choiceId &&
            previous.number == number
        ? previous
        : DailyPendingAction(
            storyId: card.question.storyId,
            versionId: card.question.versionId,
            action: action,
            operationId: ref.read(dailyOperationIdsProvider)(),
            recordedAt: ref.read(dailyClockProvider)().toUtc(),
            choiceId: choiceId,
            number: number,
          );
    state = state._copy(busy: true, pending: pending, clearActionFailure: true);
    // Wer das Blatt vor der Antwort schließt, hat trotzdem geantwortet
    // (E-631).
    final KeepAliveLink link = ref.keepAlive();
    try {
      await _send(walk, pending);
    } finally {
      link.close();
    }
  }

  Future<void> _send(DailyWalk walk, DailyPendingAction pending) async {
    final DailyRepository repository = ref.read(dailyRepositoryProvider);
    final DailyOutcome outcome;
    try {
      outcome = key.account == null
          ? await repository.guess(
              versionId: pending.versionId,
              action: pending.action,
              choiceId: pending.choiceId,
              number: pending.number,
            )
          : await repository.submit(
              versionId: pending.versionId,
              action: pending.action,
              operationId: pending.operationId,
              choiceId: pending.choiceId,
              number: pending.number,
              recordedAt: pending.recordedAt,
            );
    } on DailyStoryGone {
      if (!ref.mounted) {
        return;
      }
      // Die Geschichte ist weg (zurückgezogen oder umgeplant). Weiter mit der
      // nächsten, mit einem Hinweis, statt auf einer toten Karte zu stehen.
      final DailyWalk skipped = walk.advance();
      state = state._copy(busy: false);
      await _show(skipped);
      if (ref.mounted) {
        state = state._copy(storyGone: true);
      }
      return;
    } on DailyFailure catch (failure) {
      if (ref.mounted) {
        state = state._copy(busy: false, actionFailure: failure);
      }
      return;
    }
    if (!ref.mounted) {
      return;
    }
    final DailyReveal? reveal =
        outcome.reveals[key.languageCode] ?? outcome.reveals.values.firstOrNull;
    DailyRecord record = outcome.record;
    if (key.account == null) {
      record = DailyRecord(
        storyId: record.storyId,
        versionId: record.versionId,
        action: record.action,
        day: record.day,
        choiceId: record.choiceId,
        number: record.number,
        correct: record.correct,
        near: record.near,
        cityId: record.cityId,
        factId: reveal?.factId,
        operationId: pending.operationId,
        recordedAt: pending.recordedAt,
      );
      await ref.read(dailyGuestRecordsProvider.notifier).add(record);
      if (!ref.mounted) {
        return;
      }
    }
    state = state._copy(
      walk: (state.walk ?? walk).withRecord(record),
      reveals: <String, DailyReveal>{...state.reveals, record.storyId: ?reveal},
      busy: false,
      clearPending: true,
      stampFor: pending.action == DailyAction.read ? null : record.storyId,
    );
    _remember();
    // P121, E-506: ab hier steht die Geschichte da, der Tag zählt für die
    // Lese-Serie im Profil. Eine Rechnung des Geräts, der Server kennt keine.
    // Ist inzwischen ein anderes Konto da, wäre es dessen Serie.
    if (ref.read(dailyAccountProvider) == key.account) {
      reportDetached(
        ref.read(readDaysProvider.notifier).markRead(),
        origin: 'daily.read_day',
      );
    }
    // Die Zeile im Reisebuch soll den neuen Stand zeigen.
    ref.invalidate(dailyFeedProvider(key));
    // Und „Schon gelesen“ am Buchdeckel darunter (P63). Für einen Gast reicht
    // der neue Eintrag am Gerät, die Liste beobachtet ihn.
    ref.invalidate(dailyReadHistoryProvider(key));
  }
}
