import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Adapter auf Kiosk und Level-Münzen. `bootstrap()` setzt den echten
/// ein.
final kioskRepositoryProvider = Provider<KioskRepository>(
  (ref) => unavailableKioskRepository,
);

/// Merkzettel der gemeldeten Level. `bootstrap()` setzt den Gerätespeicher
/// ein.
final levelUpSeenStoreProvider = Provider<LevelUpSeenStore>(
  (ref) => InMemoryLevelUpSeenStore(),
);

/// Der Katalog für [account] (`null` für Gäste), je Konto geführt wie alle
/// Stände in `progression` (E-100): B sieht nie Besitz oder Guthaben von A.
///
/// Ohne Netz fragt die App den Server nicht im Hintergrund weiter: der Kiosk
/// hat einen Knopf, und solange er offen ist, holt [loadWithRecovery] ihn nach.
final kioskCatalogProvider = FutureProvider.autoDispose
    .family<KioskCatalog, String?>(
      (ref, account) => loadWithRecovery(
        ref,
        () => ref.watch(kioskRepositoryProvider).catalog(account),
      ),
      retry: leaveToLoadRecovery,
    );

/// Die Level-Münzen von [account], für „Dein Weg“.
final levelRewardsProvider = FutureProvider.autoDispose
    .family<LevelRewards, String>(
      (ref, account) => loadWithRecovery(
        ref,
        () => ref.watch(kioskRepositoryProvider).levelRewards(account),
      ),
      retry: leaveToLoadRecovery,
    );

/// Was [account] angezogen hat, mit Anziehen über `set_equipment`.
final kioskEquipmentProvider = AsyncNotifierProvider.autoDispose
    .family<KioskEquipmentNotifier, KioskEquipment, String>(
      KioskEquipmentNotifier.new,
      retry: leaveToLoadRecovery,
    );

/// Was das angemeldete Konto gerade trägt, Schlüssel des Teils je Platz
/// (P44c). Für Figur, Reisebuch und Profil.
///
/// Leer für Gäste. Solange die Auswahl lädt und ohne Netz gilt, was dieses
/// Gerät zuletzt vom Server wusste (P121, E-554): ein gekauftes Shirt ist
/// nicht weg, nur weil gerade kein Netz da ist. Je Konto über
/// [kioskEquipmentProvider], damit B nie die Auswahl von A trägt (E-100); ein
/// Anziehen im Kiosk kommt hier ohne Neuladen an.
final equippedItemKeysProvider = Provider.autoDispose<Map<String, String>>((
  ref,
) {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return const <String, String>{};
  }
  return ref.watch(kioskEquipmentProvider(account)).value?.itemsBySlot ??
      ref.watch(lastStandingStoreProvider).readOutfit(account)?.worn ??
      const <String, String>{};
});

/// Was das angemeldete Konto besitzt, Schlüssel der Teile (P44d). Für die
/// Sticker im Reisebuch, die nach Besitz kleben und nicht nach Auswahl.
///
/// Wie [equippedItemKeysProvider] je Konto und leer für Gäste. Der Besitz
/// kommt aus `get_my_customization` (`owned_items`), das nicht nach dem
/// Status des Teils filtert: geht ein gekauftes Teil auf Entwurf zurück, fällt
/// es aus dem Katalog, bleibt aber hier (P70). Dazu der Besitz aus dem
/// Katalog, der nach einem Kauf als Erstes neu liest.
final ownedItemKeysProvider = Provider.autoDispose<Set<String>>((ref) {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return const <String>{};
  }
  final KioskEquipment? equipment = ref
      .watch(kioskEquipmentProvider(account))
      .value;
  final KioskCatalog? catalog = ref.watch(kioskCatalogProvider(account)).value;
  return <String>{
    ...equipment?.ownedKeys ??
        ref.watch(lastStandingStoreProvider).readOutfit(account)?.owned ??
        const <String>{},
    for (final KioskItem item in catalog?.items ?? const <KioskItem>[])
      if (item.owned) item.key,
  };
});

/// Hält die Auswahl eines Kontos.
class KioskEquipmentNotifier extends AsyncNotifier<KioskEquipment> {
  /// [account] ist das Konto.
  KioskEquipmentNotifier(this.account);

  /// Wessen Auswahl das ist.
  final String account;

  @override
  Future<KioskEquipment> build() {
    listenSelf((_, AsyncValue<KioskEquipment> next) {
      if (next case AsyncData<KioskEquipment>(:final value)) {
        _remember(value);
      }
    });
    return loadWithRecovery(
      ref,
      () => ref.watch(kioskRepositoryProvider).equipment(account),
    );
  }

  /// Nur solange das Konto noch angemeldet ist, wie beim Münzstand.
  void _remember(KioskEquipment equipment) {
    if (ref.read(progressionAccountProvider) != account) {
      return;
    }
    reportDetached(
      ref.read(lastStandingStoreProvider).writeOutfit(account, (
        worn: equipment.itemsBySlot,
        owned: equipment.ownedKeys,
      )),
      origin: 'progression.last_outfit',
    );
  }

  /// Zieht [item] auf [slot] an, `null` für „Standard“. Gibt den Fehler
  /// zurück, `null` bei Erfolg.
  ///
  /// Der Server zählt Ausrüstung und Vitrine mit **einer** Fassung. Steht nach
  /// einem Konflikt auf [slot] noch dasselbe Teil, war es die Vitrine oder ein
  /// anderer Platz, und der Wunsch geht einmal mit der neuen Fassung (P115).
  /// Sonst gilt der Stand des Servers, und der nächste Tipp gelingt.
  Future<KioskFailure?> equip(String slot, KioskItem? item) async {
    final KioskRepository repository = ref.read(kioskRepositoryProvider);
    final KioskEquipment current = state.value ?? await future;
    if (!ref.mounted) {
      return const KioskUnreachable('disposed');
    }
    Future<KioskEquipment> send(KioskEquipment known) => repository.equip(
      account,
      slot: slot,
      itemId: item?.id,
      expectedVersion: known.version,
    );
    try {
      KioskEquipment next;
      try {
        next = await send(current);
      } on KioskEquipConflict {
        final KioskEquipment fresh = await repository.equipment(account);
        if (ref.mounted) {
          state = AsyncData<KioskEquipment>(fresh);
        }
        if (fresh.itemsBySlot[slot] != current.itemsBySlot[slot]) {
          rethrow;
        }
        next = await send(fresh);
      }
      if (ref.mounted) {
        state = AsyncData<KioskEquipment>(next);
      }
      return null;
    } on KioskFailure catch (failure) {
      if (ref.mounted && failure is KioskEquipConflict) {
        ref.invalidateSelf();
      }
      return failure;
    }
  }
}

/// Ein Kauf, der noch keine Antwort hat: Teil, gezeigter Preis und die
/// Operation, die bis zur Antwort dieselbe bleibt.
typedef PendingKioskPurchase = ({
  String itemId,
  int shownPrice,
  String operationId,
});

/// Stand des Kaufens für ein Konto.
final class KioskPurchaseState {
  /// Erzeugt den Stand.
  const KioskPurchaseState({
    this.pending,
    this.busy = false,
    this.failure,
    this.done,
  });

  /// Nichts läuft.
  static const KioskPurchaseState idle = KioskPurchaseState();

  /// Der Kauf ohne Antwort. Er bleibt nach [KioskUnreachable] stehen, damit
  /// „Noch einmal“ dieselbe Operation schickt.
  final PendingKioskPurchase? pending;

  /// Eine Anfrage läuft.
  final bool busy;

  /// Der letzte Fehler.
  final KioskFailure? failure;

  /// Der letzte gelungene Kauf.
  final KioskPurchase? done;
}

/// Das Kaufen im Kiosk, je Konto.
///
/// Nicht `autoDispose`: schließt jemand den Kiosk, während ein Kauf ohne
/// Antwort blieb, gilt die Operation weiter, und der nächste Versuch für
/// dasselbe Teil zum selben Preis schickt sie wieder. Der Server antwortet
/// dann mit dem Ergebnis des ersten Versuchs (`command_begin`), statt ein
/// zweites Mal abzubuchen.
final kioskPurchaseProvider =
    NotifierProvider.family<KioskPurchaseNotifier, KioskPurchaseState, String>(
      KioskPurchaseNotifier.new,
    );

/// Kauft und hält die Operation bis zur Antwort.
class KioskPurchaseNotifier extends Notifier<KioskPurchaseState> {
  /// [account] ist das Konto.
  KioskPurchaseNotifier(this.account);

  /// Wessen Käufe das sind.
  final String account;

  @override
  KioskPurchaseState build() => KioskPurchaseState.idle;

  /// Kauft [item] zum angezeigten Preis.
  ///
  /// Nach dem Kauf lesen Münzpille und Katalog neu, und das Teil wird
  /// angezogen, wie in der PWA
  /// (`screen-profil.jsx:537-544`). Bei 40001 liest der Katalog neu, und der
  /// nächste Kauf zeigt und schickt den neuen Preis mit neuer Operation.
  Future<void> buy(KioskItem item) async {
    if (state.busy) {
      return;
    }
    final PendingKioskPurchase? before = state.pending;
    final PendingKioskPurchase pending =
        before != null &&
            before.itemId == item.id &&
            before.shownPrice == item.price
        ? before
        : (
            itemId: item.id,
            shownPrice: item.price,
            operationId: newOperationId(),
          );
    state = KioskPurchaseState(pending: pending, busy: true);
    try {
      final KioskPurchase purchase = await ref
          .read(kioskRepositoryProvider)
          .buy(
            account,
            itemId: pending.itemId,
            shownPrice: pending.shownPrice,
            operationId: pending.operationId,
          );
      if (!ref.mounted) {
        return;
      }
      state = KioskPurchaseState(done: purchase);
      // Neu lesen statt das Guthaben der Antwort zu nehmen: auf einen
      // wiederholten Versuch antwortet der Server mit der Quittung des
      // ersten, samt dem Guthaben von damals (P70).
      ref.invalidate(progressProvider(account));
      ref.invalidate(kioskCatalogProvider(account));
      // Nur, solange jemand die Auswahl zeigt (der Kiosk); sonst gäbe es
      // niemanden, der den neuen Stand hält.
      if (ref.exists(kioskEquipmentProvider(account))) {
        unawaited(
          ref
              .read(kioskEquipmentProvider(account).notifier)
              .equip(item.slot, item.copyWith(owned: true)),
        );
      }
    } on KioskUnreachable catch (failure) {
      if (ref.mounted) {
        state = KioskPurchaseState(pending: pending, failure: failure);
      }
    } on KioskFailure catch (failure) {
      if (!ref.mounted) {
        return;
      }
      state = KioskPurchaseState(failure: failure);
      if (failure is KioskPriceChanged) {
        ref.invalidate(kioskCatalogProvider(account));
      }
      if (failure case KioskNotEnoughCoins(balance: final int balance)) {
        ref.read(progressProvider(account).notifier).applyCoinBalance(balance);
      }
    }
  }

  /// Nimmt Fehler und Erfolgsmeldung weg; ein offener Kauf bleibt.
  void dismiss() {
    if (!state.busy) {
      state = KioskPurchaseState(pending: state.pending);
    }
  }
}

/// Die Hinweise „Level erreicht“ (P44b), eine Warteschlange für das
/// angemeldete Konto. Die App-Shell zeigt die erste.
///
/// Geprüft wird, wenn das Level aus dem angezeigten Stand steigt. Dann liest
/// der Provider `get_my_level_rewards` für die gezahlten Münzen und den
/// Münzstand neu: `collect_fact` meldet das Guthaben vor der Level-Zahlung
/// (`docs/rebuild/p44-kiosk.md`, Abschnitt „Für P44b“). Ein Kontowechsel
/// leert die Schlange.
final levelUpNoticeProvider =
    NotifierProvider<LevelUpNoticeNotifier, List<LevelUpNotice>>(
      LevelUpNoticeNotifier.new,
    );

/// Vergleicht das Level mit dem Merkzettel und reiht Aufstiege ein.
class LevelUpNoticeNotifier extends Notifier<List<LevelUpNotice>> {
  @override
  List<LevelUpNotice> build() {
    final String? account = ref.watch(progressionAccountProvider);
    if (account == null) {
      return const <LevelUpNotice>[];
    }
    ref.listen<ProgressSnapshot?>(
      progressProvider(
        account,
      ).select((AsyncValue<ProgressSnapshot> p) => p.hasError ? null : p.value),
      (ProgressSnapshot? before, ProgressSnapshot? after) {
        if (after != null) {
          final int level = levelForXp(after.xp).level;
          final bool rose =
              before != null && level > levelForXp(before.xp).level;
          unawaited(_check(account, level, rose: rose));
        }
      },
      fireImmediately: true,
    );
    return const <LevelUpNotice>[];
  }

  bool _checking = false;

  Future<void> _check(String account, int level, {required bool rose}) async {
    // Steigt das Level im angezeigten Stand, hat der Server Level-Münzen
    // gezahlt, die in der Antwort des Sammelns fehlen (P70). Neu gelesen wird
    // dann auf jedem Weg, auch ohne Merkzettel und wenn die Anfrage scheitert.
    bool reread = rose;
    final LevelUpSeenStore store = ref.read(levelUpSeenStoreProvider);
    final int? seen = store.read(account);
    if (seen == null) {
      // Erster Stand auf diesem Gerät: still übernehmen, ohne Anfrage. Die
      // Kurve der App ist per Test die des Servers.
      await store.write(account, level);
      _reread(account, reread);
      return;
    }
    if (level <= seen || _checking) {
      _reread(account, reread);
      return;
    }
    _checking = true;
    try {
      final LevelRewards rewards = await ref
          .read(kioskRepositoryProvider)
          .levelRewards(account);
      if (!ref.mounted || ref.read(progressionAccountProvider) != account) {
        return;
      }
      final LevelUpCheck check = levelUpNoticesSince(
        seen: store.read(account),
        rewards: rewards,
      );
      await store.write(account, check.seen);
      if (!ref.mounted || check.notices.isEmpty) {
        return;
      }
      state = <LevelUpNotice>[...state, ...check.notices];
      // Die Level-Münzen stehen im Guthaben, aber nicht in der Antwort des
      // Sammelns. Neu lesen; das Level ändert sich dadurch nicht.
      reread = true;
    } on KioskFailure {
      // Beim nächsten Anstieg wieder; der Merkzettel bleibt, wie er war.
    } finally {
      _checking = false;
      _reread(account, reread);
    }
  }

  /// Liest den Stand von [account] neu, wenn [needed] und das Konto noch
  /// angemeldet ist.
  void _reread(String account, bool needed) {
    if (needed &&
        ref.mounted &&
        ref.read(progressionAccountProvider) == account) {
      ref.invalidate(progressProvider(account));
    }
  }

  /// Nimmt die vorderste Meldung weg.
  void dismiss() {
    if (state.isNotEmpty) {
      state = state.sublist(1);
    }
  }
}
