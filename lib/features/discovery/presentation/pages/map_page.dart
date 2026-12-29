import 'dart:async';

import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/diagnostics/diagnostics_providers.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/discovery/application/map_orientation_providers.dart';
import 'package:fact_app/features/discovery/domain/map_orientation.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/discovery_balloon_anchor.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_images.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_booking.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_group_expand.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/features/discovery/presentation/location_status_layer.dart';
import 'package:fact_app/features/discovery/presentation/map_atmosphere.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/map_city_orbs.dart';
import 'package:fact_app/features/discovery/presentation/map_credit.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_circle.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/map_walk_trail.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_beacon_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_card_target_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_overlay_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/user_marker_cues.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/bearing_smoothing.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/orientation/device_heading.dart';
import 'package:fact_app/services/orientation/orientation_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Karten-Bildschirm (`02_Frontend/app/screen-map.jsx`).
///
/// Unter dem Top-Chrome liegt die echte Karte mit den Fakten darauf. Sie
/// gehört dem Host unter `lib/map/`.
/// Dieses Feature steuert weder Kamera noch Layer, es gibt über `map/domain/`
/// Absichten ab und legt Überlagerungen auf.
///
/// ## Was dieser Bildschirm mit den Fakten tut, und was nicht
///
/// Er ist auch hier Kurier. Geladen werden sie von
/// `notifiers/fact_overlay_providers.dart`, übersetzt von `fact_overlay.dart`,
/// gezeichnet von `fact_balloon_images.dart`. Hier stehen nur die drei Dinge,
/// die ein Widget beitragen muss: **wann** die Bilder entstehen (dafür braucht
/// es das Bildverhältnis des Bildschirms), **dass** die fertige Überlagerung
/// den Weg zum Host findet, und **in welcher Reihenfolge** beides geschieht.
///
/// ## Die Reihenfolge ist eine Zusage, kein Zufall
///
/// `MapHost.registerOverlayImages` verlangt ausdrücklich, vor `setOverlay`
/// gerufen zu werden, und der Grund ist eine Meldung: der Host meldet jede
/// Stil-Kennung, für die kein Bild registriert ist, als
/// `map.overlay.unknown_style`. Die Bilder entstehen asynchron in
/// [_ensureBalloonImages], die Überlagerung kommt unabhängig davon aus dem
/// Netz. Kämen die Fakten zuerst, feuerte die Meldung mit allen zwölf
/// Kategorien auf einmal, und ein „doch alles da" gibt es hinterher nicht.
/// Damit wäre der einzige Schutz gegen eine wirklich vertippte Kennung ein
/// Fehlalarm bei jedem Start.
///
/// Gesichert wird das **hier** und nicht im Host, weil hier die Reihenfolge
/// entsteht. Der Host könnte stattdessen erst beim Einklinken prüfen, das
/// verschiebt das Problem nur: auch dann können Bilder danach eintreffen, und
/// die Meldung hätte wieder einen Zeitpunkt, den niemand kontrolliert. Der
/// Bildschirm dagegen weiß genau, wann er fertig ist. Die Überlagerung wartet
/// deshalb in [_latestOverlay], bis die Bilder angemeldet sind, siehe
/// [_deliverOverlay]. Dass dabei nichts verloren geht, ist derselbe Gedanke wie
/// beim Sky-Fall eine Zeile weiter unten.
///
/// **Was beim Antippen eines einzelnen Ballons passiert, steht bewusst nicht
/// hier.** Es steht in `fact_collect_overlay.dart`; dieser
/// Bildschirm setzt das Widget nur ein und liefert die drei Dinge, die die
/// Komposition angehen: die angezeigte Münzzahl, wohin der Sammel-Rückruf
/// geht und wie das Fakt-Blatt geöffnet wird. **Der Tipp auf eine Gruppe
/// dagegen hat einen Empfänger hier**, [_onGroupTap]:
/// er fährt die Kamera auf ein Rechteck, das die eigenen, genäherten
/// Gruppenmitglieder umschließt.
///
/// ## Die nahen Fakten liegen nicht nativ
///
/// `FactBalloonOverlay` zeichnet die Handvoll Fakten innerhalb von 150 Metern
/// als Flutter-Widgets über der Karte, mit Größe, Glühen und Drehung. Dieser
/// Bildschirm trägt davon genau ein Stück: er **nimmt sie aus der nativen
/// Punktliste heraus**, solange sie leben, siehe [_animatedIds]. Ohne das
/// stünde jeder nahe Ballon doppelt da, einmal lebend und einmal als stehendes
/// Bild darunter.
///
/// ## Warum die Karte hereingereicht wird und nicht hier entsteht
///
/// [mapSurface] kommt von außen, obwohl es hier bequemer wäre, das Widget
/// selbst zu bauen. **Regel 18 des Prüfskripts lässt das nicht zu**, und zwar
/// gemessen und nicht vermutet: ein Import von
/// `package:fact_app/map/presentation/...` aus einem Feature bricht den
/// Architektur-Check mit Exit-Code 1 ab. Das ist genau die Grenze, die die
/// Kamerahoheit des Hosts absichert.
///
/// Der Ausweg ist derselbe wie bei der Audio-Präferenz auf dem
/// Startbildschirm: ein Kompositions-Adapter auf App-Ebene (Regel 10 der
/// `dependency-rules.md`). `MapRoute.build` in `lib/app/routing/app_routes.dart`
/// setzt die Kartenfläche ein, und `discovery` erfährt nicht, woraus sie
/// besteht. Von `maplibre_gl` steht in diesem Verzeichnis deshalb kein
/// einziger Import, was Regel 20 zusätzlich absichert. Erlaubt und vorgesehen
/// ist dagegen der Weg über `map/application/`: [mapHostProvider] ist auf den
/// Vertrag `MapHost` typisiert und hat kein `attach`.
///
/// ## Der Bildschirm ist der Kurier, nicht der Fahrer
///
/// Fünf Fragen kann nur ein Widget beantworten, und deshalb hängt dieser
/// Bildschirm an einem `State` statt an einem Notifier:
///
/// 1. **Lebt die Karte schon?** Der Host verwirft jede Absicht, die vor der
///    Karte eintrifft, und meldet sie als `map.host.intent_dropped`. Der erste
///    GPS-Fix kann früher kommen, und dann gäbe es die Eröffnungsanimation nie.
///    Also wird sie aufgehoben und nachgeholt, siehe [_deliverPendingSkyFall].
/// 2. **Ist der eigene Tab-Zweig sichtbar?** Siehe [_branchIsActive].
/// 3. **Wo steht die Kamera gerade?** Das Neuzentrieren rechnet mit
///    `max(aktueller Zoom, 15)` (`screen-map.jsx:2985`).
/// 4. **Wohin blickt die Karte?** Die Kompassnadel dreht gegen die
///    Kartenblickrichtung (`:1792`), und die ändert sich, während dieser
///    Bildschirm längst steht.
/// 5. **Wie fein löst der Bildschirm auf?** Die Ballonbilder entstehen zur
///    Laufzeit, und ein Bild für ein 3x-Gerät muss dreifach aufgelöst sein.
///    `MediaQuery` gibt es nur mit einem `BuildContext`.
///
/// ## Woher die Werte im Top-Chrome kommen
///
/// Münzen, Level und Fortschritt kommen vom Server (P09), über
/// `knownProgressProvider` und `knownLevelProvider`. Die Stadt-Pille zeigt
/// `currentCityProvider` (P11), also die Stadt an der Kartenmitte, und
/// „Unterwegs“, wenn dort keine ist. Ein Tipp auf sie öffnet das
/// Städte-Blatt (P42), siehe [MapPage.onShowCities].
class MapPage extends ConsumerStatefulWidget {
  /// Erzeugt den Karten-Bildschirm mit der Kartenfläche [mapSurface].
  const MapPage({
    required this.mapSurface,
    this.userMarker,
    this.huntOverlay,
    this.tourPin,
    this.tourOverlay,
    this.discoverSheet,
    this.ownStories,
    this.storyPrompt,
    this.nudge,
    this.onShowLevelPath,
    this.onOpenKiosk,
    this.onCreateAccount,
    this.onShowCities,
    this.onOpenDaily,
    this.onOpenFact,
    this.onHideDailyToday,
    this.isPlanning = false,
    this.now,
    this.buildBalloonImages = buildFactBalloonImages,
    super.key,
  });

  /// Die Kartenfläche, die unter dem Top-Chrome liegt.
  ///
  /// Verpflichtend und nicht `null`-fähig: ein Standard wäre eine leere Fläche,
  /// und eine Karte, die aus Versehen fehlt, sähe dann genauso aus wie eine,
  /// die noch lädt.
  final Widget mapSurface;

  /// Der eigene Standort als Figur, Schritt 18.
  ///
  /// **Nullbar wie [huntOverlay] und aus demselben Grund**: ein Standard
  /// dafür wäre ein `UserMarkerOverlay`, und dieses Feature darf es nicht
  /// sehen. Wer den Bildschirm ohne Marker aufbaut, bekommt eine Karte ohne
  /// Figur und keinen Fehler.
  ///
  /// **Ein Bauplan und kein fertiges Widget (P30).** Die Figur braucht
  /// Blickrichtung, Jubel und Tipp von diesem Bildschirm, siehe
  /// `user_marker_cues.dart`; der Adapter in `app_routes.dart` setzt sie ein.
  final UserMarkerBuilder? userMarker;

  /// Die Jagd-Pille der laufenden Solo-Jagd, `HuntPill` in
  /// `screen-map.jsx:1011-1135`, Schritt 37.
  ///
  /// **Nullbar, und das ist der Gegensatz zu [mapSurface] und aus demselben
  /// Grund bewusst.** [mapSurface] ist verpflichtend, weil ein Standard dafür
  /// eine leere Fläche wäre und eine fehlende Karte optisch nicht von einer
  /// ladenden zu unterscheiden ist. Für das Jagd-Overlay gilt das Gegenteil:
  /// **kein** Overlay ist der weit überwiegende Normalzustand dieses
  /// Bildschirms, denn die allermeiste Zeit läuft gar keine Jagd. `HuntPill`
  /// zeigt sich in diesem Fall selbst nicht (siehe seinen Kopfkommentar), ein
  /// `null` hier ist also keine Notlösung, sondern deckt sich mit dem, was das
  /// Widget ohnehin täte. Ein Pflichtparameter zwänge jeden Aufrufer ohne
  /// laufende Jagd, trotzdem ein Widget zu bauen (und via `challenges`
  /// aufzulösen), nur um es sofort nichts zeichnen zu lassen.
  final Widget? huntOverlay;

  /// Die Karte, auf der man den Start eines Rundgangs mit der Nadel wählt
  /// (P133). Unter dem Umschalter, sonst käme man von dort nicht zurück.
  final Widget? tourPin;

  /// Der Rundgang über der Karte (P125), aus demselben Grund hereingereicht wie
  /// [huntOverlay]. Er liegt zuoberst: Sein Blatt deckt bei großer Schrift auch
  /// die Knöpfe oben, und schließen lässt es sich dort selbst.
  final Widget? tourOverlay;

  /// Das Blatt „Entdecken“ (P173), hereingereicht wie [tourOverlay]. Voll
  /// deckt es die Knöpfe oben. `null`, wenn der Schalter aus ist.
  ///
  /// Mit ihm entfallen Tageskreis, Karte „Heute“ und die Karte zum nächsten
  /// Fakt: die Geschichte des Tages steht im Blatt.
  final Widget? discoverSheet;

  /// Die eigenen, noch ungeprüften Geschichten (P107). Sie gehören `creator`
  /// (Regel 8), siehe [FactCollectOverlay.ownStories].
  final Widget? ownStories;

  /// „Hier weiß ich was“ nach einem langen Druck (P107), ebenso.
  final Widget? storyPrompt;

  /// Der einmalige Hinweis unten, siehe `FactCollectOverlay.nudge` (P131e).
  final Widget? nudge;

  /// Öffnet „Dein Weg“, das Ziel von „Alle Level ansehen“ in der
  /// Level-Blase (P35).
  ///
  /// Nullbar aus demselben Grund wie [huntOverlay]: das Blatt gehört
  /// `progression/presentation`, und dieses Feature darf es nicht sehen
  /// (Regel 8). Ohne Ziel zeigt die Blase den Knopf nicht.
  final VoidCallback? onShowLevelPath;

  /// Öffnet den Kiosk, das Ziel von „Zum Kiosk“ in der Münz-Blase (P44b).
  /// Nullbar aus demselben Grund wie [onShowLevelPath].
  final VoidCallback? onOpenKiosk;

  /// Öffnet die Registrierung, das Ziel von „Konto erstellen“ in den Blasen
  /// eines Gastes (P121).
  final VoidCallback? onCreateAccount;

  /// Öffnet das Städte-Blatt, der Tipp auf die Stadt-Pille (P42).
  ///
  /// Nullbar aus demselben Grund wie [onShowLevelPath]: das Blatt gehört
  /// `city/presentation` (Regel 8). Ohne Ziel ist die Pille kein Knopf.
  final VoidCallback? onShowCities;

  /// Öffnet die Geschichte des Tages, Ziel von Kreis und Karte unten (P54).
  ///
  /// Nullbar aus demselben Grund wie [onShowCities]: `/daily` gehört dem
  /// Feature `daily`, und dieses Feature sieht es nicht. Ohne Ziel gibt es
  /// weder Ballon noch Karte.
  final VoidCallback? onOpenDaily;

  /// Öffnet die Fakt-Seite nach dem Sammeln, mit der Kennung als Zahl.
  ///
  /// Die Route gehört der App (`lib/app/routing/`), und kein Feature
  /// importiert `lib/app/` (P18). Nullbar wie [onOpenDaily]: ohne Ziel bleibt
  /// die Karte nach dem Sammeln stehen, was ein Widget-Test ohne Router
  /// braucht.
  final void Function(int factId)? onOpenFact;

  /// „Für heute ausblenden“ an der Karte unten (P54). Den Tag merkt sich
  /// `daily`, die Komposition reicht nur den Tipp weiter.
  final VoidCallback? onHideDailyToday;

  /// Ob über der Karte gerade etwas eingerichtet wird, siehe
  /// [MapTopChrome.isPlanning] (P133). Den Zustand hält die Shell, denn auch
  /// ihre Leiste geht dann weg.
  final bool isPlanning;

  /// Die Uhr des Kompass-Wachhunds, siehe `_MapPageState._now`.
  ///
  /// `null` im echten Betrieb: dann legt der Zustand selbst eine laufende
  /// [Stopwatch] an. Ein Test setzt einen eigenen Rückgabewert, um die
  /// verstrichene Zeit ohne echtes Warten vorzuspulen, dasselbe Muster wie
  /// `now` bei `MapCameraHost`.
  final Duration Function()? now;

  /// Zeichnet die Ballonbilder, im echten Betrieb [buildFactBalloonImages].
  ///
  /// Eine Naht für Tests, dasselbe Muster wie [now]: ob ein gescheitertes
  /// Zeichnen beim nächsten Anlass wiederholt wird, lässt sich nur mit einem
  /// Zeichnen prüfen, das auf Zuruf scheitert.
  final BalloonImageBuilder buildBalloonImages;

  /// Die Zahl, die der Münzflug beim Sammeln anzeigt.
  ///
  /// ## Warum sie hier steht und nicht im Widget
  ///
  /// Weil sie zur Ökonomie gehört und die gehört `features/progression`,
  /// genau wie [placeholderCoins] darüber. `FactCollectBurst.coinAmount` ist
  /// **erforderlich**, damit niemand versehentlich eine stille
  /// Voreinstellung erbt; entschieden wird die Zahl also hier, an derselben
  /// Stelle wie die anderen Platzhalter dieser Domäne.
  ///
  /// ## Woher die 50 kommt
  ///
  /// Es ist die Regel `discover` auf dem Server (P08c):
  /// `configure_discovery_reward_rule(50, 10, 10, …)` in
  /// `20261023124500_discovery_rewards.sql`. Ein Test liest die Zahl aus
  /// der Migration und vergleicht sie mit dieser Konstante. Die
  /// widersprüchlichen Zahlen der Quelle (E-06) gelten nicht mehr.
  ///
  /// **Die Animation läuft vor der Antwort des Servers**, deshalb steht die
  /// Zahl hier fest. Gutgeschrieben wird, was `collect_fact` sagt; bei einem
  /// zweiten Sammeln desselben Fakts sind das 0 Münzen.
  static const int collectCoinAmount = 50;

  /// Gemeldet, wenn `collect_fact` ein Sammeln ablehnt (P08c), siehe
  /// [factCollectRejectedEvent].
  static const String collectRejectedEvent = factCollectRejectedEvent;

  /// Gemeldet, wenn eine Fakt-Kennung aus der Überlagerung keine Zahl ist.
  ///
  /// Ein Verdrahtungsfehler und kein Normalfall, siehe [_MapPageState._onOpenFact].
  /// Die Kennung darf hier ins Log, denn sie ist genau das Kaputte; eine
  /// Koordinate steht nicht daneben.
  static const String unreadableFactIdEvent = 'discovery.collect.unreadable_id';

  /// Wo die Karte steht, bis der erste GPS-Fix kommt.
  ///
  /// **Startinhalt, keine Annahme über die Stadt:** irgendwo muss die Karte
  /// stehen, und FACT startet in München. Welche Stadt die Pille nennt, folgt
  /// daraus nicht, das entscheidet die Städteliste.
  ///
  /// `screen-map.jsx:1668` nimmt `cachedPos || { lat: 48.1351, lng: 11.5820 }`
  /// und setzt damit `center`, `zoom: 14`, `pitch: 35` und `bearing: 0`
  /// (`:1669-1682`). Sie steht hier und nicht im Karten-Host: der Host hat
  /// keine Stadt, und eine Startkamera in seinem Code wäre genau die fest
  /// verdrahtete Annahme, die Mehrstädtigkeit verbietet.
  ///
  /// **Der `cachedPos`-Teil fehlt und bleibt bewusst weg**, siehe
  /// `map_camera_intents.dart`, „Was hier bewusst fehlt". Sobald es dauerhafte
  /// Speicherung gibt, kommt der Wert von dort und diese Konstante fällt weg.
  static const MapCameraView placeholderCamera = MapCameraView(
    center: MapPosition(latitude: 48.1351, longitude: 11.582),
    zoom: 14,
    bearing: 0,
    pitch: 35,
  );

  @override
  ConsumerState<MapPage> createState() => _MapPageState();
}

class _MapPageState extends ConsumerState<MapPage> {
  /// Ob der Sky-Fall schon abgegeben wurde.
  ///
  /// Der Riegel `skyFallDone` der Quelle (`screen-map.jsx:1726-1729`). Er steht
  /// hier und nicht im Notifier, weil er erst umgelegt wird, wenn die Absicht
  /// wirklich abgegeben werden **konnte**: liegt keine Karte, bleibt er unten
  /// und der Sky-Fall wird nachgeholt.
  bool _skyFallDone = false;

  /// Ob die Karte lebt, also schon einmal eine Kamera gemeldet hat.
  ///
  /// **Gemerkt statt nachgefragt.** `MapHost.camera` ginge auch, meldet aber
  /// bei jedem Zugriff ohne eingeklinkten Host `map.host.missing`
  /// (`map_host_providers.dart`), und das ist als Verdrahtungsfehler gedacht,
  /// nicht als Normalfall jedes Startvorgangs. Der Strom sagt dasselbe, ohne
  /// etwas zu melden: `MapCameraHost.bindSurface` schiebt die Startkamera
  /// hinein, sobald `onMapCreated` gelaufen ist.
  bool _mapIsAlive = false;

  /// Ob der eigene Tab-Zweig gerade angezeigt wird.
  ///
  /// ## Warum es diese Sperre gibt
  ///
  /// **Der Tabwechsel entsorgt diesen Bildschirm nicht.** `go_router 18.0.0`
  /// legt jeden Zweig in `Offstage` innerhalb eines `IndexedStack`
  /// (`go_router-18.0.0/lib/src/route.dart:1630-1634`), und `RenderOffstage`
  /// legt sein Kind trotzdem aus. Ohne Gegenmaßnahme zöge die Karte im
  /// Hintergrund mit jedem GPS-Fix weiter, und der Nutzer käme auf einen
  /// Bildschirm zurück, der sich ohne sein Zutun bewegt hat.
  ///
  /// Die Sperre sitzt auf der **abgebenden** Seite und nicht im Host: der Host
  /// bedient vier Features, und ob eines davon gerade sichtbar ist, weiß nur
  /// dieses selbst. In der Quelle gibt es dafür keine Vorlage, sie kennt keine
  /// Tabs.
  ///
  /// Der Schalter liegt schon im Baum: dieselbe Zeile von `go_router` wickelt
  /// den Zweig zusätzlich in ein `TickerMode`. [TickerMode.valuesOf] stellt
  /// dabei eine Abhängigkeit her, dieser `State` bekommt den Wechsel also über
  /// [didChangeDependencies] mit. `TickerMode.of` wäre der ältere Weg und ist
  /// seit 3.35.0-0.0.pre veraltet.
  ///
  /// **Der Ortungsstrom läuft weiter**, nur die Kamera folgt nicht, siehe
  /// `notifiers/user_location_providers.dart`.
  ///
  /// **Der Kompass läuft aus derselben Erwägung weiter mit.**
  /// [_headingSubscription] bleibt bestehen und [_compassWatchdog]
  /// tickt unbedingt weiter, auch während dieser Zweig unsichtbar ist; nur
  /// [compassBearingFollowIntent] geht nicht an den Host, solange [_canSteer]
  /// `false` ist, siehe [_onHeading]. Die Nebenwirkung, die das in Kauf
  /// nimmt: der Sensor bleibt an und [_smoothedBearing] läuft weiter, auch
  /// während der Nutzer einen anderen Reiter ansieht. Der Gewinn ist derselbe
  /// wie beim GPS: kommt der Nutzer zurück, folgt die Karte sofort einer
  /// eingelebten Richtung statt eines kaltgestarteten Werts, der erst wieder
  /// anlaufen müsste, und der Wachhund zeigt beim Zurückkommen den wahren
  /// Stand, keine künstliche Pause, die nur am Tabwechsel lag. Der
  /// Gegenkandidat, das Abonnement beim Verstecken abzubauen, spart den
  /// Sensor, kostet aber genau diesen kalten Neustart der Glättung.
  bool _branchIsActive = true;

  /// Die Blickrichtung der Karte in Grad, wie die Kompassnadel sie braucht.
  ///
  /// Der Startwert ist die Blickrichtung der Startkamera und keine erfundene
  /// Null: bis `bindSurface` die erste Kamera meldet, steht die Karte
  /// nachweislich dort ([MapPage.placeholderCamera]).
  ///
  /// **Gehalten und nicht bei jedem Bild neu gefragt.** Der Kamerastrom liefert
  /// auf dem Gerät bis zu 60 Ausgaben je Sekunde; neu gebaut wird nur, wenn
  /// sich die Blickrichtung wirklich geändert hat, siehe [_onCameraChange].
  /// Die Quelle macht dasselbe an einem eigenen Ereignis: `map.on('rotate')`
  /// (`screen-map.jsx:1790-1793`).
  double _bearingDegrees = MapPage.placeholderCamera.bearing;

  StreamSubscription<MapCameraView>? _cameraSubscription;

  /// Die geglättete Kompass-Blickrichtung, siehe [SmoothedBearing.towards].
  ///
  /// **Startwert 0, aus zwei Gründen und nicht nur, weil die Quelle so
  /// beginnt.** `let smoothBearing = 0;` (`screen-map.jsx:2805`) ist der
  /// Startwert dort, aber ein Nachbau, der nur deshalb 0 wählt, hätte hier
  /// keine eigene Begründung, sondern nur die abgeschriebene. Die zweite,
  /// eigene: [MapPage.placeholderCamera.bearing] ist ebenfalls 0, die
  /// Startkamera zeigt also bereits genau dorthin, wo diese Glättung
  /// beginnt. Ein anderer Startwert liefe der sichtbaren Kamera von der
  /// ersten Sekunde an hinterher, ohne dass ein einziger Kopfwert das
  /// verlangt hätte.
  SmoothedBearing _smoothedBearing = SmoothedBearing(
    MapPage.placeholderCamera.bearing,
  );

  /// Ob je ein Kopfwert kam, für den Lichtkegel der Figur (P30).
  ///
  /// [_smoothedBearing] beginnt bei 0 und sieht deshalb nicht anders aus als
  /// ein Kompass, der nach Norden zeigt. Ein Kegel daraus behauptete eine
  /// Richtung, die niemand gemessen hat.
  bool _hasHeading = false;

  /// Die Richtung des Lichtkegels, siehe [avatarBeamHeading].
  ///
  /// Ein `ValueNotifier` und kein Feld mit `setState`: der Kompass liefert bis
  /// zu 60 Kopfwerte je Sekunde, und so baut nur der Kegel neu.
  final ValueNotifier<double?> _beamHeading = ValueNotifier<double?>(null);

  /// Wie oft die Figur bisher jubeln sollte (P30): beim Sammeln und beim
  /// Antippen. Ein Zähler, weil ein Jubel ein Ereignis ist und kein Zustand.
  final ValueNotifier<int> _cheers = ValueNotifier<int>(0);

  /// Zuhörer auf rohe Kopfwerte des Kompasses, siehe [_onHeading].
  StreamSubscription<DeviceHeading>? _headingSubscription;

  /// Wann der letzte Kopfwert einging, gemessen mit [_now].
  ///
  /// Bekommt in [initState] schon vor dem ersten Kopfwert einen Startwert,
  /// dieselbe „Baseline, damit der Wachhund nicht sofort anschlägt" wie
  /// `compassLastEventRef.current = Date.now()` bei der Registrierung der
  /// Quelle (`screen-map.jsx:2858`). Ohne sie wäre der Kompass in der Sekunde
  /// zwischen Bildschirmstart und erstem Sensorwert fälschlich „tot".
  Duration? _lastHeadingAt;

  /// Der Wachhund-Takt, `screen-map.jsx:2846-2853`: alle 2 Sekunden geprüft,
  /// ob seit [_lastHeadingAt] mehr als [compassStaleAfter] vergangen ist,
  /// siehe [_checkCompassAlive].
  Timer? _compassWatchdog;

  /// Der Wecker für „die Karte steht“ (P33), siehe [_armSettle].
  Timer? _settleTimer;

  /// Ob „die Karte steht“ fällig wurde, während der Zweig verdeckt war.
  ///
  /// Dann wartet die Meldung, bis die Karte wieder vorn liegt: das Tutorial
  /// soll über der Karte beginnen, auf die es zeigt, `route === 'map'` in
  /// `app.jsx:1594`.
  bool _settleWhenVisible = false;

  /// Ob der Kompass gerade als tot gilt, siehe [_checkCompassAlive]. Geht an
  /// [MapTopChrome.isCompassDead].
  bool _isCompassDead = false;

  /// Jetzt, als Abstand zu einem monotonen Nullpunkt. Nur der Wachhund
  /// braucht das, um zu messen, wie lange der letzte Kopfwert her ist.
  ///
  /// ## Warum eine [Duration] und keine [DateTime]
  ///
  /// Dieselbe Erwägung wie in `map_camera_gate.dart` und
  /// `map/presentation/map_camera_host.dart`: eine Uhr, die rückwärts
  /// springen kann, ist für eine Karenzzeit die falsche Uhr. Anders als dort
  /// hat `map_page.dart` selbst noch kein eigenes Muster dafür, aber
  /// `MapCameraHost` hat exakt eines, für exakt dieselbe Aufgabenklasse
  /// (`Duration Function()? now`, Standard eine laufende [Stopwatch]), und es
  /// ist bereits geprüft: `map_camera_host_test.dart` steuert es über einen
  /// `TestClock`, ohne echtes Warten. Diese Datei übernimmt das Muster
  /// unverändert, statt ein zweites, eigenes zu erfinden.
  ///
  /// **Das ist die eine Stelle, an der diese Datei von der wörtlichen Vorgabe
  /// abweicht, `DateTime.now` als Standard zu nehmen, und der Grund ist
  /// mehr als Geschmack:** `DateTime.now()` springt bei `tester.pump(Duration)`
  /// nicht mit vor, `fake_async` (das dahinterliegt) verspult nur `Timer`,
  /// `Future.delayed` und `Stopwatch`, nicht die Wanduhr. Ein Wachhund-Test
  /// gegen `DateTime.now()` bräuchte entweder `package:clock` (ein neues
  /// Paket, freigabepflichtig) oder echtes Warten (von `.claude/rules/tests.md`
  /// verboten). Der `Duration`-Weg braucht beides nicht.
  late final Duration Function() _now;

  /// Zuhörer auf Gruppen-Tipps, siehe [_onGroupTap].
  ///
  /// Ein eigenes Abonnement und kein zweiter Zweig in [_onCameraChange]:
  /// `MapHost.groupTaps` ist ein eigener Strom, vier Features teilen sich
  /// ihn, und dieser Bildschirm filtert selbst auf [factOverlayId].
  StreamSubscription<MapOverlayGroupTap>? _groupTapSubscription;

  /// Ob gerade eine Projektion für einen Gruppen-Tipp unterwegs ist.
  ///
  /// Die dritte Stelle mit demselben Zusammenfassungs-Muster wie
  /// `discovery_balloon_anchor.dart` (`_selectionInFlight`) und
  /// `fact_balloon_overlay.dart` (`_projectionInFlight`), hier aber mit einem
  /// Unterschied in der Auswertung, siehe [_onGroupTap]: dort darf eine
  /// veraltete Antwort noch gelten, weil sie nur einen Bildschirmzustand neu
  /// zeichnet, den die nächste Antwort ohnehin gleich wieder überschreibt.
  /// Hier gibt eine Antwort eine **einmalige** Kameraabsicht ab
  /// (`MapCameraOneShot`, „es gibt keine Warteschlange"), und die nimmt
  /// niemand zurück: kommt die Antwort auf einen älteren Tipp erst nach der
  /// eines neueren zurück, überschriebe ihre Absicht die frische, und die
  /// Kamera führe auf die falsche Gruppe zurück. Nicht die zweite Anfrage ist
  /// dabei das Problem, sondern die veraltete Antwort auf die erste.
  bool _groupTapInFlight = false;

  /// Der jüngste Gruppen-Tipp, der während einer laufenden Anfrage eintraf.
  ///
  /// Es gibt keine Warteschlange: trifft während der laufenden Anfrage noch
  /// ein zweiter und danach ein dritter Tipp ein, verwirft der dritte den
  /// zweiten hier, nicht umgekehrt. Bei Einmal-Absichten gewinnt die letzte.
  MapOverlayGroupTap? _pendingGroupTap;

  /// Für welches Bildverhältnis die Ballonbilder schon gezeichnet wurden.
  ///
  /// `null` heißt „noch keine". Gemerkt, weil [didChangeDependencies] bei jeder
  /// Änderung der Umgebung erneut läuft, auch bei einem Tabwechsel: ohne diese
  /// Marke entstünden zwölf Bilder je Wechsel. Scheitert das Zeichnen, wird
  /// die Marke zurückgenommen, damit der nächste Lauf es erneut versucht.
  double? _balloonPixelRatio;

  /// Ob die Ballonbilder beim Host angemeldet sind.
  ///
  /// Der Riegel vor [_deliverOverlay], siehe die Reihenfolge im
  /// Klassenkommentar. Er fällt genau einmal und geht nicht wieder zu: ein
  /// zweiter Durchgang mit anderem Bildverhältnis **ersetzt** Bilder, er nimmt
  /// keine weg.
  bool _balloonImagesRegistered = false;

  /// Die zuletzt geladene Überlagerung, oder `null`, solange keine geladen ist.
  ///
  /// Wird nach dem Ablegen **nicht** geleert, anders als ein Riegel: kommt
  /// später ein zweiter Satz Bilder (anderes Bildverhältnis), legt
  /// [_deliverOverlay] dieselbe Überlagerung noch einmal auf. Das ist gewollt,
  /// der Host ersetzt eine gleichnamige, und ein Symbol-Layer, dessen Bilder
  /// gewechselt haben, soll sie auch benutzen.
  MapOverlay? _latestOverlay;

  /// Ob die Näherungs-Animation bei der aktuellen Zoomstufe läuft.
  ///
  /// Ein `bool` und nicht die Zoomstufe selbst, und das ist der Unterschied
  /// zwischen einem Neuaufbau je Kamerabild und einem beim Überqueren einer
  /// Zoomgrenze. Die Zahl selbst braucht dieser Bildschirm nicht, sie gehört
  /// dem Zeichner.
  bool _animationRuns = false;

  /// Die Fakten, die gerade **nicht** nativ liegen, weil sie leben.
  ///
  /// ## Warum die native Liste überhaupt schrumpft
  ///
  /// Ein Fakt in Reichweite wird von `FactBalloonOverlay` als Widget über der
  /// Karte gezeichnet. Bliebe er zusätzlich im Symbol-Layer, stünde er
  /// doppelt da: einmal lebend, einmal als stehendes Bild darunter. Der
  /// Unterschied fällt genau dann auf, wenn er wächst, also im auffälligsten
  /// Moment.
  ///
  /// ## Warum das hier steht und nicht im Zeichner
  ///
  /// Weil die Überlagerung diesem Bildschirm gehört: er hält die Reihenfolge
  /// „erst Bilder, dann Punkte" ein, und die ist eine Zusage von
  /// `MapHost.registerOverlayImages`. Zwei Absender für dieselbe Überlagerung
  /// wären zwei Wahrheiten.
  ///
  /// **Der Preis ist ein Bild Versatz, und der ist bekannt.** Zeichner und
  /// Bildschirm hören beide auf den Kamerastrom und auf `factProximityProvider`
  /// und wenden beide dieselbe Regel [factAnimationRunsAt] an; welcher zuerst
  /// dran ist, entscheidet niemand. Der native Weg ist ohnehin asynchron, ein
  /// gemeinsamer Zeitpunkt wäre also auch mit einem gemeinsamen Zustand nicht
  /// zu haben.
  Set<String> _animatedIds = const <String>{};

  @override
  void initState() {
    super.initState();
    // Vor der Kartenfläche, und das ist nicht beliebig: `MapSurface` ist ein
    // Kind dieses Bildschirms, sein `initState` läuft also später, und
    // `bindSurface` noch einmal später. Ein Abonnement, das erst danach
    // entstünde, verpasste die einzige Ausgabe, die „die Karte lebt" bedeutet,
    // und der Sky-Fall bliebe für immer liegen.
    _cameraSubscription = ref
        .read(mapHostProvider)
        .cameraChanges
        .listen(_onCameraChange);

    // Aus demselben Grund vor der Kartenfläche wie das Abonnement oben: ein
    // Tipp, der vor diesem Aufruf einträfe, wäre für immer verpasst.
    _groupTapSubscription = ref
        .read(mapHostProvider)
        .groupTaps
        .listen(_onGroupTap);

    // Ein offener Flugwunsch ist der Anflug beim ersten Öffnen (P172).
    ref.listenManual<MapFlightRequest?>(mapFlightRequestProvider, (
      MapFlightRequest? previous,
      MapFlightRequest? next,
    ) {
      if (next != null &&
          ref.read(mapFlightRequestProvider.notifier).isOpen(next)) {
        _flightTakesOver = true;
      }
    }, fireImmediately: true);

    // Der Kompass. Keine Reihenfolge-Zwangslage wie
    // bei den beiden Strömen oben: `OrientationService` hängt an keinem Kind
    // dieses Bildschirms, ein später eintreffender erster Kopfwert geht nicht
    // verloren, er wartet einfach auf sein Abonnement.
    _now = widget.now ?? _stopwatchClock();
    _lastHeadingAt = _now();
    _headingSubscription = ref
        .read(orientationServiceProvider)
        .headingUpdates()
        .listen(_onHeading);
    _compassWatchdog = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _checkCompassAlive(),
    );

    // **`listenManual` und nicht `ref.listen` im `build`, und der Grund ist
    // `fireImmediately`.** `ref.listen` kennt den Schalter in
    // `flutter_riverpod 3.4.2` nicht (`widget_ref.dart:227-232`), es meldet nur
    // **Änderungen**. Ein Bildschirm, der neu entsteht, während die Fakten
    // längst geladen sind, bekäme also nie eine Ausgabe und legte nie eine
    // Überlagerung auf. `listenManual` hat den Schalter
    // (`widget_ref.dart:249-255`) und räumt sich beim Entsorgen des Widgets
    // selbst auf, ein `close()` im `dispose` ist ausdrücklich nicht nötig.
    //
    // Und es ist ein Zuhören und kein `watch`: die Fakten ändern an diesem
    // Widget nichts, sie gehen an den Karten-Host. Ein `watch` baute das ganze
    // Top-Chrome neu, sobald 600 Fakten eintreffen.
    ref.listenManual(
      factOverlayProvider,
      _onFactOverlay,
      fireImmediately: true,
    );

    // **Nur halten, nicht lesen.** `FactBeaconNotifier` gibt es für seine
    // Wirkung: er hört am Ortungsstrom und macht bei Nähe ein Geräusch. Ein
    // Provider, den niemand liest, entsteht in Riverpod nie, und dann bliebe
    // der Audio-Beacon still, ohne Fehler und ohne Meldung. Diese Zeile ist
    // sein einziger Halter.
    //
    // Der leere Rückruf ist Absicht: an seiner Zählung hängt hier nichts,
    // und ein `watch` baute diesen Bildschirm bei jedem Hinweiston neu.
    ref.listenManual(factBeaconProvider, (int? previous, int next) {});

    // P27d: das Ziel eines Wegs verlässt die native Liste, siehe
    // [_nativeHiddenIds]. Ein Hörer und kein `watch`, aus demselben Grund
    // wie bei den Fakten: es ändert an diesem Bildschirm nichts, es geht an
    // den Host.
    ref.listenManual<FactWay?>(factWayProvider, (
      FactWay? previous,
      FactWay? next,
    ) {
      final String? id = next?.factId;
      if (id == _wayTargetId) {
        return;
      }
      _wayTargetId = id;
      _deliverOverlay();
    });

    // P65: der Ballon des Fakts, der unten in der Karte steht, bekommt den
    // Ring. Nativ heißt das ein anderes Bild, siehe `factOverlayWithTarget`.
    ref.listenManual<String?>(factCardTargetProvider, (
      String? previous,
      String? next,
    ) {
      if (next == _cardTargetId) {
        return;
      }
      _cardTargetId = next;
      _deliverOverlay();
    });

    // P133: das Einrichten eines Rundgangs hat die Karte für sich.
    ref.listenManual<bool>(
      mapIsPlanningTourProvider,
      (_, _) => _deliverOverlay(),
    );
  }

  /// Der Fakt, zu dem gerade ein Weg führt, oder `null` (P27d).
  String? _wayTargetId;

  /// Der Fakt der Karte unten, oder `null` (P65).
  String? _cardTargetId;

  /// Was nicht nativ liegt: die lebenden Ballons und das Ziel eines Wegs.
  ///
  /// Das Ziel trägt seinen eigenen Pin (`fact_way_target_pin.dart`), und die
  /// Quelle blendet seinen Marker aus, solange der Weg steht
  /// (`screen-map.jsx:2672-2674`). Ohne das stünde er doppelt da, und bei
  /// weiten Wegen läge er obendrein in einer Gruppe, aus der der Pin ihn
  /// gerade herausholen soll (`sm:2654-2656`).
  Set<String> get _nativeHiddenIds {
    final String? wayTarget = _wayTargetId;
    if (wayTarget == null) {
      return _animatedIds;
    }
    return <String>{..._animatedIds, wayTarget};
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // **Vor der Zweigprüfung, weil die früh zurückkehrt.** Die Ballonbilder
    // hängen am Bildverhältnis des Bildschirms, und das steht erst hier zur
    // Verfügung; ein `initState` hat noch keine `MediaQuery`.
    _ensureBalloonImages(MediaQuery.devicePixelRatioOf(context));

    final bool isActive = TickerMode.valuesOf(context).enabled;
    if (isActive == _branchIsActive) {
      return;
    }
    _branchIsActive = isActive;
    if (isActive) {
      // Der Zweig wird wieder sichtbar: ein liegengebliebener Sky-Fall ist
      // jetzt fällig. Ein liegengebliebenes GPS-Folgen dagegen nicht, es holt
      // sich der nächste Fix mit einem neueren Wert.
      _deliverPendingSkyFall();
      if (_settleWhenVisible) {
        _settleWhenVisible = false;
        // Nach dem Frame und nicht hier: `didChangeDependencies` läuft im
        // Aufbau, und ein Provider darf sich währenddessen nicht ändern.
        WidgetsBinding.instance.addPostFrameCallback((_) => _settleNow());
      }
    }
  }

  /// Stellt den Wecker für „die Karte steht“ auf [after] (P33).
  ///
  /// Zwei Aufrufer: der Sky-Fall stellt ihn auf seine Dauer plus
  /// [mapSettleCalm], das erste Lebenszeichen der Karte ohne Ortung auf
  /// [mapSettleFallback]. Der spätere Aufruf gewinnt; ein Sky-Fall in Sekunde
  /// sieben verschiebt das Ende also hinter seinen Flug.
  void _armSettle(Duration after) {
    if (ref.read(mapSettledProvider)) {
      return;
    }
    _settleTimer?.cancel();
    _settleTimer = Timer(after, _settleNow);
  }

  /// Meldet „die Karte steht“, sobald der Zweig vorn liegt.
  void _settleNow() {
    if (!mounted) {
      return;
    }
    if (!_branchIsActive) {
      _settleWhenVisible = true;
      return;
    }
    ref.read(mapSettledProvider.notifier).markSettled();
  }

  /// Zeichnet die zwölf Ballons und meldet sie beim Karten-Host an.
  ///
  /// ## Warum das hier passiert und nicht im Karten-Host
  ///
  /// Weil hier die Kategorien bekannt sind. `lib/map/` darf nicht wissen, was
  /// eine Fakt-Kategorie ist (Regel 18); es bekommt fertige Bytes unter einer
  /// Stil-Kennung. Und weil nur ein Widget das Bildverhältnis des Bildschirms
  /// kennt: ein Bild für ein 3x-Gerät muss dreifach aufgelöst sein.
  ///
  /// ## Der Host ist zu diesem Zeitpunkt noch nicht eingeklinkt
  ///
  /// [didChangeDependencies] läuft, **bevor** die Kartenfläche als Kind gebaut
  /// ist, und erst deren `initState` klinkt den Host ein. Verloren geht
  /// trotzdem nichts: `MapHostRegistry` hebt Bilder und Überlagerungen auf und
  /// reicht sie beim Einklinken weiter, Bilder zuerst. Das ist dort begründet
  /// und ist der Grund, warum hier kein `addPostFrameCallback` steht.
  ///
  /// **Scheitert das Zeichnen, bleibt die Überlagerung liegen**, und das ist
  /// die richtige Seite: ohne Bilder zeichnet ein Symbol-Layer ohnehin nichts,
  /// eine aufgelegte Überlagerung wäre also unsichtbar und erzeugte zusätzlich
  /// zwölf Meldungen über unbekannte Kennungen. Der Fehlschlag selbst geht
  /// über [reportDetached] laut heraus.
  void _ensureBalloonImages(double pixelRatio) {
    if (_balloonPixelRatio == pixelRatio) {
      return;
    }
    _balloonPixelRatio = pixelRatio;
    // Vor der Unterbrechung gelesen: nach einem `await` ist `ref` nur noch
    // gültig, solange dieser `State` lebt, und die Registry ist ohnehin
    // dieselbe.
    final MapHost host = ref.read(mapHostProvider);
    reportDetached(
      widget
          .buildBalloonImages(pixelRatio: pixelRatio)
          .then(
            (List<MapOverlayImage> drawn) {
              if (!mounted) {
                return;
              }
              host.registerOverlayImages(drawn);
              _balloonImagesRegistered = true;
              _deliverOverlay();
            },
            onError: (Object error, StackTrace stackTrace) {
              // Die Marke wieder freigeben, sonst gälte dieses
              // Bildverhältnis als erledigt, und der nächste
              // [didChangeDependencies] zeichnete nicht erneut. Nur wenn
              // sie noch auf diesem Verhältnis steht: hat sich das Gerät
              // inzwischen umgestellt, läuft schon ein neuer Versuch.
              // Weitergeworfen, damit [reportDetached] den Fehlschlag
              // meldet.
              if (_balloonPixelRatio == pixelRatio) {
                _balloonPixelRatio = null;
              }
              Error.throwWithStackTrace(error, stackTrace);
            },
          ),
      origin: 'discovery.fact_balloons',
    );
  }

  /// Die Fakten sind da: auf die Karte damit.
  ///
  /// Ein Fehlschlag wird hier **nicht** in eine leere Überlagerung übersetzt.
  /// Eine leere Karte sähe aus wie eine Stadt ohne Fakten, und `FactRepository`
  /// trennt beides ausdrücklich. Was der Bildschirm einem Nutzer stattdessen
  /// zeigt, entscheidet der Schritt, der die Fehleranzeige baut; bis dahin
  /// bleibt der Fehlschlag im `AsyncValue` stehen, wo ihn jeder sieht, der ihn
  /// braucht.
  void _onFactOverlay(
    AsyncValue<MapOverlay>? previous,
    AsyncValue<MapOverlay> next,
  ) {
    final MapOverlay? overlay = next.value;
    if (overlay == null) {
      return;
    }
    _latestOverlay = overlay;
    _deliverOverlay();
  }

  /// Legt die wartende Überlagerung auf, sobald die Bilder angemeldet sind.
  ///
  /// Zwei Auslöser rufen das, und welcher zuerst kommt, entscheidet niemand:
  /// die geladenen Fakten und die fertig gezeichneten Bilder. Deshalb steht die
  /// vollständige Bedingung an einer Stelle statt an zweien, genau wie bei
  /// [_deliverPendingSkyFall].
  ///
  /// **Es gibt keinen Riegel wie beim Sky-Fall**, und das ist der Unterschied
  /// zwischen Ereignis und Zustand: eine Absicht wird einmal abgegeben, eine
  /// Überlagerung darf sich ändern. Der Host ersetzt eine gleichnamige.
  void _deliverOverlay() {
    final MapOverlay? overlay = _latestOverlay;
    if (overlay == null || !_balloonImagesRegistered) {
      return;
    }
    if (ref.read(mapIsPlanningTourProvider)) {
      ref.read(mapHostProvider).removeOverlay(overlay.id);
      return;
    }
    ref
        .read(mapHostProvider)
        .setOverlay(
          factOverlayWithTarget(
            factOverlayWithout(overlay, _nativeHiddenIds),
            _cardTargetId,
          ),
        );
  }

  @override
  void dispose() {
    unawaited(_cameraSubscription?.cancel());
    _cameraSubscription = null;
    unawaited(_groupTapSubscription?.cancel());
    _groupTapSubscription = null;
    unawaited(_headingSubscription?.cancel());
    _headingSubscription = null;
    _compassWatchdog?.cancel();
    _compassWatchdog = null;
    _settleTimer?.cancel();
    _settleTimer = null;
    _beamHeading.dispose();
    _cheers.dispose();
    super.dispose();
  }

  /// Die Karte hat sich gemeldet.
  ///
  /// Zwei Dinge hängen daran, und nur eines davon einmalig: die **erste**
  /// Ausgabe bedeutet „die Karte lebt", **jede** trägt die aktuelle
  /// Blickrichtung für die Kompassnadel. Neu gebaut wird nur bei einer echten
  /// Drehung; ein Schwenk oder ein Zoom ändert die Blickrichtung nicht, und
  /// beide sind auf dem Gerät der Normalfall.
  void _onCameraChange(MapCameraView view) {
    if (!_mapIsAlive) {
      _mapIsAlive = true;
      _deliverPendingSkyFall();
      // Ohne Ortung kein Sky-Fall. Damit ein Neuling ohne GPS das Tutorial
      // trotzdem bekommt, steht die Karte spätestens nach acht Sekunden
      // (`screen-tour.jsx:115`).
      if (!_skyFallDone) {
        _armSettle(mapSettleFallback);
      }
    }
    final bool runs = factAnimationRunsAt(view.zoom);
    if (runs != _animationRuns) {
      _animationRuns = runs;
      _syncAnimatedIds();
    }
    if (view.bearing != _bearingDegrees) {
      setState(() => _bearingDegrees = view.bearing);
    }
    // P26e: ob die Kamera folgt, entscheidet über die Beschriftung des
    // Kompass. Der Host setzt den Zustand, bevor dieser Strom ankommt.
    final bool follows = ref.read(mapHostProvider).followsUser;
    if (follows != _cameraFollows) {
      setState(() => _cameraFollows = follows);
    }
  }

  /// Ob die Kamera zuletzt dem Nutzer folgte, für die Beschriftung (P26e).
  bool _cameraFollows = true;

  /// Was ein Tipp auf den Kompass gerade tut, `screen-map.jsx:4738-4749`:
  /// folgt die Kamera, schaltet er die Ausrichtung um, sonst holt er zurück.
  MapCompassSymbol _compassSymbol({required bool hasFix}) {
    if (!hasFix || !_cameraFollows) {
      return MapCompassSymbol.recenter;
    }
    return ref.watch(mapOrientationProvider) == MapOrientation.north
        ? MapCompassSymbol.needle
        : MapCompassSymbol.heading;
  }

  /// Ein roher Kopfwert des Kompasses ist da, `screen-map.jsx:2817-2843`.
  ///
  /// Drei Dinge passieren, und nur eines davon bedingt:
  ///
  /// 1. [_lastHeadingAt] wird **unbedingt** nachgeführt, der Wachhund-Puls.
  /// 2. War der Kompass als tot markiert, wird das **hier** zurückgenommen,
  ///    nicht erst beim nächsten Takt des Wachhunds: `if (compassDead)
  ///    setCompassDead(false);` steht in der Quelle im Kopfwert-Zweig
  ///    (`:2828`), nicht im Zwei-Sekunden-Takt.
  /// 3. Die Glättung zieht in Richtung [heading], **immer**, siehe
  ///    [_smoothedBearing].
  ///
  /// Erst danach die eine bedingte Wirkung: die Absicht geht nur an den Host,
  /// wenn [_canSteer] gilt. Läuft der Bildschirm im unsichtbaren Zweig oder
  /// ohne lebende Karte, bleiben Glättung und Zeitstempel trotzdem aktuell,
  /// siehe die Begründung bei [_branchIsActive].
  ///
  /// **`setState` nur, wenn sich [_isCompassDead] wirklich ändert.** Ein
  /// Strom, der bis zu 60 Mal je Sekunde einen neuen Kopfwert liefert, darf
  /// nicht bei jedem einzelnen den ganzen Bildschirm neu bauen; dieselbe
  /// Zusicherung wie bei [_onCameraChange] für `view.bearing`, nur auf der
  /// Zeitachse statt auf der Winkelachse. Die Glättung selbst braucht kein
  /// `setState`: [_smoothedBearing] wird nirgends direkt gezeichnet, sie geht
  /// nur in die nächste Absicht ein.
  void _onHeading(DeviceHeading heading) {
    _lastHeadingAt = _now();
    if (_isCompassDead) {
      setState(() => _isCompassDead = false);
    }
    _smoothedBearing = _smoothedBearing.towards(heading.degrees);
    _hasHeading = true;
    _syncBeamHeading();
    // P26c: nur bei der Ausrichtung „Blickrichtung“ dreht die Karte mit.
    if (!_canSteer ||
        ref.read(mapOrientationProvider) != MapOrientation.heading) {
      return;
    }
    ref
        .read(mapHostProvider)
        .submitIntent(
          compassBearingFollowIntent(bearing: _smoothedBearing.degrees),
        );
  }

  /// Der Wachhund-Takt, `screen-map.jsx:2846-2853`: prüft alle 2 Sekunden, ob
  /// der Kompass seit mehr als [compassStaleAfter] keinen Kopfwert mehr
  /// geliefert hat, und meldet das Ergebnis an [MapTopChrome.isCompassDead].
  ///
  /// **`setState` nur bei echter Änderung**, aus demselben Grund wie in
  /// [_onHeading]: ein Takt, der bei jedem Aufruf neu baut, obwohl sich am
  /// Ergebnis nichts geändert hat, ist derselbe Fehler wie ein 60-Hz-Strom
  /// ohne Totzone, nur langsamer.
  void _checkCompassAlive() {
    final Duration? lastHeadingAt = _lastHeadingAt;
    final bool dead =
        lastHeadingAt != null &&
        isCompassStale(sinceLastHeading: _now() - lastHeadingAt);
    if (dead == _isCompassDead) {
      return;
    }
    setState(() => _isCompassDead = dead);
    _syncBeamHeading();
  }

  /// Stellt den Lichtkegel der Figur nach (P30), siehe [avatarBeamHeading].
  ///
  /// Gerufen bei jedem Kopfwert und wenn der Wachhund den Kompass für tot
  /// erklärt. Die Wiederbelebung braucht keinen eigenen Aufruf: sie kommt
  /// mit einem Kopfwert, und [_onHeading] setzt [_isCompassDead] zurück,
  /// bevor es hierher ruft.
  void _syncBeamHeading() {
    _beamHeading.value = avatarBeamHeading(
      hasHeading: _hasHeading,
      compassDead: _isCompassDead,
      smoothedDegrees: _smoothedBearing.degrees,
    );
  }

  /// Ein Tipp auf die eigene Figur, `screen-map.jsx:3042-3047` (P30).
  ///
  /// Folgt die Kamera nicht (verschoben oder in der Übersicht), holt der Tipp
  /// sie zurück und jubelt nicht; sonst jubelt die Figur. Das Zurückholen ist
  /// `recenter` der Quelle, [_recenterOnUser].
  void _onAvatarTap() {
    if (!ref.read(mapHostProvider).followsUser) {
      _recenterOnUser();
      return;
    }
    _cheers.value++;
  }

  /// Ein Tipp auf eine Gruppe, `screen-map.jsx:2439-2459`.
  ///
  /// ## Vier Features teilen sich `groupTaps`
  ///
  /// Verarbeitet wird nur ein Tipp auf die **eigene** Überlagerung, siehe
  /// [factOverlayId]. Ein Tipp auf eine fremde Gruppe geht diesen Bildschirm
  /// nichts an.
  ///
  /// ## Die Kandidaten sind die wirklich nativ liegenden Punkte
  ///
  /// Nicht `_latestOverlay` selbst, sondern
  /// `factOverlayWithout(_latestOverlay!, _nativeHiddenIds).points`, dieselbe
  /// Übersetzung, die [_deliverOverlay] auch an den Host schickt. Die
  /// ausgeblendeten, lebenden Ballons sind Flutter-Widgets über der Karte und
  /// stecken in **keiner** nativen Gruppe; die volle Liste zöge Punkte ins
  /// Rechteck, die MapLibre gar nicht zusammengefasst hat.
  ///
  /// ## Die Näherung, mitprojiziert im selben Aufruf
  ///
  /// Die Kandidatenpositionen und die getippte Stelle gehen in **einem**
  /// `projectToScreen`-Aufruf hinaus, damit beide Seiten im selben
  /// Bildschirmraster landen; siehe `fact_group_expand.dart`,
  /// `selectGroupMembers`, für die Auswahlregel selbst und ihre
  /// Fehlerrichtung.
  ///
  /// ## Nie zwei Anfragen gleichzeitig, und die veraltete Antwort zählt nicht
  ///
  /// Läuft schon eine Anfrage, wird ein neuer Tipp nur in [_pendingGroupTap]
  /// gemerkt und erst nach der laufenden verarbeitet, siehe
  /// [_groupTapInFlight] für die Begründung. Trifft dabei ein dritter Tipp
  /// ein, verwirft er den zweiten, denn bei Einmal-Absichten gewinnt die
  /// letzte, nicht die erste.
  ///
  /// Kommt die Antwort auf einen Tipp zurück, während schon ein neuerer
  /// gemerkt ist, entsteht aus dieser Antwort **keine** Absicht mehr: sie
  /// gehört zu einem Tipp, den der Nutzer bereits hinter sich gelassen hat,
  /// und eine `MapCameraOneShot`-Absicht kann niemand zurücknehmen. Ohne
  /// diese Prüfung führe die Kamera kurz auf die richtige Gruppe und dann,
  /// sobald die veraltete Antwort eintrifft, wieder auf die falsche zurück.
  ///
  /// ## Nach der Unterbrechung
  ///
  /// `projectToScreen` liefert ein `Future`; nach dem `await` wird geprüft, ob
  /// dieser `State` noch lebt (`mounted`) und ob der Host noch eine Fläche
  /// kennt (`host.viewport`, erneut gelesen und nicht der Stand von vor dem
  /// Aufruf). Ohne beide Prüfungen könnte eine `setState`-freie, aber
  /// trotzdem falsche Absicht bei einem längst entsorgten Bildschirm
  /// abgegeben werden.
  ///
  /// Findet die Näherung keinen einzigen Punkt, entsteht keine Absicht,
  /// siehe [groupTapFoundNoMembersEvent] für die Begründung, warum das
  /// trotzdem gemeldet wird.
  void _onGroupTap(MapOverlayGroupTap tap) {
    if (tap.overlayId != factOverlayId) {
      return;
    }
    if (_groupTapInFlight) {
      _pendingGroupTap = tap;
      return;
    }
    final MapOverlay? overlay = _latestOverlay;
    if (overlay == null) {
      return;
    }
    final MapHost host = ref.read(mapHostProvider);
    if (host.viewport == null) {
      // Vor dem ersten Layout der Kartenfläche entsteht keine Absicht: ohne
      // Fläche kann `rectFitZoom` nicht rechnen, siehe dort.
      return;
    }
    final List<MapOverlayPoint> candidates = factOverlayWithout(
      overlay,
      _nativeHiddenIds,
    ).points;
    if (candidates.isEmpty) {
      return;
    }

    _groupTapInFlight = true;
    reportDetached(
      host
          .projectToScreen(<MapPosition>[
            for (final MapOverlayPoint point in candidates) point.position,
            tap.position,
          ])
          .then((List<MapScreenPoint?> located) {
            final MapViewport? viewport = host.viewport;
            if (!mounted || viewport == null) {
              return;
            }
            if (_pendingGroupTap != null) {
              // Während diese Anfrage unterwegs war, ist schon ein neuerer
              // Tipp eingetroffen. Diese Antwort gehört zum veralteten Tipp,
              // siehe [_groupTapInFlight]; sie löst keine Absicht mehr aus,
              // das übernimmt gleich die Anfrage zum gemerkten Tipp.
              return;
            }
            final MapScreenPoint? tapAt = located.last;
            if (tapAt == null) {
              return;
            }
            final List<MapOverlayPoint> selected = selectGroupMembers(
              candidates: candidates,
              candidateScreenPositions: located.sublist(0, candidates.length),
              tapScreenPosition: tapAt,
              radiusInStylePixels: factOverlayGrouping.radiusInScreenPixels,
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
            );
            if (selected.isEmpty) {
              ref
                  .read(diagnosticSinkProvider)
                  .report(DiagnosticEvent(groupTapFoundNoMembersEvent));
              return;
            }
            final MapPositionRect rect = MapPositionRect.enclosingOrNull(
              <MapPosition>[
                for (final MapOverlayPoint point in selected) point.position,
              ],
            )!;
            host.submitIntent(
              groupExpandIntent(rect: rect, viewport: viewport),
            );
          })
          .whenComplete(() {
            _groupTapInFlight = false;
            if (!mounted) {
              return;
            }
            final MapOverlayGroupTap? pending = _pendingGroupTap;
            if (pending != null) {
              _pendingGroupTap = null;
              _onGroupTap(pending);
            }
          }),
      origin: 'discovery.group_tap',
    );
  }

  /// Gleicht ab, welche Fakten aus der nativen Liste fallen.
  ///
  /// Zwei Auslöser, und welcher zuerst kommt, entscheidet niemand: eine neue
  /// Ortung und das Überqueren der Gruppierungsgrenze. Deshalb steht die
  /// vollständige Bedingung an einer Stelle statt an zweien, genau wie bei
  /// [_deliverPendingSkyFall] und [_deliverOverlay].
  ///
  /// **Ohne Änderung passiert nichts.** Jeder Aufruf von `setOverlay` schiebt
  /// das vollständige GeoJSON über den Plattformkanal; bei fünf Ortungen je
  /// Sekunde wäre das fünfmal je Sekunde die ganze Sammlung, ohne dass sich
  /// etwas geändert hätte.
  void _syncAnimatedIds() {
    final Set<String> next = _animationRuns
        ? ref.read(factProximityProvider).ids
        : const <String>{};
    if (setEquals(next, _animatedIds)) {
      return;
    }
    _animatedIds = next;
    _deliverOverlay();
  }

  /// Eine neue Ortung ist angekommen.
  ///
  /// Genau **eine** Absicht je Ortung, wie in der Quelle: der erste Fix löst
  /// den Sky-Fall aus (`screen-map.jsx:2622`), jeder weitere das GPS-Folgen
  /// (`:2653-2676`). Der Zweig `isFirst` dort trennt beide.
  void _onLocationChange(UserLocationState? previous, UserLocationState next) {
    if (next.acceptedFixes == (previous?.acceptedFixes ?? 0)) {
      return;
    }
    if (!_skyFallDone) {
      _deliverPendingSkyFall();
      return;
    }
    final DevicePosition? fix = next.fix;
    if (fix == null || !_canSteer) {
      return;
    }
    ref
        .read(mapHostProvider)
        .submitIntent(userPositionFollowIntent(mapPositionOf(fix)));
  }

  /// Ob ein Flugwunsch an die Stelle des Sky-Falls tritt.
  bool _flightTakesOver = false;

  /// Gibt den Sky-Fall ab, sobald er abgegeben werden kann.
  ///
  /// Drei Auslöser rufen das: eine neue Ortung, die erste Kamerameldung und
  /// das Sichtbarwerden des Zweigs. Welcher zuerst kommt, ist offen, und
  /// deshalb steht die vollständige Bedingung an einer Stelle statt an dreien.
  ///
  /// **Er passiert genau einmal.** [_skyFallDone] wird gesetzt, bevor die
  /// Absicht abgegeben wird; ein zweiter Auslöser im selben Zug fände den
  /// Riegel schon oben.
  ///
  /// Abgegeben wird auf die **neueste** Ortung und nicht auf die erste. Die
  /// Quelle hat diesen Fall nicht, weil sie den Sky-Fall nie aufhebt; wer eine
  /// Minute nach dem ersten Fix zurück auf die Karte wechselt, soll dorthin
  /// fallen, wo er steht, und nicht dorthin, wo er stand.
  void _deliverPendingSkyFall() {
    if (_skyFallDone || !_canSteer) {
      return;
    }
    // Wer schon woandershin will, fällt nicht mehr: der Sky-Fall überschriebe
    // den Flug.
    if (_flightTakesOver) {
      _skyFallDone = true;
      _armSettle(factFlightDuration + mapSettleCalm);
      return;
    }
    final DevicePosition? fix = ref.read(userLocationProvider).fix;
    if (fix == null) {
      return;
    }
    _skyFallDone = true;
    ref.read(mapHostProvider).submitIntent(skyFallIntent(mapPositionOf(fix)));
    // P33: das Tutorial beginnt erst, wenn der Flug vorbei ist und die Karte
    // kurz ruhig stand (`7ec853f`). Vorher stehen Figur und Ballons nicht an
    // ihrem Platz, und der Spot zeigte ins Leere.
    _armSettle(skyFallDuration + mapSettleCalm);
  }

  /// Ob eine Absicht jetzt überhaupt etwas bewirken kann.
  bool get _canSteer => _mapIsAlive && _branchIsActive;

  /// Wo die Kamera steht, oder `null`, solange keine Karte lebt.
  ///
  /// Die Abfrage von [_mapIsAlive] steht davor, damit ohne Karte kein
  /// `map.host.missing` entsteht, siehe dort.
  MapCameraView? get _camera =>
      _mapIsAlive ? ref.read(mapHostProvider).camera : null;

  /// Die letzte Ortung als Kartenpunkt, oder `null`.
  MapPosition? get _target {
    final DevicePosition? fix = ref.read(userLocationProvider).fix;
    return fix == null ? null : mapPositionOf(fix);
  }

  /// Holt die Kamera zum Nutzer zurück, `recenter` (`screen-map.jsx:4717`).
  void _recenterOnUser() {
    final MapCameraView? camera = _camera;
    final MapPosition? target = _target;
    if (camera == null || target == null) {
      return;
    }
    ref
        .read(mapHostProvider)
        .submitIntent(recenterIntent(target: target, currentZoom: camera.zoom));
  }

  /// Kurzer Druck auf den Kompass (`screen-map.jsx:3175-3185`).
  ///
  /// Auch ohne Ortung ein Befehl, weil er das Einrasten der Blickrichtung
  /// unbedingt löst; die Begründung steht bei [compassTapIntent].
  void _onCompassTap() {
    final MapCameraView? camera = _camera;
    if (camera == null) {
      return;
    }
    final MapHost host = ref.read(mapHostProvider);
    final MapPosition? target = _target;
    // P26c, `screen-map.jsx:4738-4749`: folgt die Kamera, schaltet der Knopf
    // die Ausrichtung um; sonst holt er sie zurück.
    if (target == null || !host.followsUser) {
      host.submitIntent(
        compassTapIntent(currentZoom: camera.zoom, target: target),
      );
      return;
    }
    final MapOrientation next = ref.read(mapOrientationProvider).toggled;
    unawaited(ref.read(mapOrientationProvider.notifier).toggle());
    host.submitIntent(
      orientationToggleIntent(
        bearing: next == MapOrientation.north ? 0 : _smoothedBearing.degrees,
      ),
    );
  }

  /// Es wurde gesammelt, `onCollectFact` in `screen-map.jsx:3069`.
  ///
  /// Die Figur jubelt, und gebucht wird über [bookFactCollect]: lokale
  /// Sammlung, `collect_fact` mit der Ortung, Stand vom Server.
  ///
  /// **Eine nicht lesbare Kennung sammelt nichts**, dieselbe Regel wie in
  /// [_onOpenFact] und aus demselben Grund: die Kennungen setzt
  /// `factOverlayOf` selbst aus `Fact.id`, ein Fehlschlag wäre also ein
  /// Verdrahtungsfehler. Er wird dort gemeldet, wo er auffällt, und nicht
  /// zweimal; deshalb steht hier keine eigene Meldung.
  void _onFactCollected(String factId, DevicePosition? fix) {
    final int? id = int.tryParse(factId);
    if (id == null) {
      return;
    }
    // P30: die Figur jubelt, zugleich mit dem Münzflug, wie in der Quelle
    // direkt nach `setCollectAnim` (`screen-map.jsx:4906`).
    _cheers.value++;
    // In `fact_collect_booking.dart`, weil auch die Akte sammelt (P38).
    bookFactCollect(
      ref,
      factId: id,
      fix: fix,
      messenger: ScaffoldMessenger.maybeOf(context),
    );
  }

  /// Das Fakt-Blatt öffnen, `onSelectFact` in `screen-map.jsx:3075`.
  ///
  /// ## Der einzige Einstieg in `FactRoute`, und er trägt die Bedingung
  ///
  /// `app_routes.dart` hält an der Route fest, dass die Akte niemals ohne
  /// räumliche Nähe erreichbar sein darf, mit dem Wortlaut des Fixes aus der
  /// Quelle. Dieser Aufruf ist der erste und einzige Einstieg, und er liegt
  /// hinter `decideFactTap`: hierher kommt nur, wer innerhalb des
  /// Sammelradius getippt hat, mit einer Ortung. Ein schon gesammelter Fakt
  /// geht unter derselben Bedingung gleich auf, ohne Sammeln (P101). Wer einen
  /// zweiten Einstieg legt, muss dieselbe Bedingung mitbringen.
  ///
  /// Die Kennung kommt als Zeichenkette aus der Überlagerung, weil GeoJSON
  /// nur Zeichenketten trägt; hier wird sie in die Zahl der Route
  /// zurückverwandelt. **Ein nicht lesbarer Wert öffnet nichts**, statt mit
  /// einem `!` abzustürzen: die Kennungen setzt `factOverlayOf` selbst aus
  /// `Fact.id`, ein Fehlschlag wäre also ein Verdrahtungsfehler und keine
  /// Nutzereingabe, und ein Absturz auf der Karte wäre die teuerste Art, ihn
  /// zu melden.
  void _onOpenFact(String factId) {
    final int? id = int.tryParse(factId);
    if (id == null) {
      ref
          .read(diagnosticSinkProvider)
          .report(
            DiagnosticEvent(MapPage.unreadableFactIdEvent, <String, String>{
              'factId': factId,
            }),
          );
      return;
    }
    widget.onOpenFact?.call(id);
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(mapModeProvider);
    final bool isPlanningTour = ref.watch(mapIsPlanningTourProvider);
    ref.listen(userLocationProvider, _onLocationChange);
    // **Zuhören und nicht beobachten.** Wer in Reichweite ist, ändert an
    // diesem Bildschirm nichts Sichtbares; es entscheidet allein darüber,
    // welche Punkte nativ liegen. Ein `watch` baute das ganze Top-Chrome bei
    // jeder Ortung neu.
    ref.listen(factProximityProvider, (
      FactProximity? previous,
      FactProximity next,
    ) {
      _syncAnimatedIds();
    });
    // **Nur die Frage, ob es überhaupt eine Ortung gibt, und nicht welche.**
    // Ohne `select` baute sich das ganze Top-Chrome bei jeder Ortung neu, also
    // bis zu fünfmal je Sekunde, obwohl sich daran nichts ändert.
    final bool hasFix = ref.watch(
      userLocationProvider.select((state) => state.fix != null),
    );
    final double huntBottom = mapCardBottom(
      MediaQuery.paddingOf(context).bottom,
    );

    final Size screen = MediaQuery.sizeOf(context);
    final ({double left, double right}) huntSides = mapCardSides(
      screenWidth: screen.width,
      screenHeight: screen.height,
      inset: 12,
    );

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.mapSurface,
        // P65: Himmel und Vignette über dem Kartenbild, unter allem, was
        // Flutter selbst auf die Karte setzt. Begründung im Kopf von
        // `map_atmosphere.dart`.
        const MapAtmosphere(),
        // P65: die Stadtkugeln unter Zoom 11, wo keine Ballons stehen. Unter
        // den Ballons und der Karte unten, wie die Marker der Quelle.
        // Beim Einrichten eines Rundgangs lägen sie auf dessen Punkten.
        if (!isPlanningTour) const MapCityOrbs(),
        // P44d: die gekaufte Spur. Zeichnet nichts in Flutter, sie liegt als
        // Linie in der Karte und damit hinter der Figur.
        const MapWalkTrailLine(),
        // **Unmittelbar über der Kartenfläche und im selben `Stack`.** Die
        // Bildschirmlagen, die das Karten-SDK liefert, zählen ab der linken
        // oberen Ecke **der Karte** (`controller.dart:1779`); ein Rahmen
        // dazwischen verschöbe jeden Ballon und jede Münze. Und unter dem
        // Top-Chrome, damit ein wachsender Ballon nicht über die Stadt-Pille
        // läuft.
        //
        // `FactCollectOverlay` enthält `FactBalloonOverlay`, es steht hier
        // also nicht zusätzlich. Warum die beiden zusammengehören, steht im
        // Kopf von `fact_collect_overlay.dart`: ein naher Ballon liegt nicht
        // nativ, sein Tipp kommt deshalb aus dem Zeichner und nicht aus
        // `MapHost.pointTaps`.
        FactCollectOverlay(
          // Der eigene Standort als Figur liegt **in** der
          // Sammel-Überlagerung, über den Ballons und dem Ziel-Pin, unter
          // Münzflug und Karte (P30). Begründung dort bei `userMarker`.
          //
          // Im selben `Stack` wie die Kartenfläche, aus demselben Grund wie
          // die Ballons: die Bildschirmlagen des SDK zählen ab der linken
          // oberen Ecke **der Karte**.
          //
          // Hereingereicht und nicht hier gebaut, derselbe Grund wie bei
          // [mapSurface]: die Figur liegt wegen Regel 19 in
          // `map/presentation/avatar/`, und Regel 18 lässt einem Feature von
          // dort nur `map/domain/` sehen.
          userMarker: widget.userMarker?.call(
            UserMarkerCues(
              headingDegrees: _beamHeading,
              cheers: _cheers,
              onTap: _onAvatarTap,
              tapLabel: ref.watch(appStringsProvider).text('map.avatarTapAria'),
            ),
          ),
          // P134: Er beobachtet die Einladung selbst, dieser Bildschirm baut
          // dafür nie neu.
          dailyCircle: switch (widget.onOpenDaily) {
            final VoidCallback open
                when widget.discoverSheet == null &&
                    !ref.watch(mapHasTourProvider) =>
              MapDailyCircle(onOpen: open),
            _ => null,
          },
          ownStories: widget.ownStories,
          storyPrompt: widget.storyPrompt,
          nudge: widget.nudge,
          onOpenDaily: widget.discoverSheet == null ? widget.onOpenDaily : null,
          onHideDailyToday: widget.onHideDailyToday,
          onlyWhenNeeded: widget.discoverSheet != null,
          coinAmount: MapPage.collectCoinAmount,
          onCollected: _onFactCollected,
          onOpenFact: _onOpenFact,
        ),
        // Meldet den Tutorial-Anker `DiscoveryAnchors.balloon` an, ohne selbst
        // etwas zu zeichnen; siehe `discovery_balloon_anchor.dart`. Nach
        // `FactBalloonOverlay`, damit beide dieselbe Kartenfläche als
        // Bezugspunkt für ihre Bildschirmlagen haben.
        const DiscoveryBalloonAnchor(),
        // P83: der Kartennachweis, immer sichtbar. Er weicht jeder Karte unten
        // aus (E-754).
        ExcludeSemantics(
          // Dann liegt das Blatt darüber und trägt einen eigenen.
          excluding: isPlanningTour,
          child: const MapCredit(),
        ),
        // Die Jagd-Pille, `screen-map.jsx:1011-1135`: über der Tab-Leiste und
        // unter dem Top-Chrome, wie die Quelle sie zeigt. **Vor**
        // `MapTopChrome` im Baum, damit das Chrome bei einer zufälligen
        // Überlappung sichtbar bleibt (Malreihenfolge = Reihenfolge im Baum,
        // wie im Klassenkommentar von `MapTopChrome` begründet).
        //
        // **Eine gemessene Abweichung in der Malreihenfolge, ohne sichtbare
        // Folge.** Die Quelle staffelt: Ballons im
        // Kartencontainer auf `zIndex:0` (`:3086`), Jagd-Pille auf 50
        // (`:1074`), Mini-Vorschau auf 60 (`:3845`), Münzflug auf 70
        // (`:1183`). Hier liegt die Pille **über** Karte und Münzflug,
        // weil `FactCollectOverlay` beide zusammen mit den Ballons trägt und
        // die Ballons unten bleiben müssen. Die Karte zum Ballon sitzt auf
        // derselben Höhe wie die Pille, aber `FactCollectOverlay` zeigt sie
        // während einer Jagd gar nicht, wie die Quelle (`!activeHunt`,
        // `screen-map.jsx:5924`). Übrig bleibt der Münzflug unter der Pille,
        // wenn während einer Jagd gesammelt wird.
        if (widget.huntOverlay case final Widget pill)
          Positioned(
            left: huntSides.left,
            right: MapTopChrome.cardRightInset(
              context,
              bottomOffset: huntBottom,
              inset: huntSides.right,
            ),
            bottom: huntBottom,
            child: AnchorTarget(
              anchorId: DiscoveryAnchors.gameCard,
              child: pill,
            ),
          ),
        // P36: GPS-Status-Pille oben. Über Ballons, Karte zum Ballon und
        // Jagd-Pille (`zIndex` 45 in der Quelle), unter dem Top-Chrome und
        // seinen Blasen.
        const LocationStatusLayer(),
        ?widget.tourPin,
        MapTopChrome(
          cityName:
              ref
                  .watch(currentCityProvider)
                  ?.nameIn(ref.watch(appLanguageProvider).code) ??
              ref.watch(appStringsProvider).text('map.cityNone'),
          // E-330: ohne Netz der letzte bekannte Stand, sonst ein Strich.
          coins: ref.watch(knownProgressProvider)?.coinBalance,
          level: ref.watch(knownLevelProvider)?.level,
          levelPercent: ref.watch(knownLevelProvider)?.percent ?? 0,
          // P35: die Level-Blase rechnet „Noch N Geschichten“ aus der
          // XP-Zahl, die auch Level und Prozent liefert.
          xp: ref.watch(knownProgressProvider)?.xp,
          onShowAllLevels: widget.onShowLevelPath,
          onOpenKiosk: widget.onOpenKiosk,
          isGuest: ref.watch(progressionAccountProvider) == null,
          onCreateAccount: widget.onCreateAccount,
          isPlanning: widget.isPlanning,
          mode: mode,
          showModeToggle:
              MapMode.switcherVisible ||
              ref.watch(tourIsOnProvider) && !ref.watch(tourUnderwayProvider),
          tourReady: ref.watch(tourIsReadyProvider),
          onModeSelected: ref.read(mapModeProvider.notifier).select,
          // `null`, solange es keine Ortung gibt: dann zeigt die Quelle nicht
          // einmal einen Zeiger (`cursor: userPos ? pointer : default`,
          // `screen-map.jsx:3112`), und `recenter` kehrte ohnehin sofort
          // zurück (`:2978-2979`).
          onCityTap: widget.onShowCities,
          // Der Kompass ist immer bedienbar, auch ohne Ortung: der Tipp löst
          // unbedingt das Einrasten der Blickrichtung (`:3182`).
          onCompassTap: _onCompassTap,
          compassSymbol: _compassSymbol(hasFix: hasFix),
          // Die Nadel dreht weiterhin gegen die **Kartenblickrichtung**
          // (`:1792`) und nicht gegen den Rohwert des Kompasses; das ist ein
          // Unterschied und keine Doppelung mit dem Kompass-Folgen seit
          // Schritt 14 Teil 2. Der Gerätekompass (`:2805-2840`, [_onHeading])
          // lässt die Karte seiner Richtung folgen, aber nur, wenn die
          // Winkel-Totzone und das Gate es zulassen; wie weit die Karte
          // wirklich gedreht hat, kommt unverändert aus dem Kamerastrom, den
          // dieser Bildschirm ohnehin abonniert, und genau den zeigt die
          // Nadel.
          bearingDegrees: _bearingDegrees,
          // Der Wachhund meldet einen toten Kompass, siehe
          // [_checkCompassAlive].
          isCompassDead: _isCompassDead,
          // P36: `mapDark = theme === 'dark'` (`screen-map.jsx:2168`).
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
        ?widget.discoverSheet,
        // Die Standort-Erklärkarte über dem Top-Chrome (J173).
        const LocationPrimeLayer(),
        ?widget.tourOverlay,
      ],
    );
  }

  /// Die Standarduhr des Kompass-Wachhunds: eine laufende [Stopwatch], die
  /// dieser Zustand selbst anlegt. Wortgleiches Vorbild:
  /// `MapCameraHost._stopwatchClock` in `map/presentation/map_camera_host.dart`.
  static Duration Function() _stopwatchClock() {
    final Stopwatch watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}
