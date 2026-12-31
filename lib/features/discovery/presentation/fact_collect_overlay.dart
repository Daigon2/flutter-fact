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
/// 4. Ist der Fakt **schon gesammelt**, öffnet der Tipp vor Ort sofort das
///    Blatt, ohne Buchung und ohne Münzflug (P101, J86).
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
/// **Die Buchung.** Die Belohnungsregel (je Nutzer und Fakt zwei Anlässe,
/// jeder einmal für immer, J-C in `REBUILD_STATUS.md`) gehört dem Server.
/// Gebaut ist hier das Erlebnis, nicht die Buchung:
/// [FactCollectOverlay.onCollected] feuert an der richtigen Stelle und zur
/// richtigen Zeit, und was daran hängt, entscheidet der Aufrufer
/// (`fact_collect_booking.dart`).
///
/// **Der Tour-Zweig** (`:2120-2127`), siehe `fact_collect_decision.dart`.
///
/// ## Der zweite Auslöser: die Nähe selbst
///
/// Das automatische Sammeln bei 18 Metern (`:1470-1490`) gehört in **diese
/// Datei**, und der Grund ist derselbe, aus dem die Ballon-Überlagerung hier
/// liegt: es endet in genau demselben `_startCollect`. Ein zweiter Ort mit
/// einer zweiten Sperre und einem zweiten Zeitgeber wären zwei
/// Sammelvorgänge, die sich überlagern können.
///
/// Der Auslöser hängt am Ortungsstrom statt am Tipp, die Regel steht in
/// `fact_auto_collect.dart`, und was sie an der Quelle gefunden hat, steht
/// dort: drei widersprüchliche Angaben und eine Anzeige, die nie erscheinen
/// kann (E-68).
///
/// ## Die Karte unten steht auch ohne Tipp (P27c)
///
/// Ohne angetippten Ballon zeigt sie den nächsten offenen Fakt
/// (`pickNextFact` in `discovery/application/next_fact.dart`), eingeklappt
/// als Pille ([FactNextPill]) und im Sammelradius von selbst aufgeklappt.
/// Was wann unten steht, ordnet `_bottomCard`; der PWA-Stand steht in
/// `docs/rebuild/p27-ballon-tipp.md`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/fact_collect_limits.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/application/next_fact.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/domain/fact_arrival.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/fact_auto_collect.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_burst.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_spin.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/fact_way_target_pin.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_card.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/map_sparkle_burst.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_card_target_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_touch_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_bottom_card_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/sealed_fact_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/tour_stop_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:flutter/rendering.dart';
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
    this.userMarker,
    this.dailyCircle,
    this.ownStories,
    this.storyPrompt,
    this.nudge,
    this.onOpenDaily,
    this.onHideDailyToday,
    this.onlyWhenNeeded = false,
    super.key,
  });

  /// Die Zahl, die im Münzflug aufsteigt und rechts oben auf der Karte zum
  /// Ballon steht (P27b).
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
  /// Was daran hängt, entscheidet der Aufrufer. Er bucht damit auf dem
  /// Server (P08c), deshalb geht die Ortung mit, die das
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

  /// Die eigene Figur, `null` ohne Figur (P30).
  ///
  /// ## Warum sie hier hineingereicht wird
  ///
  /// Weil die Malreihenfolge der Quelle sie **zwischen** zwei Dinge legt,
  /// die beide in diesem Stapel stehen. Die Figur hat `MAP_AVATAR_Z = 500`
  /// und liegt damit über jedem Fakten-Pin, die keinen eigenen z-index haben
  /// (`screen-map.jsx:767-768`, `1d38606`), und über dem Ziel-Pin der
  /// Übersicht bei `MAP_AVATAR_Z - 50` (`:2665`). Münzflug und Karte unten
  /// liegen außerhalb des Kartencontainers und damit über ihr. Vor P30 lag
  /// die Figur unter diesem ganzen Stapel, also auch unter den nahen
  /// Ballons.
  final Widget? userMarker;

  /// Die Geschichte des Tages als goldener Kreis (P134), über der Figur und
  /// unter Münzflug und Karte unten.
  final Widget? dailyCircle;

  /// Die eigenen, noch ungeprüften Geschichten (P107). Der Baustein zeichnet
  /// selbst nichts, er legt eine eigene Überlagerung in die Karte, unter die
  /// der Fakten. Seine Stelle in diesem Stapel entscheidet also nichts: nur die
  /// lebenden Ballons sind Widgets, alle anderen Fakten und die Gruppen liegen
  /// in der Karte, und den Tipp bekommt dort die oberste Ebene.
  final Widget? ownStories;

  /// „Hier weiß ich was“ (P107), über Ballons und Figur, unter der Karte unten.
  final Widget? storyPrompt;

  /// Ein einmaliger Hinweis (P131e). Er steht dort, wo sonst der nächste Fakt
  /// oder die Geschichte des Tages steht, und weicht allem, was gerade
  /// gebraucht wird.
  final Widget? nudge;

  /// Öffnet die Geschichte des Tages (P54). Ohne Ziel steht unten nie die
  /// Geschichte, nur die Fakten-Karte.
  final VoidCallback? onOpenDaily;

  /// „Für heute ausblenden“ an der Karte unten (P54).
  final VoidCallback? onHideDailyToday;

  /// Unten steht nur, was jemand angetippt hat, was zum Einsammeln einlädt,
  /// oder ein Hinweis: keine Pille und keine Karte zum nächsten Fakt. So, wenn
  /// dort sonst das Blatt „Entdecken“ liegt (P173).
  final bool onlyWhenNeeded;

  @override
  ConsumerState<FactCollectOverlay> createState() => _FactCollectOverlayState();
}

class _FactCollectOverlayState extends ConsumerState<FactCollectOverlay> {
  StreamSubscription<MapOverlayPointTap>? _pointTapSubscription;

  /// Die Kamerameldungen, für den Rücksprung aus der Übersicht über den
  /// Kompass (P27d), siehe [_onCameraChange].
  StreamSubscription<MapCameraView>? _cameraSubscription;

  /// „Vom Nutzer freigeschoben“, für das Löschen beim Verschieben (P27e),
  /// siehe [_onUserPan].
  StreamSubscription<void>? _userPanSubscription;

  /// Der Karten-Host, einmal gelesen. Gebraucht wird er auch in [dispose],
  /// und dort ist `ref` nicht mehr zu benutzen.
  late final MapHost _host;

  /// Die Linie des Wegs, die gerade beim Host liegt (P27d), oder `null`.
  ///
  /// Damit ein Löschen ohne Linie nicht `removeRouteLine` ruft und dieselbe
  /// Linie nicht zweimal gesetzt wird: eine Ortung ändert Standort und Fußweg,
  /// und beide ziehen sie nach (P41).
  MapRouteLine? _shownLine;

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

  /// Die angetippte oder festgehaltene Karte, `teaserFactId`, oder `null`.
  ///
  /// Ohne sie zeigt die Karte unten den nächsten offenen Fakt (P27c,
  /// [_nextCard]). „Weg zeigen“ hält diesen hier fest, wie
  /// `setTeaserFactIdRef.current?.(…)` in `mapStartOverview`
  /// (`screen-map.jsx:4763-4764`).
  _FactTeaser? _teaser;

  /// Ob die Karte „Nächster Fakt“ eingeklappt ist, `nfbCollapsed`
  /// (`screen-map.jsx:2227`).
  ///
  /// **Startet immer eingeklappt, gespeichert wird nichts.** Die
  /// Quelle schreibt `fact_nfb_collapsed` in den `localStorage` (`:2234`),
  /// liest den Schlüssel aber nie; sie beginnt mit Absicht eingeklappt
  /// (`:2224-2226`, PWA-Stand 25.10.2026). Der tote Schreibzugriff ist hier
  /// nicht nachgebaut. Im Sammelradius und mit einem angetippten Ballon geht
  /// die Karte trotzdem auf, ohne diesen Wert zu ändern.
  bool _nextCollapsed = true;

  /// Geschichten, deren Karte jemand in Sammelweite geschlossen hat (P173,
  /// nur mit [FactCollectOverlay.onlyWhenNeeded]). Sie bleiben zu, bis man sie
  /// klar verlassen hat, siehe [_releaseClosedCards].
  final Set<String> _closedNear = <String>{};

  /// Ob die Karte gerade aus der Pille aufgeklappt wurde, `nfbJustExpanded`
  /// (`:2229-2233`): nur dann erscheint sie mit `nfbCardIn`.
  bool _justExpanded = false;

  /// Nimmt [_justExpanded] nach 400 ms zurück, wie `setTimeout(…, 400)`.
  Timer? _justExpandedTimer;

  /// Wo ein Finger auf der Karte aufgesetzt hat, `nfbTouchY` (`:2236`), für
  /// das Wegwischen nach unten.
  double? _swipeStartY;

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

  /// Das Gedächtnis der Ankunftsregeln (P29): scharf oder nicht, und welche
  /// Fakten in dieser Sitzung nicht mehr von selbst aufspringen.
  ///
  /// `autoScanArmedRef` und `autoOpenedRef` aus `screen-map.jsx:2152-2153`,
  /// mit derselben Lebensdauer: sie hängt am Bildschirm und nicht am
  /// Gerätespeicher. Die Vormerkung beantwortet eine andere Frage als die
  /// Sammlung. „Schon gesammelt" ist dauerhaft und gehört dem Server;
  /// „vorgemerkt" heißt nur: springt nicht von selbst auf, weil man beim Start
  /// schon daneben stand, weil er Nachbar eines gerade gesammelten war, oder
  /// weil er selbst schon aufsprang und die Buchung ins Leere lief.
  ///
  /// **Sie ist damit auch die zweite Absicherung gegen doppeltes Sammeln.**
  /// Fiele sie weg, wäre die Sammlung immer noch die Sperre; fiele die
  /// Sammlung weg, hielte die Vormerkung wenigstens die Sitzung ruhig.
  FactArrivals _arrivals = const FactArrivals.unarmed();

  /// Ob die Karte der sichtbare Reiter ist (P29, `isVisibleRef`,
  /// `screen-map.jsx:2364`), aus `TickerMode`, siehe
  /// [didChangeDependencies].
  bool _mapTabVisible = true;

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

  /// Läuft, solange Standort oder Fakten fehlen (E-546).
  ///
  /// Eine eigene Uhr, weil es keine andere gibt: `LocationPhase.active` heißt
  /// „erlaubt“ und bleibt drinnen für immer so, und die Zeitgrenze für ungenaue
  /// Ortungen zählt erst, wenn eine eintrifft.
  Timer? _searchTimer;

  /// Ob [mapDailySearchPatience] seit Beginn der Suche vorbei ist.
  bool _searchedLongEnough = false;

  /// Ob die Geschichte des Tages unten steht und erst nach [keepsDailyCard]
  /// weicht (E-546).
  bool _dailyHeld = false;

  /// Die erste Ortung, seit sie steht, oder `null`.
  MapPosition? _dailyHeldFrom;

  @override
  void initState() {
    super.initState();
    // Vor der Kartenfläche im Baum, aus demselben Grund wie in `map_page.dart`
    // und `fact_balloon_overlay.dart`: ein Tipp, der vor diesem Aufruf
    // einträfe, wäre für immer verpasst.
    _host = ref.read(mapHostProvider);
    _pointTapSubscription = _host.pointTaps.listen(_onPointTap);
    _cameraSubscription = _host.cameraChanges.listen(_onCameraChange);
    _userPanSubscription = _host.cameraFreedByUser.listen((_) {
      _dropFlight();
      _onUserPan();
    });

    // P42, P43: Flüge in eine Stadt oder zu einem Fakt. `fireImmediately`,
    // weil der Wunsch älter sein kann als diese Karte (P172).
    ref.listenManual<MapFlightRequest?>(mapFlightRequestProvider, (
      MapFlightRequest? previous,
      MapFlightRequest? next,
    ) {
      if (next != null &&
          ref.read(mapFlightRequestProvider.notifier).isOpen(next)) {
        _awaitedCard = null;
        _pendingFlight = next;
        _deliverPendingFlight();
      }
    }, fireImmediately: true);

    // P125: der Rundgang.
    ref
      ..listenManual<TourTargets>(tourTargetsProvider, _onTourTargets)
      ..listenManual<bool>(tourIsWalkingProvider, (_, bool isWalking) {
        // Der Weg zurück hängt an keinem Stopp und ginge sonst nie weg.
        if (!isWalking && (_teaser?.isForTour ?? false)) {
          _onCardFactChange(null);
          setState(() => _teaser = null);
        }
      })
      ..listenManual<TourStopRequest?>(tourStopRequestProvider, (
        TourStopRequest? previous,
        TourStopRequest? next,
      ) {
        if (next != null) {
          _onTourStopRequest(next);
        }
      });

    // P27e: der Wechsel Entdecken/Rundgang, siehe [_onModeChange].
    ref.listenManual<MapMode>(
      mapModeProvider,
      (MapMode? previous, MapMode next) => _onModeChange(),
    );

    // Jede Änderung des Wegs zieht die Linie nach (P27d). Ein Hörer statt
    // eines Aufrufs an jeder Stelle, die den Weg ändert: es sind sieben
    // (zeigen, ausblenden, Ankunft, Einklappen, Wechsel des Fakts,
    // Verschieben und Moduswechsel), und eine
    // vergessene ließe eine Linie ohne Weg liegen. Er hält den Provider
    // nebenbei am Leben, der sonst als `autoDispose` mit dem letzten
    // Beobachter verschwände.
    ref.listenManual<FactWay?>(factWayProvider, (
      FactWay? previous,
      FactWay? next,
    ) {
      if (next == null) {
        ref.read(wayRouteProvider.notifier).clear();
      } else {
        _followWay(next);
      }
      _syncRouteLine();
    });

    // P41: die Antwort des Servers ersetzt die Luftlinie.
    ref.listenManual<WayRoute>(
      wayRouteProvider,
      (WayRoute? previous, WayRoute next) => _syncRouteLine(),
    );

    // **`listenManual` mit `fireImmediately` und nicht `ref.listen` im
    // `build`.** `ref.listen` kennt den Schalter in `flutter_riverpod 3.4.2`
    // nicht und meldet nur Änderungen; ein Widget, das entsteht, während die
    // Fakten längst geladen sind, bekäme also nie eine Ausgabe. Dieselbe
    // Begründung wie in `map_page.dart`, dort ausführlich. `listenManual`
    // räumt sich beim Entsorgen selbst auf.
    // P27c: wird der Fakt der festgehaltenen Karte gesammelt, springt sie
    // auf den nächsten offenen (`screen-map.jsx:2205-2211`, „Gesammelt =
    // erledigt“). Ein Weg zu ihm geht mit, aus der Übersicht geht es zurück
    // zu dir (`:4969-4974`).
    ref.listenManual<List<FactId>>(collectedFactsProvider, (
      List<FactId>? previous,
      List<FactId> next,
    ) {
      final _FactTeaser? teaser = _teaser;
      if (teaser == null || !_isCollected(teaser.factId, next)) {
        return;
      }
      _onCardFactChange(null);
      setState(() => _teaser = null);
    });

    ref.listenManual(factOverlayProvider, (
      AsyncValue<MapOverlay>? previous,
      AsyncValue<MapOverlay> next,
    ) {
      _latestOverlay = next.value ?? _latestOverlay;
      _syncSearchTimer();
      _showAwaitedCard();
      // Die Karte „Nächster Fakt“ wählt aus diesen Punkten (P27c). Nicht beim
      // sofortigen Feuern in `initState`, dort folgt das erste Bild ohnehin.
      if (previous != null) {
        setState(() {});
      }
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
      _releaseClosedCards();
      _syncSearchTimer();
      // P27d, der GPS-Takt des Wegs (`screen-map.jsx:4008-4017`): Ankunft
      // oder neue Linie. Vor dem Scan, damit ein Fakt, der gleich von selbst
      // gesammelt wird, keinen Weg mehr hat.
      _onFixForWay();
      // Die Karte rechnet Entfernung und „nah dran“ mit der jetzigen Ortung,
      // also braucht sie ein neues Bild. Sie steht fast immer,
      // als Karte oder als Pille, und welcher Fakt der nächste ist, hängt
      // ebenfalls an der Ortung (`nearbyFact`, `sm:2480`). Nicht beim
      // sofortigen Feuern in `initState`, dort folgt das erste Bild ohnehin.
      if (previous != null) {
        setState(() {});
      }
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

    ref.listenManual<LocationPhase>(
      locationAccessProvider,
      (LocationPhase? previous, LocationPhase next) => _syncSearchTimer(),
      fireImmediately: true,
    );
  }

  /// Gibt die geschlossenen Karten frei, deren Geschichte klar außer
  /// Reichweite ist. Derselbe Rand wie beim Aufspringen
  /// ([factArrivalReleaseMarginInMeters]), nur um den Sammelradius: sonst
  /// klappte die Karte mit jedem Zittern der Ortung wieder auf.
  void _releaseClosedCards() {
    final DevicePosition? fix = _fix;
    final MapOverlay? overlay = _latestOverlay;
    if (_closedNear.isEmpty || fix == null || overlay == null) {
      return;
    }
    final MapPosition user = mapPositionOf(fix);
    final double release =
        factCollectLimits.radiusInMeters + factArrivalReleaseMarginInMeters;
    for (final MapOverlayPoint point in overlay.points) {
      if (user.distanceInMetersTo(point.position) > release) {
        _closedNear.remove(point.id);
      }
    }
  }

  /// Startet die Wartezeit, wenn eine Suche beginnt, und beendet sie mit ihr
  /// (E-546).
  ///
  /// Solange die Frage nach dem Standort offen ist, zählt sie nicht: deren
  /// Karte liegt unten auf demselben Platz.
  void _syncSearchTimer() {
    final bool asking = switch (ref.read(locationAccessProvider)) {
      LocationPhase.primeCard || LocationPhase.requesting => _fix == null,
      _ => false,
    };
    if (asking || !_isSearchingNext(ref.read(locationAccessProvider))) {
      _searchTimer?.cancel();
      _searchTimer = null;
      _searchedLongEnough = false;
      return;
    }
    if (_searchedLongEnough || _searchTimer != null) {
      return;
    }
    _searchTimer = Timer(mapDailySearchPatience, () {
      _searchTimer = null;
      setState(() => _searchedLongEnough = true);
    });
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
    // P29, „nur wenn sichtbar“: im Reiter-Zweig, der nicht oben liegt,
    // schaltet die `StatefulShellRoute` `TickerMode` ab. Dieselbe Quelle wie
    // `MapPage._branchIsActive`. Kein Rescan beim Zurückwechseln, wie in der
    // PWA: der nächste Fix sucht.
    _mapTabVisible = TickerMode.valuesOf(context).enabled;
    final bool isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    final bool wasCurrent = _routeIsCurrent;
    _routeIsCurrent = isCurrent;
    if (!isCurrent || !_mapTabVisible) {
      // Verdeckt liegt kein Finger mehr auf der Karte unten. Wer von der
      // Geschichte zurückkommt, findet dort den nächsten Fakt (E-546).
      _dailyHeld = false;
    }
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
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    unawaited(_userPanSubscription?.cancel());
    _userPanSubscription = null;
    // Der Weg stirbt mit diesem Widget (`factWayProvider` ist `autoDispose`),
    // die Linie liegt aber beim Host, und die Registry hebt sie auf. Ohne
    // diese Zeile stünde sie beim nächsten Kartenbildschirm wieder da, ohne
    // Karte zum Ballon und ohne Zielpin.
    if (_shownLine != null) {
      _host.removeRouteLine(factWayLineId);
      _shownLine = null;
    }
    _revealTimer?.cancel();
    _revealTimer = null;
    _rescanTimer?.cancel();
    _rescanTimer = null;
    _searchTimer?.cancel();
    _searchTimer = null;
    _justExpandedTimer?.cancel();
    _justExpandedTimer = null;
    super.dispose();
  }

  /// Ob [factId] in [collected] steht. Eine Kennung, die keine Zahl ist,
  /// steht nie darin.
  static bool _isCollected(String factId, List<FactId> collected) {
    final int? numeric = int.tryParse(factId);
    return numeric != null && collected.contains(FactId(numeric));
  }

  /// Ob [factId] als „Nächster Fakt“ in Frage kommt (P27c): noch nicht
  /// gesammelt und eine lesbare Kennung. Die zweite Bedingung aus demselben
  /// Grund wie in [_isEligibleForAutomaticCollect]: eine Karte, deren
  /// „Einsammeln“ nie in der Sammlung ankäme, zeigte immer wieder denselben
  /// Fakt an.
  static bool _isNextCandidate(String factId, List<FactId> collected) =>
      int.tryParse(factId) != null && !_isCollected(factId, collected);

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
  void _onBalloonTap(FactProximityPoint point) {
    ref.read(factTouchesProvider).note();
    _handleTap(
      factId: point.id,
      factPosition: point.position,
      style: point.style,
    );
  }

  /// Die Regel anwenden und verzweigen, `screen-map.jsx:2129-2145`.
  ///
  /// **Ein schon gesammelter Fakt öffnet vor Ort nur sein Blatt** (P101, J86).
  /// Die Quelle sammelt ihn noch einmal: Münzflug, Jubel und ein Aufruf an den
  /// Server, der null Münzen gutschreibt. Der Rätsel wegen soll man
  /// zurückkommen können, einen neuen Fund gibt es dabei nicht. Zu schnell
  /// oder zu ungenau sperrt das Buchen und nicht das Lesen, wie
  /// `FactCollectGate.onSite` in der Akte.
  void _handleTap({
    required String factId,
    required MapPosition factPosition,
    required FactCategoryStyle? style,
  }) {
    if (_collecting ||
        ref.read(mapIsPlanningTourProvider) ||
        ref.read(tourResultIsShownProvider)) {
      return;
    }
    final DevicePosition? fix = _fix;
    final FactTapDecision decision = decideFactTap(
      user: fix == null ? null : mapPositionOf(fix),
      accuracyInMeters: fix?.accuracyInMeters,
      speedInMetersPerSecond: fix?.speedInMetersPerSecond,
      fact: factPosition,
    );
    if ((decision.collects || decision.isLocked) &&
        _isCollected(factId, ref.read(collectedFactsProvider))) {
      _onCardFactChange(null);
      setState(() => _teaser = null);
      ref.read(factTouchesProvider).note();
      widget.onOpenFact(factId);
      return;
    }
    if (decision.collects) {
      // `setTeaserFactRef.current?.(null)` vor `triggerCollect` (`:2132`):
      // wer sammelt, soll nicht gleichzeitig die Vorschau eines anderen
      // Fakts vor sich haben.
      _onCardFactChange(null);
      setState(() => _teaser = null);
      _startCollect(factId: factId, factPosition: factPosition, style: style);
      return;
    }
    if (_teaser case _FactTeaser(
      factId: final String shown,
      isForTour: false,
    ) when shown == factId) {
      // Derselbe Fakt: die Karte bleibt, wie sie ist, samt Übersicht und Weg.
      // Entfernung und „zu ungenau“ rechnet sie ohnehin mit jeder Ortung neu
      // (P27d), eine neue Karte hätte nichts Neues zu sagen.
      return;
    }
    _onCardFactChange(factId);
    setState(() {
      _teaser = _FactTeaser(
        factId: factId,
        position: factPosition,
        // Derselbe Rückfall wie in `factOverlayOf`.
        style: style ?? unknownFactCategoryStyle,
      );
    });
  }

  /// Die Karte zeigt gleich [nextFactId] statt des bisherigen Fakts, oder
  /// gar keinen. P27d, `screen-map.jsx:4969-4974`: gehört der Weg zu einem
  /// anderen Fakt, geht er weg, und aus der Übersicht geht es zurück zu dir.
  ///
  /// **Das Zurück hängt an der Übersicht der bisherigen Karte**, nicht am Weg:
  /// in der Quelle ruft der Effekt `recenter` nur bei `camMode ===
  /// 'overview'`, und hier ist das [_FactTeaser.inOverview].
  void _onCardFactChange(String? nextFactId) {
    final FactWay? way = ref.read(factWayProvider);
    if (way != null && way.factId != nextFactId) {
      _clearWay();
    }
    final _FactTeaser? teaser = _teaser;
    if (teaser != null && teaser.factId != nextFactId && teaser.inOverview) {
      _recenter(teaser);
    }
  }

  /// Die Suche nach einem Fakt, der von selbst eingesammelt wird,
  /// `scanAutoOpenRef`, `screen-map.jsx:2362-2391`.
  ///
  /// Mit den Ankunftsregeln aus `fact_arrival.dart` (P29): erst die
  /// Sperren ([factArrivalHoldOf]), dann das Gedächtnis ([FactArrivals.scan]),
  /// das beim ersten durchgelassenen Scan nur scharfschaltet und beim
  /// Aufspringen alle Nachbarn im Radius vormerkt. Der PWA-Stand steht in
  /// `docs/rebuild/p29-ankunft.md`.
  ///
  /// **Die Vorschau wird nicht weggeräumt**, anders als beim Tipp. Die Quelle
  /// leert `teaserFact` nur im Tipp-Zweig und ruft aus dem Scan direkt
  /// `triggerCollect`. Wer also die Vorschau eines fernen Fakts vor sich hat
  /// und dabei an einen nahen herantritt, behält sie, bis das Fakt-Blatt 1400
  /// Millisekunden später aufgeht.
  void _scanForAutomaticCollect() {
    // `if (!pos) return` (`:2363`): ohne Ortung gibt es nichts zu prüfen,
    // auch kein Scharfschalten.
    final DevicePosition? fix = _fix;
    if (fix == null) {
      return;
    }
    final MapOverlay? overlay = _latestOverlay;
    // E2: dieselbe Genauigkeitsgrenze wie beim Tipp und wie in
    // `collect_fact`. Ein Fix zwischen 30 und 35 m kommt durch die Schranke
    // des Ortungsdienstes, würde vom Server aber abgelehnt.
    final bool accurateEnough = factCollectLimits.isAccurateEnough(
      fix.accuracyInMeters,
    );
    // `read` und nicht `watch`: dieser Aufruf ist ein Ereignis am
    // Ortungsstrom und keine Abhängigkeit eines Bildes.
    final FactArrivalHold? hold = factArrivalHoldOf(
      mapVisible:
          _mapTabVisible &&
          _appInForeground &&
          !ref.read(mapIsPlanningTourProvider),
      factOpen: !_routeIsCurrent,
      collecting: _collecting,
      // In einer Runde mit Freunden sammelt man weiter wie immer (P126).
      huntRunning:
          ref.read(huntRunningProvider) && !ref.read(groupRoundRunningProvider),
      speedInMetersPerSecond: fix.speedInMetersPerSecond,
      factsLoaded: overlay != null,
      accurateEnough: accurateEnough,
    );
    if (overlay == null || !accurateEnough) {
      return;
    }
    final List<FactId> collected = ref.read(collectedFactsProvider);
    final Iterable<FactArrivalCandidate> candidates = arrivalCandidatesOf(
      user: mapPositionOf(fix),
      points: overlay.points,
      isEligible: (String factId) =>
          _isEligibleForAutomaticCollect(factId, collected),
      preferenceOf: _preferenceOf,
    );
    if (hold != null) {
      // Aufspringen darf gerade nichts, weggegangen sein kann man trotzdem
      // (J9).
      _arrivals = _arrivals.release(candidates);
      return;
    }
    final FactArrivalStep step = _arrivals.scan(
      candidates.toList(growable: false),
    );
    _arrivals = step.arrivals;
    final String? arrived = step.arrivedFactId;
    if (arrived == null) {
      return;
    }
    for (final MapOverlayPoint point in overlay.points) {
      if (point.id == arrived) {
        _startCollect(
          factId: point.id,
          factPosition: point.position,
          style: factBalloonCategoryOf(point.styleId),
        );
        return;
      }
    }
  }

  /// Auf einem Rundgang gehen seine Stopps vor (P125).
  FactArrivalPreference _preferenceOf(String factId) {
    final TourTargets targets = ref.read(tourTargetsProvider);
    final int? id = int.tryParse(factId);
    return id != null && id == targets.due
        ? FactArrivalPreference.dueStop
        : targets.open.contains(id)
        ? FactArrivalPreference.openStop
        : FactArrivalPreference.none;
  }

  /// Das Ziel des Rundgangs hat sich geändert.
  void _onTourTargets(TourTargets? before, TourTargets next) {
    final bool begins = (before?.open.isEmpty ?? true) && next.open.isNotEmpty;
    if (begins && _teaser != null) {
      // Eine Karte von vorher läge sonst über der des ersten Stopps.
      _onCardFactChange(null);
      setState(() => _teaser = null);
    }
    if (ref.read(tourOnMapProvider) case TourRunning(
      isResumed: false,
    ) when begins) {
      // Wer beim Losgehen schon am ersten Stopp steht, soll ihn auch bekommen,
      // selbst wenn er seit dem App-Start vorgemerkt ist.
      _arrivals = _arrivals.forget(<String>{
        for (final int id in next.open) '$id',
      });
    }
    // Der Weg galt dem Stopp, der dran war. Ist er erreicht oder ausgelassen,
    // geht er weg, und der nächste braucht einen neuen Tipp (N7).
    if (_teaser case _FactTeaser(
      isForTour: true,
      :final String factId,
    ) when factId != '${next.due}') {
      _onCardFactChange(null);
      setState(() => _teaser = null);
    }
  }

  /// Die Karte des Rundgangs bittet um Weg oder Sammeln.
  void _onTourStopRequest(TourStopRequest request) {
    MapOverlayPoint? pointOf(int factId) => _latestOverlay?.points
        .where((MapOverlayPoint point) => point.id == '$factId')
        .firstOrNull;
    switch (request) {
      case TourStopCollect(:final int factId):
        if (pointOf(factId) case final MapOverlayPoint point) {
          _handleTap(
            factId: point.id,
            factPosition: point.position,
            style: factBalloonCategoryOf(point.styleId),
          );
        }
      case TourStopRead(:final int factId):
        _onCardFactChange(null);
        setState(() => _teaser = null);
        widget.onOpenFact('$factId');
      case TourStopWay(:final int factId):
        if (pointOf(factId) case final MapOverlayPoint point) {
          _toggleTourWay(
            point.id,
            point.position,
            factBalloonCategoryOf(point.styleId),
          );
        }
      case TourHomeWay(:final MapPosition start):
        _toggleTourWay(tourHomeWayId, start, null);
    }
  }

  void _toggleTourWay(String id, MapPosition to, FactCategoryStyle? style) {
    if (ref.read(factWayProvider)?.factId == id) {
      _onCardFactChange(null);
      setState(() => _teaser = null);
      return;
    }
    _onCardFactChange(id);
    _startWay(
      _FactTeaser(
        factId: id,
        position: to,
        style: style ?? unknownFactCategoryStyle,
        isForTour: true,
      ),
    );
  }

  /// Ob die App im Vordergrund ist (P29, „nur wenn sichtbar“).
  ///
  /// Die PWA braucht diese Frage nicht, sie stoppt die Ortung bei
  /// `document.hidden` (`screen-map.jsx:4138-4139`). `geolocator` liefert
  /// unter Android weiter, solange der Prozess lebt; ohne diese Zeile
  /// sammelte die App in der Hosentasche. `inactive` zählt als Vordergrund
  /// (unter iOS etwa die heruntergezogene Mitteilungszentrale), `null` auch:
  /// vor der ersten Meldung ist nichts bekannt, und ein `false` schaltete den
  /// Scan beim Start ab.
  static bool get _appInForeground {
    final AppLifecycleState? state = WidgetsBinding.instance.lifecycleState;
    return state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }

  /// Ob [factId] von selbst eingesammelt werden darf, vor der Vormerkung.
  ///
  /// Zwei Ausschlüsse:
  ///
  ///  * schon gesammelt, [collected] (`:2380`);
  ///  * **die Kennung ist keine Zahl.**
  ///
  /// Der zweite ist neu und behandelt denselben Fall strenger als der Tipp.
  /// Ein Tipp auf einen Ballon mit unlesbarer Kennung sammelt sichtbar und
  /// wird nicht dauerhaft vermerkt, weil hinter ihm eine Absicht steht, die
  /// man nicht ins Leere laufen lassen will. Ein automatisches Sammeln, das
  /// niemand vermerken kann, hat diese Absicht nicht: es wäre eine Buchung,
  /// die die Sammlung nie erreicht. Solche Kennungen entstehen ohnehin nur bei
  /// einem Verdrahtungsfehler, `factOverlayOf` setzt sie aus `Fact.id`.
  ///
  /// Was in dieser Sitzung schon vorgemerkt ist, prüft [FactArrivals.scan].
  static bool _isEligibleForAutomaticCollect(
    String factId,
    List<FactId> collected,
  ) {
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
    required FactCategoryStyle? style,
  }) {
    _collecting = true;
    // P117: der Münzflug wäre dasselbe Versprechen wie die Zahl auf der Karte.
    final bool withoutCoins =
        ref.read(progressionAccountProvider) == null ||
        !ref.read(serverReachableProvider);
    ref.read(factTouchesProvider).note();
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
        setState(
          () => _burst = _FactBurst(
            factId: factId,
            origin: origin,
            withoutCoins: withoutCoins,
            style: style ?? unknownFactCategoryStyle,
            mapScale: factBalloonZoomScale(host.camera?.zoom ?? mapHomeZoom),
          ),
        );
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

  /// Die Ebene der Ballons, damit die Figur ihnen den Tipp lassen kann.
  final GlobalKey _balloonLayerKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final _FactBurst? burst = _burst;
    final Widget? bottomCard = _bottomCard(context);
    // Wer das Ziel schreibt, hält es auch am Leben: ohne Hörer ginge der
    // `autoDispose`-Wert zwischen zwei Bildern verloren, etwa solange kein
    // lebender Ballon ihn beobachtet. Ein Hörer und kein `watch`, dieser
    // Aufbau hängt nicht an seinem eigenen Ergebnis.
    ref.listen(factCardTargetProvider, (_, _) {});
    _publishCardTarget();
    ref.listen(mapBottomCardProvider, (_, _) {});
    // Beim Einsammeln bleibt der Platz belegt, sonst führe das Blatt für die
    // Dauer des Münzflugs dazwischen.
    _publishBottomCard(isShown: bottomCard != null || _collecting);
    final bool isPlanningTour = ref.watch(mapIsPlanningTourProvider);
    return Stack(
      // **`expand` und nicht der Standard**, aus demselben Grund wie in
      // `fact_balloon_overlay.dart`: ein Stapel mit lauter gesetzten Kindern
      // nimmt sonst die kleinste erlaubte Größe an und schneidet hart.
      fit: StackFit.expand,
      children: <Widget>[
        ?widget.ownStories,
        if (!isPlanningTour)
          FactBalloonOverlay(
            key: _balloonLayerKey,
            onBalloonTap: _onBalloonTap,
            labels: _balloonLabels(),
          ),
        // Über den Ballons, wie in der Quelle (`z-index: MAP_AVATAR_Z - 50`,
        // `sm:2664`), und unter Münzflug und Karte.
        const FactWayTargetPin(),
        // P30: die Figur vor allen Pins und unter Münzflug und Karte, siehe
        // [FactCollectOverlay.userMarker].
        if (widget.userMarker case final Widget marker)
          _YieldsTapsTo(
            layer: _balloonLayerKey,
            // Ein eigener Stapel: die Figur setzt ihre Lage mit `Positioned`,
            // und das versteht nur ein Stapel direkt darüber (E-610).
            child: Visibility(
              // Beim Einrichten steht hier ein schwarzer Punkt (P133). Die
              // Figur bleibt geladen, sonst käme sie danach erst spät wieder.
              visible: !isPlanningTour,
              maintainState: true,
              child: Stack(fit: StackFit.expand, children: <Widget>[marker]),
            ),
          ),
        ?widget.dailyCircle,
        ?widget.storyPrompt,
        // P123: der goldene Ballon dreht sich, unter den Münzen. Ohne Ort auf
        // dem Bildschirm (Ursprung null) stünde er in der Ecke.
        if (burst != null && burst.origin != Offset.zero)
          FactCollectSpin(
            key: ValueKey<String>('collect-spin-${burst.factId}'),
            origin: burst.origin,
            style: burst.style,
            mapScale: burst.mapScale,
          ),
        if (burst != null && !burst.withoutCoins)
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
        ?bottomCard,
        // P44d: das gekaufte Funkeln obendrauf, über allem wie in der Quelle
        // (`z-index: 9999`), nur wenn angezogen und nie bei „Bewegung
        // reduzieren“ (`mapSparkleBurst`, `screen-map.jsx:974`).
        if (burst != null &&
            ref.watch(mapCollectSparkleProvider) &&
            !MediaQuery.disableAnimationsOf(context))
          MapSparkleBurst(
            key: ValueKey<String>('collect-sparkle-${burst.factId}'),
            origin: burst.origin,
            nextDouble: widget.nextDouble,
          ),
      ],
    );
  }

  /// Die Karte unten, `screen-map.jsx:5918-6006`, als gesetztes Kind des
  /// Stapels, oder `null`.
  ///
  /// | Lage | unten steht |
  /// |---|---|
  /// | Jagd läuft oder Modus Rundgang | nichts (`!activeHunt && mode === 'fact-finder'`, `:5924`) |
  /// | Ballon angetippt oder Weg festgehalten | die Karte zu diesem Fakt |
  /// | ohne Ortung | nichts (`if (!tf && !userPos) return null`, `:5944`) |
  /// | kein offener Fakt | nichts |
  /// | nächster Fakt im Sammelradius | die Karte, auch eingeklappt |
  /// | eingeklappt | die Pille |
  /// | aufgeklappt | die Karte zum nächsten Fakt |
  ///
  /// Ein Hinweis ([FactCollectOverlay.nudge]) geht allem vor, was nicht
  /// angetippt ist und nicht zum Sammeln einlädt.
  ///
  /// Vor der Fakten-Karte kommt die Geschichte des Tages, wenn
  /// `showsDailyCard` es sagt (P54, `:5934-5942`), siehe [_dailyCard]. Den
  /// Rundgang zeigt seine eigene Karte (`:5895-5915`), siehe
  /// `ToursOnMainMap`.
  Widget? _bottomCard(BuildContext context) {
    final bool huntActive = ref.watch(huntRunningProvider);
    final MapMode mode = ref.watch(mapModeProvider);
    final List<FactId> collected = ref.watch(collectedFactsProvider);
    _cardTargetId = null;
    if (huntActive || mode != MapMode.factFinder) {
      _dailyHeld = false;
      return null;
    }
    final double safeBottom = MediaQuery.paddingOf(context).bottom;
    // Während eines Rundgangs gehört der Platz seiner Karte. Nur ein
    // angetippter Ballon macht ihn ihr streitig, und dann weicht sie (N11).
    final bool hasTour = ref.watch(tourUnderwayProvider);
    if (hasTour &&
        ((_teaser?.isForTour ?? true) ||
            ref.watch(tourResultIsShownProvider))) {
      return null;
    }
    final _FactTeaser? card = _teaser ?? _nextCard(collected);
    final FactTapDecision? live = card == null ? null : _liveDecision(card);
    final bool near = live != null && (live.collects || live.isLocked);
    if (widget.nudge case final Widget nudge when _teaser == null && !near) {
      return Positioned(
        left: _cardSides.left,
        right: _cardRightInset(safeBottom),
        bottom: mapCardBottom(safeBottom),
        child: AnchorTarget(
          anchorId: DiscoveryAnchors.bottomCard,
          child: nudge,
        ),
      );
    }
    if (hasTour) {
      _dailyHeld = false;
    }
    final Widget? daily = hasTour
        ? null
        : _dailyCard(hasPick: card != null, near: near, safeBottom: safeBottom);
    if (daily != null) {
      return daily;
    }
    if (card == null || live == null) {
      return null;
    }
    if (widget.onlyWhenNeeded && _teaser == null && !near) {
      return null;
    }
    // P65: ab hier zeigt unten etwas auf genau diesen Fakt, Karte oder
    // Pille, und sein Ballon bekommt den Ring. Steht stattdessen die
    // Geschichte des Tages unten (oben zurückgekehrt), gibt es keinen Ring;
    // die Quelle zeichnet ihn dann trotzdem um `nearbyFact`, an einem
    // Ballon, auf den unten nichts verweist (E-171).
    _cardTargetId = card.factId;
    if (hasTour && ref.watch(factCardTargetProvider) != card.factId) {
      // Das Ziel meldet sich erst nach diesem Bild. So lange liegt noch die
      // Karte des Rundgangs da, und beide wechseln im selben Bild.
      return null;
    }
    final FactTapDecision decision = live;
    if (_teaser == null && _nextCollapsed && !near) {
      // Eingeklappt: „Von selbst wieder auf geht die Karte nur im
      // Sammelradius oder wenn ein Ballon angetippt wird“ (`:5953-5954`).
      final double? distance = decision.distanceInMeters;
      final AppStrings strings = ref.watch(appStringsProvider);
      final String distanceLabel = distance == null
          ? ''
          : distanceText(distance, strings.language);
      return Positioned(
        right: FactNextPill.rightInset,
        bottom: mapCardBottom(safeBottom),
        child: AnchorTarget(
          anchorId: DiscoveryAnchors.bottomCard,
          child: FactNextPill(
            style: card.style,
            distance: distanceLabel,
            semanticLabel: strings.text(
              'map.nfb.expand',
              params: <String, String>{'d': distanceLabel},
            ),
            onTap: _expandNext,
          ),
        ),
      );
    }
    Widget child = _teaserCard(card, decision: decision);
    if (!near || widget.onlyWhenNeeded) {
      // Wegwischen nach unten, über 40 Pixel (`:5982-5987`). Ein `Listener`
      // und kein Wisch-Erkenner, wie `touchstart`/`touchend` der Quelle:
      // er tritt nicht gegen den Tipp der Karte an, und ein Tipp bewegt den
      // Finger nie um 40 Pixel.
      child = Listener(
        onPointerDown: (PointerDownEvent event) =>
            _swipeStartY = event.position.dy,
        onPointerUp: (PointerUpEvent event) {
          final double? start = _swipeStartY;
          _swipeStartY = null;
          if (start != null && event.position.dy - start > 40) {
            _collapseCard(near: near ? card.factId : null);
          }
        },
        onPointerCancel: (_) => _swipeStartY = null,
        // Wer den Text schiebt, wischt die Karte nicht weg.
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (_) {
            _swipeStartY = null;
            return false;
          },
          child: child,
        ),
      );
    }
    return Positioned(
      left: _cardSides.left,
      right: _cardRightInset(safeBottom),
      bottom: mapCardBottom(safeBottom),
      // Zurück schließt erst die Karte. Ohne das verließe es nach „Hinlaufen“
      // die App (P173).
      child: AnchorTarget(
        anchorId: DiscoveryAnchors.bottomCard,
        child: PopScope<Object?>(
          canPop: !widget.onlyWhenNeeded,
          onPopInvokedWithResult: (bool didPop, _) {
            if (!didPop) {
              _collapseCard(near: near ? card.factId : null);
            }
          },
          child: child,
        ),
      ),
    );
  }

  ({double left, double right}) get _cardSides {
    final Size screen = MediaQuery.sizeOf(context);
    return mapCardSides(
      screenWidth: screen.width,
      screenHeight: screen.height,
      inset: FactTeaserCard.horizontalInset,
    );
  }

  double _cardRightInset(double safeBottom) => MapTopChrome.cardRightInset(
    context,
    bottomOffset: mapCardBottom(safeBottom),
    inset: _cardSides.right,
  );

  /// Der Fakt, auf den unten Karte oder Pille zeigen, gesetzt von
  /// [_bottomCard] bei jedem Aufbau (P65).
  String? _cardTargetId;

  /// Der zuletzt gezeigte nächste Fakt. Er behält die Karte gegen kleine
  /// GPS-Schwankungen, siehe `next_fact.dart` (E-1017). Wie [_cardTargetId]
  /// beim Bauen gesetzt: derselbe Fix ergibt dieselbe Antwort noch einmal.
  String? _shownNextId;

  /// Der zuletzt an [factCardTargetProvider] gemeldete Wert.
  String? _publishedCardTargetId;

  /// Meldet das Ziel nach dem Bild, und nur bei einer Änderung.
  ///
  /// **Nach dem Bild**, weil ein Provider während eines Aufbaus nicht
  /// geschrieben werden darf; der Ring erscheint damit ein Bild nach der
  /// Karte. Gelesen wird im Rückruf der dann aktuelle Wert, nicht der beim
  /// Anmelden.
  void _publishCardTarget() {
    if (_cardTargetId == _publishedCardTargetId) {
      return;
    }
    _publishedCardTargetId = _cardTargetId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(factCardTargetProvider.notifier).show(_publishedCardTargetId);
      }
    });
  }

  /// Der zuletzt an [mapBottomCardProvider] gemeldete Wert.
  bool _publishedBottomCard = false;

  /// Meldet nach dem Bild, wie [_publishCardTarget].
  void _publishBottomCard({required bool isShown}) {
    if (isShown == _publishedBottomCard) {
      return;
    }
    _publishedBottomCard = isShown;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(mapBottomCardProvider.notifier)
            .show(isShown: _publishedBottomCard);
      }
    });
  }

  /// Die Geschichte des Tages unten statt der Fakten-Karte, oder `null`
  /// (P54, `screen-map.jsx:5926-5942`).
  ///
  /// Ob sie erscheint, steht in `showsDailyCard`, wie lange sie bleibt, in
  /// `keepsDailyCard`. Beobachtet wird die Einladung nur,
  /// wenn es ein Ziel zum Öffnen gibt; ändert sie sich (beantwortet,
  /// ausgeblendet, Schalter), baut diese Überlagerung neu, nicht die Karte.
  Widget? _dailyCard({
    required bool hasPick,
    required bool near,
    required double safeBottom,
  }) {
    final VoidCallback? open = widget.onOpenDaily;
    if (open == null) {
      return null;
    }
    final MapDailyInvite? invite = ref.watch(mapDailyInviteProvider);
    final LocationPhase phase = ref.watch(locationAccessProvider);
    final bool tapped = _teaser != null;
    final DevicePosition? fix = _fix;
    if (_dailyHeld) {
      final MapPosition? at = fix == null ? null : mapPositionOf(fix);
      final MapPosition? from = _dailyHeldFrom ??= at;
      _dailyHeld =
          // Die Frage nach dem Standort steht auf demselben Platz.
          !(at == null && phase == LocationPhase.primeCard) &&
          keepsDailyCard(
            invite,
            tapped: tapped,
            near: near,
            movedInMeters: at == null || from == null
                ? 0
                : from.distanceInMetersTo(at),
          );
    }
    if (invite == null ||
        !(_dailyHeld ||
            showsDailyCard(
              invite,
              tapped: tapped,
              near: near,
              hasPick: hasPick,
              searching: !_searchedLongEnough && _isSearchingNext(phase),
            ))) {
      return null;
    }
    if (!_dailyHeld && _routeIsCurrent && _mapTabVisible) {
      _dailyHeld = true;
      _dailyHeldFrom = fix == null ? null : mapPositionOf(fix);
    }
    return Positioned(
      left: _cardSides.left,
      right: _cardRightInset(safeBottom),
      bottom: mapCardBottom(safeBottom),
      child: AnchorTarget(
        anchorId: DiscoveryAnchors.bottomCard,
        child: MapDailyCard(
          invite: invite,
          onOpen: open,
          onHide: widget.onHideDailyToday,
        ),
      ),
    );
  }

  /// Ob noch offen ist, welcher Fakt der nächste ist: mit Ortung fehlen nur
  /// noch die Fakten, ohne sie kommt entweder noch eine oder es gibt keine.
  bool _isSearchingNext(LocationPhase phase) => _fix != null
      ? _latestOverlay == null
      : switch (phase) {
          LocationPhase.approximate ||
          LocationPhase.denied ||
          LocationPhase.serviceOff ||
          LocationPhase.later => false,
          LocationPhase.checking ||
          LocationPhase.primeCard ||
          LocationPhase.requesting ||
          LocationPhase.active => true,
        };

  /// Der nächste offene Fakt als Karte, `nearbyFact` (`sm:2477-2485`), oder
  /// `null` ohne Ortung, ohne Fakten oder ohne offenen Fakt.
  _FactTeaser? _nextCard(List<FactId> collected) {
    final DevicePosition? fix = _fix;
    final MapOverlay? overlay = _latestOverlay;
    if (fix == null || overlay == null) {
      return null;
    }
    final MapOverlayPoint? next = pickNextFact(
      user: mapPositionOf(fix),
      candidates: overlay.points,
      // Eine geschlossene gibt den Platz für die nächste in Reichweite frei.
      isOpen: (String factId) =>
          _isNextCandidate(factId, collected) && !_closedNear.contains(factId),
      shownId: _shownNextId,
    );
    _shownNextId = next?.id;
    if (next == null) {
      return null;
    }
    return _FactTeaser(
      factId: next.id,
      position: next.position,
      style: factBalloonCategoryOf(next.styleId) ?? unknownFactCategoryStyle,
    );
  }

  /// Die Pille wurde angetippt, `setNfbCollapsedPersist(false)` (`:5960`).
  void _expandNext() {
    _justExpandedTimer?.cancel();
    // Ohne `setState`: der Wert gilt erst beim nächsten Bild, und an einer
    // stehenden Karte ändert er nichts Sichtbares mehr.
    _justExpandedTimer = Timer(
      const Duration(milliseconds: 400),
      () => _justExpanded = false,
    );
    setState(() {
      _nextCollapsed = false;
      _justExpanded = true;
    });
  }

  /// Pfeil oder Wischen: Weg weg, Karte zu, eingeklappt (`:5986`, `:6000`).
  /// Die Kamera bleibt, wo sie ist, auch in der Übersicht, wie in der
  /// Quelle (`mapClearOverview` fasst `camMode` nicht an).
  ///
  /// [near] ist die Geschichte, wenn ihre Karte in Sammelweite geschlossen
  /// wird.
  void _collapseCard({String? near}) {
    _clearWay();
    if (near != null && widget.onlyWhenNeeded) {
      _closedNear.add(near);
    }
    final bool hasTour = ref.read(tourUnderwayProvider);
    setState(() {
      _teaser = null;
      // Auf einem Rundgang schließt jemand nur diese Karte. Danach soll der
      // nächste Fakt nicht eingeklappt sein.
      _nextCollapsed = _nextCollapsed || !hasTour;
    });
  }

  /// Die Lage der Karte, gerechnet mit der **jetzigen** Ortung (P27d).
  ///
  /// Nicht der Stand beim Tipp: die Quelle rechnet Entfernung und „nah“ mit
  /// jeder Ortung neu (`sm:5921-5925`), und mit dem Weg ist das keine
  /// Feinheit: wer der Linie folgt, kommt an, und die Karte muss dann
  /// „Einsammeln“ sagen. Dieselbe Regel wie beim Tipp,
  /// [decideFactTap], damit Karte und Tipp sich nie widersprechen.
  FactTapDecision _liveDecision(_FactTeaser teaser) {
    final DevicePosition? fix = _fix;
    return decideFactTap(
      user: fix == null ? null : mapPositionOf(fix),
      accuracyInMeters: fix?.accuracyInMeters,
      speedInMetersPerSecond: fix?.speedInMetersPerSecond,
      fact: teaser.position,
    );
  }

  /// Setzt die Karte zum Ballon aus Sprache und Entscheidung zusammen, P27b
  /// und P27d.
  ///
  /// Zeile und Handlung nach `screen-map.jsx:5947-5952`, `:5999-6003` und
  /// `mapCardCta` (`:4979-4983`):
  ///
  /// | Lage | Zeile | Handlung |
  /// |---|---|---|
  /// | fern oder ohne Ortung | Hook oder `map.teaser.fallback` | `320 m · Weg zeigen` |
  /// | fern, Weg aktiv | Hook oder `map.teaser.fallback` | `320 m · Weg ausblenden` |
  /// | fern, Übersicht aktiv | Hook oder `map.teaser.fallback` | `Zurück zu mir` |
  /// | nah, GPS genau genug | `map.teaser.here` | `Einsammeln` |
  /// | nah, GPS zu ungenau | `map.teaser.gpsTooInaccurate` | `Einsammeln` |
  /// | nah, schneller als 2 m/s (P36) | `map.tooFast` | `Einsammeln` |
  /// | fern, schon gesammelt (P101) | `map.teaser.collected` | wie oben |
  /// | nah, schon gesammelt (P101) | `map.teaser.collected` | `Fakt öffnen` |
  ///
  /// Ein schon gesammelter Fakt zeigt auch keine Münzen: es gibt keine mehr.
  ///
  /// **`map.teaser.here` kommt nur so vor:** ein Tipp in der Sammelzone mit
  /// gutem GPS sammelt sofort und öffnet diese Karte gar nicht, wer aber mit
  /// offener Karte ankommt, behält sie (`sm:4011`, „Karte unten bleibt auf
  /// dem Fakt“). Den Hook liefert die Datenbank (P28), siehe [_hookOf];
  /// solange die Pipeline keine schreibt (J8), steht fern der Rückfall.
  ///
  /// **Ohne Pfeil im Sammelradius** (`onCollapse={near ? null : …}`,
  /// `:6000`): nach dem Einklappen stünde ohnehin wieder die Karte da, denn
  /// ein Fakt im Sammelradius öffnet sie von selbst.
  Widget _teaserCard(_FactTeaser teaser, {required FactTapDecision decision}) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool wayActive = ref.watch(factWayProvider)?.factId == teaser.factId;
    final bool near = decision.collects || decision.isLocked;
    final bool collected = _isCollected(
      teaser.factId,
      ref.watch(collectedFactsProvider),
    );
    final double? distance = decision.distanceInMeters;
    final String? wayLength = wayActive && !near
        ? wayLengthText(ref.watch(wayRouteProvider), strings)
        : null;
    final String verb = strings.text(
      wayActive ? 'map.cta.hideWay' : 'tour.cta.showWay',
    );
    // P170: ein geschlossener Halt verrät nichts, auch nicht den Anreißer.
    final int? sealedStop = near
        ? null
        : ref.watch(sealedFactsProvider)[int.tryParse(teaser.factId)];
    final String cta = near
        ? strings.text(collected ? 'map.nfb.openFact' : 'map.nfb.collect')
        : teaser.inOverview
        // In der Übersicht ohne Entfernung (`mapCardCta`, `:4979-4983`).
        ? strings.text('map.cta.backToMe')
        : distance == null || wayLength != null
        ? verb
        : '${distanceText(distance, strings.language)} · $verb';
    // P117, E-336: `collect_fact` bucht nur mit einer frischen Messung, ohne
    // Netz gibt es also auch später keine Coins.
    final bool isGuest = ref.watch(progressionAccountProvider) == null;
    final bool offline =
        decision.collects &&
        !collected &&
        !isGuest &&
        !ref.watch(serverReachableProvider);
    return FactTeaserCard(
      key: _teaserCardKey,
      maxHeight: math.max(
        mapCardSmallestHeight,
        MediaQuery.sizeOf(context).height -
            wayTargetInViewTop -
            wayStripMinHeight -
            mapCardBottom(MediaQuery.paddingOf(context).bottom),
      ),
      style: teaser.style,
      categoryName: _categoryNameOf(teaser.factId, teaser.style, strings),
      // Gäste bekommen nie welche (E-721).
      coins: collected || offline || isGuest ? null : widget.coinAmount,
      coinsLabel: strings.text('fact.coinsLabel'),
      wholeLine: offline || sealedStop != null,
      lineSpoken: sealedStop == null
          ? null
          : strings.text(
              'walk.sealedSpoken',
              params: <String, String>{'n': '$sealedStop'},
            ),
      readLabel: sealedStop == null ? null : strings.text('walk.readAnyway'),
      onRead: sealedStop == null ? null : () => _readSealed(teaser.factId),
      line: sealedStop != null
          ? strings.text('walk.sealed')
          : collected
          ? strings.text('map.teaser.collected')
          : offline
          ? strings.text('collect.offlineHint')
          : decision.collects
          ? strings.text('map.teaser.here')
          : decision.gpsTooInaccurate
          ? strings.text('map.teaser.gpsTooInaccurate')
          // P36: die Tempo-Sperre beim Tipp, `sm:4882-4886`.
          : decision.tooFast
          ? strings.text('map.tooFast')
          : _hookOf(teaser.factId) ?? strings.text('map.teaser.fallback'),
      cta: cta,
      wayLength: wayLength,
      collapseLabel: strings.text(
        widget.onlyWhenNeeded ? 'common.close' : 'map.nfb.collapse',
      ),
      onOpen: () => _onTeaserAction(teaser),
      // Auf einem Rundgang liegt die Karte des nächsten Stopps darunter, da
      // muss diese sich immer schließen lassen.
      // Mit dem Blatt „Entdecken“ lässt sie sich auch dort schließen, sonst
      // käme niemand an ihm vorbei, der neben einer Geschichte steht (P173).
      onCollapse:
          near && !widget.onlyWhenNeeded && !ref.watch(tourUnderwayProvider)
          ? null
          : () => _collapseCard(near: near ? teaser.factId : null),
      closes: widget.onlyWhenNeeded,
      entrance: _justExpanded
          ? FactTeaserEntrance.expand
          : FactTeaserEntrance.fade,
    );
  }

  /// „Trotzdem lesen“ unter einem geschlossenen Halt.
  void _readSealed(String factId) {
    ref.read(readSealedFactProvider)(int.parse(factId));
    _onCardFactChange(null);
    setState(() => _teaser = null);
    widget.onOpenFact(factId);
  }

  /// Der Hook zu [factId] **nur** in der Sprache der App, oder `null` (P28).
  ///
  /// **Bewusst anders als die PWA.** `factField(pick, 'hook', lang)`
  /// (`screen-map.jsx:5947`) fällt von `_i18n[lang].hook` auf die flache,
  /// deutsche Spalte zurück (`storage.jsx:326-329`); wer Englisch eingestellt
  /// hat, läse also einen deutschen Anreißer. Hier gibt es keinen Rückfall in
  /// eine andere Sprache: `CLAUDE.md` sagt „English-speaking users see
  /// English“, und `map.teaser.fallback` gibt es in beiden Sprachen. Ohne
  /// Hook in der App-Sprache steht also der feste Satz. Anders als beim
  /// Titel, der ohne Übersetzung deutsch bleiben muss, weil es keinen Ersatz
  /// gibt.
  ///
  /// Quelle ist `_i18n[Sprache].hook`; die flachen Spalten tragen die
  /// Standardsprache, also zählen sie nur, wenn die App in
  /// [AppLanguage.fallback] läuft. Nur Leerraum gilt als kein Hook, wie
  /// `hook.trim()` in der Quelle.
  ///
  /// `null` auch dann, wenn der Fakt nicht in [allFactsProvider] steht:
  /// Überlagerung und Faktenliste sind zwei Provider, und der feste Satz ist
  /// dann die ehrliche Zeile.
  String? _hookOf(String factId) {
    final AppLanguage language = ref.watch(appLanguageProvider);
    final Fact? fact = _factOf(factId);
    if (fact == null) {
      return null;
    }
    final String? hook =
        _nonBlank(fact.translations[language.code]?.hook) ??
        (language == AppLanguage.fallback
            ? _nonBlank(fact.content.hook)
            : null);
    return hook?.trim();
  }

  Fact? _factOf(String factId) {
    final int? numeric = int.tryParse(factId);
    final List<Fact> facts =
        ref.watch(allFactsProvider).value ?? const <Fact>[];
    for (final Fact fact in facts) {
      if (fact.id.value == numeric) {
        return fact;
      }
    }
    return null;
  }

  /// Was ein Vorleser zu den nahen Ballons sagt: Kategorie, Entfernung, ob
  /// gesammelt, und den Satz, der auch auf der Karte zum Ballon steht (E-616).
  ///
  /// Während einer Jagd ohne diesen Satz, er verriete das Ziel.
  Map<String, String> _balloonLabels() {
    final AppStrings strings = ref.watch(appStringsProvider);
    final List<FactId> collected = ref.watch(collectedFactsProvider);
    final bool hunting = ref.watch(huntRunningProvider);
    // P170: statt des Anreißers die Nummer und dass er sich vor Ort öffnet.
    final Map<int, int> sealed = ref.watch(sealedFactsProvider);
    String? sentenceOf(String factId) => switch (sealed[int.tryParse(factId)]) {
      final int number => strings.text(
        'walk.sealedSpoken',
        params: <String, String>{'n': '$number'},
      ),
      null => _hookOf(factId),
    };
    return <String, String>{
      for (final FactProximityPoint point
          in ref.watch(factProximityProvider).points)
        point.id: <String>[
          strings.text(
            'map.balloon.label',
            params: <String, String>{
              'category': _categoryNameOf(point.id, point.style, strings),
              'distance': distanceText(
                point.distanceInMeters,
                strings.language,
              ),
              'state': strings.text(
                _isCollected(point.id, collected)
                    ? 'map.balloon.collected'
                    : 'map.balloon.open',
              ),
            },
          ),
          if (!hunting) ?sentenceOf(point.id),
        ].join('. '),
    };
  }

  /// Der Name der Kategorie in der Kopfzeile der Karte (`:5945`), bei einer
  /// unbekannten Kategorie der vom Server.
  String _categoryNameOf(
    String factId,
    FactCategoryStyle style,
    AppStrings strings,
  ) {
    final Fact? fact = _factOf(factId);
    final String? label = fact == null
        ? null
        : unlistedCategoryLabel(
            fact,
            languageCode: strings.language.code,
            fallbackLanguageCode: AppLanguage.fallback.code,
          );
    return label ?? strings.text(FactCategory.ofId(style.key).nameKey);
  }

  static String? _nonBlank(String? value) =>
      value == null || value.trim().isEmpty ? null : value;

  /// Ein Tipp auf die Karte zum Ballon: die Handlung (`onOpen`, `:6004`),
  /// und fern `mapToggleOverview` (`:4984-4988`).
  void _onTeaserAction(_FactTeaser teaser) {
    if (_collecting) {
      return;
    }
    final FactTapDecision decision = _liveDecision(teaser);
    if (decision.collects || decision.isLocked) {
      // „Einsammeln“, oder „Fakt öffnen“ an einem gesammelten. **Die Regel
      // wird mit der jetzigen Ortung neu gefragt**, statt blind zu sammeln oder
      // gar nichts zu tun: ist die
      // Ortung weiter ungenauer als 30 m, sammelt nichts, und die Karte bleibt
      // stehen, denn `collect_fact` lehnte genau diese Messung ab, und ein
      // Münzflug ohne Gutschrift wäre ein Versprechen, das der Server bricht
      // (E2). Ist sie genau genug, sammelt der Tipp wie jeder andere in der
      // Sammelzone, mit derselben Buchung.
      _handleTap(
        factId: teaser.factId,
        factPosition: teaser.position,
        style: teaser.style,
      );
      return;
    }
    if (teaser.inOverview) {
      // „Kamera zurück, Weg bleibt“ (`:4985`).
      _leaveOverview(teaser);
      return;
    }
    if (ref.read(factWayProvider)?.factId == teaser.factId) {
      // „Weg ausblenden“ (`:4986`): Weg weg und Karte zu.
      _clearWay();
      setState(() => _teaser = null);
      return;
    }
    _startWay(teaser);
  }

  /// „Weg zeigen“, `mapStartOverview` (`screen-map.jsx:4752-4785`).
  ///
  /// **Der Weg entsteht immer, die Übersicht nur über 250 m.** Hinge beides
  /// zusammen, täte der Tipp bis 250 m sichtbar nichts. In der Quelle ist der
  /// nahe Fall gerade der, für den die Linie da ist: „die
  /// Punkte führen hin, der Blick bleibt“ (`:4774-4776`).
  ///
  /// Auch **ohne Ortung** entsteht der Weg, wie `overviewTargetRef` in der
  /// Quelle: Zielpin sofort, die Linie mit dem ersten Fix
  /// (`mapDrawWayLine` kehrt ohne Position zurück, `:2629`).
  ///
  /// **Der Weg hält die Karte fest** (`setTeaserFactIdRef`,
  /// `:4763-4764`): kam sie als „Nächster Fakt“, bleibt sie auf diesem
  /// Fakt, auch wenn mit dem Gehen ein anderer näher rückt.
  ///
  /// **Und die Kamera fährt nur, wenn das Ziel nicht frei im Bild steht**
  /// (`:4766-4772`). Die
  /// Projektion ist hier ein Umlauf über den Plattformkanal, die Fahrt kommt
  /// also einen Augenblick nach dem Tipp; die Quelle rechnet synchron.
  void _startWay(_FactTeaser teaser) {
    ref
        .read(factWayProvider.notifier)
        .show(
          FactWay(
            factId: teaser.factId,
            target: teaser.position,
            style: teaser.style,
          ),
        );
    if (_teaser?.factId != teaser.factId) {
      setState(() => _teaser = teaser);
    }
    final DevicePosition? fix = _fix;
    if (fix == null) {
      // Ohne Ortung gibt es kein Rechteck aus Nutzer und Ziel. Die Quelle
      // fährt dann allein auf das Ziel, aber nur, wenn es nicht im Bild
      // steht. Ohne Ortung öffnet nur ein Tipp die Karte (`if (!tf &&
      // !userPos) return null`, `:5944`), und ein angetippter Ballon steht
      // im Bild.
      return;
    }
    final MapPosition user = mapPositionOf(fix);
    // Bis 250 m bleibt die Kamera (`:4774-4776`), außer das Ziel steckt hinter
    // der Karte oder neben dem Bild. Die Quelle lässt es dort (P121, E-504).
    final bool isFar = wayOverviewMovesCameraAt(
      user.distanceInMetersTo(teaser.position),
    );
    if (_host.camera == null || _host.viewport == null) {
      // Vor dem ersten Bild der Karte gibt es nichts einzupassen.
      return;
    }
    // Erst nach dem nächsten Bild: mit dem Weg kommt die Zeile mit seiner Länge
    // dazu, und gerechnet wird mit der Karte, wie sie dann dasteht (E-547).
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) {
          _frameWay(teaser, user: user, isFar: isFar);
        }
      })
      ..ensureVisualUpdate();
  }

  /// Die Karte zum Ballon, um sie zu messen.
  final GlobalKey _teaserCardKey = GlobalKey();

  /// Wie viel die Karte zum Ballon unten verdeckt, von der Unterkante bis zu
  /// ihrer Oberkante (E-547).
  double _coveredBelow() {
    final RenderObject? card = _teaserCardKey.currentContext
        ?.findRenderObject();
    final RenderObject? area = context.findRenderObject();
    if (card is! RenderBox || area is! RenderBox || !card.hasSize) {
      return 0;
    }
    return area.size.height -
        card.localToGlobal(Offset.zero, ancestor: area).dy;
  }

  /// Fährt in die Übersicht, wenn das Ziel nicht frei im Bild steht.
  void _frameWay(
    _FactTeaser teaser, {
    required MapPosition user,
    required bool isFar,
  }) {
    reportDetached(
      _host.projectToScreen(<MapPosition>[teaser.position]).then((
        List<MapScreenPoint?> located,
      ) {
        if (!mounted) {
          return;
        }
        // Inzwischen ausgeblendet, eingeklappt oder ein anderer Fakt: dann
        // gehört die Fahrt zu nichts mehr.
        final _FactTeaser? current = _teaser;
        if (current == null ||
            current.factId != teaser.factId ||
            ref.read(factWayProvider)?.factId != teaser.factId) {
          return;
        }
        final MapCameraView? camera = _host.camera;
        final MapViewport? viewport = _host.viewport;
        if (camera == null || viewport == null) {
          return;
        }
        final double coveredBelow = _coveredBelow();
        final MapScreenPoint? at = located.isEmpty ? null : located.first;
        // Keine Antwort oder ein gespiegelter Punkt zählt als „nicht im
        // Bild“, wie der `catch` der Quelle `onScreen` auf `false` lässt.
        // Nah am Ziel bleibt der Blick ohne Antwort stehen.
        if (at == null && !isFar) {
          return;
        }
        if (at != null && at.isInFrontOfCamera) {
          // Gerätepixel in Stilpixel, Begründung an
          // `FactBalloonOverlay._balloonAt`.
          final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
          if (wayTargetFreeInView(
            x: at.xInScreenPixels / pixelRatio,
            y: at.yInScreenPixels / pixelRatio,
            viewport: viewport,
            coveredBelow: coveredBelow,
          )) {
            return;
          }
        }
        // Vor der Absicht gelesen: der Host stellt die Kamera beim Ausführen
        // frei, danach folgte sie nie.
        final bool wasFollowing = _host.followsUser;
        _host.submitIntent(
          wayOverviewIntent(
            user: user,
            target: teaser.position,
            viewport: viewport,
            currentPitch: camera.pitch,
            currentBearing: camera.bearing,
            coveredBelow: coveredBelow,
          ),
        );
        setState(() {
          _teaser = current.withOverview(
            inOverview: true,
            // Nur aus dem Folgen gemerkt (`if (camModeRef.current ===
            // 'follow')`, `:4778`): wer vorher selbst verschoben hat, kehrt
            // auf den Heimatzoom zurück.
            zoomBeforeOverview: wasFollowing ? camera.zoom : null,
          );
        });
      }),
      origin: 'discovery.way.projection',
    );
  }

  /// „Zurück zu mir“ aus der Übersicht, `recenter` (`:4717-4734`). Der Weg
  /// bleibt.
  void _leaveOverview(_FactTeaser teaser) {
    _recenter(teaser);
    setState(() {
      _teaser = teaser.withOverview(inOverview: false);
    });
  }

  /// Gibt `recenter` als Absicht ab, mit dem Zoom von vor der Übersicht.
  void _recenter(_FactTeaser teaser) {
    final DevicePosition? fix = _fix;
    final MapCameraView? camera = _host.camera;
    if (fix != null && camera != null) {
      _host.submitIntent(
        recenterIntent(
          target: mapPositionOf(fix),
          currentZoom: camera.zoom,
          zoomBeforeOverview: teaser.zoomBeforeOverview,
        ),
      );
    }
  }

  /// Löscht den Weg, `mapClearOverview` (`:2676-2689`). Die Linie geht über
  /// den Hörer in `initState` mit, der Zielpin über seinen eigenen.
  void _clearWay() => ref.read(factWayProvider.notifier).clear();

  /// Der GPS-Takt des Wegs, `screen-map.jsx:4008-4017`.
  ///
  /// Im Sammelradius des Ziels: Weg weg, und aus der Übersicht zurück zu
  /// dir. Die Karte bleibt auf dem Fakt und sagt jetzt „Einsammeln“, weil
  /// [_teaserCard] mit derselben Ortung rechnet. Sonst: Linie neu ab hier.
  ///
  /// **Der Radius ist der des Sammelns, mit demselben `<`**
  /// ([factTapCollectsAt]), nicht das `<=` der Quelle. Bei genau 50,0 m
  /// sagte die Karte sonst „Einsammeln“ ohne Weg, und ein Tipp darauf zeigte
  /// wieder „Weg zeigen“; der Fall ist über Koordinaten ohnehin kaum zu
  /// treffen (E-67).
  void _onFixForWay() {
    final FactWay? way = ref.read(factWayProvider);
    final DevicePosition? fix = _fix;
    if (way == null || fix == null) {
      return;
    }
    final MapPosition user = mapPositionOf(fix);
    if (!factTapCollectsAt(user.distanceInMetersTo(way.target))) {
      _followWay(way);
      _syncRouteLine();
      return;
    }
    _clearWay();
    final _FactTeaser? teaser = _teaser;
    if (teaser != null && teaser.inOverview) {
      _leaveOverview(teaser);
    }
  }

  /// Sagt dem Fußweg, wo der Nutzer steht (P41). Wann daraus eine Anfrage
  /// wird, entscheidet `way_route.dart`; bei verdeckter Karte nie.
  void _followWay(FactWay way) {
    final DevicePosition? fix = _fix;
    if (fix != null) {
      ref
          .read(wayRouteProvider.notifier)
          .follow(
            user: mapPositionOf(fix),
            target: way.target,
            mayAsk: _mapTabVisible && _routeIsCurrent,
          );
    }
  }

  /// Zieht die Linie beim Host nach, solange es einen Weg und eine Ortung
  /// gibt: den Fußweg, wenn einer da ist (P41), sonst die Luftlinie.
  ///
  /// Mit Ortung und ohne Weg ist die Linie weg; mit Weg und ohne Ortung
  /// bleibt sie, wo sie ist, bis zum ersten Fix.
  void _syncRouteLine() {
    final FactWay? way = ref.read(factWayProvider);
    if (way == null) {
      if (_shownLine != null) {
        _host.removeRouteLine(factWayLineId);
        _shownLine = null;
      }
      return;
    }
    final DevicePosition? fix = _fix;
    if (fix == null) {
      return;
    }
    final WayRoute route = ref.read(wayRouteProvider);
    final MapRouteLine line = MapRouteLine(
      id: factWayLineId,
      path: route.kind == WayRouteKind.onFoot
          ? route.path
          : <MapPosition>[mapPositionOf(fix), way.target],
    );
    if (line != _shownLine) {
      _host.setRouteLine(line);
      _shownLine = line;
    }
  }

  /// Die Karte hat sich bewegt (P27d).
  ///
  /// **Folgt die Kamera wieder, ist die Übersicht vorbei**, egal wer sie
  /// zurückgeholt hat: der Kompass, die Stadt-Pille oder diese Karte. In der
  /// Quelle hängt „Zurück zu mir“ an `camMode === 'overview'`
  /// (`mapInOverview`, `:4977`), und `recenter` setzt `camMode` auf
  /// `follow`. Hier sagt das der Host mit `followsUser`, den die
  /// Übersicht-Absicht auf `false` stellt; ein eigener Rückweg je Knopf wäre
  /// eine zweite Wahrheit.
  void _onCameraChange(MapCameraView view) {
    _deliverPendingFlight();
    final _FactTeaser? teaser = _teaser;
    if (teaser == null || !teaser.inOverview || !_host.followsUser) {
      return;
    }
    setState(() => _teaser = teaser.withOverview(inOverview: false));
  }

  /// Der Nutzer hat die Karte freigeschoben, `dragstart` in
  /// `screen-map.jsx:2948-2952` (P27e).
  ///
  /// Weg weg und aus der Übersicht heraus, **ohne Kamerafahrt**: „Karte
  /// bleibt, wo du sie hingeschoben hast (auch aus der Übersicht heraus)“
  /// (`:2947`). **Die Karte zum Ballon bleibt**, `mapClearOverview` fasst
  /// `teaserFactId` nicht an; sie bietet danach wieder „Weg zeigen“ an.
  ///
  /// Wann das kommt, entscheidet der Host (`MapHost.cameraFreedByUser`):
  /// aus dem Folgen und aus der Übersicht ja, auf einer schon
  /// freigeschobenen Kamera nicht, wie die Sperre `camMode === 'free'` der
  /// Quelle. Ein Weg, der auf freigeschobener Kamera bis 250 m angelegt
  /// wurde, übersteht deshalb ein weiteres Schieben, wie dort.
  void _onUserPan() {
    if (ref.read(factWayProvider) != null) {
      _clearWay();
    }
    final _FactTeaser? teaser = _teaser;
    if (teaser != null && teaser.inOverview) {
      setState(() => _teaser = teaser.withOverview(inOverview: false));
    }
  }

  /// Der Flugwunsch, für den es noch keine Karte gibt.
  MapFlightRequest? _pendingFlight;

  /// Der Fakt eines Flugs, dessen Punkt noch fehlt, und was in dem Moment
  /// unten stand. Steht inzwischen etwas anderes da, verfällt er.
  ({String factId, _FactTeaser? before})? _awaitedCard;

  /// Gibt den wartenden Flug ab, sobald die Karte steht. Der Host verwirft
  /// jede Absicht davor (`MapHost.submitIntent`), deshalb hält das Feature
  /// ihn selbst zurück, wie den Sky-Fall (`map_page.dart`).
  void _deliverPendingFlight() {
    final MapFlightRequest? request = _pendingFlight;
    if (request == null || _host.camera == null) {
      return;
    }
    _dropFlight();
    _onFlightRequest(request);
  }

  void _dropFlight() {
    final MapFlightRequest? request = _pendingFlight;
    _awaitedCard = null;
    if (request != null) {
      _pendingFlight = null;
      ref.read(mapFlightRequestProvider.notifier).done(request);
    }
  }

  /// Die Karte unten zum Fakt eines Flugs, sobald sein Punkt da ist.
  void _showAwaitedCard() {
    final ({String factId, _FactTeaser? before})? awaited = _awaitedCard;
    if (awaited == null) {
      return;
    }
    if (!identical(_teaser, awaited.before)) {
      _awaitedCard = null;
      return;
    }
    final MapOverlayPoint? point = _latestOverlay?.points
        .where((MapOverlayPoint point) => point.id == awaited.factId)
        .firstOrNull;
    if (point == null) {
      return;
    }
    _awaitedCard = null;
    setState(() {
      _teaser = _FactTeaser(
        factId: point.id,
        position: point.position,
        style: factBalloonCategoryOf(point.styleId) ?? unknownFactCategoryStyle,
      );
    });
  }

  /// Ein Flug in eine Stadt (`mapFlyToCity`, `screen-map.jsx:4706-4714`) oder
  /// zu einem Fakt (`fact-focus`, `:4193-4211`).
  ///
  /// Beide rufen zuerst `mapClearOverview`: Weg weg, Übersicht verlassen, und
  /// zwar ohne Rückfahrt zum Nutzer, genau wie beim Verschieben. Der Flug
  /// selbst ist die einzige Kamerafahrt.
  void _onFlightRequest(MapFlightRequest request) {
    _onUserPan();
    switch (request) {
      case MapFlightToPlace():
        _host.submitIntent(cityFlightIntent(request.position));
      case MapFlightToFact():
        // Ohne Punkt fliegt die Karte trotzdem, die Karte unten folgt.
        _awaitedCard = (factId: request.factId, before: _teaser);
        _showAwaitedCard();
        _host.submitIntent(factFlightIntent(request.position));
    }
  }

  /// Entdecken und Rundgang wurden gewechselt, `useEffect(..., [mode])` in
  /// `screen-map.jsx:4476-4483` (P27e).
  ///
  /// **Nur aus der Übersicht**: „eine offene Übersicht gehört nicht mehr
  /// dazu“. Ein Weg ohne Übersicht bleibt stehen, wie in der Quelle.
  ///
  /// Die Quelle setzt dort nur `camMode` auf `follow` und das Padding
  /// zurück, die Kamera holt erst der nächste GPS-Takt, und zwar auf dem
  /// Zoom der Übersicht. Hier ist es [_leaveOverview], also `recenter` mit
  /// dem Zoom von vorher, derselbe Rückweg wie bei Ankunft und anderem
  /// Ballon; ein Folgen ohne Fahrt gibt der Host nicht her.
  void _onModeChange() {
    final _FactTeaser? teaser = _teaser;
    if (teaser == null || !teaser.inOverview) {
      return;
    }
    _clearWay();
    _leaveOverview(teaser);
  }
}

/// Was die Zahl zum gezeigten Weg bedeutet (P41), `null` ohne Fußwege.
String? wayLengthText(WayRoute route, AppStrings strings) {
  final double? meters = route.meters;
  return meters == null
      ? null
      : strings.text(
          route.kind == WayRouteKind.onFoot
              ? 'map.way.onFoot'
              : 'map.way.beeline',
          params: <String, String>{
            'distance': distanceText(meters, strings.language),
          },
        );
}

/// Der laufende Münzflug: welcher Fakt, und wo auf dem Bildschirm.
class _FactBurst {
  const _FactBurst({
    required this.factId,
    required this.origin,
    required this.withoutCoins,
    required this.style,
    required this.mapScale,
  });

  final String factId;
  final Offset origin;

  /// Farbe und Zeichen des Ballons, der sich dreht.
  final FactCategoryStyle style;

  /// Die Größe der Ballons beim Zoom im Moment des Sammelns.
  final double mapScale;

  /// Ob ohne Netz gesammelt wurde; dann fliegen keine Münzen.
  final bool withoutCoins;
}

/// Die stehende Karte zum Ballon.
///
/// **Ohne Entfernung und ohne „zu ungenau“**: beides rechnet
/// [_FactCollectOverlayState._liveDecision] mit jeder Ortung neu.
class _FactTeaser {
  const _FactTeaser({
    required this.factId,
    required this.position,
    required this.style,
    this.inOverview = false,
    this.zoomBeforeOverview,
    this.isForTour = false,
  });

  final String factId;

  /// Die Koordinate des Fakts aus der Überlagerung, das Ziel von „Weg
  /// zeigen“.
  final MapPosition position;

  final FactCategoryStyle style;

  /// Ob „Weg zeigen“ die Kamera in die Übersicht gefahren hat, `camMode ===
  /// 'overview'`. Dann heißt die Handlung „Zurück zu mir“.
  final bool inOverview;

  /// Der Zoom vor der Übersicht, `zoomBeforeOverviewRef` (`:4778`).
  final double? zoomBeforeOverview;

  /// Ob die Karte des Rundgangs um diesen Weg gebeten hat. Dann bleibt sie
  /// unten stehen, und die zum Ballon kommt nicht dazu (N12).
  final bool isForTour;

  _FactTeaser withOverview({
    required bool inOverview,
    double? zoomBeforeOverview,
  }) => _FactTeaser(
    factId: factId,
    position: position,
    style: style,
    inOverview: inOverview,
    zoomBeforeOverview: inOverview ? zoomBeforeOverview : null,
    isForTour: isForTour,
  );
}

/// Lässt einen Tipp zu [layer] durch, wenn dort etwas liegt (P121, E-519).
///
/// Am eigenen Ort steht die Figur genau vor dem Ballon, wie in der Quelle. Der
/// Tipp gilt dann der Geschichte und nicht der Figur.
class _YieldsTapsTo extends SingleChildRenderObjectWidget {
  const _YieldsTapsTo({required this.layer, required super.child});

  final GlobalKey layer;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderYieldsTapsTo(layer);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderYieldsTapsTo renderObject,
  ) => renderObject.layerKey = layer;
}

class _RenderYieldsTapsTo extends RenderProxyBox {
  _RenderYieldsTapsTo(this.layerKey);

  GlobalKey layerKey;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final RenderObject? below = layerKey.currentContext?.findRenderObject();
    if (below is RenderBox &&
        below.hasSize &&
        below.hitTest(
          BoxHitTestResult(),
          position: below.globalToLocal(localToGlobal(position)),
        )) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}
