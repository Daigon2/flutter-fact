import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was der Server je Konto bestätigt hat, seit die App läuft (P40).
///
/// Das Abmelden löscht am Gerät nur, was hier steht
/// (`lib/app/account/account_data_wipe.dart`). Bewusst nur im Arbeitsspeicher:
/// ohne Abgleich in dieser Sitzung ist nichts bestätigt, und dann bleibt
/// lieber eine Kennung zu viel liegen, als dass ein Fund verloren geht.
final confirmedCollectionProvider =
    NotifierProvider<ConfirmedCollectionNotifier, Map<String, Set<int>>>(
      ConfirmedCollectionNotifier.new,
    );

/// Besitzer von [confirmedCollectionProvider].
class ConfirmedCollectionNotifier extends Notifier<Map<String, Set<int>>> {
  @override
  Map<String, Set<int>> build() => const <String, Set<int>>{};

  /// Merkt [factIds] als den bestätigten Stand von [account].
  void confirm(String account, Set<int> factIds) {
    state = <String, Set<int>>{...state, account: Set<int>.of(factIds)};
  }
}

/// Gleicht die Sammlung auf dem Gerät mit dem Server ab (P09b).
///
/// Läuft, sobald ein Konto angemeldet ist, und erneut bei jedem
/// Kontowechsel, weil der Provider am Kontoschlüssel hängt, und nach einer
/// längeren Pause, falls ein zweites Gerät gesammelt hat (E-680). Die App-Wurzel
/// hält ihn wach (`lib/app/app.dart`).
///
/// 1. Die Sammlung des Servers (`collected_facts`) ist die Wahrheit.
/// 2. Was das Gerät für dieses Konto **oder als Gast** gesammelt hat und
///    der Server nicht kennt, geht über `record_offline_collection` nach
///    oben, ohne Münzen, so will es das Schema.
/// 3. Ein Fakt, den der Server nicht mehr veröffentlicht, fällt weg.
/// 4. Ohne Netz bleibt der Rest lokal und wird beim nächsten Abgleich
///    nachgetragen. Aus der Gast-Liste verschwindet nur, was angekommen ist,
///    damit ein zweites Konto die Gast-Funde nicht noch einmal bekommt.
///
/// Scheitert schon das Lesen, endet der Provider im Fehler. In beiden Fällen
/// geht es weiter, sobald der Server wieder zu erreichen ist (E-553).
final collectionSyncProvider = FutureProvider<void>(
  (ref) => loadWithRecovery(ref, () => _syncCollection(ref)),
  retry: leaveToLoadRecovery,
);

/// Ruft jemand das Ergebnis, steht ein Fund nur am Gerät: beim nächsten Netz
/// läuft [collectionSyncProvider] noch einmal (P121, E-556). Vorher blieb der
/// Fund bis zum nächsten Start der App liegen.
final Provider<void Function()> collectionResyncProvider =
    Provider<void Function()>(
      (Ref ref) =>
          () => ref
              .read(loadRecoveryProvider)
              .waitFor(
                collectionSyncProvider,
                () => ref.invalidate(collectionSyncProvider),
              ),
    );

Future<void> _syncCollection(Ref ref) async {
  final String? account = ref.watch(collectedFactsAccountProvider);
  if (account == null) {
    return;
  }
  final CollectionRepository repository = ref.watch(
    collectionRepositoryProvider,
  );
  final void Function() finishLater = reloadLater(ref);
  refreshAfterAbsence(ref);
  // Vor dem Lesen: was danach dazukommt, ist gerade erst gesammelt und selbst
  // unterwegs zum Server, mit Coins.
  final Set<FactId> before = ref.read(collectedFactsProvider).toSet();
  final List<int> server = await repository.collectedFactIds(account);
  if (!ref.mounted) {
    return;
  }

  final CollectedFactsStore guestStore = ref.read(
    collectedFactsStoreForAccountProvider(null),
  );
  final List<int> guest = <int>[
    for (final FactId id in guestStore.readCollectedFacts()) id.value,
  ];
  final Set<int> known = server.toSet();
  final List<int> candidates = <int>[
    for (final FactId id in before) id.value,
    ...guest,
  ].where((int id) => !known.contains(id)).toSet().toList();

  final List<int> recorded = <int>[];
  final Set<int> dropped = <int>{};
  List<int> pending = const <int>[];
  for (int i = 0; i < candidates.length; i++) {
    // `record_offline_collection` trägt keine Kennung, der Server bucht auf
    // das Konto des Tokens. Ist die Sitzung inzwischen eine andere, landeten
    // die Funde von [account] im nächsten Konto (E-159). Der Rest bleibt
    // unter dem Schlüssel von [account] liegen und geht beim nächsten
    // Anmelden dieses Kontos hoch.
    if (!ref.mounted || ref.read(collectedFactsAccountProvider) != account) {
      return;
    }
    try {
      await repository.recordOffline(
        factId: candidates[i],
        operationId: newOperationId(),
      );
      recorded.add(candidates[i]);
    } on CollectFactUnavailable {
      dropped.add(candidates[i]);
    } on CollectFailure {
      pending = candidates.sublist(i);
      break;
    }
  }
  if (!ref.mounted) {
    return;
  }

  await ref.read(collectedFactsProvider.notifier).replaceAll(<FactId>[
    for (final int id in <int>[...server, ...recorded, ...pending]) FactId(id),
    // Was währenddessen gesammelt wurde, kennt die Liste des Servers nicht.
    for (final FactId id in ref.read(collectedFactsProvider))
      if (!before.contains(id)) id,
  ]);
  ref.read(confirmedCollectionProvider.notifier).confirm(account, <int>{
    ...known,
    ...recorded,
  });
  final Set<int> settled = <int>{...known, ...recorded, ...dropped};
  await guestStore.replaceCollectedFacts(<FactId>[
    for (final int id in guest)
      if (!settled.contains(id)) FactId(id),
  ]);
  if (pending.isNotEmpty) {
    finishLater();
  }
}
