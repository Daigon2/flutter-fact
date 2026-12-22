/// Die zuletzt brauchbare Ortung des Nutzers, als Zustand des
/// Kartenbildschirms.
///
/// ## Was hier passiert und was ausdrücklich nicht
///
/// Hier passiert **eine** Entscheidung: ist diese Ortung genau genug, um
/// benutzt zu werden. Alles Weitere, also ob daraus ein Sky-Fall oder ein
/// GPS-Folgen wird, ob die Karte überhaupt schon lebt und ob der eigene
/// Tab-Zweig sichtbar ist, entscheidet der Bildschirm in
/// `pages/map_page.dart`. Der Grund ist keine Geschmacksfrage: der Notifier
/// hat keinen `BuildContext` und kann deshalb nicht wissen, ob sein Zweig
/// gerade angezeigt wird, und ein Notifier, der Kameraabsichten abgibt, wäre
/// nur zusammen mit einem Karten-Host prüfbar.
///
/// ## Der Strom läuft auch im unsichtbaren Tab weiter
///
/// Der Kartenbildschirm gibt keine Kameraabsicht ab, solange sein Zweig
/// inaktiv ist. **Dieser Strom läuft trotzdem**, und das ist Absicht: er trägt
/// später den Audio-Beacon (`02_Frontend/app/screen-map.jsx:2692` und folgende)
/// und das Geofencing, und ein Strom, der beim Tabwechsel abreißt, bricht
/// beide. Beendet wird er erst, wenn der Provider entsorgt wird.
library;

import 'dart:async';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was der Kartenbildschirm über den Standort weiß.
///
/// ## Bewusst ohne Wertgleichheit
///
/// Zwei Ortungen an derselben Stelle, eine Sekunde auseinander, sind **zwei
/// Ereignisse**. Riverpod benachrichtigt seine Zuhörer nur, wenn
/// `previous != next` (`riverpod-3.4.2`,
/// `ProviderElement.defaultUpdateShouldNotify`); mit einem `==` über die
/// Felder verschwände die zweite Ortung lautlos, und mit ihr der Anlass, die
/// Kamera nachzuziehen. Ob eine Ortung etwas bewirkt, entscheiden Totzone und
/// Mindestpause im Karten-Gate, nicht der Vergleichsoperator hier. Dieselbe
/// Begründung wie bei `MapCameraIntent`, siehe dort „Warum keine Absicht
/// Wertgleichheit hat".
///
/// [acceptedFixes] gibt es genau deshalb: es macht „eine neue Ortung ist
/// angekommen" auch dann prüfbar, wenn sie zufällig dieselben Koordinaten
/// trägt wie die vorige.
@immutable
final class UserLocationState {
  /// Erzeugt einen Zustand. Der Startzustand ist „noch keine Ortung".
  const UserLocationState({this.fix, this.acceptedFixes = 0});

  /// Die zuletzt **angenommene** Ortung, oder `null`, solange es keine gibt.
  ///
  /// Angenommen heißt: sie hat den Genauigkeitsfilter passiert. Eine zu
  /// ungenaue Ortung ersetzt diesen Wert nicht und lässt ihn auch nicht auf
  /// `null` zurückfallen.
  final DevicePosition? fix;

  /// Wie viele Ortungen angenommen wurden. `1` ist die erste.
  final int acceptedFixes;
}

/// Die Uhr der Genauigkeitsregel, für Tests austauschbar.
final userLocationClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Der Standort des Nutzers auf dem Kartenbildschirm.
final userLocationProvider =
    NotifierProvider<UserLocationNotifier, UserLocationState>(
      UserLocationNotifier.new,
    );

/// Besitzer des Standorts.
class UserLocationNotifier extends Notifier<UserLocationState> {
  /// Name des Diagnose-Ereignisses für einen Fehler auf dem Ortungsstrom.
  static const String streamErrorEvent = 'discovery.user_location.stream_error';

  /// Wann zuletzt eine Ortung angenommen oder die Suche gestartet wurde,
  /// `lastAcceptedAt` (`screen-map.jsx:4108`, `:4112`).
  DateTime? _lastAcceptedAt;

  /// Wie lange [nextFix] auf eine neue Ortung wartet.
  ///
  /// Die Frist der Quelle für eine Ortung, `timeout: 10000` in
  /// `screen-map.jsx:2748`.
  static const Duration remeasureTimeout = Duration(seconds: 10);

  /// Wer gerade auf die nächste angenommene Ortung wartet.
  final List<Completer<DevicePosition?>> _waitingForFix =
      <Completer<DevicePosition?>>[];

  /// Die **nächste** angenommene Ortung, oder `null` nach [timeout] (P77).
  ///
  /// Für das Sammeln, wenn die stehende Ortung nicht im Messfenster liegt.
  /// Die stehende zählt ausdrücklich nicht: sie kann nach der Rückkehr aus
  /// dem Hintergrund Minuten alt sein (der Stand überlebt den Neuaufbau,
  /// siehe [build]), und genau sie wäre sonst wieder die Antwort. Eine zu
  /// ungenaue Ortung beantwortet die Frage ebenfalls nicht, sie wird ja auch
  /// nicht angenommen.
  Future<DevicePosition?> nextFix({Duration timeout = remeasureTimeout}) {
    final Completer<DevicePosition?> waiting = Completer<DevicePosition?>();
    _waitingForFix.add(waiting);
    return waiting.future.timeout(
      timeout,
      onTimeout: () {
        _waitingForFix.remove(waiting);
        return null;
      },
    );
  }

  @override
  UserLocationState build() {
    // **Der bisherige Stand überlebt den Neuaufbau.** Gebaut wird neu, wenn
    // die App in den Hintergrund geht oder zurückkommt und wenn die Freigabe
    // sich ändert; die letzte Position bleibt dabei stehen, wie `posRef` der
    // Quelle bei `stopWatch` (`sm:4137-4140`).
    final UserLocationState previous = stateOrNull ?? const UserLocationState();
    // P36: nur mit Freigabe und nur im Vordergrund. Die Quelle ruft
    // `clearWatch` bei `document.hidden` und startet nur, wenn GPS vorher
    // freigegeben war (`geoEnabled`, `sm:4139`). `geolocator` liefert unter
    // Android sonst weiter, solange der Prozess lebt.
    final bool granted = ref.watch(
      locationAccessProvider.select(
        (LocationPhase phase) => phase == LocationPhase.active,
      ),
    );
    final bool foreground = ref.watch(appForegroundProvider);
    if (!granted || !foreground) {
      return previous;
    }
    _lastAcceptedAt = ref.read(userLocationClockProvider)();
    final subscription = ref
        .watch(locationServiceProvider)
        .positionUpdates()
        .listen(_apply, onError: _reportStreamError);
    ref.onDispose(subscription.cancel);
    return previous;
  }

  /// Nimmt eine Ortung an oder verwirft sie.
  ///
  /// **Der Filter ist Parität und keine Vorsicht.** `screen-map.jsx:2744`
  /// verwirft jede Ortung mit `accuracy > 35`, und der Kommentar darüber nennt
  /// den Grund: sonst springt die Karte während der Aufwärmfolge Funkzelle,
  /// WLAN, GPS. Ohne ihn landet der Sky-Fall auf einer groben Ortung und die
  /// Karte fährt danach weg.
  ///
  /// **Zweistufig** (P36, `d555f66`, `sm:4105-4119`): kam 8 s lang keine
  /// Ortung bis 35 m, gilt eine bis 100 m („Altstadtgassen, Innenräume“).
  /// Die Regel steht in `acceptsFixAccuracy`; Sammeln verlangt weiter 30 m
  /// (E2).
  ///
  /// Die verworfene Ortung wird **nicht** gemeldet. Beim Kaltstart ist sie der
  /// Normalfall, und ein Diagnose-Ereignis, das im Normalbetrieb im Sekundentakt
  /// feuert, liest nach der dritten Woche niemand mehr.
  void _apply(DevicePosition position) {
    // Dieselbe Prüfung und derselbe Grund wie in `AuthSessionNotifier._apply`:
    // der Strom kommt von außen, seine Zustellgarantien sind nicht unsere, und
    // eine bereits eingereihte Ausgabe nach dem Entsorgen ließe `state =` mit
    // „Cannot use the Ref ... after it has been disposed" werfen.
    if (!ref.mounted) {
      return;
    }
    final DateTime now = ref.read(userLocationClockProvider)();
    final DateTime since = _lastAcceptedAt ?? now;
    if (!acceptsFixAccuracy(
      position.accuracyInMeters,
      sinceLastAccepted: now.difference(since),
    )) {
      return;
    }
    _lastAcceptedAt = now;
    state = UserLocationState(
      fix: position,
      acceptedFixes: state.acceptedFixes + 1,
    );
    final List<Completer<DevicePosition?>> waiting =
        List<Completer<DevicePosition?>>.of(_waitingForFix);
    _waitingForFix.clear();
    for (final Completer<DevicePosition?> each in waiting) {
      each.complete(position);
    }
  }

  /// Ein Fehler auf dem Strom nimmt die letzte Ortung **nicht** zurück.
  ///
  /// Dieselbe Regel wie bei der Sitzung: der letzte bekannte Stand bleibt
  /// gültig. Die Quelle verhält sich genauso, ihr Fehlerzweig
  /// (`screen-map.jsx:2747`) blendet nur die Suchanzeige aus und lässt
  /// `posRef` stehen.
  ///
  /// Gemeldet wird ausschließlich der **Typname**. Die Meldung des Vendors kann
  /// Interna tragen, und eine Ortungsmeldung kann Koordinaten tragen, was
  /// `docs/engineering/security.md` §6 im Log verbietet.
  void _reportStreamError(Object error, StackTrace stackTrace) {
    if (!ref.mounted) {
      return;
    }
    ref
        .read(diagnosticSinkProvider)
        .report(
          DiagnosticEvent(streamErrorEvent, <String, String>{
            'type': error.runtimeType.toString(),
          }, stackTrace),
        );
  }
}
