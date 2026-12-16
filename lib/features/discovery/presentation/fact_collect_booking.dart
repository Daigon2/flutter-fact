/// Die Buchung eines Sammelns, für die Karte und für die Akte (P38).
///
/// ## Warum das aus `map_page.dart` herausgezogen ist
///
/// Bis P38 sammelte nur die Karte, und die Buchung stand dort als
/// `_onFactCollected`. Seit P38 hat auch die Akte einen Sammelknopf
/// (`screen-fact.jsx:877-882`). Zwei Buchungswege wären zwei Gelegenheiten,
/// dass einer die lokale Sammlung vergisst oder den Stand des Servers nicht
/// übernimmt; deshalb gibt es genau diese eine Funktion. Die Akte erreicht
/// sie über den Kompositions-Adapter `FactRoute`, weil `facts` dieses
/// Verzeichnis nicht sehen darf (Regel 8).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gemeldet, wenn `collect_fact` ein Sammeln ablehnt (P08c).
///
/// Das Attribut `failure` trägt nur die Art der Ablehnung, etwa
/// `CollectOutOfRange`. **Keine Fakt-Kennung**: zusammen mit der
/// öffentlichen Koordinate des Fakts wäre sie eine Standortspur
/// (`security.md` §6).
const String factCollectRejectedEvent = 'discovery.collect.rejected';

/// Bucht das Sammeln von [factId], `onCollectFact` in `screen-map.jsx:3069`.
///
/// Zwei Dinge passieren, unabhängig voneinander:
///
///  1. **Der Fakt geht in die lokale Sammlung**, für Gäste und Angemeldete.
///     Sie ist der Zwischenspeicher, aus dem Karte, Akte und Reiseführer
///     lesen.
///  2. **Angemeldet geht das Sammeln an `collect_fact`** (P08c), mit der
///     Ortung, die es ausgelöst hat. Der Server prüft Abstand, Genauigkeit
///     und Alter der Messung und bucht die Münzen; der Client bestimmt nie
///     einen Betrag (E-06). Als Gast passiert hier nichts (Runde 2).
///
/// [isMounted] fragt, ob der Aufrufer noch steht, wenn die Antwort kommt;
/// erst dann wird der Stand des Servers übernommen. [onConfirmed] bekommt die
/// Bestätigung auf jeden Fall; die Schnitzeljagd zählt damit ihre Coins.
void bookFactCollect(
  WidgetRef ref, {
  required int factId,
  required DevicePosition? fix,
  required bool Function() isMounted,
  void Function(CollectOutcome outcome)? onConfirmed,
}) {
  // `read` und nicht `watch`: das ist ein Befehl aus einem Rückruf und
  // keine Abhängigkeit eines Bildes. Das Ergebnis wird bewusst nicht
  // abgewartet, der Vertrag verspricht, dass es nicht wirft.
  reportDetached(
    ref.read(collectedFactsProvider.notifier).collect(FactId(factId)),
    origin: 'discovery.collect.persist',
  );
  if (fix == null) {
    // Ohne Ortung kann der Server nichts prüfen. Das Sammeln selbst setzt
    // eine Ortung voraus (`decideFactTap`), der Fall ist also theoretisch.
    return;
  }
  final DiagnosticSink sink = ref.read(diagnosticSinkProvider);
  // Jetzt gelesen und nicht erst mit der Antwort: bis dahin kann ein anderes
  // Konto angemeldet sein, und das bekäme sonst diese Münzen angezeigt.
  final String? account = ref.read(progressionAccountProvider);
  reportDetached(
    ref
        .read(collectFactServiceProvider)
        .collect(
          factId: factId,
          latitude: fix.latitude,
          longitude: fix.longitude,
          accuracyMeters: fix.accuracyInMeters,
          measuredAtUtc: fix.measuredAtUtc,
        )
        .then<void>(
          (CollectOutcome? outcome) {
            if (outcome != null) {
              onConfirmed?.call(outcome);
            }
            // Der Stand aus derselben Transaktion wie die Buchung. Ein
            // Gast bekommt `null` und behält seine 0.
            if (outcome != null && isMounted()) {
              ref
                  .read(progressProvider(account).notifier)
                  .applyServerTotals(
                    coinBalance: outcome.coinBalance,
                    xp: outcome.xp,
                    score: outcome.score,
                  );
            }
          },
          onError: (Object error) {
            if (error is! CollectFailure) {
              throw error;
            }
            sink.report(
              DiagnosticEvent(factCollectRejectedEvent, <String, String>{
                'failure': error.runtimeType.toString(),
              }),
            );
          },
        ),
    origin: 'discovery.collect.server',
  );
}
