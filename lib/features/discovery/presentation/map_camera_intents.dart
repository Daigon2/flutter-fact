/// Die Kameraabsichten des Kartenbildschirms, als reine Funktionen.
///
/// Sieben Anlässe, keine Zeile Oberfläche: Sky-Fall, GPS-Folgen,
/// Neuzentrieren, der harte Reset, der Tipp auf eine Gruppe, das Folgen der
/// Kompass-Blickrichtung und die Übersicht von „Weg zeigen“
/// ([wayOverviewIntent]). Jede Funktion
/// nimmt entgegen, was sie wissen muss, und gibt eine Absicht zurück. Ob sie
/// ausgeführt wird, entscheidet der Karten-Host mit `decideMapCameraIntent`.
///
/// ## Warum das in `presentation/` liegt und nicht in `domain/`
///
/// Weil es in `discovery/domain/` nicht liegen **kann**: Gate 6 des
/// Prüfskripts lässt in einer Feature-Domäne nur `dart:`-Importe und Dateien
/// derselben Feature-Domäne zu, und diese Datei lebt von `map/domain/`.
/// `discovery/application/` wäre erlaubt, entstünde aber allein für diese
/// Datei; ADR-002 lässt die Struktur mit der Komplexität wachsen, und
/// `discovery` hat heute nur `presentation/`. Vorbild ist
/// `map/presentation/map_auto_pitch.dart`: dieselbe Sorte reiner Rechnung,
/// ebenfalls in `presentation/`, ebenfalls ohne einen Flutter-Import.
///
/// ## Was hier bewusst fehlt
///
/// **Die zwischengespeicherte letzte Position.** Die Quelle legt jeden Fix in
/// `localStorage` ab (`screen-map.jsx:2648`), liest ihn beim Start wieder
/// (`:1663`) und startet damit sowohl die Startkamera (`:1668`) als auch den
/// Sky-Fall (`:1746-1747`, `map.once` auf `idle`). Dafür bräuchte es dauerhafte
/// Speicherung, die es im Neubau nicht gibt; ein Paket dafür wäre
/// freigabepflichtig. **Die Startkamera bleibt deshalb die Rückfallstadt, bis
/// der erste Fix kommt** (`MapPage.placeholderCamera`), und der Sky-Fall hat
/// genau einen Auslöser statt zwei.
///
/// **Der Auslöser, ab dem diese Auslassung fällt:** die erste Entscheidung
/// über dauerhafte Speicherung auf dem Gerät. Dann ist es eine gespeicherte
/// Position, eine geänderte Startkamera und ein zweiter Aufrufer für
/// [skyFallIntent], und keine Zeile hier ändert sich.
///
/// **Der Abbruch per `stop()` beim harten Reset** (`:3164`) ist eine
/// Paketlücke, die in `map/domain/map_camera_intent.dart` festgehalten ist.
///
/// **Das Kamera-Padding von 320 Pixeln** (`:779`) sitzt seit P123 im
/// Karten-Host (`mapFocusHeightShare`). Ein Ziel hier heißt also „steht bei
/// 64 % der Höhe“ und nicht mehr „steht in der Bildmitte“; Gruppe und Übersicht
/// rechnen das ein.
library;

import 'dart:math' as math;

import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_fit.dart';
import 'package:fact_app/map/domain/map_camera_gate.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_viewport.dart';

/// Der Heimatzoom der Karte, `MAP_HOME_ZOOM` in `screen-map.jsx:753`.
///
/// Sky-Fall und „zurück zu mir“ landen beide hier. Die PWA kam in drei
/// Schritten von 16,5 dorthin (`7e9be61`, `a93995f`, `168abf0`), siehe
/// `docs/rebuild/p26-kamera.md`.
const double mapHomeZoom = 17.4;

/// Zoomstufe, auf die der Sky-Fall zufliegt: der Heimatzoom
/// (`screen-map.jsx:2989-3004`).
const double skyFallZoom = mapHomeZoom;

/// Neigung am Ende des Sky-Falls, in Grad. `screen-map.jsx:1735`.
///
/// **58 und nicht 65 oder 75**, dieselbe Falle wie bei der Auto-Neigung: der
/// Kommentar bei `:1752-1753` nennt noch die alten Werte, der Code sagt
/// `pitch: 58` mit dem Zusatz „(vorher 65 = zu steil, zu viel Himmel)".
const double skyFallPitch = 58;

/// Blickrichtung am Ende des Sky-Falls, in Grad. `screen-map.jsx:1736`.
///
/// Ausgeschrieben und nicht weggelassen: `bearing: 0` steht in der Quelle, und
/// ein weggelassenes Feld hieße nach [MapCameraChange] „Blickrichtung
/// behalten". Der Sky-Fall dreht die Karte also ausdrücklich nach Norden.
const double skyFallBearing = 0;

/// Wie lange der Sky-Fall dauert.
///
/// **Diese Zahl ist geschätzt und steht in keiner Quelle.** Die Quelle steuert
/// ihren Flug über `speed: 4.2` und `curve: 1.2` (`screen-map.jsx:1737-1738`),
/// und `maplibre_gl 0.26.2` hat dafür kein Gegenstück: `animateCamera` kennt
/// ausschließlich eine [Duration]. Das ist bereits in
/// `map/domain/map_camera.dart` festgehalten, samt der Forderung, jede daraus
/// entstehende Dauer als Ersatzwert zu kennzeichnen. Hier ist sie.
///
/// **Wogegen zu messen wäre:** die PWA im Browser, Sky-Fall auslösen und die
/// Zeit von der ersten Bewegung bis zum Stillstand nehmen. Das Ergebnis hängt
/// zusätzlich von der Strecke ab, weil die Quelle mit einer Geschwindigkeit
/// und nicht mit einer Dauer rechnet; ein fester Wert kann das grundsätzlich
/// nicht abbilden.
///
/// Eine Herleitung wird hier **nicht** behauptet. Die einzige Randbedingung,
/// die wirklich aus dem Code folgt: solange die Animation läuft, unterdrückt
/// das Gate jede Dauerabsicht (Vorrangregel 3), eine sehr lange Dauer
/// verzögert also das erste GPS-Folgen. Und es ist eine Zeile.
const Duration skyFallDuration = Duration(milliseconds: 900);

/// Wie lange das GPS-Folgen für einen Schritt braucht.
///
/// `screen-map.jsx:2673`: `duration: 900` am `easeTo`.
const Duration followDuration = Duration(milliseconds: 900);

/// Wie lange das Neuzentrieren dauert, `screen-map.jsx:4717-4734`.
const Duration recenterDuration = Duration(milliseconds: 500);

/// Die Eröffnungsanimation auf den ersten Fix, `screen-map.jsx:1731-1739`.
///
/// Einmal-Absicht und kein Befehl: sie ist keine Nutzergeste, sondern die
/// Reaktion auf den ersten GPS-Fix. [MapCameraOneShot.yieldsToRunningAnimation]
/// bleibt beim Standard `false`, weil der Flug überschreibt, was gerade läuft.
///
/// ## Zwei Dinge der Quelle, die hier nicht auftauchen
///
/// **Der Riegel `skyFallDone`** (`:1726-1729`) steht nicht hier, sondern beim
/// Aufrufer. Eine reine Funktion kann sich nicht merken, dass sie schon einmal
/// gerufen wurde, und ein Modulzustand dafür wäre genau die Sorte versteckter
/// Zustand, die einen Test von der Reihenfolge seiner Nachbarn abhängig macht.
///
/// **Die 60 Millisekunden Verzögerung** (`:1730`, „Slight delay so the user
/// perceives starting high before falling") sind bewusst nicht nachgebaut. Sie
/// sorgen im Browser dafür, dass der Startzustand einmal gezeichnet ist, bevor
/// die Animation beginnt: dort kann der Sky-Fall im selben Umlauf ausgelöst
/// werden, in dem der Stil fertig lädt. Im Neubau zeichnet die Kartenfläche,
/// seit sie im Baum hängt, und die Absicht entsteht frühestens mit dem ersten
/// GPS-Fix, also viele Bilder später.
MapCameraOneShot skyFallIntent(MapPosition target) => MapCameraOneShot(
  change: MapCameraChange(
    center: target,
    zoom: skyFallZoom,
    bearing: skyFallBearing,
    pitch: skyFallPitch,
  ),
  motion: const MapCameraAnimated(skyFallDuration),
  origin: MapCameraIntentOrigin.discovery,
);

/// Die Karte folgt dem Nutzer, `screen-map.jsx:2665-2675`.
///
/// Die vier Eigenschaften stehen alle in einer Zeile der Quelle:
/// `if (!m.isEasing() && movedSinceCamera > 12 && sinceLastEase > 800)`
/// (`:2668`).
///
/// * **Totzone 12 Meter** und **Mindestpause 800 Millisekunden**, beide aus
///   [MapCameraThresholds], wo sie mit Fundstelle stehen.
/// * **Weicht keiner Geste.** `userInteracting` ist an dieser Stelle gar nicht
///   erreichbar, es ist eine lokale Variable im Closure des Kompass-Effekts
///   (`:2807`). Das ist keine Nachlässigkeit der Quelle, sondern der
///   Unterschied zur zweiten Dauerabsicht, siehe
///   [MapCameraFollow.yieldsToUserGesture].
/// * **Keine Winkel-Totzone**, weil diese Absicht die Blickrichtung nicht
///   anfasst. [MapCameraChange.changesBearing] ist damit `false`, und das
///   Einrasten der Blickrichtung hält sie nicht auf.
///
/// Sie verschiebt allein den Mittelpunkt. Zoom, Blickrichtung und Neigung
/// bleiben `null`, also unverändert, genau wie beim `easeTo` der Quelle.
MapCameraFollow userPositionFollowIntent(MapPosition target) => MapCameraFollow(
  kind: MapCameraFollowKind.userPosition,
  change: MapCameraChange(center: target),
  motion: const MapCameraAnimated(followDuration),
  origin: MapCameraIntentOrigin.discovery,
  yieldsToUserGesture: false,
  deadZoneMeters: MapCameraThresholds.followDeadZoneMeters,
  minPause: MapCameraThresholds.followMinPause,
);

/// Die Blickrichtung folgt dem Kompass, `screen-map.jsx:2834-2839`.
///
/// Die vier Bedingungen der Quelle stehen alle in einer Zeile:
/// `if (m && !m.isEasing() && !userInteracting && !manualBearingRef.current &&
/// bearingDelta > 1.5) { m.setBearing(smoothBearing); }` (`:2837-2838`).
///
/// * **Keine Winkel-Totzone hier, ausdrücklich.** Die 1,5° stehen bereits als
///   [MapCameraThresholds.bearingDeadZoneDegrees] und gehen als
///   [MapCameraFollow.bearingDeadZoneDegrees] mit; das Gate prüft sie, diese
///   Funktion tut es **nicht**. Genau das steht im Auftrag dieser Datei: eine
///   Absicht entstehen zu lassen, nicht zu entscheiden, ob sie durchkommt.
/// * **Weicht einer Geste**, anders als das GPS-Folgen. `!userInteracting`
///   steht in der Bedingung (`:2837`), und der Kommentar direkt darüber
///   (`:2833-2834`) nennt die Folge des Weglassens: „Without this, 60Hz
///   setBearing interrupts user gestures and blocks pinch-zoom-out."
/// * **`MapCameraImmediate` und keine Animation, und das ist keine Vermutung:
///   die Quelle ruft `m.setBearing(...)` (`:2838`), und [MapCameraMotion]
///   nennt `setBearing` wörtlich als das Gegenstück zu [MapCameraImmediate]**
///   (`map_camera.dart:176-177`, „Entspricht `jumpTo` und `setBearing` der
///   Quelle"). Ein `MapCameraAnimated` wäre für diesen Strom ohnehin die
///   falsche Wahl: er liefert bis zu 60 neue Zielwerte je Sekunde, und jede
///   neue Ausgabe unterbräche eine noch laufende Animation, bevor sie zu
///   sehen war. Eine Animation, die nie zu Ende läuft, ist keine.
///
/// Nur die Blickrichtung ändert sich. Mittelpunkt, Zoom und Neigung bleiben
/// `null`, also unverändert, dasselbe Prinzip wie bei [userPositionFollowIntent]
/// mit vertauschten Rollen: dort ändert sich nur der Mittelpunkt.
///
/// **Die Glättung ist nicht Teil dieser Funktion.** [bearing] kommt bereits
/// geglättet an, siehe `lib/map/domain/bearing_smoothing.dart`
/// (`SmoothedBearing`). Diese Funktion weiß nichts von einem Rohwert und baut
/// aus einer Zahl eine Absicht, dasselbe Verhältnis wie zwischen
/// `map_camera_gate.dart`s Uhr-losen Schwellen und dem Aufrufer, der die Uhr
/// tatsächlich liest.
MapCameraFollow compassBearingFollowIntent({required double bearing}) =>
    MapCameraFollow(
      kind: MapCameraFollowKind.compassBearing,
      change: MapCameraChange(bearing: bearing),
      motion: const MapCameraImmediate(),
      origin: MapCameraIntentOrigin.discovery,
      yieldsToUserGesture: true,
      bearingDeadZoneDegrees: MapCameraThresholds.bearingDeadZoneDegrees,
    );

/// Was das Neuzentrieren an der Kamera ändert, `screen-map.jsx:4717-4734`.
///
/// Der Heimatzoom und Norden oben. Früher galt `max(zoom, 15)` ohne
/// Richtung. [currentZoom] bleibt im Vertrag, aus der Zeit vor P26a.
///
/// **Die eine Ausnahme ist [zoomBeforeOverview]** (P27b): wer aus der
/// Übersicht von „Weg zeigen“ zurückkehrt, landet auf dem Zoom von vorher,
/// `zoomBeforeOverviewRef` in `screen-map.jsx:4724-4725`. Ohne ihn der
/// Heimatzoom.
///
/// Eigene Funktion, weil zwei Absichten sie teilen: die Stadt-Pille
/// ([recenterIntent]) und der kurze Druck auf den Kompass
/// ([compassTapIntent]). In der Quelle rufen beide dieselbe Funktion
/// `recenter` (`:3106` und `:3183`), und die Ränge unterscheiden sich trotzdem.
MapCameraChange recenterChange({
  required MapPosition target,
  required double currentZoom,
  double? zoomBeforeOverview,
}) => MapCameraChange(
  center: target,
  zoom: zoomBeforeOverview ?? mapHomeZoom,
  bearing: 0,
);

/// Neuzentrieren, ausgelöst von der Stadt-Pille (`screen-map.jsx:3106`).
///
/// **Einmal-Absicht und kein Befehl, und das ist der Unterschied zum Kompass.**
/// Die Pille ruft `recenter` und sonst nichts; sie fasst `manualBearingRef`
/// nicht an. Ein [MapCameraCommand] hier wäre die bequeme Verallgemeinerung
/// „jeder Tipp ist ein Nutzerbefehl", und sie wäre falsch: das Lösen des
/// Einrastens gilt nur für [MapCameraCommand], die Pille löste damit eine
/// Sperre, die nur der Kompassknopf lösen darf (`map_camera_gate.dart`,
/// `releasesBearingLock`).
///
/// Die Quelle ruft die Pille ohne Position gar nicht wirksam auf: `recenter`
/// kehrt bei fehlender Position sofort zurück (`:2978-2979`), und die Pille
/// zeigt dann nicht einmal einen Zeiger (`cursor: userPos ? pointer :
/// default`, `:3112`). Deshalb nimmt diese Funktion eine nicht-nullbare
/// Position: wo es keine gibt, entsteht kein Rückruf, siehe
/// `MapTopChrome.onCityTap`.
MapCameraOneShot recenterIntent({
  required MapPosition target,
  required double currentZoom,
  double? zoomBeforeOverview,
}) => MapCameraOneShot(
  change: recenterChange(
    target: target,
    currentZoom: currentZoom,
    zoomBeforeOverview: zoomBeforeOverview,
  ),
  motion: const MapCameraAnimated(recenterDuration),
  origin: MapCameraIntentOrigin.discovery,
  resumesFollow: true,
);

/// Kurzer Druck auf den Kompass, `screen-map.jsx:3175-3185`.
///
/// Zwei Wirkungen in dieser Reihenfolge, und die zweite hängt an einer
/// Bedingung, die erste nicht:
///
/// 1. `manualBearingRef.current = false` (`:3182`), **unbedingt**. Das
///    Einrasten der Blickrichtung wird gelöst, auch wenn es keine Position
///    gibt.
/// 2. `recenter()` (`:3183`), das ohne Position sofort zurückkehrt.
///
/// Deshalb ist das ein [MapCameraCommand] mit `releasesBearingLock: true`, und
/// deshalb ist [target] nullbar. **`clearsFollowAnchor` bleibt `false`:** der
/// kurze Druck fasst `lastCameraPosRef` nicht an, nur der lange tut das
/// (`:3165`).
///
/// ## Die eine Abweichung, ohne Position
///
/// Gibt es keine Position, entsteht in der Quelle **gar kein** Kameraaufruf.
/// Hier entsteht trotzdem eine Absicht, weil das Einrasten nur über einen
/// Befehl lösbar ist und ein Befehl immer eine Bewegung mitbringt. Ihre
/// [MapCameraChange] ist leer, also „nichts ändern", und **der Host ruft den
/// Treiber dann gar nicht**: er führt die Nebenwirkungen des Befehls aus, das
/// Lösen des Einrastens, und lässt die Kamera stehen, wo sie ist
/// (`map/presentation/map_camera_host.dart`, `_touchesNothing`). An der Kamera
/// ist die Abweichung damit folgenlos.
///
/// **Hier stand einmal eine andere Begründung, und sie war falsch.** Sie
/// lautete, der Sprung auf die eigene Ist-Stellung sei unsichtbar und der
/// einzige messbare Unterschied, der verworfene Animationszustand, sei ohne
/// Position unerreichbar, „denn ohne Position gab es auch keinen Sky-Fall".
/// Die Aufzählung der Animationsquellen war unvollständig: **die Auto-Neigung
/// braucht keine Position** (`map/presentation/map_auto_pitch.dart`), sie
/// hängt am Zoom-Ende. Wer ohne Ortungsfreigabe zoomt und in diesen 300
/// Millisekunden den Kompass tippt, sah seine Neigung auf halbem Weg
/// einfrieren.
MapCameraCommand compassTapIntent({
  required double currentZoom,
  MapPosition? target,
}) => MapCameraCommand(
  change: target == null
      ? const MapCameraChange()
      : recenterChange(target: target, currentZoom: currentZoom),
  motion: target == null
      ? const MapCameraImmediate()
      : const MapCameraAnimated(recenterDuration),
  origin: MapCameraIntentOrigin.discovery,
  releasesBearingLock: true,
  clearsFollowAnchor: false,
  // Ohne Position bewegt der Tipp nichts und die Kamera bleibt frei.
  resumesFollow: target != null,
);

/// Der Kompass-Knopf schaltet die Ausrichtung um, während die Kamera folgt
/// (P26c, `screen-map.jsx:4738-4749`): in 500 ms auf [bearing], also 0 für
/// Norden oder die geglättete Blickrichtung. Ein Nutzerbefehl, der das
/// Einrasten löst, sonst bliebe die neue Wahl wirkungslos.
MapCameraCommand orientationToggleIntent({required double bearing}) =>
    MapCameraCommand(
      change: MapCameraChange(bearing: bearing),
      motion: const MapCameraAnimated(recenterDuration),
      origin: MapCameraIntentOrigin.discovery,
      releasesBearingLock: true,
      clearsFollowAnchor: false,
    );

/// Wie lange die Fahrt auf eine angetippte Gruppe dauert.
///
/// `02_Frontend/app/screen-map.jsx:2450` (Lese-Repo, Pfad in `CLAUDE.md`):
/// `map.easeTo({ ..., duration: 700 })`.
const Duration groupExpandDuration = Duration(milliseconds: 700);

/// Obergrenze der Zoomstufe, auf die eine angetippte Gruppe maximal fährt.
///
/// `02_Frontend/app/screen-map.jsx:2449`: `zoom: Math.min(zoom + 0.4, 18)`.
/// Die 18 ist die Obergrenze der Quelle selbst und unabhängig vom Rechteck
/// dieses Baus; [rectFitZoom] bekommt sie als eigenen Parameter `maxZoom` mit
/// und wendet sie auf die **geometrische** Zoomstufe an, nicht auf
/// `expansionZoom + 0,4` wie die Quelle, siehe der Entwurf zu Schritt 15,
/// Block 3, „Die Entscheidung, und wo sie von D-12s Vorhersage abweicht".
const double groupExpandMaxZoom = 18;

/// Tipp auf eine angetippte Gruppe, `screen-map.jsx:2439-2459`.
///
/// ## Ein Rechteck statt `getClusterExpansionZoom`
///
/// Die Quelle fragt das SDK selbst, auf welche Zoomstufe eine Gruppe
/// aufgeht (`getClusterExpansionZoom`), und fährt dorthin plus 0,4, gedeckelt
/// auf 18. `maplibre_gl 0.26.2` hat dafür kein Gegenstück: kein
/// `getClusterExpansionZoom`, kein `getClusterLeaves`. Stattdessen rechnet
/// dieser Bau vorab ein Rechteck aus den eigenen, geografisch genäherten
/// Gruppenmitgliedern (`fact_group_expand.dart`, `selectGroupMembers`) und
/// lässt [rectFitZoom] die Zoomstufe bestimmen, auf der dieses Rechteck
/// gerade noch ins Bild passt. [rect] und [viewport] kommen deshalb fertig
/// vom Aufrufer (`pages/map_page.dart`); diese Funktion selbst kennt weder
/// den Host noch eine Projektion.
///
/// [groupExpandMinZoom] (`fact_overlay.dart`) hebt das Ergebnis notfalls an:
/// die geometrische Zoomstufe kann niedriger ausfallen als jede Zoomstufe,
/// auf der MapLibre die Gruppe überhaupt noch zusammenfasst, etwa wenn die
/// Näherung wegen Kettenbildung zu wenige Punkte gewählt hat (siehe dort,
/// „Die Fehlerrichtung ist die sichere").
///
/// **`MapCameraOneShot` und kein `MapCameraCommand`.** Ein Tipp auf eine
/// Gruppe ist keine der beiden Kompass-Gesten, er darf das Einrasten der
/// Blickrichtung nicht lösen; dieselbe Begründung wie bei [recenterIntent].
///
/// **Neigung und Blickrichtung bleiben `null`, also unverändert, und das ist
/// hier ausdrücklich erwähnt, weil es der ganze Punkt dieses Baus ist.**
/// `CameraUpdate.newLatLngBounds` hätte beide auf 0 gezogen (siehe der
/// Entwurf zu Schritt 15, Block 3, „Die Entscheidung..."), diese Absicht
/// rührt sie gar nicht erst an: [MapCameraChange] lässt jedes ausgelassene
/// Feld, wie es ist, und hier werden nur [MapCameraChange.center] und
/// [MapCameraChange.zoom] gesetzt.
MapCameraOneShot groupExpandIntent({
  required MapPositionRect rect,
  required MapViewport viewport,
}) => MapCameraOneShot(
  change: MapCameraChange(
    center: rect.center,
    zoom: math.max(
      rectFitZoom(
        rect: rect,
        // Um den Punkt, auf den die Kamera schaut, ist nur so viel Höhe
        // nach oben wie nach unten frei (P123).
        viewport: MapViewport(
          widthInScreenPixels: viewport.widthInScreenPixels,
          heightInScreenPixels:
              viewport.heightInScreenPixels - viewport.topInsetInScreenPixels,
        ),
        maxZoom: groupExpandMaxZoom,
      ),
      groupExpandMinZoom,
    ),
  ),
  motion: const MapCameraAnimated(groupExpandDuration),
  origin: MapCameraIntentOrigin.discovery,
);

/// Ab welcher Entfernung „Weg zeigen“ die Kamera bewegt, in Metern.
///
/// `screen-map.jsx:4774-4776`: „Nahe Ziele (bis 250 m) nie anfliegen: die
/// Punkte führen hin, der Blick bleibt.“ Bis einschließlich 250 m bleibt die
/// Kamera, wo sie ist.
const double wayOverviewMinDistanceMeters = 250;

/// Ob „Weg zeigen“ bei [distanceInMeters] die Kamera in die Übersicht fahren
/// **darf**.
///
/// Die erste der beiden Bedingungen der Quelle. Die zweite, ob das Ziel
/// schon frei im Bild steht, ist [wayTargetFreeInView]; die Kamera fährt nur,
/// wenn beide es verlangen (`:4767-4776`). Die Entfernung allein genügt
/// nicht: die Karte steht auch ungefragt (P27c), und das Ziel kann dann
/// außerhalb des Bildes liegen.
bool wayOverviewMovesCameraAt(double distanceInMeters) =>
    distanceInMeters > wayOverviewMinDistanceMeters;

/// Ränder, innerhalb derer ein Ziel als „frei im Bild“ gilt, in Stilpixeln:
/// seitlich 24, oben 150 (Kopfzeile), unten die Karte zum Ballon und darüber
/// [wayCardGap].
const double wayTargetInViewSide = 24;

/// Siehe [wayTargetInViewSide].
const double wayTargetInViewTop = 150;

/// So viel Luft bleibt zwischen Ziel und Karte zum Ballon: ein ganzer Ballon.
const double wayCardGap = 40;

/// So hoch bleibt die Karte zwischen Kopfzeile und Karte zum Ballon mindestens
/// zu sehen. Mehr Platz nimmt die Karte zum Ballon auch bei großer Schrift
/// nicht, ihr Text lässt sich dann schieben (E-547).
const double wayStripMinHeight = 120;

/// Ob das Ziel von „Weg zeigen“ frei im Bild steht, `screen-map.jsx:4766-4772`:
/// `pt.x > 24 && pt.x < w - 24 && pt.y > 150 && pt.y < h - 280`.
///
/// **Unten zählt die echte Karte** ([coveredBelow]: von der Unterkante des
/// Bildschirms bis zu ihrer Oberkante) und nicht die feste 280 der Quelle: bei
/// großer Schrift ist sie mehr als doppelt so hoch, und dann stand das Ziel
/// dahinter (E-547).
///
/// [x] und [y] in **Stilpixeln**, also die Projektion schon durch das
/// Pixelverhältnis geteilt; [viewport] ist ohnehin in Stilpixeln. Wie
/// `MapScreenPoint` in Gerätepixeln umzurechnen ist, steht an
/// `FactBalloonOverlay._balloonAt`. Alle Grenzen ausschließend, wie in der
/// Quelle.
bool wayTargetFreeInView({
  required double x,
  required double y,
  required MapViewport viewport,
  required double coveredBelow,
}) =>
    x > wayTargetInViewSide &&
    x < viewport.widthInScreenPixels - wayTargetInViewSide &&
    y > wayTargetInViewTop &&
    y < viewport.heightInScreenPixels - coveredBelow - wayCardGap;

/// Wie lange die Fahrt in die Übersicht dauert, `mapFitOverview(…, 700)`
/// (`screen-map.jsx:4779`).
const Duration wayOverviewDuration = Duration(milliseconds: 700);

/// Höchster Zoom der Übersicht, `maxZoom: 17.5` (`screen-map.jsx:2620`).
const double wayOverviewMaxZoom = 17.5;

/// Höchste Neigung der Übersicht, `MAP_OVERVIEW_MAX_PITCH`
/// (`screen-map.jsx:2621`).
const double wayOverviewMaxPitch = 25;

/// Der obere Rand der Übersicht in Stilpixeln, `screen-map.jsx:2620`:
/// Kopfzeile und Knöpfe. Auf kleinen Bildschirmen wird er schmaler, siehe
/// [wayOverviewStripFor].
const double wayOverviewPaddingTop = 290;

/// So hoch soll der Streifen für den Weg sein, bevor die Knöpfe oben weichen.
const double _wayOverviewStripHeight = 100;

/// Der Streifen, in den die Übersicht Nutzer und Ziel stellt, als Zeilen von
/// oben: zwischen Kopfzeile und Karte zum Ballon.
///
/// Oben [wayOverviewPaddingTop], solange darunter 100 bleiben, sonst weniger bis
/// zur Kopfzeile. Unten immer über der echten Karte, siehe
/// [wayTargetFreeInView]; die Quelle rechnet fest 250. Passt beides nicht (ein
/// Bildschirm unter etwa 400 Höhe), geht die Karte zum Ballon vor.
({double top, double bottom}) wayOverviewStripFor({
  required double height,
  required double coveredBelow,
}) {
  final double bottom = height - coveredBelow - wayCardGap;
  if (bottom <= 0) {
    return (top: 0, bottom: height);
  }
  final double wanted = bottom - _wayOverviewStripHeight;
  final double top = wanted.clamp(wayTargetInViewTop, wayOverviewPaddingTop);
  return (top: bottom - top >= 40 ? top : math.max(0, wanted), bottom: bottom);
}

/// Siehe [wayOverviewPaddingTop], links und rechts gleich.
const double wayOverviewPaddingSide = 70;

/// Die Übersicht von „Weg zeigen“, `mapFitOverview` in
/// `screen-map.jsx:2610-2622`: Nutzer und Ziel zusammen ins Bild.
///
/// ## `fitBounds` nachgebaut
///
/// `maplibre_gl 0.26.2` kann `newLatLngBounds`, setzt dabei aber Neigung und
/// Blickrichtung auf 0, dieselbe Lücke wie bei [groupExpandIntent]. Die Quelle
/// behält die Blickrichtung ausdrücklich („fitBounds würde sonst nach Norden
/// drehen“) und deckelt die Neigung auf 25. Gerechnet wird deshalb selbst:
///
/// * **Zoom** mit [rectFitZoom] auf den Streifen aus [wayOverviewStripFor] und
///   die Breite minus 140, höchstens [wayOverviewMaxZoom].
/// * **Mittelpunkt** so, dass das Rechteck in diesem Streifen liegt. Der ist
///   weiter oben als der Punkt, auf den die Kamera schaut
///   ([MapViewport.focusYInScreenPixels]); sie sieht deshalb unter die Mitte des
///   Rechtecks.
/// * **Neigung** `min(jetzt, 25)`, **Blickrichtung** unverändert.
///
/// Gerechnet mit Neigung und Blickrichtung, dieselbe Lochkamera wie in
/// `picturePointOf`: der Streifen ist bei großer Schrift nur 80 hoch, da stünde
/// ein kleiner Fehler schon hinter der Karte (E-547).
///
/// **[MapCameraIntent.freesCamera]**, damit der nächste GPS-Fix die Übersicht
/// nicht zurückzieht; erst „zurück zu mir“ ([recenterIntent]) holt das
/// Folgen zurück.
MapCameraOneShot wayOverviewIntent({
  required MapPosition user,
  required MapPosition target,
  required MapViewport viewport,
  required double currentPitch,
  required double coveredBelow,
  double currentBearing = 0,
}) {
  final MapPositionRect rect = MapPositionRect.enclosingOrNull(<MapPosition>[
    user,
    target,
  ])!;
  final double paddedWidth =
      viewport.widthInScreenPixels - 2 * wayOverviewPaddingSide;
  final ({double top, double bottom}) strip = wayOverviewStripFor(
    height: viewport.heightInScreenPixels,
    coveredBelow: coveredBelow,
  );
  final double pitch = math.min(currentPitch, wayOverviewMaxPitch);
  final double sin = math.sin(pitch * math.pi / 180);
  final double cos = math.cos(pitch * math.pi / 180);
  final double distance = 1.5 * viewport.heightInScreenPixels;
  // Wie weit vor dem Punkt, auf den die Kamera schaut, der Boden in der
  // Bildzeile y liegt, in Stilpixeln: die Umkehrung von `picturePointOf`.
  double aheadAt(double y) {
    final double up = viewport.focusYInScreenPixels - y;
    return up / (cos - up * sin / distance);
  }

  final double near = aheadAt(strip.bottom);
  final double far = aheadAt(strip.top);
  final double zoom = rectFitZoom(
    rect: rect,
    viewport: MapViewport(
      // Unten im Streifen ist der Boden am nächsten und das Bild am schmalsten.
      widthInScreenPixels:
          (paddedWidth > 0 ? paddedWidth : viewport.widthInScreenPixels) *
          (distance + near * sin) /
          distance,
      heightInScreenPixels: far - near,
    ),
    maxZoom: wayOverviewMaxZoom,
    bearingInDegrees: currentBearing,
  );
  final MapPosition middle = rect.center;
  // Stilpixel nach Breitengrad: eine Welt von 512 · 2^zoom Pixeln umfasst
  // 360 Längengrad; in Nord-Süd-Richtung schrumpft ein Grad mit dem Kosinus
  // der Breite. Dieselbe Kachelgröße wie in [rectFitZoom].
  // Wie weit die Kamera im Bild nach oben sieht, negativ heißt nach unten. Oben
  // im Bild liegt die Blickrichtung, nicht immer Norden.
  final double shiftInPixels = -(near + far) / 2;
  final double bearing = currentBearing * math.pi / 180;
  final double degreesPerPixel =
      360 *
      math.cos(middle.latitude * math.pi / 180) /
      (512 * math.pow(2, zoom));
  return MapCameraOneShot(
    change: MapCameraChange(
      center: MapPosition(
        latitude:
            middle.latitude +
            shiftInPixels * math.cos(bearing) * degreesPerPixel,
        longitude:
            middle.longitude +
            shiftInPixels *
                math.sin(bearing) *
                degreesPerPixel /
                math.cos(middle.latitude * math.pi / 180),
      ),
      zoom: zoom,
      pitch: pitch,
    ),
    motion: const MapCameraAnimated(wayOverviewDuration),
    origin: MapCameraIntentOrigin.discovery,
    freesCamera: true,
  );
}

/// Zoom beim Flug in eine Stadt, `zoom: 14.5` (`screen-map.jsx:4712`): die
/// Stadt als Ganzes, mit ihren Gruppen.
const double cityFlightZoom = 14.5;

/// Dauer des Flugs in eine Stadt, `duration: 1600`.
const Duration cityFlightDuration = Duration(milliseconds: 1600);

/// Zoom beim Flug zu einem Fakt (`screen-map.jsx:4193-4211`).
const double factFlightZoom = 17;

/// Dauer des Flugs zu einem Fakt.
const Duration factFlightDuration = Duration(milliseconds: 1200);

/// Der Flug in eine Stadt (P42).
///
/// `freesCamera` wie `setCamMode('free')` in der Quelle: ohne ihn holte die
/// nächste Ortung die Kamera sofort aus der fremden Stadt zurück.
MapCameraOneShot cityFlightIntent(MapPosition target) =>
    _flightIntent(target, zoom: cityFlightZoom, duration: cityFlightDuration);

/// Der Flug zu einem Fakt aus dem Stadt-Intro (P43).
MapCameraOneShot factFlightIntent(MapPosition target) =>
    _flightIntent(target, zoom: factFlightZoom, duration: factFlightDuration);

MapCameraOneShot _flightIntent(
  MapPosition target, {
  required double zoom,
  required Duration duration,
}) => MapCameraOneShot(
  change: MapCameraChange(center: target, zoom: zoom),
  motion: MapCameraAnimated(duration),
  origin: MapCameraIntentOrigin.discovery,
  freesCamera: true,
);
