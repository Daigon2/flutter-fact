/// Die Fakten des Kartenbildschirms, fertig als Überlagerung.
///
/// ## Warum ein [FutureProvider] und kein Notifier
///
/// Hier gibt es nichts zu **führen**: die Liste wird einmal geladen und
/// danach nur noch gelesen. Ein Notifier ist der richtige Typ, wenn ein
/// Zustand von außen verändert wird (`UserLocationNotifier` bekommt
/// fortlaufend Ortungen), und der falsche für eine einmalige Abfrage. Sobald
/// der Sammelzustand dazukommt, ändert sich das, und dann ist der Wechsel eine
/// Zeile hier und keine im Bildschirm.
///
/// ## Warum das Laden nicht im Bildschirm steht
///
/// Regel 17 lässt `presentation` nicht in ein `data`-Verzeichnis greifen, auch
/// nicht in das eigene. Der Weg führt über
/// `features/facts/application/fact_providers.dart`, der auf dem Vertrag
/// `FactRepository` typisiert ist; die Supabase-Fassung setzt
/// `lib/app/bootstrap.dart` per Override ein und dieses Feature erfährt nie,
/// dass es sie gibt.
///
/// ## Mehrstädtigkeit
///
/// Geladen wird **ohne Stadtfilter**, siehe [allFactsProvider]. Das ist kein
/// Versäumnis: die Karte zeigt alle Städte, auch die, in der man gerade nicht
/// ist. Die Quelle lädt aus demselben Grund alle
/// veröffentlichten Fakten und filtert erst danach
/// (`02_Frontend/app/api.jsx:119`, siehe auch `FactQuery`).
library;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Fakten dieser Karte als Überlagerung.
///
/// `FactRepository` wirft bei Infrastrukturproblemen, und `AsyncValue.error`
/// ist genau die Form, in der ein Bildschirm daraus etwas Sichtbares machen
/// kann. **Eine leere Liste wäre hier die schlechteste Antwort**, weil sie von
/// einer Stadt ohne Fakten nicht zu unterscheiden ist.
///
/// ## Nach einem Fehlschlag (E-553)
///
/// Dann steht hier derselbe Fehler, die Karte sagt es (`map_stories_missing.dart`),
/// und die Überlagerung entsteht neu, sobald [allFactsProvider] nachgeladen
/// hat. Eine eigene Wiederholung hier hülfe niemandem.
final FutureProvider<MapOverlay> factOverlayProvider =
    FutureProvider<MapOverlay>((ref) async {
      // Vor dem `await` gelesen: nach einer Unterbrechung ist ein `ref.watch`
      // nicht mehr das, was es vorher war, und die Abhängigkeit soll an diesem
      // Provider hängen und nicht an der Reihenfolge der Mikrotasks.
      //
      // **Hier wird nicht selbst geladen.** Der zweite Verbraucher der
      // vollständigen Faktenliste ist der Startpunkt-Picker in `challenges`,
      // und Regel 8 lässt ihn nicht an diesen Provider heran. Geladen wird
      // deshalb in `features/facts/application/fact_providers.dart`, ein
      // Abruf für beide; hier bleibt allein die Umformung zur Überlagerung.
      //
      // **Was schon da ist, gilt weiter, während neu geladen wird (E-665).**
      // Nach einem Kontowechsel holt [allFactsProvider] die Fakten neu. Wartete
      // diese Überlagerung darauf, blieben so lange die alten Ballons liegen,
      // mit den Haken des vorigen Kontos.
      final List<Fact>? held = ref.watch(
        allFactsProvider.select(
          (AsyncValue<List<Fact>> facts) =>
              facts.isLoading ? facts.value : null,
        ),
      );
      final Future<List<Fact>>? loading = held == null
          ? ref.watch(allFactsProvider.future)
          : null;
      final DiagnosticSink diagnostics = ref.watch(diagnosticSinkProvider);
      // **`watch` und nicht `read`.** Ein Sammelvorgang muss den Ballon
      // golden machen, und dafür muss diese Überlagerung neu entstehen. Der
      // Preis ist ein `setOverlay` je gesammeltem Fakt, also ein GeoJSON über
      // den Plattformkanal; das ist derselbe Preis, den die Quelle mit ihrem
      // Neuzeichnen zahlt, und er fällt höchstens so oft an, wie jemand
      // sammelt.
      final Set<int> collected = ref
          .watch(collectedFactsProvider)
          .map((FactId id) => id.value)
          .toSet();
      return factOverlayOf(
        held ?? await loading!,
        diagnostics: diagnostics,
        collected: collected,
      );
    }, retry: leaveToLoadRecovery);
