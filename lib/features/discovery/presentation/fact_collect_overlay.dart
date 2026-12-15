/// Das Sammel-Erlebnis: was ein Tipp auf einen einzelnen Fakt-Ballon auslöst.
/// Schritt 20.
///
/// ## Der Ablauf, `screen-map.jsx:2110-2145` und `:3056-3078`
///
/// 1. Ein Tipp kommt an, entweder auf einen lebenden Ballon
///    ([FactBalloonOverlay]) oder über `MapHost.pointTaps` auf einen nativen
///    Punkt.
/// 2. [decideFactTap] entscheidet: innerhalb des Radius sammeln, sonst nur die
///    Vorschau. **Ohne Ortung immer die Vorschau.**
/// 3. Beim Sammeln: die Vorschau verschwindet, der Sammel-Rückruf feuert
///    **sofort**, die Bildschirmlage des Ballons wird geholt, die Münzen
///    fliegen, und nach 1400 Millisekunden ist die Animation weg und das
///    Fakt-Blatt offen.
///
/// ## Warum dieses Widget die Ballon-Überlagerung enthält
///
/// Weil beide Wege hier zusammenlaufen müssen. **Ein Fakt innerhalb von 150
/// Metern liegt nicht nativ**: `map_page.dart` nimmt ihn mit
/// `factOverlayWithout` aus der Punktliste, damit er nicht doppelt dasteht.
/// Damit meldet `MapHost.pointTaps` ihn nicht, es gibt im SDK kein Merkmal
/// mehr, das man treffen könnte. Genau diese Fakten sind aber die, bei denen
/// gesammelt wird. Ein Sammel-Erlebnis, das nur an `pointTaps` hängt, wäre im
/// Normalfall unerreichbar und funktionierte allein unterhalb der
/// Gruppierungsgrenze; das ist beim Bauen aufgefallen und nicht abgeleitet,
/// siehe `factAnimationRunsAt`.
///
/// Der Tipp auf einen **nahen** Ballon kommt deshalb aus
/// [FactBalloonOverlay.onBalloonTap], der auf einen **fernen** aus dem Strom.
/// Beide gehen durch dieselbe Regel, damit es nicht zwei Wahrheiten gibt.
///
/// ## Was hier bewusst fehlt
///
/// **Die Buchung.** Die Belohnungsregel ist am 02.09.2026 entschieden (je
/// Nutzer und Fakt zwei Anlässe, jeder einmal für immer) und verlangt ein
/// Buchungsjournal, also eine neue Tabelle und damit eine Entscheidung der
/// Stufe 3 (J-C in `REBUILD_STATUS.md`). Gebaut ist das Erlebnis, nicht die
/// Buchung: [FactCollectOverlay.onCollected] feuert an der richtigen Stelle
/// und zur richtigen Zeit, und was daran hängt, entscheidet der Aufrufer. Der
/// fehlende Vertrag ist hier benannt und nicht erfunden.
///
/// **Der Tour-Zweig** (`:2120-2127`), siehe `fact_collect_decision.dart`.
///
/// ## Der zweite Auslöser, seit dem 02.09.2026: die Nähe selbst
///
/// Hier stand bis dahin, das automatische Sammeln bei 18 Metern
/// (`:1470-1490`) gehöre nicht in diesen Schritt. Es gehört aber in **diese
/// Datei**, und der Grund ist derselbe, aus dem die Ballon-Überlagerung hier
/// liegt: es endet in genau demselben `_startCollect`. Ein zweiter Ort mit
/// einer zweiten Sperre und einem zweiten Zeitgeber wären zwei
/// Sammelvorgänge, die sich überlagern können.
///
/// Der Auslöser hängt am Ortungsstrom statt am Tipp, die Regel steht in
/// `fact_auto_collect.dart`, und was sie an der Quelle gefunden hat, steht
/// dort: drei widersprüchliche Angaben und eine Anzeige, die nie erscheinen
/// kann (E-68).
library;

import 'dart:async';

import 'package:fact_app/app/localization/app_strings.dart';
import 'package:fact_app/app/localization/localization_providers.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/discovery/presentation/fact_auto_collect.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_burst.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wie lange zwischen dem Tipp und dem Fakt-Blatt liegt,
/// `setTimeout(..., 1400)` in `screen-map.jsx:3076`.
///
/// **Länger als der Münzflug selbst** ([factCollectBurstDuration], 1250
/// Millisekunden). Die 150 Millisekunden Rest sind eine ruhige Pause, bevor
/// das Blatt aufgeht, und keine Reserve für die Animation.
const Duration factCollectRevealDelay = Duration(milliseconds: 1400);

/// Das Sammel-Erlebnis, siehe den Bibliothekskopf.
class FactCollectOverlay extends ConsumerStatefulWidget {
  /// Erzeugt die Überlagerung.
  const FactCollectOverlay({
    required this.coinAmount,
    required this.onCollected,
    required this.onOpenFact,
    this.nextDouble,
    super.key,
  });

  /// Die Zahl, die im Münzflug aufsteigt und rechts oben auf der Karte zum
  /// Ballon steht (P27b, `{points} 🪙`).
  ///
  /// **Erforderlich**, und die Begründung samt der drei gemessenen,
  /// widersprüchlichen Zahlen steht an [FactCollectBurst.coinAmount]. Die
  /// Quelle zieht auf der Karte noch die Hinweis-Ausgaben ab
  /// (`max(0, COLLECT_COINS − Storage.getHintSpend(id))`, `screen-map.jsx:5998`);
  /// Hinweise gibt es im Neubau noch nicht, also steht hier die volle Zahl.
  final int coinAmount;

  /// Feuert, sobald gesammelt wird, **vor** der Animation und vor dem Blatt.
  ///
  /// ## Die Reihenfolge ist die Aussage
  ///
  /// Die Quelle setzt die Animation, ruft `onCollectFact` und legt erst dann
  /// den 1400-Millisekunden-Zeitgeber (`:3068-3077`). Dass die Buchung
  /// **nicht** am Ende der Animation hängt, ist der Punkt: der Nutzer könnte
  /// in dieser Sekunde den Bildschirm wechseln, die App könnte abgeschossen
  /// werden, und ein Sammeln, das erst danach zählte, wäre verloren.
  ///
  /// Was daran hängt, entscheidet der Aufrufer. Seit P08c (15.12.2026)
  /// bucht er damit auf dem Server, deshalb geht die Ortung mit, die das
  /// Sammeln ausgelöst hat: `collect_fact` prüft genau diese Messung, nicht
  /// eine spätere.
  final void Function(String factId, DevicePosition? fix) onCollected;

  /// Öffnet das Fakt-Blatt, [factCollectRevealDelay] nach dem Tipp.
  ///
  /// **Ein Rückruf und keine Navigation an dieser Stelle.** Die Route liegt in
  /// `lib/app/routing/app_routes.dart` und trägt dort die Näherungsbedingung
  /// als ausdrückliche Regel; wer sie von hier aus selbst aufriefe, hätte zwei
  /// Stellen, an denen die Bedingung stehen muss. Der Aufrufer navigiert, und
  /// ein Test liest hier ab, **wann** und **womit**.
  final void Function(String factId) onOpenFact;

  /// Die Zufallsquelle der Fluglängen, siehe [FactCollectBurst.nextDouble].
  final double Function()? nextDouble;

  @override
  ConsumerState<FactCollectOverlay> createState() => _FactCollectOverlayState();
}

class _FactCollectOverlayState extends ConsumerState<FactCollectOverlay> {
  StreamSubscription<MapOverlayPointTap>? _pointTapSubscription;

  /// Ob gerade gesammelt wird.
  ///
  /// Die Sperre aus `screen-map.jsx:1474` (`if (collectAnim) return;`): läuft
  /// schon eine Animation, tut ein zweiter Tipp nichts.
  ///
  /// **Ein eigenes Feld und nicht `_burst != null`**, und der Unterschied ist
  /// ein Zeitfenster. `_burst` entsteht erst, wenn die Projektion antwortet,
  /// also einen Umlauf über den Plattformkanal später; in dieser Lücke wäre
  /// die Sperre offen und ein schneller zweiter Tipp käme durch. In der Quelle
  /// gibt es diese Lücke nicht, weil `mapInst.project` dort synchron ist.
  bool _collecting = false;

  /// Der laufende Münzflug, oder `null`.
  _FactBurst? _burst;

  /// Die stehende Vorschau, oder `null`.
  _FactTeaser? _teaser;

  Timer? _revealTimer;

  /// Die zuletzt geladene Überlagerung, oder `null`.
  ///
  /// ## Warum die hier liegt und nicht bei jedem Tipp gelesen wird
  ///
  /// **Gemessen beim ersten Testlauf, und es hat jeden Punkt-Tipp
  /// verschluckt.** `ref.read(factOverlayProvider)` auf einen
  /// [FutureProvider], den sonst niemand hält, gibt **`AsyncLoading`**
  /// zurück: der Abruf startet mit dem Lesen und ist im selben Zug nicht
  /// fertig. Der Empfänger fand damit nie einen Punkt und kehrte still
  /// zurück.
  ///
  /// In der App fiele das nicht auf, weil `map_page.dart` denselben Provider
  /// ohnehin mit `listenManual` hält. Genau darauf zu bauen wäre eine stille
  /// Abhängigkeit von der Reihenfolge zweier Widgets, und dieses hier braucht
  /// die Überlagerung für seine eigene Aufgabe.
  MapOverlay? _latestOverlay;

  /// Die zuletzt angenommene Ortung, oder `null`.
  ///
  /// ## Warum auch die gehalten wird, und nicht beim Tipp gelesen
  ///
  /// **Dieselbe gemessene Falle wie bei [_latestOverlay], nur schlimmer.**
  /// `UserLocationNotifier` klinkt sich erst am Ortungsdienst ein, wenn ihn
  /// jemand liest; ein `ref.read` **im Augenblick des Tipps** legt ihn also
  /// gerade erst an, und `fix` ist dann `null`, obwohl das Gerät längst
  /// Ortungen liefert. Die Regel entschiede damit „ohne Ortung" und zeigte
  /// nur die Vorschau, und zwar dauerhaft: es gäbe **kein** Sammeln, nie.
  ///
  /// In der App fiele es nicht auf, weil `map_page.dart` denselben Provider
  /// mit `ref.listen` hält. Ein Sammel-Erlebnis, das nur funktioniert, solange
  /// ein anderes Widget zufällig zuhört, ist keins.
  ///
  /// **Gehalten und nicht beobachtet**, weil `UserLocationState` bewusst keine
  /// Wertgleichheit hat: ein `watch` baute dieses Widget bei jeder Ortung neu,
  /// also bis zu fünfmal je Sekunde, obwohl sich nichts Sichtbares ändert.
  DevicePosition? _fix;

  /// Die Fakten, die in dieser Sitzung schon **automatisch** ausgelöst wurden.
  ///
  /// `autoOpenedRef` aus `screen-map.jsx:1344`, und die Lebensdauer ist
  /// dieselbe: sie hängt am Bildschirm und nicht am Gerätespeicher. Die Menge
  /// beantwortet eine andere Frage als die Sammlung. „Schon gesammelt" ist
  /// dauerhaft und gehört dem Server; „in dieser Sitzung schon von selbst
  /// aufgesprungen" verhindert nur, dass ein Fakt beim Herumstehen wieder und
  /// wieder aufspringt, wenn die Buchung ins Leere lief.
  ///
  /// **Sie ist damit die zweite Absicherung und nicht die erste.** Fiele sie
  /// weg, wäre die Sammlung immer noch die Sperre; fiele die Sammlung weg,
  /// hielte diese Menge wenigstens die laufende Sitzung ruhig.
  final Set<String> _automaticallyTriggered = <String>{};

  /// Ob dieser Bildschirm oben liegt, oder `true` außerhalb einer Route.
  ///
  /// Die Sperre aus `screen-map.jsx:1474` (`if (factSheetOpenRef.current)
  /// return;`): solange ein Fakt-Blatt offen ist, sucht der Scan nicht. Ohne
  /// sie sammelte die Karte unter dem Blatt weiter, und wer liest, bekäme
  /// alle 1400 Millisekunden eine neue Akte vorgesetzt.
  ///
  /// **`true` außerhalb einer Route ist die richtige Voreinstellung**, nicht
  /// die bequeme: ohne Navigator gibt es kein Blatt, das etwas verdecken
  /// könnte. Ein `false` würde den Scan in genau der Umgebung abschalten, in
  /// der die Tests laufen.
  bool _routeIsCurrent = true;

  /// Der Zeitgeber der zweiten Suche nach dem Schließen des Blatts.
  Timer? _rescanTimer;

  @override
  void initState() {
    super.initState();
    // Vor der Kartenfläche im Baum, aus demselben Grund wie in `map_page.dart`
    // und `fact_balloon_overlay.dart`: ein Tipp, der vor diesem Aufruf
    // einträfe, wäre für immer verpasst.
    _pointTapSubscription = ref
        .read(mapHostProvider)
        .pointTaps
        .listen(_onPointTap);

    // **`listenManual` mit `fireImmediately` und nicht `ref.listen` im
    // `build`.** `ref.listen` kennt den Schalter in `flutter_riverpod 3.4.2`
    // nicht und meldet nur Änderungen; ein Widget, das entsteht, während die
    // Fakten längst geladen sind, bekäme also nie eine Ausgabe. Dieselbe
    // Begründung wie in `map_page.dart`, dort ausführlich. `listenManual`
    // räumt sich beim Entsorgen selbst auf.
    ref.listenManual(factOverlayProvider, (
      AsyncValue<MapOverlay>? previous,
      AsyncValue<MapOverlay> next,
    ) {
      _latestOverlay = next.value ?? _latestOverlay;
      // **Auch hier gesucht, und das ist gemessen.** Die Quelle sucht nur am
      // Ortungsstrom (`screen-map.jsx:2650`), weil `window.FACTS` dort längst
      // geladen ist, bevor der Kartenbildschirm entsteht. Hier ist es ein
      // `FutureProvider`: beim ersten Bild ist er `AsyncLoading`, und wenn
      // die Ortung **vor** den Fakten eintrifft, hatte der Scan von dort
      // keine Überlagerung und ist still zurückgekehrt. Ohne diese Zeile
      // sammelt in genau dieser Reihenfolge nichts von selbst, bis das
      // nächste GPS-Signal kommt. Gefunden hat es der Test „eine Ortung, die
      // schon vorlag, sammelt beim Entstehen".
      _scanForAutomaticCollect();
    }, fireImmediately: true);

    // Die Ortung, aus dem Grund an [_fix]. `fireImmediately`, weil dieses
    // Widget nach einem Tabwechsel neu entstehen kann, während längst eine
    // Ortung vorliegt.
    ref.listenManual(userLocationProvider, (
      UserLocationState? previous,
      UserLocationState next,
    ) {
      _fix = next.fix;
      // Der zweite Auslöser: die Nähe selbst, `scanAutoOpenRef.current?.(pos)`
      // im Ortungs-Handler der Quelle (`screen-map.jsx:2650`). Er hängt hier
      // **im** Hörer und nicht in `build`, weil `UserLocationState` bewusst
      // keine Wertgleichheit hat: in `build` liefe er bis zu fünfmal je
      // Sekunde auch dann, wenn sich nichts bewegt hat.
      //
      // **Der Aufruf sitzt bewusst auch im sofortigen Feuern.** Wer die App
      // neben einem Fakt öffnet oder auf die Karte zurückwechselt, während
      // eine Ortung längst vorliegt, soll nicht auf das nächste GPS-Signal
      // warten. Ein `setState` löst das nicht aus, `_startCollect` setzt
      // synchron nur Felder; der sichtbare Teil kommt einen Umlauf später aus
      // der Projektion.
      _scanForAutomaticCollect();
    }, fireImmediately: true);
  }

  /// Fängt den Augenblick, in dem das Fakt-Blatt sich schließt.
  ///
  /// `ModalRoute.isCurrentOf` hängt an einem `InheritedModel`, dessen
  /// `updateShouldNotify` ausdrücklich `isCurrent != old.isCurrent` prüft
  /// (`flutter/lib/src/widgets/routes.dart:1032-1038`). Der Aufruf hier
  /// meldet dieses Widget also als Abhängigen an, und Flutter ruft
  /// `didChangeDependencies` genau dann, wenn eine Route darüber aufgeht oder
  /// zugeht. **Das ist die ganze Verdrahtung**, ohne `NavigatorObserver` und
  /// ohne einen Zustand, der „Blatt offen" doppelt führt.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    final bool wasCurrent = _routeIsCurrent;
    _routeIsCurrent = isCurrent;
    if (isCurrent && !wasCurrent) {
      _rescanTimer?.cancel();
      _rescanTimer = Timer(factAutoCollectRescanDelay, () {
        _rescanTimer = null;
        _scanForAutomaticCollect();
      });
    }
  }

  @override
  void dispose() {
    unawaited(_pointTapSubscription?.cancel());
    _pointTapSubscription = null;
    _revealTimer?.cancel();
    _revealTimer = null;
    _rescanTimer?.cancel();
    _rescanTimer = null;
    super.dispose();
  }

  /// Ein Tipp auf einen nativen Punkt.
  ///
  /// Verarbeitet wird nur die **eigene** Überlagerung, wie bei den
  /// Gruppen-Tipps in `map_page.dart`: vier Features teilen sich diesen Strom.
  ///
  /// **Die Koordinate des Fakts kommt aus der Überlagerung und nicht aus dem
  /// Tipp.** `MapOverlayPointTap.position` ist die Stelle, auf die der Finger
  /// traf, und das ist bei einem 40 Pixel breiten Ballon nicht dieselbe
  /// Stelle. Eine Entfernungsregel, die mit der Fingerstelle rechnet, ist um
  /// die halbe Ballonbreite falsch.
  void _onPointTap(MapOverlayPointTap tap) {
    if (tap.overlayId != factOverlayId) {
      return;
    }
    final MapOverlay? overlay = _latestOverlay;
    if (overlay == null) {
      return;
    }
    for (final MapOverlayPoint point in overlay.points) {
      if (point.id == tap.pointId) {
        _handleTap(
          factId: point.id,
          factPosition: point.position,
          style: factBalloonCategoryOf(point.styleId),
        );
        return;
      }
    }
    // Eine Kennung, die die eigene Überlagerung nicht kennt. Kein Fehler und
    // keine Meldung: zwischen dem Auflegen der Punkte und dem Tipp kann die
    // Überlagerung gewechselt haben, und ein Tipp auf einen Punkt, den es
    // nicht mehr gibt, ist dann der Normalfall.
  }

  /// Ein Tipp auf einen lebenden Ballon.
  ///
  /// Er ist per Definition in Reichweite, [decideFactTap] wird trotzdem
  /// gefragt: zwei Wege mit zwei Regeln wären zwei Gelegenheiten, sich zu
  /// widersprechen, und die Abweichung sähe aus wie ein Ballon, der manchmal
  /// nicht sammelt.
  void _onBalloonTap(FactProximityPoint point) => _handleTap(
    factId: point.id,
    factPosition: point.position,
    style: point.style,
  );

  /// Die Regel anwenden und verzweigen, `screen-map.jsx:2129-2145`.
  void _handleTap({
    required String factId,
    required MapPosition factPosition,
    required FactCategoryStyle? style,
  }) {
    if (_collecting) {
      return;
    }
    final DevicePosition? fix = _fix;
    final FactTapDecision decision = decideFactTap(
      user: fix == null ? null : mapPositionOf(fix),
      accuracyInMeters: fix?.accuracyInMeters,
      fact: factPosition,
    );
    if (decision.collects) {
      // `setTeaserFactRef.current?.(null)` vor `triggerCollect` (`:2132`):
      // wer sammelt, soll nicht gleichzeitig die Vorschau eines anderen
      // Fakts vor sich haben.
      setState(() => _teaser = null);
      _startCollect(factId: factId, factPosition: factPosition);
      return;
    }
    setState(() {
      _teaser = _FactTeaser(
        factId: factId,
        position: factPosition,
        distanceInMeters: decision.distanceInMeters,
        gpsTooInaccurate: decision.gpsTooInaccurate,
        // `CAT[teaserFact.catKey] || CAT['hist']` (`:3850`): derselbe
        // Rückfall wie in der Quelle, und derselbe wie in `factOverlayOf`.
        style: style ?? factCategoryStylesByKey[fallbackFactCategoryKey]!,
      );
    });
  }

  /// Die Suche nach einem Fakt, der von selbst eingesammelt wird,
  /// `scanAutoOpenRef`, `screen-map.jsx:1471-1489`.
  ///
  /// Drei Sperren stehen vor der Suche, alle aus der Quelle: eine laufende
  /// Animation (`:1475`), ein offenes Fakt-Blatt (`:1474`, hier
  /// [_routeIsCurrent]) und eine fehlende Ortung (`:1472`).
  ///
  /// **Die Vorschau wird nicht weggeräumt**, anders als beim Tipp. Die Quelle
  /// leert `teaserFact` nur im Tipp-Zweig (`:2132`) und ruft aus dem Scan
  /// direkt `triggerCollect`. Wer also die Vorschau eines fernen Fakts vor
  /// sich hat und dabei an einen nahen herantritt, behält sie. Gemessenes
  /// Verhalten der Quelle, und die harmlosere der beiden Möglichkeiten: die
  /// Vorschau verschwindet ohnehin mit dem Fakt-Blatt, das 1400
  /// Millisekunden später aufgeht.
  void _scanForAutomaticCollect() {
    if (_collecting || !_routeIsCurrent) {
      return;
    }
    final DevicePosition? fix = _fix;
    final MapOverlay? overlay = _latestOverlay;
    if (fix == null || overlay == null) {
      return;
    }
    // E2: dieselbe Genauigkeitsgrenze wie beim Tipp und wie in
    // `collect_fact`. Ein Fix zwischen 30 und 35 m kommt durch die Schranke
    // des Ortungsdienstes, würde vom Server aber abgelehnt.
    if (fix.accuracyInMeters > CollectAttempt.maxAccuracyMeters) {
      return;
    }
    // `read` und nicht `watch`: dieser Aufruf ist ein Ereignis am
    // Ortungsstrom und keine Abhängigkeit eines Bildes. Ein `watch` hier
    // wäre ohnehin nicht möglich, ein Hörer ist kein `build`.
    final List<FactId> collected = ref.read(collectedFactsProvider);
    final MapOverlayPoint? target = pickAutomaticCollect(
      user: mapPositionOf(fix),
      candidates: overlay.points,
      isEligible: (String factId) =>
          _isEligibleForAutomaticCollect(factId, collected),
    );
    if (target == null) {
      return;
    }
    _automaticallyTriggered.add(target.id);
    _startCollect(factId: target.id, factPosition: target.position);
  }

  /// Ob [factId] von selbst eingesammelt werden darf.
  ///
  /// Zwei Ausschlüsse der Quelle (`:1479-1480`) und einer, der dazugehört:
  ///
  ///  * schon in dieser Sitzung ausgelöst, siehe [_automaticallyTriggered];
  ///  * schon gesammelt, [collected];
  ///  * **die Kennung ist keine Zahl.**
  ///
  /// Der dritte ist neu und behandelt denselben Fall strenger als der Tipp.
  /// Ein Tipp auf einen Ballon mit unlesbarer Kennung sammelt sichtbar und
  /// wird nicht dauerhaft vermerkt, weil hinter ihm eine Absicht steht, die
  /// man nicht ins Leere laufen lassen will. Ein automatisches Sammeln, das
  /// niemand vermerken kann, hat diese Absicht nicht: es wäre eine Buchung,
  /// die die Sammlung nie erreicht, und nur [_automaticallyTriggered] hielte
  /// sie von der Wiederholung ab. Solche Kennungen entstehen ohnehin nur bei
  /// einem Verdrahtungsfehler, `factOverlayOf` setzt sie aus `Fact.id`.
  bool _isEligibleForAutomaticCollect(String factId, List<FactId> collected) {
    if (_automaticallyTriggered.contains(factId)) {
      return false;
    }
    final int? numeric = int.tryParse(factId);
    if (numeric == null) {
      return false;
    }
    return !collected.contains(FactId(numeric));
  }

  /// `triggerCollect`, `screen-map.jsx:3057-3078`.
  ///
  /// Drei Dinge passieren **sofort**, und nur eines später:
  ///
  /// 1. Die Sperre geht zu, siehe [_collecting].
  /// 2. [FactCollectOverlay.onCollected] feuert. Die Begründung, warum das
  ///    nicht ans Ende der Animation gehört, steht dort.
  /// 3. Der Zeitgeber läuft, gemessen **ab dem Tipp**. Er wartet nicht auf die
  ///    Projektion: eine Karte, die auf ihre Antwort eine halbe Sekunde
  ///    braucht, soll das Fakt-Blatt nicht um eine halbe Sekunde verschieben.
  ///
  /// Erst danach, und asynchron, kommt die Bildschirmlage. Die Quelle rechnet
  /// sie synchron (`mapInst.project` in einem `try/catch`) und nimmt bei einem
  /// Fehlschlag `0/0` statt abzubrechen (`:3059-3067`). Hier ist es ein Umlauf
  /// über den Plattformkanal, der Rückfall ist derselbe: **eine Animation an
  /// der falschen Stelle ist besser als kein Sammeln**, denn das Fakt-Blatt
  /// hängt an derselben Handlung.
  void _startCollect({
    required String factId,
    required MapPosition factPosition,
  }) {
    _collecting = true;
    widget.onCollected(factId, _fix);
    _revealTimer?.cancel();
    _revealTimer = Timer(factCollectRevealDelay, () => _reveal(factId));

    final MapHost host = ref.read(mapHostProvider);
    reportDetached(
      host.projectToScreen(<MapPosition>[factPosition]).then((
        List<MapScreenPoint?> located,
      ) {
        if (!mounted || !_collecting) {
          return;
        }
        final MapScreenPoint? at = located.isEmpty ? null : located.first;
        // Die Projektion liefert Gerätepixel, `Positioned` rechnet in
        // logischen. Begründung und Gerätemessung stehen an
        // `FactBalloonOverlay._balloonAt`.
        final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
        // **Ein gespiegelter Punkt zählt wie keiner.** Seine Zahlen sehen
        // gültig aus und liegen geometrisch nirgends, siehe
        // `MapScreenPoint.isInFrontOfCamera`; die Münzen flögen dann von
        // einer Stelle los, an der nichts steht.
        final Offset origin = at == null || !at.isInFrontOfCamera
            ? Offset.zero
            : Offset(
                at.xInScreenPixels / pixelRatio,
                at.yInScreenPixels / pixelRatio,
              );
        setState(() => _burst = _FactBurst(factId: factId, origin: origin));
      }),
      origin: 'discovery.collect.projection',
    );
  }

  /// Nach [factCollectRevealDelay]: Animation weg, Blatt auf (`:3074-3077`).
  ///
  /// Die Reihenfolge ist die der Quelle, `setCollectAnim(null)` vor
  /// `onSelectFact`. **Und die Sperre fällt hier**, nicht früher: sie hängt
  /// dort an `collectAnim`, und das wird genau in dieser Zeile geleert.
  void _reveal(String factId) {
    _revealTimer = null;
    setState(() {
      _burst = null;
      _collecting = false;
    });
    widget.onOpenFact(factId);
  }

  @override
  Widget build(BuildContext context) {
    final _FactBurst? burst = _burst;
    final _FactTeaser? teaser = _teaser;
    return Stack(
      // **`expand` und nicht der Standard**, aus demselben Grund wie in
      // `fact_balloon_overlay.dart`: ein Stapel mit lauter gesetzten Kindern
      // nimmt sonst die kleinste erlaubte Größe an und schneidet hart.
      fit: StackFit.expand,
      children: <Widget>[
        FactBalloonOverlay(onBalloonTap: _onBalloonTap),
        if (burst != null)
          FactCollectBurst(
            // Ein Schlüssel je Fakt: ein zweiter Sammelvorgang bekommt eine
            // frische Animation und nicht den weitergelaufenen Zustand der
            // vorigen. Ohne ihn behielte Flutter denselben `State`, und die
            // Münzen des zweiten Fluges starteten mitten in der Bewegung.
            key: ValueKey<String>('collect-burst-${burst.factId}'),
            origin: burst.origin,
            coinAmount: widget.coinAmount,
            nextDouble: widget.nextDouble,
          ),
        if (teaser != null)
          Positioned(
            left: FactTeaserCard.horizontalInset,
            right: FactTeaserCard.horizontalInset,
            bottom: FactTeaserCard.bottomOffsetFor(
              MediaQuery.paddingOf(context).bottom,
            ),
            child: _teaserCard(teaser),
          ),
      ],
    );
  }

  /// Setzt die Karte zum Ballon aus Sprache und Entscheidung zusammen, P27b.
  ///
  /// Zeile und Handlung nach `screen-map.jsx:5947-5952` und `:5999-6003`,
  /// mit den Lagen, die dieser Bau wirklich erreicht:
  ///
  /// | Lage | Zeile | Handlung |
  /// |---|---|---|
  /// | fern oder ohne Ortung | `map.teaser.fallback` | `320 m · Weg zeigen` |
  /// | fern, Übersicht aktiv | `map.teaser.fallback` | `Zurück zu mir` |
  /// | nah, GPS zu ungenau | `map.teaser.gpsTooInaccurate` | `Einsammeln` |
  ///
  /// **`map.teaser.here` kommt nicht vor.** Die Quelle zeigt ihn nah dran;
  /// hier sammelt ein Tipp in der Sammelzone mit gutem GPS sofort und öffnet
  /// diese Karte gar nicht. Nah dran ist sie nur bei schlechtem GPS, und dann
  /// sagt die Zeile den Grund (E2). Hooks hat noch kein Fakt (J8, P28), also
  /// steht fern immer der Rückfall.
  Widget _teaserCard(_FactTeaser teaser) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final double? distance = teaser.distanceInMeters;
    final String showWay = strings.text('tour.cta.showWay');
    final String cta = teaser.gpsTooInaccurate
        ? strings.text('map.nfb.collect')
        : teaser.inOverview
        // In der Übersicht ohne Entfernung (`mapCardCta`, `:4979-4983`).
        ? strings.text('map.cta.backToMe')
        : distance == null
        ? showWay
        : '${formatFactTeaserDistance(distance)} · $showWay';
    return FactTeaserCard(
      style: teaser.style,
      categoryName: strings.text(factCategoryNameKey(teaser.style.key)),
      coins: widget.coinAmount,
      line: strings.text(
        teaser.gpsTooInaccurate
            ? 'map.teaser.gpsTooInaccurate'
            : 'map.teaser.fallback',
      ),
      cta: cta,
      collapseLabel: strings.text('map.nfb.collapse'),
      onOpen: () => _onTeaserAction(teaser),
      // Einklappen schließt hier die Karte. Die eingeklappte Pille kommt mit
      // P27c; die Kamera bleibt, wo sie ist, auch in der Übersicht, wie in
      // der Quelle (`mapClearOverview` fasst `camMode` nicht an).
      onCollapse: () => setState(() => _teaser = null),
    );
  }

  /// Ein Tipp auf die Karte zum Ballon: die Handlung (`onOpen`, `:6004`).
  void _onTeaserAction(_FactTeaser teaser) {
    if (_collecting) {
      return;
    }
    if (teaser.gpsTooInaccurate) {
      // „Einsammeln“ bei schlechtem GPS. **Die Regel wird mit der jetzigen
      // Ortung neu gefragt**, statt blind zu sammeln oder gar nichts zu tun:
      // ist die Ortung weiter ungenauer als 30 m, sammelt nichts, und die
      // Karte bleibt stehen, denn `collect_fact` lehnte genau diese Messung
      // ab, und ein Münzflug ohne Gutschrift wäre ein Versprechen, das der
      // Server bricht (E2). Ist sie inzwischen genau genug, sammelt der Tipp
      // wie jeder andere in der Sammelzone, mit derselben Buchung.
      _handleTap(
        factId: teaser.factId,
        factPosition: teaser.position,
        style: teaser.style,
      );
      return;
    }
    if (teaser.inOverview) {
      _leaveOverview(teaser);
      return;
    }
    _startOverview(teaser);
  }

  /// „Weg zeigen“, `mapStartOverview` (`screen-map.jsx:4752-4785`), ohne die
  /// Linie und den Zielpin: beide kommen mit P27d.
  void _startOverview(_FactTeaser teaser) {
    final DevicePosition? fix = _fix;
    if (fix == null) {
      // Ohne Ortung gibt es kein Rechteck aus Nutzer und Ziel. Die Quelle
      // fährt dann allein auf das Ziel, aber nur, wenn es nicht im Bild
      // steht, und ein gerade angetippter Ballon steht im Bild.
      return;
    }
    final MapPosition user = mapPositionOf(fix);
    if (!wayOverviewMovesCameraAt(user.distanceInMetersTo(teaser.position))) {
      // Bis 250 m bleibt die Kamera (`:4774-4776`): „die Punkte führen hin,
      // der Blick bleibt.“ Die Punkte sind die Linie aus P27d; bis dahin tut
      // dieser Tipp sichtbar nichts, und die Handlung bleibt „Weg zeigen“.
      return;
    }
    final MapHost host = ref.read(mapHostProvider);
    final MapCameraView? camera = host.camera;
    final MapViewport? viewport = host.viewport;
    if (camera == null || viewport == null) {
      // Vor dem ersten Bild der Karte gibt es nichts einzupassen.
      return;
    }
    host.submitIntent(
      wayOverviewIntent(
        user: user,
        target: teaser.position,
        viewport: viewport,
        currentPitch: camera.pitch,
      ),
    );
    setState(() {
      _teaser = teaser.withOverview(
        inOverview: true,
        // Nur aus dem Folgen gemerkt (`if (camModeRef.current === 'follow')`,
        // `:4778`): wer vorher selbst verschoben hat, kehrt auf den
        // Heimatzoom zurück.
        zoomBeforeOverview: host.followsUser ? camera.zoom : null,
      );
    });
  }

  /// „Zurück zu mir“ aus der Übersicht, `recenter` (`:4717-4734`).
  void _leaveOverview(_FactTeaser teaser) {
    final DevicePosition? fix = _fix;
    final MapHost host = ref.read(mapHostProvider);
    final MapCameraView? camera = host.camera;
    if (fix != null && camera != null) {
      host.submitIntent(
        recenterIntent(
          target: mapPositionOf(fix),
          currentZoom: camera.zoom,
          zoomBeforeOverview: teaser.zoomBeforeOverview,
        ),
      );
    }
    setState(() {
      _teaser = teaser.withOverview(inOverview: false);
    });
  }
}

/// Der laufende Münzflug: welcher Fakt, und wo auf dem Bildschirm.
class _FactBurst {
  const _FactBurst({required this.factId, required this.origin});

  final String factId;
  final Offset origin;
}

/// Die stehende Karte zum Ballon.
class _FactTeaser {
  const _FactTeaser({
    required this.factId,
    required this.position,
    required this.distanceInMeters,
    required this.gpsTooInaccurate,
    required this.style,
    this.inOverview = false,
    this.zoomBeforeOverview,
  });

  final String factId;

  /// Die Koordinate des Fakts aus der Überlagerung, das Ziel von „Weg
  /// zeigen“.
  final MapPosition position;

  /// `null` heißt **ohne Ortung**, siehe [FactTapDecision.distanceInMeters].
  ///
  /// Der Stand beim Tipp. Die Quelle rechnet die Entfernung mit jeder Ortung
  /// neu; das kommt mit der ständigen Karte aus P27c.
  final double? distanceInMeters;

  /// Nah genug, aber die Ortung ist zu ungenau.
  final bool gpsTooInaccurate;

  final FactCategoryStyle style;

  /// Ob „Weg zeigen“ die Kamera in die Übersicht gefahren hat, `camMode ===
  /// 'overview'`. Dann heißt die Handlung „Zurück zu mir“.
  final bool inOverview;

  /// Der Zoom vor der Übersicht, `zoomBeforeOverviewRef` (`:4778`).
  final double? zoomBeforeOverview;

  _FactTeaser withOverview({
    required bool inOverview,
    double? zoomBeforeOverview,
  }) => _FactTeaser(
    factId: factId,
    position: position,
    distanceInMeters: distanceInMeters,
    gpsTooInaccurate: gpsTooInaccurate,
    style: style,
    inOverview: inOverview,
    zoomBeforeOverview: inOverview ? zoomBeforeOverview : null,
  );
}
