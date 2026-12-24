/// Die Entwürfe auf diesem Handy und ihr Weg zum Server (R14).
///
/// Jede Änderung liegt sofort am Gerät. Kennt der Server den Plan, geht sie
/// kurz danach von selbst hinaus. Hat ein anderes Gerät ihn inzwischen
/// geändert, entscheidet die Person, nichts wird still überschrieben
/// (`nv1-rallye-faelle.md` 2.6).
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/application/rally_providers.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/application/round_planning.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/plan_draft_store.dart';
import 'package:fact_app/features/rally/domain/rally_plans.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Speicher der Entwürfe je Konto. `bootstrap()` setzt den am Gerät ein.
final planDraftStoreProvider = Provider.family<PlanDraftStore, String?>(
  (Ref ref, String? account) => InMemoryPlanDraftStore(),
);

/// So lange nach der letzten Änderung geht ein Plan hinaus.
const Duration planSaveDelay = Duration(milliseconds: 1200);

/// Wie es um einen Entwurf steht.
enum DraftState {
  /// Nichts zu tun, oder er liegt nur hier.
  resting,

  /// Unterwegs.
  sending,

  /// Kein Netz. Er geht hinaus, sobald es wieder da ist.
  waiting,

  /// Dafür braucht es ein Konto.
  needsAccount,

  /// Ein anderes Gerät hat ihn geändert.
  conflict,

  /// Ein anderes Gerät hat ihn gelöscht.
  gone,

  /// Es gibt schon zu viele Pläne.
  full,

  /// Der Server nimmt ihn nicht.
  refused,
}

/// Ein Entwurf und wie es um ihn steht.
final class DraftEntry {
  /// Erzeugt ihn.
  const DraftEntry(
    this.draft, {
    this.state = DraftState.resting,
    this.failure,
    this.theirs,
  });

  /// Der Entwurf.
  final PlanDraft draft;

  /// Wie es um ihn steht.
  final DraftState state;

  /// Warum er nicht hinausging.
  final RallyFailure? failure;

  /// Die andere Fassung bei [DraftState.conflict], wenn sie schon da ist.
  final SavedPlan? theirs;

  /// Liegt etwas davon nur auf diesem Handy?
  bool get isLocal =>
      draft.isSaved ? draft.hasChanges : draft.plan.occasion != null;
}

/// Die Entwürfe, der zuletzt geänderte zuerst.
final NotifierProvider<PlanDraftsNotifier, List<DraftEntry>>
planDraftsProvider = NotifierProvider<PlanDraftsNotifier, List<DraftEntry>>(
  PlanDraftsNotifier.new,
);

/// Der Entwurf mit dieser Kennung.
final planDraftProvider = Provider.family<DraftEntry?, String>(
  (Ref ref, String key) => _entryOf(ref.watch(planDraftsProvider), key),
);

DraftEntry? _entryOf(List<DraftEntry> entries, String key) =>
    entries.where((DraftEntry each) => _isNamed(each.draft, key)).firstOrNull;

/// Ein hier entstandener Plan behält seine Kennung, bekommt vom Server aber
/// noch eine. Beide meinen ihn.
bool _isNamed(PlanDraft draft, String key) =>
    draft.key == key || draft.base?.id.value == key;

/// Führt [planDraftsProvider].
class PlanDraftsNotifier extends Notifier<List<DraftEntry>> {
  /// So heißt die Meldung über einen Plan, den der Server für falsch hält.
  static const String refusedEvent = 'rally.plan_refused';

  late PlanDraftStore _store;
  final Map<String, Timer> _due = <String, Timer>{};
  final Map<String, Future<void>> _sending = <String, Future<void>>{};
  Timer? _retry;

  /// Steigt mit jedem Wechsel des Kontos.
  int _generation = 0;

  @override
  List<DraftEntry> build() {
    final String? account = ref.watch(rallyAccountProvider);
    _store = ref.watch(planDraftStoreProvider(account));
    _reset();
    ref
      ..onDispose(_reset)
      ..listen(appForegroundProvider, (_, bool isForeground) {
        if (isForeground) {
          _sendAll();
        }
      });
    final List<PlanDraft> drafts = <PlanDraft>[..._store.read()];
    if (account != null) {
      // Wer ohne Konto geplant hat, soll nach dem Anmelden nicht von vorn
      // anfangen.
      final PlanDraftStore guest = ref.watch(planDraftStoreProvider(null));
      final List<PlanDraft> brought = guest.read();
      if (brought.isNotEmpty) {
        drafts.insertAll(0, brought);
        _write(_store, drafts);
        _write(guest, const <PlanDraft>[]);
      }
    }
    if (drafts.isNotEmpty) {
      final int generation = _generation;
      scheduleMicrotask(() {
        if (ref.mounted && generation == _generation) {
          _sendAll();
        }
      });
    }
    return <DraftEntry>[for (final PlanDraft each in drafts) DraftEntry(each)];
  }

  /// Der Entwurf mit [key].
  DraftEntry? entryOf(String key) => _entryOf(state, key);

  /// Nimmt [draft] auf. Eigene Änderungen an demselben Plan gehen vor.
  void open(PlanDraft draft) {
    if (entryOf(draft.key)?.isLocal != true) {
      _put(DraftEntry(draft));
    }
  }

  /// Der Inhalt von [key] ist jetzt [plan].
  void change(String key, RallyPlan plan, {bool? hasStart}) {
    final DraftEntry? entry = entryOf(key);
    if (entry == null) {
      return;
    }
    _put(
      DraftEntry(
        entry.draft.withPlan(plan, hasStart: hasStart),
        state: entry.state,
        failure: entry.failure,
        theirs: entry.theirs,
      ),
    );
    if (entry.draft.isSaved && !_needsAnswer(entry.state)) {
      _due.remove(key)?.cancel();
      _due[key] = Timer(
        planSaveDelay,
        () => reportDetached(save(key), origin: 'rally.plan.save'),
      );
    }
  }

  /// Sendet [key] jetzt, auch zum ersten Mal. Fertig, sobald der Server alles
  /// hat oder die Person etwas entscheiden muss.
  Future<void> save(String key) {
    _due.remove(key)?.cancel();
    return _sending[key] ??= _send(key, _generation);
  }

  /// Was am Gerät liegt, geht jetzt hinaus, etwa beim Schließen der Seite.
  void flush(String key) {
    if (_due.containsKey(key)) {
      reportDetached(save(key), origin: 'rally.plan.save');
    }
  }

  /// Wirft weg, was nur hier liegt.
  void discard(String key) {
    _due.remove(key)?.cancel();
    _set(<DraftEntry>[
      for (final DraftEntry each in state)
        if (!_isNamed(each.draft, key)) each,
    ]);
  }

  /// Bei [DraftState.conflict]: die Fassung vom anderen Gerät.
  void takeTheirs(String key) {
    final DraftEntry? entry = entryOf(key);
    if (entry?.theirs case final SavedPlan theirs) {
      _put(DraftEntry(entry!.draft.withPlan(theirs.plan).withSaved(theirs)));
    }
  }

  /// Der eigene Inhalt von [key] als neuer Plan, etwa bei [DraftState.conflict]
  /// und [DraftState.gone]. Bei [isCopy] bleibt der alte daneben stehen. Gibt
  /// die neue Kennung.
  String keepAsNew(String key, {String? title, bool isCopy = false}) {
    final RallyPlan plan = entryOf(key)!.draft.plan;
    final String copy = newOperationId();
    if (!isCopy) {
      discard(key);
    }
    _put(
      DraftEntry(
        PlanDraft(
          key: copy,
          plan: plan.copyWith(title: title),
        ),
      ),
    );
    reportDetached(save(copy), origin: 'rally.plan.save');
    return copy;
  }

  /// Löscht [id] auf allen Geräten. Wirft [RallyFailure].
  Future<void> delete(PlanId id) async {
    _due.remove(id.value)?.cancel();
    try {
      await ref
          .read(rallyPlansProvider)
          .delete(id, _deletions.putIfAbsent(id, newOperationId))
          .timeout(_patience, onTimeout: () => throw const RallyOffline());
    } on PlanNotFound {
      // Schon weg, also ist erreicht, was man wollte.
    }
    _deletions.remove(id);
    if (ref.mounted) {
      state
          .where((DraftEntry e) => e.draft.base?.id == id)
          .map((DraftEntry e) => e.draft.key)
          .toList()
          .forEach(discard);
      _refreshLists();
    }
  }

  /// Vergisst die Entwürfe von [account], im Zustand und am Gerät. Für das
  /// Abmelden und das Löschen eines Kontos.
  Future<void> forgetAccount(String account) {
    if (ref.read(rallyAccountProvider) == account) {
      _reset();
      state = const <DraftEntry>[];
    }
    return ref.read(planDraftStoreProvider(account)).write(const <PlanDraft>[]);
  }

  final Map<PlanId, String> _deletions = <PlanId, String>{};

  static const Duration _patience = Duration(seconds: 10);

  /// Wartet der Entwurf auf eine Entscheidung? Dann sendet ihn niemand von
  /// selbst.
  static bool _needsAnswer(DraftState state) => switch (state) {
    DraftState.conflict || DraftState.gone || DraftState.full => true,
    _ => false,
  };

  void _sendAll() {
    for (final DraftEntry each in state) {
      final PlanDraft draft = each.draft;
      if (!_needsAnswer(each.state) &&
          (draft.pending != null || (draft.isSaved && draft.hasChanges))) {
        reportDetached(save(draft.key), origin: 'rally.plan.save');
      }
    }
  }

  Future<void> _send(String key, int generation) async {
    bool isMine() => ref.mounted && generation == _generation;
    // Erst danach, damit [save] den Auftrag kennt, bevor er fertig ist.
    await null;
    try {
      while (isMine()) {
        final DraftEntry? entry = entryOf(key);
        if (entry == null) {
          return;
        }
        PlanDraft draft = entry.draft;
        if (draft.pending == null && !draft.hasChanges) {
          _put(DraftEntry(draft), isChange: false);
          return;
        }
        final ({String operationId, RallyPlan plan}) going =
            draft.pending ?? (operationId: newOperationId(), plan: draft.plan);
        draft = draft.withPending(going);
        _put(DraftEntry(draft, state: DraftState.sending), isChange: false);
        final RallyPlans plans = ref.read(rallyPlansProvider);
        try {
          final SavedPlan saved = await (switch (draft.base) {
            null => plans.create(going.plan, going.operationId),
            (:final PlanId id, :final int version, plan: _) => plans.save(
              id,
              going.plan,
              going.operationId,
              basedOn: version,
            ),
          }).timeout(_patience, onTimeout: () => throw const RallyOffline());
          if (!isMine()) {
            return;
          }
          // Was inzwischen dazukam, geht in der nächsten Runde hinaus.
          if (entryOf(key) case final DraftEntry now) {
            _put(DraftEntry(now.draft.withSaved(saved)), isChange: false);
          }
          _refreshLists();
        } on RallyFailure catch (failure) {
          if (isMine()) {
            await _stop(key, failure);
          }
          return;
        }
      }
    } finally {
      if (generation == _generation) {
        unawaited(_sending.remove(key));
      }
    }
  }

  Future<void> _stop(String key, RallyFailure failure) async {
    final DraftEntry? entry = entryOf(key);
    if (entry == null) {
      return;
    }
    if (failure is RallyOffline ||
        failure is RallyUnavailable ||
        failure is RallyUpdateRequired) {
      _put(
        DraftEntry(entry.draft, state: DraftState.waiting, failure: failure),
        isChange: false,
      );
      _retry?.cancel();
      if (failure is! RallyUpdateRequired &&
          failure is! RallySwitchedOff &&
          ref.read(appForegroundProvider)) {
        _retry = Timer(RoundRules.retryOffline, _sendAll);
      }
      return;
    }
    final PlanDraft draft = entry.draft.withPending(null);
    void stop(DraftState state, [SavedPlan? theirs]) => _put(
      DraftEntry(draft, state: state, failure: failure, theirs: theirs),
      isChange: false,
    );
    switch (failure) {
      case AccountRequired():
        stop(DraftState.needsAccount);
      case PlanLimit():
        stop(DraftState.full);
      case PlanNotFound():
        stop(DraftState.gone);
      case PlanConflict():
        stop(DraftState.conflict);
        await _readTheirs(key);
      default:
        // Das bietet der Planer nicht an, also ist es ein Fehler von uns.
        ref.read(diagnosticSinkProvider).report(DiagnosticEvent(refusedEvent));
        stop(DraftState.refused);
    }
  }

  Future<void> _readTheirs(String key) async {
    final PlanId id = entryOf(key)!.draft.base!.id;
    DraftState state = DraftState.conflict;
    SavedPlan? theirs;
    try {
      theirs = await ref.read(rallyPlansProvider).read(id).timeout(_patience);
    } on PlanNotFound {
      state = DraftState.gone;
    } on Exception {
      // Ohne Netz fragt die Seite, sobald jemand noch einmal speichert.
      state = DraftState.waiting;
    }
    final DraftEntry? entry = ref.mounted ? entryOf(key) : null;
    if (entry != null) {
      _put(
        DraftEntry(
          entry.draft,
          state: state,
          failure: state == DraftState.waiting ? const RallyOffline() : null,
          theirs: theirs,
        ),
        isChange: false,
      );
    }
  }

  void _refreshLists() => ref.invalidate(allPlansProvider);

  /// Setzt [entry] ein, nach einer Änderung ganz nach vorn.
  void _put(DraftEntry entry, {bool isChange = true}) {
    final String key = entry.draft.key;
    final bool isNew = entryOf(key) == null;
    _set(<DraftEntry>[
      if (isChange || isNew) entry,
      for (final DraftEntry each in state)
        if (!_isNamed(each.draft, key)) each else if (!isChange) entry,
    ]);
  }

  void _set(List<DraftEntry> entries) {
    state = entries;
    _write(_store, <PlanDraft>[
      for (final DraftEntry each in entries)
        if (each.isLocal || each.draft.pending != null) each.draft,
    ]);
  }

  static void _write(PlanDraftStore store, List<PlanDraft> drafts) =>
      reportDetached(store.write(drafts), origin: 'rally.plan_draft_store');

  void _reset() {
    _generation++;
    for (final Timer timer in _due.values) {
      timer.cancel();
    }
    _due.clear();
    _retry?.cancel();
    _sending.clear();
  }
}
