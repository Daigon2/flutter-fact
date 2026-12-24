/// Die Buchung eines Sammelns, für die Karte und für die Akte (P38).
///
/// ## Warum das aus `map_page.dart` herausgezogen ist
///
/// Gesammelt wird auf der Karte und über den Sammelknopf der Akte
/// (`screen-fact.jsx:877-882`). Zwei Buchungswege wären zwei Gelegenheiten,
/// dass einer die lokale Sammlung vergisst oder den Stand des Servers nicht
/// übernimmt; deshalb gibt es genau diese eine Funktion. Die Akte erreicht
/// sie über den Kompositions-Adapter `FactRoute`, weil `facts` dieses
/// Verzeichnis nicht sehen darf (Regel 8).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/daily/application/daily_read_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gemeldet, wenn `collect_fact` ein Sammeln ablehnt (P08c).
///
/// Das Attribut `failure` trägt nur die Art der Ablehnung, etwa
/// `CollectOutOfRange`. **Keine Fakt-Kennung**: zusammen mit der
/// öffentlichen Koordinate des Fakts wäre sie eine Standortspur
/// (`security.md` §6).
const String factCollectRejectedEvent = 'discovery.collect.rejected';

/// Der Satz, wenn der Server antwortet, dieser Fakt sei schon gebucht (P69).
///
/// Keine Ablehnung: `collect_fact` antwortet mit Erfolg, `already_claimed`
/// und null Münzen. Erreichbar, wenn die lokale Sammlung den Fakt nicht
/// kennt, der Server aber schon (neues Gerät, Abgleich noch nicht durch).
const String collectAlreadyClaimedKey = 'collect.notice.alreadyCollected';

/// Wie lange ein Hinweis zum Sammeln steht. Die Sätze sind lang, und wer
/// gerade jubelt, schaut nicht sofort hin.
const Duration collectNoticeDuration = Duration(seconds: 6);

/// Der Textschlüssel für [failure], ein Satz je Ablehnung (P69, E-120).
///
/// - `clock`: Messung zu alt **oder** Uhr falsch gestellt. Der Server meldet
///   beides mit demselben Text (`GPS measurement exceeds 30s age or 5s
///   future skew`), die Vorprüfung im Gerät auch; unterscheiden lässt es
///   sich nicht. Der Satz schickt in die Einstellungen für Datum und Uhrzeit,
///   weil eine falsche Uhr der Fall ist, den der Nutzer selbst beheben kann.
/// - `location`: GPS zu ungenau oder keine gültige Position.
/// - `unconfirmed`: der Server hat geantwortet, aber nicht mit einer
///   bekannten Ablehnung, oder die Kennung kollidierte. Ob gebucht wurde,
///   ist offen, der Satz verspricht deshalb nichts über Münzen.
/// - `network`: die Anfrage kam nicht an.
String collectNoticeKey(CollectFailure failure) => switch (failure) {
  CollectMeasurementStale() => 'collect.notice.clock',
  CollectOutOfRange() => 'collect.notice.distance',
  CollectGpsTooInaccurate() ||
  CollectInvalidPosition() => 'collect.notice.location',
  CollectFactUnavailable() => 'collect.notice.fact',
  CollectAccountRequired() => 'collect.notice.account',
  CollectOperationConflict() => 'collect.notice.unconfirmed',
  CollectUnavailable(reachedServer: true) => 'collect.notice.unconfirmed',
  CollectUnavailable() => 'collect.notice.network',
};

/// Eine Ortung als Messung fürs Sammeln (P77).
///
/// Eigene Funktion, damit ein vertauschtes Feld ohne Gerät auffällt.
@visibleForTesting
CollectFix collectFixOf(DevicePosition position) => (
  latitude: position.latitude,
  longitude: position.longitude,
  accuracyMeters: position.accuracyInMeters,
  measuredAtUtc: position.measuredAtUtc,
);

/// So lange gehört der Bildschirm der Freude über den Fund, dann kommt „Die
/// kennst du schon aus der Geschichte des Tages“ (`app.jsx:1229-1236`).
const Duration factKnownFromDailyDelay = Duration(milliseconds: 1800);

void _showCollectNotice(ScaffoldMessengerState? messenger, String text) {
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(duration: collectNoticeDuration, content: Text(text)),
    );
}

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
/// Der neue Stand kommt in der App an, egal welche Seite dann offen ist
/// (E-631). [onConfirmed] bekommt die Bestätigung ebenso; die Schnitzeljagd
/// zählt damit ihre Coins.
///
/// [messenger] zeigt den Satz, wenn der Server ablehnt oder nichts gutschreibt
/// (P69). Er wird beim Aufruf gelesen und nicht mit der Antwort: dann ist die
/// Akte vielleicht schon zu, der Messenger der App steht aber noch, und der
/// Satz erscheint auf der Seite, auf der der Nutzer jetzt ist.
void bookFactCollect(
  WidgetRef ref, {
  required int factId,
  required DevicePosition? fix,
  required ScaffoldMessengerState? messenger,
  void Function(CollectOutcome outcome)? onConfirmed,
}) {
  // Nach dem Warten nur noch der Container: `ref` gehört der Seite, und die
  // ist dann vielleicht zu (E-631).
  final ProviderContainer container = ProviderScope.containerOf(
    ref.context,
    listen: false,
  );
  // `read` und nicht `watch`: das ist ein Befehl aus einem Rückruf und
  // keine Abhängigkeit eines Bildes. Das Ergebnis wird bewusst nicht
  // abgewartet, der Vertrag verspricht, dass es nicht wirft.
  reportDetached(
    ref.read(collectedFactsProvider.notifier).collect(FactId(factId)),
    origin: 'discovery.collect.persist',
  );
  // Derselbe Augenblick für den Rundgang: Der Stopp gilt sofort, auch ohne
  // Netz. Lehnt der Server ab, bleibt er erreicht, denn auch die Sammlung am
  // Gerät behält den Fakt, und ein offener Stopp ließe sich nie mehr sammeln.
  if (ref.read(tourIsWalkingProvider)) {
    ref.read(activeTourProvider.notifier).collectedHere(FactId(factId));
  }
  bool rejected = false;
  reportDetached(
    _greetFromDaily(
      ref,
      factId: factId,
      messenger: messenger,
      isRejected: () => rejected,
    ),
    origin: 'discovery.collect.known_from_daily',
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
  final Object? standing = account == null
      ? null
      : ref.read(progressProvider(account).notifier).standing;
  final AppStrings strings = ref.read(appStringsProvider);
  final void Function() syncLater = ref.read(collectionResyncProvider);
  reportDetached(
    ref
        .read(collectFactServiceProvider)
        .collect(
          factId: factId,
          latitude: fix.latitude,
          longitude: fix.longitude,
          accuracyMeters: fix.accuracyInMeters,
          measuredAtUtc: fix.measuredAtUtc,
          // P77: liegt die Ortung nicht im Messfenster, einmal auf die
          // nächste warten. Inzwischen ein anderes Konto: dann nicht, der Fund
          // ginge sonst an das neue.
          remeasure: () async {
            final DevicePosition? next = await container
                .read(userLocationProvider.notifier)
                .nextFix();
            return next == null ||
                    container.read(progressionAccountProvider) != account
                ? null
                : collectFixOf(next);
          },
        )
        .then<void>(
          (CollectOutcome? outcome) {
            if (outcome != null) {
              onConfirmed?.call(outcome);
              if (outcome.alreadyClaimed) {
                rejected = true;
                _showCollectNotice(
                  messenger,
                  strings.text(collectAlreadyClaimedKey),
                );
              }
            }
            // Der Stand aus derselben Transaktion wie die Buchung. Ein
            // Gast bekommt `null` und behält seine 0. Ist jemand anderes
            // angemeldet, zeigt niemand diesen Stand, und er wird beim
            // nächsten Anmelden gelesen.
            if (outcome != null &&
                container.read(progressionAccountProvider) == account) {
              container
                  .read(progressProvider(account).notifier)
                  .applyServerTotals(
                    coinBalance: outcome.coinBalance,
                    xp: outcome.xp,
                    score: outcome.score,
                    sentAt: standing,
                  );
            }
          },
          onError: (Object error) {
            rejected = true;
            if (error is! CollectFailure) {
              throw error;
            }
            if (error is CollectUnavailable) {
              syncLater();
            }
            sink.report(
              DiagnosticEvent(factCollectRejectedEvent, <String, String>{
                'failure': error.runtimeType.toString(),
              }),
            );
            _showCollectNotice(
              messenger,
              strings.text(collectNoticeKey(error)),
            );
          },
        ),
    origin: 'discovery.collect.server',
  );
}

/// Sagt nach einem Augenblick, dass man den Fakt aus der Geschichte des Tages
/// kennt. Hat der Server abgelehnt, geht dessen Satz vor.
Future<void> _greetFromDaily(
  WidgetRef ref, {
  required int factId,
  required ScaffoldMessengerState? messenger,
  required bool Function() isRejected,
}) async {
  final String text = ref.read(appStringsProvider).text('daily.known');
  if (!await dailyKnowsFact(ref.read, factId)) {
    return;
  }
  await Future<void>.delayed(factKnownFromDailyDelay);
  if (!isRejected()) {
    _showCollectNotice(messenger, text);
  }
}
