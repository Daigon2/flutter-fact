import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/saved_facts_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Weg zum Server. `bootstrap()` setzt den Supabase-Adapter ein.
final savedFactsRepositoryProvider = Provider<SavedFactsRepository>(
  (ref) => unavailableSavedFactsRepository,
);

/// Die Merkliste am Gerät, je Konto, `null` für Gäste.
///
/// Eine Liste von Fakt-Kennungen wie die Sammlung, deshalb derselbe Speicher
/// unter einem anderen Schlüssel.
final savedFactsStoreForAccountProvider =
    Provider.family<CollectedFactsStore, String?>(
      (ref, String? account) => InMemoryCollectedFactsStore(),
    );

/// Die Merkliste des Kontos im Argument, das Älteste zuerst.
///
/// Das Konto ist der Schlüssel (E-100): eine Antwort, die erst nach einem
/// Wechsel eintrifft, kann nicht in der Liste des anderen landen.
final savedFactsForAccountProvider = NotifierProvider.autoDispose
    .family<SavedFactsNotifier, List<FactId>, String?>(SavedFactsNotifier.new);

/// Die Merkliste, die gerade gilt.
final savedFactsProvider = Provider.autoDispose<List<FactId>>(
  (ref) => ref.watch(
    savedFactsForAccountProvider(ref.watch(collectedFactsAccountProvider)),
  ),
);

/// Gleicht die Merkliste mit dem Server ab, beim Start, nach dem Anmelden und
/// bei jedem Kontowechsel. Die App-Wurzel hält ihn wach.
///
/// Was jemand als Gast gemerkt hat, geht beim Anmelden ins Konto über, wie in
/// der PWA (`hydrateUser`, `app.jsx:909-955`). Aus der Gast-Liste verschwindet
/// nur, was angekommen ist oder was es nicht mehr gibt.
///
/// Scheitert etwas, bleibt der Rest liegen und wird nachgeholt, sobald der
/// Server wieder zu erreichen ist.
final savedFactsSyncProvider = FutureProvider<void>(
  (ref) => loadWithRecovery(ref, () => _syncSavedFacts(ref)),
  retry: leaveToLoadRecovery,
);

Future<void> _syncSavedFacts(Ref ref) async {
  final String? account = ref.watch(collectedFactsAccountProvider);
  if (account == null) {
    return;
  }
  final SavedFactsRepository repository = ref.watch(
    savedFactsRepositoryProvider,
  );
  // Hält die Liste wach, solange das Konto angemeldet ist.
  ref.listen(savedFactsForAccountProvider(account), (_, _) {});
  final SavedFactsNotifier saved = ref.read(
    savedFactsForAccountProvider(account).notifier,
  )..beginSync();

  final List<int> server = await repository.savedFactIds(account);
  if (!ref.mounted) {
    return;
  }
  final CollectedFactsStore guestStore = ref.read(
    savedFactsStoreForAccountProvider(null),
  );
  final List<FactId> guest = guestStore.readCollectedFacts();
  final Set<FactId> settled = server.map(FactId.new).toSet();
  final List<FactId> merged = <FactId>[...settled];
  SaveFactFailure? interrupted;
  for (final FactId id in guest) {
    if (settled.contains(id)) {
      continue;
    }
    try {
      await repository.setSaved(
        factId: id.value,
        saved: true,
        operationId: newOperationId(),
      );
      merged.add(id);
      settled.add(id);
    } on SaveFactGone {
      settled.add(id);
    } on SaveFactFailure catch (failure) {
      interrupted = failure;
      break;
    }
    if (!ref.mounted) {
      return;
    }
  }
  await guestStore.replaceCollectedFacts(<FactId>[
    for (final FactId id in guest)
      if (!settled.contains(id)) id,
  ]);
  if (!ref.mounted) {
    return;
  }
  await saved.applySync(merged);
  if (interrupted != null) {
    throw interrupted;
  }
}

/// Besitzer der Merkliste eines Kontos.
class SavedFactsNotifier extends Notifier<List<FactId>> {
  /// Erzeugt den Notifier für [account].
  SavedFactsNotifier(this.account);

  /// Wessen Liste das ist, `null` für Gäste.
  final String? account;

  /// Was gerade zum Server unterwegs ist, mit dem zuletzt gewünschten Stand.
  final Map<FactId, bool> _wanted = <FactId, bool>{};
  final Map<FactId, Future<void>> _running = <FactId, Future<void>>{};

  /// Was sich seit Beginn des Abgleichs hier geändert hat. Die Liste des Servers
  /// kann davon noch nichts wissen.
  final Set<FactId> _touched = <FactId>{};

  CollectedFactsStore get _store =>
      ref.read(savedFactsStoreForAccountProvider(account));

  /// Ob die Sitzung noch [account] gehört. Nicht nur `ref.mounted`: ein
  /// `autoDispose`-Notifier wird erst etwas später entsorgt, der Wechsel gilt
  /// aber sofort.
  bool get _isCurrent =>
      ref.mounted && ref.read(collectedFactsAccountProvider) == account;

  @override
  List<FactId> build() => ref
      .watch(savedFactsStoreForAccountProvider(account))
      .readCollectedFacts();

  /// Merkt [factId] oder nimmt die Merkung zurück.
  ///
  /// Die Liste folgt sofort. Das Ergebnis kommt, wenn der Server bestätigt hat,
  /// für Gäste gleich. Scheitert es, steht wieder der bestätigte Stand da und
  /// es fliegt ein [SaveFactFailure].
  ///
  /// Tippt jemand währenddessen noch einmal, geht der neue Wunsch **nach** dem
  /// laufenden Aufruf hinaus. Zwei gleichzeitige könnten sich überholen.
  Future<void> setSaved(FactId factId, {required bool saved}) {
    if (state.contains(factId) == saved) {
      return _running[factId] ?? Future<void>.value();
    }
    _touched.add(factId);
    _show(factId, saved: saved);
    if (account == null) {
      return _store.replaceCollectedFacts(state);
    }
    _wanted[factId] = saved;
    // Ohne Block liefert `remove` das Future an `whenComplete` und wartet auf
    // sich selbst.
    return _running[factId] ??= _send(factId, confirmed: !saved).whenComplete(
      () {
        unawaited(_running.remove(factId));
      },
    );
  }

  Future<void> _send(FactId factId, {required bool confirmed}) async {
    final SavedFactsRepository repository = ref.read(
      savedFactsRepositoryProvider,
    );
    bool lastConfirmed = confirmed;
    // `null`, sobald ein Aufruf gescheitert ist: er kann trotzdem gebucht haben.
    bool? server = confirmed;
    try {
      // `set_saved` trägt keine Kennung, der Server bucht auf das Konto des
      // Tokens. Nach einem Kontowechsel geht deshalb nichts mehr hinaus,
      // sonst landete die Merkung dieses Kontos im nächsten (E-159).
      while (_isCurrent && _wanted[factId] != server) {
        final bool next = _wanted[factId]!;
        try {
          await repository.setSaved(
            factId: factId.value,
            saved: next,
            operationId: newOperationId(),
          );
          lastConfirmed = next;
          server = next;
        } on SaveFactFailure {
          if (_wanted[factId] == next) {
            rethrow;
          }
          // Inzwischen will der Nutzer das Gegenteil. Das geht noch hinaus.
          server = null;
        }
      }
    } on SaveFactFailure {
      if (ref.mounted) {
        _show(factId, saved: lastConfirmed);
      }
      rethrow;
    } finally {
      _wanted.remove(factId);
      // Nach einem Abmelden ist die Liste am Gerät gelöscht und bleibt es.
      if (ref.mounted && _wanted.isEmpty) {
        await _store.replaceCollectedFacts(state);
      }
    }
  }

  void _show(FactId factId, {required bool saved}) {
    state = List<FactId>.unmodifiable(<FactId>[
      for (final FactId id in state)
        if (id != factId) id,
      if (saved) factId,
    ]);
  }

  /// Merkt sich, ab wann Änderungen hier neuer sind als die Antwort.
  void beginSync() => _touched
    ..clear()
    ..addAll(_wanted.keys);

  /// Übernimmt die Liste des Servers, außer für das, was hier neuer ist.
  Future<void> applySync(List<FactId> server) async {
    state = List<FactId>.unmodifiable(<FactId>{
      for (final FactId id in server)
        if (!_touched.contains(id) || state.contains(id)) id,
      for (final FactId id in state)
        if (_touched.contains(id)) id,
    });
    if (_wanted.isEmpty) {
      await _store.replaceCollectedFacts(state);
    }
  }
}
