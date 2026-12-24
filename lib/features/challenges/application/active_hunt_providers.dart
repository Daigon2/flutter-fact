/// Der Weg, auf dem `discovery` an die laufende Jagd kommt, und der Ort, an dem
/// der Speicher gebunden wird. Umsetzung von ADR-007.
///
/// ## Warum diese Datei in `application/` liegt und nicht woanders
///
/// Es ist derselbe konstruktive Zwang wie beim Karten-Host und bei den Fakten,
/// und `dependency-rules.md` führt ihn dort als dritten und vierten Fall unter
/// „Providers that construct dependencies". Dies ist der **fünfte**:
///
/// * Der Vertrag liegt in `challenges/domain/`, und dort verbietet Regel 2
///   jeden Riverpod-Import. Der Provider kann also nicht zum Vertrag.
/// * `challenges/presentation/` ist für den Verbraucher `discovery` nach
///   Regel 8 unerreichbar, und **das prüft Gate 4 maschinell**. Dort kann der
///   Provider also auch nicht liegen, obwohl die vier bestehenden Speicher
///   genau dort gebunden werden (`firstLaunchStoreProvider` in
///   `identity/presentation/notifiers/`). Der Unterschied ist der Verbraucher
///   und nicht der Geschmack: die Erstlauf-Merkung liest nur ihr eigenes
///   Feature.
/// * `application/` bleibt übrig, und Regel 10 nennt genau das als erlaubten
///   Weg über eine Feature-Grenze.
///
/// ## Wie der Nur-Lese-Zugriff gehalten wird
///
/// `map/application/map_host_providers.dart` löst dieselbe Frage mit **zwei**
/// Providern über demselben Objekt: `mapHostProvider` ist auf `MapHost`
/// typisiert und hat kein `attach`, `mapHostRegistryProvider` auf die
/// Registry. Der dort notierte Kern gilt auch hier: „Whenever a provider must
/// be readable by two layers with different rights, split it by type before
/// splitting it by convention."
///
/// **Das Mittel passt, das Fahrzeug nicht.** Der Karten-Host braucht eine
/// schmale *Objekt*-Fassade, weil ein Feature dort ein Objekt in der Hand
/// halten muss, um Absichten abzugeben. Hier braucht der Verbraucher gar kein
/// Objekt: [activeHuntProvider] liefert einen **unveränderlichen Wert**. Ein
/// `ActiveHunt` hat keine Methode, die etwas ändern könnte, und ein `Provider`
/// hat, anders als ein `NotifierProvider`, kein `.notifier`. Wer nur diesen
/// Provider hält, kann den Jagdzustand nicht schreiben, und das hält der
/// Übersetzer und kein Kommentar. Ein zweiter Provider über demselben Objekt
/// wäre hier kein Gewinn, er brächte nur das Objekt zurück, das der
/// Verbraucher nicht braucht.
///
/// **Was der Übersetzer nicht hält**, und das gehört dazu:
/// [activeHuntStoreProvider] steht in derselben Bibliothek und trägt den
/// Schreibweg. Rein technisch könnte `discovery` ihn benennen, auf
/// `ActiveHuntStore` typisiert und in einer Zeile.
///
/// **Der Vergleich mit `mapHostRegistryProvider` trägt hier nicht.** Beim
/// Karten-Host ist ein falscher Griff laut: das Kartenbild ändert sich, oder es
/// ändert sich nicht. Hier ist er stumm. Weil [activeHuntProvider] sein
/// Ergebnis merkt, erzeugt ein Schreibvorgang aus `discovery` **keine**
/// Benachrichtigung; der Fehler erscheint als „die Station rückt nicht vor",
/// also als Fehler in der Karte und nicht als Fehler in der Zuständigkeit. Und
/// ADR-007 Regel 2 nennt genau diesen Griff namentlich: „Writes to hunt state
/// happen through `challenges`, never from the map screen."
///
/// Deshalb steht dafür eine Textwache in
/// `test/features/challenges/application/active_hunt_write_access_test.dart`:
/// keine Datei unter `lib/features/discovery/` darf diesen Namen nennen. Was
/// die Wache nicht kann, steht in ihrem eigenen Kommentar. Regel 10 bleibt im
/// Übrigen Review-Sache, weil `tool/check_architecture.dart` sie nach eigener
/// Aussage nicht sieht.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wer angemeldet ist, `null` für Gäste (P21b).
///
/// Eigener Provider statt eines Imports aus `identity` (Regel 10), wie
/// `collectedFactsAccountProvider`; die App-Komposition verbindet ihn mit der
/// Sitzung. Die Jagd gehört dem Konto, unter dem sie läuft: ein anderes
/// Konto sieht sie nie, auch nicht nach einem Neustart (vgl. E-100).
final Provider<String?> huntAccountProvider = Provider<String?>(
  (Ref ref) => null,
);

/// Der Speicher der Jagd je Konto. `bootstrap()` setzt den Gerätespeicher
/// ein, der Gast liegt unter dem Schlüssel der Quelle.
final activeHuntStoreForAccountProvider =
    Provider.family<ActiveHuntStore, String?>(
      (Ref ref, String? account) => InMemoryActiveHuntStore(),
    );

/// Speicher der laufenden Jagd für das angemeldete Konto.
///
/// Der Standard ist flüchtig, siehe [InMemoryActiveHuntStore]. `bootstrap()`
/// hängt die persistente Umsetzung aus `challenges/data` je Konto über
/// [activeHuntStoreForAccountProvider] ein; Tests dürfen diesen Provider auch
/// direkt überschreiben.
///
/// **Wer hier landet, weil er die laufende Jagd nur ansehen will, ist falsch:**
/// dafür gibt es [activeHuntProvider]. Dieser Provider trägt den Schreibweg
/// und wird von `challenges` selbst und von der App-Komposition gelesen.
final Provider<ActiveHuntStore> activeHuntStoreProvider =
    Provider<ActiveHuntStore>(
      (Ref ref) => ref.watch(
        activeHuntStoreForAccountProvider(ref.watch(huntAccountProvider)),
      ),
    );

/// Dass eine Jagd nach einem Neustart fortgesetzt wurde, für die Meldung
/// „Schnitzeljagd fortgesetzt" (`hunt.resumed`, `app.jsx:409-422`).
final class HuntResumed {
  /// Station [stationOrdinal] von [stationCount], wie `hunt.stationOf`.
  const HuntResumed({required this.stationOrdinal, required this.stationCount});

  /// Die Station, an der es weitergeht, ab 1.
  final int stationOrdinal;

  /// Stationen insgesamt.
  final int stationCount;

  @override
  bool operator ==(Object other) =>
      other is HuntResumed &&
      other.stationOrdinal == stationOrdinal &&
      other.stationCount == stationCount;

  @override
  int get hashCode => Object.hash(stationOrdinal, stationCount);
}

/// Die Meldung nach einer Wiederherstellung, oder `null`.
///
/// Setzt nur [HuntRunNotifier]; die Oberfläche blendet sie aus und ruft dann
/// [dismiss]. Einmal je Wiederherstellung, wie `huntRestoredRef` der Quelle.
///
/// Hängt am Konto: die Meldung nennt die Station der Jagd eines Kontos, und
/// nach einem Wechsel gehört sie niemandem mehr (E-159).
class HuntResumedNotifier extends Notifier<HuntResumed?> {
  @override
  HuntResumed? build() {
    ref.watch(huntAccountProvider);
    return null;
  }

  void _announce(HuntRun run) => show(
    HuntResumed(
      stationOrdinal: run.currentStopIndex + 1,
      stationCount: run.stops.length,
    ),
  );

  /// Zeigt [notice]. Aufrufer ist [HuntRunNotifier] nach einer
  /// Wiederherstellung; öffentlich nur, damit ein Widget-Test die Meldung
  /// ohne ganze Wiederherstellung auslösen kann.
  void show(HuntResumed notice) => state = notice;

  /// Die Meldung ist gesehen.
  void dismiss() => state = null;
}

/// Siehe [HuntResumedNotifier].
final NotifierProvider<HuntResumedNotifier, HuntResumed?> huntResumedProvider =
    NotifierProvider<HuntResumedNotifier, HuntResumed?>(
      HuntResumedNotifier.new,
    );

/// Die Uhr für Beginn und Ende einer Jagd, in Tests fest.
final huntClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Besitzer des Zustands einer laufenden Jagd, Schritt 36.
///
/// Setzt den Zustand und schreibt ihn danach in den Speicher: derselbe
/// Zwei-Schritt wie bei `FirstLaunchNotifier` in
/// `identity/presentation/notifiers/first_launch_providers.dart`, dem Vorbild
/// für diese Bauform. Die Oberfläche folgt der Zustandsänderung sofort, der
/// Schreibvorgang läuft asynchron hinterher: er kann scheitern (Punkt 3 im
/// Kopfkommentar von `active_hunt_store.dart`), und ein gescheitertes
/// Speichern soll einen bereits vollzogenen Spielzug nicht zurücknehmen.
///
/// ## Warum kein `ref.invalidateSelf()` nach dem Schreiben
///
/// Der naheliegende Gegenentwurf: [build] liest, wie es das ohnehin tut, aus
/// einer Quelle, und jeder Befehl ruft nach dem Schreiben `ref.invalidateSelf()`
/// auf, statt `state` selbst zu setzen. Zwei Gründe dagegen, beide schon in
/// `FirstLaunchNotifier.markLaunched` angelegt, dessen Kommentar es wörtlich
/// sagt: „Die Oberfläche folgt sofort, der Schreibvorgang läuft hinterher."
///
/// 1. **Die Reihenfolge kippt.** `invalidateSelf()` müsste *nach* dem
///    Schreibvorgang stehen, sonst liest [build] noch den alten Wert. Das
///    dreht „setzen, dann speichern" in „speichern, dann lesen", und die
///    Oberfläche wartet auf den Speichervorgang, statt ihm voraus zu sein.
/// 2. **Ein gescheitertes Speichern würde die Änderung verschlucken.** Bleibt
///    der Schreibvorgang aus, läse ein `invalidateSelf()` beim nächsten
///    Zugriff wieder den unveränderten Speicherinhalt, und der Spielzug wäre
///    verloren, obwohl [HuntRun] ihn korrekt vollzogen hatte.
///
/// Deshalb setzt jeder Befehl hier `state` direkt und stößt den
/// Schreibvorgang nur als Nebenwirkung an.
class HuntRunNotifier extends Notifier<HuntRun?> {
  /// Das Konto, für das [build] zuletzt lief.
  String? _account;

  /// Zählt die Aufrufe von [build]. Eine Wiederherstellung, die noch zum
  /// vorigen Konto gehört, erkennt sich daran und tut nichts mehr.
  int _generation = 0;

  /// Stellt die gespeicherte Jagd des angemeldeten Kontos wieder her (P21b,
  /// E-65: „als hätte man nie aufgehört").
  ///
  /// Gibt zuerst `null` zurück und setzt den Lauf, sobald der Faktenbestand
  /// da ist: [HuntRun.resume] baut den Plan aus [allFactsProvider] neu und
  /// prüft dabei, ob jeder Fakt und jedes Rätsel noch existiert. Fehlt
  /// etwas, wird die Jagd verworfen und der Speicher geleert (ADR-007:
  /// prüfen, nicht reparieren). Lässt sich der Bestand nicht laden, bleibt die
  /// Jagd gespeichert und geht weiter, sobald er da ist (E-553).
  ///
  /// **Kontowechsel.** [build] beobachtet [huntAccountProvider] und läuft
  /// bei jedem Wechsel neu. Verlässt jemand ein Konto, ist dessen Jagd aus
  /// dem Zustand, und die des neuen Kontos (oder des Gastes) wird geladen.
  /// Meldet sich ein **Gast** mitten in der Jagd an, spielt er weiter, und
  /// die Jagd zieht in sein Konto um; so hält es auch die Quelle, die nur
  /// einen Schlüssel kennt.
  @override
  HuntRun? build() {
    final String? account = ref.watch(huntAccountProvider);
    final ActiveHuntStore store = ref.watch(activeHuntStoreProvider);
    final String? previousAccount = _account;
    final HuntRun? previous = _generation == 0 ? null : stateOrNull;
    _account = account;
    final int generation = ++_generation;
    if (previous != null &&
        (previousAccount == account || previousAccount == null)) {
      if (previousAccount != account) {
        reportDetached(
          _moveToAccount(previous, from: previousAccount, to: store),
          origin: 'challenges.hunt_move_to_account',
        );
      }
      return previous;
    }
    final ActiveHunt? saved = store.readActiveHunt();
    if (saved != null) {
      // Ein Hörer und kein `.future`: ohne Netz endet das im Fehler, und die
      // Fakten kommen später.
      bool isResumed = false;
      void resumeWith(AsyncValue<List<Fact>> facts) {
        final List<Fact>? loaded = facts.value;
        if (loaded == null || isResumed) {
          return;
        }
        isResumed = true;
        reportDetached(
          _resume(saved, store, generation, loaded),
          origin: 'challenges.hunt_resume',
        );
      }

      ref.listen(allFactsProvider, (_, AsyncValue<List<Fact>> next) {
        resumeWith(next);
      });
      // Sind die Fakten schon da, meldet sie niemand mehr. In [build] selbst
      // darf der Zustand nicht gesetzt werden.
      scheduleMicrotask(() {
        if (ref.mounted && generation == _generation) {
          resumeWith(ref.read(allFactsProvider));
        }
      });
    }
    return null;
  }

  Future<void> _resume(
    ActiveHunt saved,
    ActiveHuntStore store,
    int generation,
    List<Fact> facts,
  ) async {
    if (!ref.mounted || generation != _generation || state != null) {
      return;
    }
    final HuntRun? run = HuntRun.resume(saved, facts);
    if (run == null) {
      await store.clearActiveHunt();
      if (ref.mounted) {
        // Über den Container: [activeHuntProvider] hängt an diesem hier, und
        // `ref.invalidate` hält das für einen Kreis (E-630).
        ref.container.invalidate(activeHuntProvider);
      }
      return;
    }
    state = run;
    ref.read(huntResumedProvider.notifier)._announce(run);
  }

  Future<void> _moveToAccount(
    HuntRun run, {
    required String? from,
    required ActiveHuntStore to,
  }) async {
    final ActiveHunt? activeHunt = run.toActiveHunt();
    if (activeHunt != null) {
      await to.writeActiveHunt(activeHunt);
    }
    await ref.read(activeHuntStoreForAccountProvider(from)).clearActiveHunt();
  }

  DateTime get _now => ref.read(huntClockProvider)();

  /// Beginnt eine neue Jagd nach [plan].
  Future<void> start(HuntPlan plan) =>
      _apply(HuntRun.start(plan, startedAt: _now));

  /// Das Rätsel an [index] ist gelöst. [coins] hat der Server dafür gebucht.
  Future<void> solveStop(int index, {required int coins}) =>
      _update((HuntRun run) => run.solveStop(index, coins: coins, at: _now));

  /// Die Versuche an [index] sind aufgebraucht.
  Future<void> missStop(int index) =>
      _update((HuntRun run) => run.missStop(index, at: _now));

  /// Überspringt die Station an [index].
  Future<void> skipStop(int index) =>
      _update((HuntRun run) => run.skipStop(index, at: _now));

  /// Der Server hat für den Fakt [factId] [coins] gebucht.
  Future<void> addFactCoins(int factId, int coins) =>
      _update((HuntRun run) => run.addFactCoins(factId, coins));

  /// Deckt an Station [index] den Weg-Hinweis [hintIndex] auf und speichert
  /// es (D17). Ein schon offener Hinweis schreibt nicht noch einmal.
  Future<void> unlockHint(int index, int hintIndex) {
    final HuntRun? current = state;
    if (current == null) {
      return Future<void>.value();
    }
    final HuntRun next = current.unlockHint(index, hintIndex);
    if (identical(next, current)) {
      return Future<void>.value();
    }
    return _apply(next);
  }

  /// Beendet die laufende Jagd und löscht sie aus dem Speicher.
  ///
  /// Ohne laufende Jagd wird nur gelöscht, wenn im Speicher noch eine liegt,
  /// etwa weil die Wiederherstellung den Bestand nicht laden konnte. Bis P21b
  /// kehrte diese Methode dann sofort zurück, und der Eintrag blieb liegen,
  /// bis die nächste Jagd ihn überschrieb (E-65, zweite Folge).
  Future<void> end() async {
    final ActiveHuntStore store = ref.read(activeHuntStoreProvider);
    if (state == null && store.readActiveHunt() == null) {
      return;
    }
    _generation++;
    state = null;
    await store.clearActiveHunt();
  }

  /// Vergisst die Jagd von [account]: Zustand weg, wenn sie gerade läuft,
  /// Speicher leer. Für das Abmelden und das Löschen eines Kontos.
  ///
  /// Nicht [end]: beim Abmelden ist die Sitzung schon gewechselt, und [end]
  /// träfe dann den Speicher des **neuen** Kontos, beim Gast also dessen
  /// eigene Jagd.
  Future<void> forgetAccount(String account) async {
    if (_account == account) {
      _generation++;
      state = null;
    }
    await ref
        .read(activeHuntStoreForAccountProvider(account))
        .clearActiveHunt();
  }

  /// Wendet [transition] auf den laufenden [HuntRun] an, oder tut nichts.
  ///
  /// **Kein Wurf ohne laufende Jagd.** Jeder Aufrufer dieser Befehle ist eine
  /// Oberfläche, die selbst nur anzeigt, was gerade läuft (die aktuelle
  /// Station, ihre Hinweise); sie kann also gar keinen Index oder Hinweis für
  /// eine Jagd anbieten, die es nicht mehr gibt. Erreicht ein Befehl den
  /// Notifier trotzdem nach dem Ende der Jagd, etwa weil eine asynchrone
  /// Prüfung erst zurückkommt, nachdem [end] schon lief, ist das ein
  /// Wettlauf zwischen zwei Bedienhandlungen und kein Programmfehler: die
  /// Jagd ist vorbei, der verspätete Befehl hat nichts mehr zu tun. Ein
  /// `StateError` dafür wäre so, als würfe ein Aufzug einen Fehler, weil ein
  /// Knopf gedrückt wurde, nachdem die Tür schon zu ist.
  Future<void> _update(HuntRun Function(HuntRun current) transition) {
    final HuntRun? current = state;
    if (current == null) {
      return Future<void>.value();
    }
    return _apply(transition(current));
  }

  /// Setzt [run] als neuen Zustand und schreibt ihn danach in den Speicher.
  ///
  /// **Speichert bei jeder Änderung, nicht nur beim Beenden** (`app.jsx:194-
  /// 201`, siehe den Kopfkommentar von `active_hunt_store.dart`). Ist
  /// [HuntRun.toActiveHunt] `null`, wird nicht geschrieben: nach dem
  /// Kopfkommentar von `hunt_run.dart` ist das kein Fehler dieser
  /// Phasenmaschine, sondern eine nicht-endliche oder außerhalb von
  /// ±90/±180 liegende Koordinate am zugrunde liegenden Fakt, also ein
  /// Datenfehler, der schon vor [HuntRun] entstanden ist. ADR-007 verlangt
  /// für genau diesen Fall „verwerfen statt reparieren, nicht werfen": der
  /// laufende Zustand bleibt im Notifier unverändert stehen, nur die
  /// Persistenz dieser einen Änderung entfällt.
  Future<void> _apply(HuntRun run) async {
    state = run;
    final ActiveHunt? activeHunt = run.toActiveHunt();
    if (activeHunt == null) {
      return;
    }
    await ref.read(activeHuntStoreProvider).writeActiveHunt(activeHunt);
  }
}

/// Der Zustand der laufenden Jagd, oder `null`, wenn keine läuft.
///
/// Besitzer ist [HuntRunNotifier]; siehe dort für die Übergänge und dafür,
/// wie [HuntRunNotifier.build] eine gespeicherte Jagd wiederherstellt (P21b).
final NotifierProvider<HuntRunNotifier, HuntRun?> huntRunProvider =
    NotifierProvider<HuntRunNotifier, HuntRun?>(HuntRunNotifier.new);

/// Die laufende Jagd, oder `null`, wenn keine läuft.
///
/// Gedacht als der Provider, den `discovery/presentation` beobachtet, und als
/// der einzige Zugang von außen zum Jagdzustand.
///
/// **Er hat keinen Verbraucher in `lib/`.** Wer nur wissen will, ob gespielt
/// wird, nimmt [huntRunProvider]. `HuntPill` ist ein Widget von `challenges`
/// und wird über die App-Komposition in die Karte gereicht, darf und muss
/// [huntRunProvider] also direkt lesen. `discovery` beobachtet hier nichts.
///
/// ## Zwei Quellen, und ihre Rangfolge
///
/// Läuft gerade eine Jagd (ein [HuntRun] steht in [huntRunProvider]), kommt
/// der Wert aus dessen `toActiveHunt()`. Läuft keine, kommt er aus dem
/// Speicher. Das ist nur die kurze Zeit nach dem Start, in der
/// [HuntRunNotifier.build] auf den Faktenbestand wartet; danach steht die
/// Jagd wieder im Notifier, oder sie ist verworfen und der Speicher leer.
///
/// ## Wann ein Beobachter benachrichtigt wird
///
/// [huntRunProvider] ist ein `NotifierProvider`; sein `ref.watch` hier löst
/// bei jeder Zustandsänderung eine neue Auswertung dieses Rumpfs aus. Ein
/// Schreibvorgang über [HuntRunNotifier] erreicht diesen Provider deshalb
/// zuverlässig. Ein Schreibvorgang **am Speicher vorbei am Notifier**, also
/// direkt über [activeHuntStoreProvider], erreicht ihn weiterhin nicht: der
/// Speicher wird nur gelesen, wenn keine Jagd läuft, und ein `Provider` fragt
/// seinen Rumpf sonst nicht erneut. Das ist kein Defekt, sondern
/// der Grund, warum es [HuntRunNotifier] gibt: wer den Speicher direkt
/// beschreibt, umgeht den Besitzer des Zustands.
final Provider<ActiveHunt?> activeHuntProvider = Provider<ActiveHunt?>((
  Ref ref,
) {
  final HuntRun? run = ref.watch(huntRunProvider);
  if (run != null) {
    return run.toActiveHunt();
  }
  return ref.watch(activeHuntStoreProvider).readActiveHunt();
});

/// Ob die Person in einer Runde mit Freunden ist (P126). Ihre Jagd ruht dann:
/// Sie bleibt gespeichert, zeigt sich aber nirgends. Die Komposition setzt es
/// ein.
final Provider<bool> groupRoundRunningProvider = Provider<bool>(
  (Ref ref) => false,
);

/// Ob gerade gespielt wird: eine Jagd, oder eine Runde mit Freunden.
///
/// Dafür fragt die Karte, wenn sie ihre eigene Karte unten und das Aufpoppen
/// zurückhält. [activeHuntProvider] wäre falsch: er liefert auch die Jagd aus
/// dem Speicher, die nach einem Neustart niemand mehr fortsetzen oder beenden
/// kann (E-65). Bis P46 sperrte die den Karten-Reiter auf Dauer (E-119).
/// Sobald E-65 gebaut ist und der Start die Jagd wiederherstellt, stimmt diese
/// Antwort ohne Änderung, weil dann [huntRunProvider] sie trägt.
final Provider<bool> huntRunningProvider = Provider<bool>(
  (Ref ref) =>
      ref.watch(groupRoundRunningProvider) ||
      ref.watch(huntRunProvider.select((HuntRun? run) => run != null)),
);

/// Seit wann die eigene Jagd offen ist, oder `null` ohne Jagd. Daran sieht die
/// Karte, ob sie von vor einer Pause ist (E-632).
final Provider<DateTime?> huntStartedAtProvider = Provider<DateTime?>(
  (Ref ref) =>
      ref.watch(huntRunProvider.select((HuntRun? run) => run?.startedAt)),
);
