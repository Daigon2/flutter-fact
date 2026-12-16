import 'package:fact_app/app/onboarding/tour_store.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Komposition des Tutorials (ADR-005: Riverpod ist der einzige
/// DI-Mechanismus). Handgeschriebene Provider, weil `riverpod_generator` mit
/// diesem Abhängigkeitsstand nicht neben `go_router_builder` auflösbar ist
/// (ADR-003).
///
/// ## Warum das hier liegt und nicht bei einem Feature
///
/// E-26 in `REBUILD_STATUS.md`: das Tutorial ist App-Komposition und kein
/// eigener Feature-Ordner. Es zeigt auf Bedienelemente aus `app/shell/` und
/// auf Anker aus `features/discovery/presentation/`, und es fragt seit P33
/// zwei Features nach ihrem Zustand: ob die Karte steht (`discovery`) und ob
/// schon etwas gesammelt ist (`facts`). Ein Feature, das das alles wüsste,
/// wäre genau die Cross-Feature-Abhängigkeit, die `dependency-rules.md`
/// verbietet.

/// Speicher der Tutorial-Merkungen. Der Standard ist flüchtig und ein
/// Bestandsgerät, siehe [InMemoryTourStore]; `bootstrap()` überschreibt ihn.
final tourStoreProvider = Provider<TourStore>((ref) => InMemoryTourStore());

/// Die Uhr für die Neulingsfrage, für Tests austauschbar.
final tourClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Ob das Tutorial schon gezeigt wurde, `fact_tour_shown`.
final tourShownProvider = NotifierProvider<TourShownNotifier, bool>(
  TourShownNotifier.new,
);

/// Besitzer der Merkung „Tour gesehen“.
///
/// Der Zustand ist ein einzelner unveränderlicher Wert, kein `ChangeNotifier`
/// (ADR-003).
class TourShownNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(tourStoreProvider).hasSeenTour();

  /// Merkt das erledigte Tutorial und speichert es danach.
  ///
  /// Die Oberfläche folgt sofort, der Schreibvorgang läuft hinterher. Ein
  /// fehlgeschlagenes Speichern soll das Overlay nicht wieder aufklappen
  /// lassen, während der Nutzer schon die Karte bedient. Idempotent; beide
  /// Ausgänge, „Los geht’s“ und „Überspringen“, laufen hier zusammen
  /// (`screen-tour.jsx:276-279`).
  Future<void> markSeen() async {
    if (state) {
      return;
    }
    state = true;
    await ref.read(tourStoreProvider).markTourSeen();
  }
}

/// Ob dieses Gerät noch Neuling ist (`178702c`, `app.jsx:96-101`).
final tourNewcomerProvider = NotifierProvider<TourNewcomerNotifier, bool>(
  TourNewcomerNotifier.new,
);

/// Besitzer des Neuling-Status.
///
/// Gerechnet wird einmal beim ersten Lesen. Läuft die Frist während einer
/// Sitzung ab, bleibt der Wert stehen; das Tutorial fragt ohnehin nur einmal.
class TourNewcomerNotifier extends Notifier<bool> {
  @override
  bool build() => isTourNewcomerAt(
    firstLaunchAt: ref.watch(tourStoreProvider).firstLaunchAt(),
    now: ref.watch(tourClockProvider)(),
  );

  /// Beendet den Neuling-Status, `factEndNewcomer` (`app.jsx:102-104`).
  Future<void> end() async {
    if (!state) {
      return;
    }
    state = false;
    await ref.read(tourStoreProvider).endNewcomer();
  }
}

/// Ob das Tutorial aus dem Profil noch einmal gewünscht ist, P40.
///
/// `onReplayTutorial` der Quelle (`app.jsx:1297-1303`) setzt die Merkung
/// `fact_tour_shown` zurück und schaltet die Tour an. Hier genügt ein Merker
/// für diese Sitzung: die Merkung zurückzusetzen hieße, dass ein Beenden der
/// App mitten im Wiederholen den Neulingszustand halb wiederherstellt.
final tourReplayProvider = NotifierProvider<TourReplayNotifier, bool>(
  TourReplayNotifier.new,
);

/// Besitzer des Wiederholungswunsches.
class TourReplayNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  /// Der Nutzer will das Tutorial noch einmal sehen.
  void request() => state = true;

  /// Das Tutorial ist durchlaufen oder übersprungen.
  void finish() => state = false;
}

/// Ob das Tutorial **jetzt** erscheinen soll.
///
/// Alle vier Bedingungen aus `docs/rebuild/p33-tutorial.md`, Abschnitt
/// „Auslöser“: nicht gesehen, Neuling, keine Sammlung, Karte steht. Die
/// Reihenfolge ist billig zuerst; [mapSettledProvider] steht zuletzt, damit
/// ein Bestandsgerät nicht bei jedem Ankommen der Karte neu rechnet.
final tourDueProvider = Provider<bool>((ref) {
  if (!ref.watch(tourPendingProvider)) {
    return false;
  }
  return ref.watch(mapSettledProvider);
});

/// Ob das Tutorial **noch kommen kann**: alle Bedingungen von
/// [tourDueProvider] außer „Karte steht“.
///
/// P36: die Standort-Erklärkarte wartet darauf (`mapTourDone`,
/// `screen-map.jsx:5856`). Ohne Karte-steht, weil die Karte ohne Ortung erst
/// nach 8 s steht und die Erklärkarte sonst kurz vor dem Tutorial aufginge.
///
/// Ein gewünschtes Wiederholen aus dem Profil ([tourReplayProvider]) geht
/// vor: es gilt auch für Bestandsnutzer mit Sammlung.
final tourPendingProvider = Provider<bool>((ref) {
  if (ref.watch(tourReplayProvider)) {
    return true;
  }
  if (ref.watch(tourShownProvider)) {
    return false;
  }
  if (!ref.watch(tourNewcomerProvider)) {
    return false;
  }
  // Ein Konto mit Fortschritt ist nie Neuling, auch auf einem neuen Gerät
  // (`app.jsx:928-933`). Die Merkung dafür schreibt `OnboardingHost`.
  return ref.watch(collectedFactsProvider).isEmpty;
});

/// Ob ein angemeldetes Konto schon etwas gesammelt hat. Dann ist hier niemand
/// neu, auch nicht auf einem neuen Gerät (`app.jsx:928-933`).
final accountHasProgressProvider = Provider<bool>(
  (ref) =>
      ref.watch(collectedFactsAccountProvider) != null &&
      ref.watch(collectedFactsProvider).isNotEmpty,
);
