/// Der Zugang zum Bücherregal des Reiseführers.
///
/// Handgeschriebene Provider, wie überall in diesem Projekt (Riverpod ist der
/// einzige DI-Mechanismus, ohne Codegenerierung).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/collection/application/avatar_patches.dart';
import 'package:fact_app/features/collection/application/library_categories.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/collection/application/library_reader.dart';
import 'package:fact_app/features/collection/application/library_shelf.dart';
import 'package:fact_app/features/collection/domain/entities/last_read.dart';
import 'package:fact_app/features/collection/domain/repositories/last_city_count_store.dart';
import 'package:fact_app/features/collection/domain/repositories/last_read_store.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Bände des Regals, fertig gezählt.
///
/// ## Warum ein [FutureProvider]
///
/// Dieselbe Begründung wie bei `factOverlayProvider`: die Fakten werden
/// einmal geladen und danach nur gelesen, geführt wird hier nichts. Der
/// Sammelzustand kommt aus einem Notifier, und der weckt diesen Provider von
/// selbst.
///
/// ## `watch` auf den Sammelzustand, nicht `read`
///
/// Ein Sammelvorgang muss den Zähler auf dem Buchrücken hochsetzen. Der Preis
/// ist ein Neuaufbau der Liste je gesammeltem Fakt, also eine Schleife über
/// alle Fakten; bei rund tausend Datensätzen ist das eine Rechnung im
/// Mikrosekundenbereich und keine Abfrage.
///
/// **Kein Stadtfilter.** Das Regal ist der Ort, an dem die Mehrstädtigkeit
/// sichtbar wird: jede Stadt mit Fakten bekommt einen Band. Ein Filter auf die
/// aktive Stadt wäre hier genau falsch.
///
/// ## Mit den eigenen archivierten Fakten (P96, J79)
///
/// Die Bände, Kapitel und der Lesemodus lesen [travelBookFactsProvider] und
/// nicht `allFactsProvider`: ein archivierter Fakt, den dieses Konto gesammelt
/// hat, bleibt lesbar und zählt in Zähler und Nenner seiner Stadt, wie im
/// Stadtfortschritt des Servers (E-215). Auf der Karte steht er nicht mehr.
final FutureProvider<List<LibraryVolume>> libraryShelfProvider =
    FutureProvider<List<LibraryVolume>>((ref) async {
      // Vor dem `await` gelesen, damit die Abhängigkeit an diesem Provider
      // hängt und nicht an der Reihenfolge der Mikrotasks.
      final Future<List<Fact>> facts = ref.watch(
        travelBookFactsProvider.future,
      );
      final Set<int> collected = ref
          .watch(collectedFactsProvider)
          .map((FactId id) => id.value)
          .toSet();
      final String? account = ref.watch(collectedFactsAccountProvider);
      final List<LibraryVolume> shelf = libraryShelfOf(
        facts: await facts,
        collected: collected,
      );
      // P117, E-330. Nicht mehr nach einem Kontowechsel: dann sind die Daten
      // dieses Kontos am Gerät schon gelöscht.
      if (ref.mounted && ref.read(collectedFactsAccountProvider) == account) {
        reportDetached(
          ref
              .read(lastCityCountStoreProvider)
              .write(account, _visitedCities(shelf)),
          origin: 'collection.last_city_count',
        );
      }
      return shelf;
    });

/// Städte, in denen schon etwas gesammelt ist (`visitedCityN` der Quelle).
int _visitedCities(List<LibraryVolume> shelf) =>
    shelf.where((LibraryVolume volume) => volume.collected > 0).length;

/// Die zuletzt berechnete Zahl der Städte je Konto. Die Komposition setzt den
/// Gerätespeicher ein.
final Provider<LastCityCountStore> lastCityCountStoreProvider =
    Provider<LastCityCountStore>((ref) => InMemoryLastCityCountStore());

/// In wie vielen Städten schon etwas gesammelt ist, oder `null` für
/// „unbekannt“: die Fakten fehlen, und dieses Gerät kannte sie nie (P117,
/// E-330).
final Provider<int?> knownCityCountProvider = Provider<int?>((ref) {
  final List<LibraryVolume>? shelf = ref.watch(libraryShelfProvider).value;
  if (shelf != null) {
    return _visitedCities(shelf);
  }
  if (ref.watch(collectedFactsProvider).isEmpty) {
    return 0;
  }
  return ref
      .watch(lastCityCountStoreProvider)
      .read(ref.watch(collectedFactsAccountProvider));
});

/// Die zuletzt gelesene Seite je Konto. Die Komposition setzt den
/// Gerätespeicher ein.
final Provider<LastReadStore> lastReadStoreProvider = Provider<LastReadStore>(
  (ref) => InMemoryLastReadStore(),
);

/// Wo dieses Konto zuletzt gelesen hat (P123, E-80).
final NotifierProvider<LastReadNotifier, LastRead?> lastReadProvider =
    NotifierProvider<LastReadNotifier, LastRead?>(LastReadNotifier.new);

/// Führt [lastReadProvider].
final class LastReadNotifier extends Notifier<LastRead?> {
  @override
  LastRead? build() => ref
      .watch(lastReadStoreProvider)
      .read(ref.watch(collectedFactsAccountProvider));

  /// Merkt sich die Seite zu [factId]. Dieselbe Seite behält ihre Stelle,
  /// wenn kein [offset] dabei ist.
  Future<void> remember(int factId, {double? offset}) async {
    final LastRead? before = state;
    final LastRead now = LastRead(
      factId,
      offset: offset ?? (before?.factId == factId ? before!.offset : 0),
    );
    if (now == before) {
      return;
    }
    state = now;
    await ref
        .read(lastReadStoreProvider)
        .write(ref.read(collectedFactsAccountProvider), now);
  }
}

/// Der Fakt für „Weiterlesen“, oder `null`. Nur, was gesammelt ist und in
/// einem Band steht, lässt sich aufschlagen.
final Provider<Fact?> lastReadFactProvider = Provider<Fact?>((ref) {
  final int? factId = ref.watch(
    lastReadProvider.select((LastRead? last) => last?.factId),
  );
  if (factId == null ||
      !ref.watch(collectedFactsProvider).contains(FactId(factId))) {
    return null;
  }
  return (ref.watch(travelBookFactsProvider).value ?? const <Fact>[])
      .where(
        (Fact fact) =>
            fact.id.value == factId && libraryCityKeyOf(fact) != null,
      )
      .firstOrNull;
});

/// Die sechs Kapitel eines Bands.
///
/// Ein `family` über den Bandschlüssel. Der Kartenbildschirm braucht das nie,
/// das Cover braucht daraus nur die Zahl der angefangenen Kapitel, und die
/// Kapitelliste aus Schritt 47 braucht alle sechs samt Zählern. Deshalb liefert
/// dieser Provider die ganze Liste und nicht die Zahl: eine Zahl wäre beim
/// nächsten Schritt zu wenig, und zwei Provider über denselben Daten wären eine
/// Rechnung zu viel.
final libraryChaptersProvider =
    FutureProvider.family<List<LibraryChapter>, String>((ref, cityKey) async {
      final Future<List<Fact>> facts = ref.watch(
        travelBookFactsProvider.future,
      );
      final Set<int> collected = ref
          .watch(collectedFactsProvider)
          .map((FactId id) => id.value)
          .toSet();
      return libraryChaptersOf(
        facts: await facts,
        cityKey: cityKey,
        collected: collected,
      );
    });

/// Die Farben der Stadt-Aufnäher auf dem Rucksack der Figur (P31), siehe
/// [avatarPatchColorsOf].
///
/// Liest das Regal und rechnet nicht selbst: der Buchrücken und der Rucksack
/// zählen damit dieselbe Zahl. Solange das Regal lädt oder scheitert, gibt es
/// keine Aufnäher; die Figur steht dann mit leerem Rucksack da, und das ist
/// richtig, weil nichts belegt ist.
///
/// Der Verbraucher ist die Figur auf der Karte, erreichbar nur über den
/// Kompositions-Adapter in `app_routes.dart` (Regel 18 und 19).
final Provider<List<int>> avatarPatchColorsProvider = Provider<List<int>>(
  (ref) => avatarPatchColorsOf(
    ref.watch(libraryShelfProvider).value ?? const <LibraryVolume>[],
  ),
);

/// Die gemerkten Fakten, das Älteste zuerst (P09c).
///
/// `null`, wenn etwas gemerkt ist, die Fakten dazu aber nicht geladen sind.
///
/// Aus [travelBookFactsProvider] (P96): ein gemerkter, gesammelter Fakt, der
/// inzwischen archiviert ist, bleibt hier stehen, und über seine Akte lässt
/// sich das Lesezeichen entfernen.
final librarySavedFactsProvider = Provider.autoDispose<List<Fact>?>((ref) {
  final List<FactId> saved = ref.watch(savedFactsProvider);
  if (saved.isEmpty) {
    return const <Fact>[];
  }
  final List<Fact>? facts = ref.watch(travelBookFactsProvider).value;
  if (facts == null) {
    return null;
  }
  final Map<FactId, Fact> byId = <FactId, Fact>{
    for (final Fact fact in facts) fact.id: fact,
  };
  return <Fact>[for (final FactId id in saved) ?byId[id]];
});

/// Wie viele Fakten insgesamt gesammelt sind.
///
/// ## Warum diese Zahl einen eigenen Provider bekommt
///
/// Weil die Quelle sie **falsch** ausrechnet, und zwar an der Stelle, an der
/// sie am größten auf dem Bildschirm steht. `WalletScreen`
/// (`02_Frontend/app/screen-wallet.jsx:1811-1816`) baut die Sammelmenge so:
///
/// ```js
/// (collectedFacts || []).forEach(id => { s.add(id); s.add(String(id)); });
/// ```
///
/// Der Grund ist echt: die Kennungen sind gemischt, Supabase liefert Zahlen,
/// selbst angelegte Fakten tragen `'local-…'`. Beide Formen in die Menge zu
/// legen macht die Suche robust. Zwei Zeilen später steht aber
/// `const totalCollected = collectedSet.size` (`:1864`), und für eine
/// Zahlkennung enthält die Menge **zwei** Einträge, `42` und `'42'`. Die
/// Schlagzeile „N Geschichten aus deinen Städten" zeigt damit das **Doppelte**
/// für jeden aus der Datenbank gesammelten Fakt.
///
/// Nachgesehen und nicht angenommen: dieselbe App rechnet an anderer Stelle
/// richtig, `app.jsx:706` nimmt `collectedFacts.length` für die
/// Erfahrungspunkte. Zwei Zahlen für dieselbe Sache, eine davon doppelt.
/// Registriert als E-74, hier nicht nachgebaut.
///
/// Uns kann das nicht passieren: `FactId` ist ein Wertobjekt mit
/// Wertgleichheit, und die Liste kennt jeden Fakt genau einmal
/// (`CollectedFactsNotifier.collect` prüft auf `contains`).
///
/// ## Gezählt wird, was das Reisebuch noch kennt (E-337)
///
/// Nach dem Blockieren eines Autors fehlt sein Fakt im Band, die Kennung bleibt
/// aber gesammelt. Der Kopf sagte sonst 5 und die Bücher darunter 4. Solange die
/// Fakten fehlen, beim Laden und nach einem Fehler, bleibt die Zahl der
/// Kennungen.
final Provider<int> collectedFactCountProvider = Provider<int>((ref) {
  final List<FactId> collected = ref.watch(collectedFactsProvider);
  final List<Fact>? facts = ref.watch(travelBookFactsProvider).value;
  if (facts == null) {
    return collected.length;
  }
  final Set<FactId> known = <FactId>{for (final Fact fact in facts) fact.id};
  return collected.where(known.contains).length;
});

/// Wonach der Lesemodus blättert, als Schlüssel einer Provider-Familie.
///
/// Eine eigene Klasse und kein Record: die Familie braucht Wertgleichheit,
/// damit Riverpod denselben Zustand wiederfindet, und der Rest dieses Projekts
/// schreibt Wertobjekte aus (`FactId`, `LibraryChapter`). Ein Record könnte das
/// auch, wäre hier aber die einzige Stelle mit dieser Bauform.
final class LibraryReaderKey {
  /// [categoryKey] `null` blättert durch den ganzen Band.
  const LibraryReaderKey({required this.cityKey, this.categoryKey});

  /// Der Band.
  final String cityKey;

  /// Das Kapitel, oder `null` für den ganzen Band.
  final String? categoryKey;

  /// Der Zusammenhang, in dem geblättert wird.
  LibraryReaderScope get scope => categoryKey == null
      ? LibraryReaderScope.volume
      : LibraryReaderScope.chapter;

  @override
  bool operator ==(Object other) =>
      other is LibraryReaderKey &&
      other.cityKey == cityKey &&
      other.categoryKey == categoryKey;

  @override
  int get hashCode => Object.hash(cityKey, categoryKey);

  @override
  String toString() => 'LibraryReaderKey($cityKey, ${categoryKey ?? '*'})';
}

/// Die Blätterfolge des Lesemodus.
///
/// Getrennt von [libraryChaptersProvider], obwohl beide über dieselben Fakten
/// laufen: die Kapitelliste braucht **Zähler** über alle Kategorien, der
/// Lesemodus braucht die **Fakten** einer einzigen, sortiert. Aus Zählern
/// bekommt man keine Nachbarseite.
///
/// ## Der einzige synchrone Provider dieser Datei, und das ist Absicht
///
/// Ein [FutureProvider] beginnt seinen ersten Bildaufbau immer im Zustand
/// `loading`, auch wenn das Future, auf das er wartet, längst fertig ist. Für
/// [libraryChaptersProvider] ist das gleichgültig: die Kapitelliste zeigt für
/// einen Bildaufbau Nullen, und das ist der dort begründete Preis.
///
/// **Für den Lesemodus wäre es sichtbar falsch.** Ohne Folge gibt es keine
/// Seite, und keine Seite heißt zurück zur Kapitelliste. Das Buch würde beim
/// Aufschlagen einmal flackern.
///
/// Der Ausweg ist keine Ausnahme, sondern die Lage: der Lesemodus ist nur von
/// der Kapitelliste aus erreichbar, und die gibt es erst, wenn die Fakten
/// geladen sind. Ein `await` auf ein erfülltes Future ist hier also kein
/// Warten, sondern nur ein verlorener Bildaufbau. `.value ?? const []` liest
/// denselben Zustand ohne ihn.
final libraryReaderOrderProvider =
    Provider.family<List<Fact>, LibraryReaderKey>((ref, key) {
      final List<Fact> facts =
          ref.watch(travelBookFactsProvider).value ?? const <Fact>[];
      final Set<int> collected = ref
          .watch(collectedFactsProvider)
          .map((FactId id) => id.value)
          .toSet();
      return libraryReaderOrder(
        facts: facts,
        cityKey: key.cityKey,
        collected: collected,
        categoryKey: key.categoryKey,
      );
    });
