/// Der Karten-Host: er führt den Zustand, den `maplibre_gl 0.26.2` nicht
/// hergibt, und entscheidet mit der Domäne über jede Kameraabsicht.
///
/// ## Warum das ein eigenes Objekt ist und kein `State`
///
/// **Im Widget-Test entsteht nie ein `MapLibreMapController`.**
/// `MapLibreMap.build` gibt auf Android eine Plattform-Ansicht zurück
/// (`method_channel_maplibre_gl.dart:133-185`), ohne Plattformkanal läuft
/// `onPlatformViewCreated` nie, und damit erzeugt `maplibre_map.dart:390-418`
/// keinen Controller. Läge die Buchführung im `State` des Kartenwidgets, wäre
/// sie ausschließlich auf einem Gerät prüfbar: kein Test könnte zeigen, dass
/// `null` von `animateCamera` den Animationszustand stehen lässt, und genau
/// daran hängt auf iOS, ob die Karte überhaupt noch dem GPS folgt.
///
/// Dieses Objekt kennt deshalb kein Flutter-Widget und keinen `BuildContext`.
/// Es spricht über [MapCameraDriver] mit dem SDK und bekommt seine Zeit als
/// Funktion. Beides ist im Test ersetzbar.
library;

import 'dart:async';
import 'dart:math';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_gate.dart';
import 'package:fact_app/map/domain/map_camera_horizon.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_picture.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/domain/map_screen_point.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/map/presentation/map_auto_pitch.dart';
import 'package:fact_app/map/presentation/map_camera_driver.dart';
import 'package:fact_app/map/presentation/map_overlay_driver.dart';
import 'package:fact_app/map/presentation/map_overlay_host.dart';
import 'package:fact_app/map/presentation/map_projection_driver.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Was eine Dauerabsicht zuletzt getan hat.
///
/// Zwei Felder, die **getrennt** gelöscht werden: der lange Druck auf den
/// Kompass setzt in der Quelle `lastCameraPosRef.current = null`
/// (`screen-map.jsx:3165`) und lässt `lastCameraAtRef` unangetastet. Ein
/// gemeinsames Löschen wäre eine stille Verhaltensänderung.
@immutable
class _FollowRun {
  const _FollowRun({required this.at, this.center});

  /// Wann diese Dauerabsicht zuletzt ausgeführt wurde.
  final Duration at;

  /// Welchen Mittelpunkt sie zuletzt angefahren hat, oder `null`.
  ///
  /// `null` bei einer Dauerabsicht, die den Mittelpunkt gar nicht anfasst: das
  /// Folgen der Blickrichtung hat in der Quelle keinen Anker, und einen zu
  /// erfinden hieße, seiner Totzone eine Messung unterzuschieben, die es dort
  /// nicht gibt.
  final MapPosition? center;
}

/// Führt Kamerazustand und Kameraabsichten einer Karte.
///
/// Lebt vom Mounten des Kartenwidgets bis zu dessen Entsorgen und wird über
/// `MapHostRegistry.attach` bekannt gemacht. Die Karte selbst kommt später:
/// bis [bindSurface] gerufen wurde, gibt es keine Kamera und keine
/// SDK-Verbindung.
///
/// ## Die Überlagerungen führt er nicht selbst
///
/// `MapHost` verlangt außer der Kamera auch Punkte und Bilder.
/// Dieses Objekt beantwortet die drei Methoden, **entscheidet aber nichts
/// davon**: es reicht sie an [MapOverlayHost] weiter, der seinen eigenen
/// Zustand und seine eigene Naht zum SDK hat. Die beiden teilen sich nichts
/// außer der Karte, und ihre Regeln sind gegensätzlich (Absicht verfällt,
/// Überlagerung bleibt liegen); in einem Objekt vermischt wären sie schwerer
/// zu lesen als in zweien.
///
/// **Der Name ist damit enger als die Aufgabe**, und das bleibt vorerst so:
/// `MapSurfaceHost` wäre die richtige Bezeichnung, die Umbenennung ist reine
/// Kosmetik über acht Dateien und gehört nicht in denselben Schritt wie die
/// Sache selbst.
class MapCameraHost implements MapHost {
  /// Erzeugt einen Host ohne Karte.
  ///
  /// [now] ist die Uhr, siehe [_now]. [thresholds] reicht der Host unverändert
  /// an das Gate weiter.
  MapCameraHost({
    DiagnosticSink diagnostics = const SilentDiagnosticSink(),
    this._thresholds = const MapCameraThresholds(),
    Duration Function()? now,
  }) : _diagnostics = diagnostics,
       _now = now ?? _stopwatchClock(),
       _overlays = MapOverlayHost(diagnostics: diagnostics);

  /// Gemeldet, wenn eine Absicht eintrifft, bevor eine Karte steht.
  static const String droppedEvent = 'map.host.intent_dropped';

  /// Gemeldet, wenn eine Projektion nicht auswertbar zurückkommt.
  ///
  /// Getrennt von [droppedEvent] und von `MapHostRegistry.missingHostEvent`,
  /// aus demselben Grund wie deren Trennung untereinander: „das SDK hat
  /// geantwortet, aber falsch" ist ein anderer Befund als „niemand hat
  /// zugehört", und ein gemeinsamer Name macht beide in jeder späteren
  /// Auswertung ununterscheidbar. **Ohne Karte feuert er ausdrücklich nicht**,
  /// das ist der Normalfall jedes Startvorgangs.
  static const String projectionFailedEvent = 'map.projection.failed';

  final DiagnosticSink _diagnostics;
  final MapCameraThresholds _thresholds;

  /// Der Teil, der Bilder und Überlagerungen führt. Siehe Klassenkommentar.
  final MapOverlayHost _overlays;

  /// Jetzt, als Abstand zu einem monotonen Nullpunkt.
  ///
  /// ## Warum hier keine `DateTime.now()` und kein neues Paket steht
  ///
  /// Die Domäne rechnet ausdrücklich mit einer monotonen [Duration] und nicht
  /// mit Wanduhrzeit (`map_camera_gate.dart`, „Keine Uhr in der Domäne"):
  /// `DateTime.now()` kann rückwärts springen, während eine Karenzzeit läuft.
  /// `package:clock` wäre ein neues Paket, also freigabepflichtig, und liefert
  /// genau die Wanduhrzeit, die hier ausgeschlossen ist.
  ///
  /// **Und es entsteht bewusst kein `lib/core/time/`**, obwohl
  /// `docs/architecture/project-structure.md:38` das Verzeichnis vorsieht: es
  /// gäbe genau einen Aufrufer. Die Wachstumsregel dieses Projekts (ADR-002)
  /// verlangt einen belegten zweiten, bevor etwas nach `core` wandert.
  ///
  /// **Ungeprüft und deshalb hier vermerkt:** eine [Stopwatch] zählt auf iOS
  /// vermutlich nicht weiter, während das Gerät schläft. Bei Fenstern von
  /// 800 ms ist das folgenlos, und im Zweifel fällt es zur richtigen Seite
  /// aus: nach dem Aufwachen wirkt eine Pause kürzer als sie war, die Karte
  /// wartet also eher zu lange als zu kurz.
  final Duration Function() _now;

  /// Meldet jede Kamerabewegung. Siehe [cameraChanges].
  ///
  /// `broadcast`, aus demselben Grund wie `MapOverlayHost._groupTaps`
  /// (`map_overlay_host.dart:98-117`, dort ausführlich mit den Fundstellen):
  /// diesen Strom abonniert zur Laufzeit genau ein Hörer,
  /// `MapHostRegistry.attach` (`map_host_providers.dart:149`), nicht
  /// mehrere. `attach` kehrt nur bei einem bereits eingeklinkten,
  /// identischen Host früh zurück, `detach` löst nur die Kennung, ohne den
  /// Host selbst anzufassen. Die Folge `attach(a)`, `detach(a)`,
  /// `attach(a)` hört damit zweimal auf denselben Strom, und ohne
  /// `broadcast` wirft das zweite `listen`, auch nach einem `cancel` des
  /// ersten. Siehe die Probe „überlebt attach, detach, attach mit demselben
  /// Host" in `map_host_providers_test.dart`.
  final StreamController<MapCameraView> _cameraChanges =
      StreamController<MapCameraView>.broadcast();

  /// Meldet den langen Druck. Siehe [longPresses]. `broadcast` aus dem Grund an
  /// [_cameraChanges].
  final StreamController<MapPosition> _longPresses =
      StreamController<MapPosition>.broadcast();

  /// Meldet „vom Nutzer freigeschoben“. Siehe [cameraFreedByUser].
  /// `broadcast` aus dem Grund an [_cameraChanges].
  final StreamController<void> _cameraFreedByUser =
      StreamController<void>.broadcast();

  /// Ob „Bewegung reduzieren“ an ist (P116, E-276).
  ///
  /// Dann springt die Kamera, wo sie sonst fährt: beim Folgen, beim
  /// Zurückholen, bei jedem Flug und bei der Auto-Neigung. Das entscheidet der
  /// Host und nicht der Aufrufer, weil alle Absichten hier zusammenlaufen und
  /// keine es vergessen kann. Den Wert setzt `MapSurface` aus `MediaQuery`.
  bool reducesMotion = false;

  MapCameraDriver? _driver;
  MapCameraView? _camera;

  /// Die zuletzt gemeldete Größe der Kartenfläche, oder `null`, siehe
  /// [viewport].
  MapViewport? _viewport;

  /// Der Skalierungsfaktor der Kartenfläche, oder `null`, solange sie nicht
  /// gemessen ist.
  ///
  /// Kommt mit [_viewport] zusammen herein und geht mit ihm zusammen wieder
  /// weg, siehe [handleViewportChange]. Gebraucht wird er an genau einer
  /// Stelle, dem Horizont in [_horizonYInDevicePixels]; er ist deshalb kein
  /// Teil der Fassade [MapHost], sondern Innenleben des Hosts.
  double? _devicePixelRatio;

  /// Die Naht, über die Koordinaten zu Bildschirmlagen werden.
  MapProjectionDriver? _projections;

  Duration? _animationStartedAt;
  Duration? _animationEndsAt;

  /// Zählt jede gestartete Animation mit.
  ///
  /// Die Antwort von [MapCameraDriver.animate] trifft asynchron ein, und bis
  /// dahin kann längst eine neue Animation laufen. Ohne diese Marke würde die
  /// späte Antwort einer abgebrochenen Animation den Zustand der aktuellen
  /// löschen, und die nächste Dauerabsicht liefe mitten in die laufende
  /// Bewegung.
  int _animationToken = 0;

  /// Wie viele Finger gerade auf der Karte liegen, siehe [handleFingerDown].
  int _fingers = 0;

  /// Ob einer davon die Karte schon zieht, siehe [handleFingerDrag].
  bool _handDrags = false;

  /// Ob die Karte nach dem Loslassen noch ausläuft. Endet mit dem Stillstand
  /// oder mit der nächsten eigenen Bewegung, die das Auslaufen abbricht.
  bool _handCoasts = false;

  /// Ob an dieser Geste zwei Finger beteiligt waren. Einer allein kann die
  /// Karte nicht drehen.
  bool _handTurns = false;

  bool _userIsGesturing = false;
  Duration? _lastUnexplainedMoveAt;
  bool _bearingLocked = false;
  bool _cameraFree = false;

  /// Ob [_cameraFree] vom **Verschieben** kommt und nicht von einer Absicht
  /// (P27e).
  ///
  /// Damit steckt in zwei Feldern, was die Quelle in `camMode` führt:
  /// `follow` (nicht frei), `overview` (frei durch „Weg zeigen“) und `free`
  /// (frei durch Verschieben). Gebraucht wird der Unterschied allein für
  /// [cameraFreedByUser]: `dragstart` kehrt in `screen-map.jsx:2950` nur
  /// bei `free` zurück, aus der Übersicht heraus meldet es sich.
  bool _freedByUser = false;

  /// Ob die Figur in der jetzigen Übersicht schon einmal im Bild stand, siehe
  /// [_resumeWhenUserWalkedOut].
  bool _userWasInPicture = false;

  double? _zoomAtLastRest;

  /// Siehe [MapCameraOneShot.keepsPitch].
  bool _keepsPitch = false;

  /// Ob die Neigung beim nächsten Stillstand geprüft wird, auch ohne Zoom.
  bool _isPitchDue = false;

  final Map<MapCameraFollowKind, _FollowRun> _followRuns =
      <MapCameraFollowKind, _FollowRun>{};

  /// Ob die Blickrichtung eingerastet ist. Nur für Tests.
  @visibleForTesting
  bool get debugBearingLocked => _bearingLocked;

  /// Ob die Kamera nach einem Verschieben (P26b) oder „Weg zeigen“ (P27b)
  /// frei steht. Nur für Tests.
  @visibleForTesting
  bool get debugCameraFree => _cameraFree;

  @override
  bool get followsUser => !_cameraFree && !_bearingLocked;

  /// Ob der Nutzer die Karte gerade anfasst. Nur für Tests.
  @visibleForTesting
  bool get debugUserIsGesturing => _userIsGesturing;

  /// Wann die Hand die Karte zuletzt bewegt hat. Nur für Tests.
  @visibleForTesting
  Duration? get debugLastUnexplainedMoveAt => _lastUnexplainedMoveAt;

  /// Das geplante Ende der laufenden Animation, sonst `null`. Nur für Tests.
  ///
  /// Es gibt diesen Zugang, weil „der Animationszustand ist gelöscht" sonst
  /// nicht von „die Animation ist nur abgelaufen" zu unterscheiden wäre. Beide
  /// sehen an jedem Urteil des Gates gleich aus, und genau die Unterscheidung
  /// ist der Kern von Fakt 5 zu `animateCamera`.
  @visibleForTesting
  Duration? get debugAnimationEndsAt => _animationEndsAt;

  /// Der Anker der Strecken-Totzone einer Dauerabsicht. Nur für Tests.
  @visibleForTesting
  MapPosition? debugFollowAnchor(MapCameraFollowKind kind) =>
      _followRuns[kind]?.center;

  /// Der Teil, der Bilder und Überlagerungen führt. Nur für Tests.
  ///
  /// Es gibt diesen Zugang, weil die Durchreichungen dieses Objekts sonst
  /// nur über ein erneutes [bindSurface] beobachtbar wären, und nach [dispose]
  /// ist das nicht mehr möglich: der Kamerastrom ist dann geschlossen und
  /// [bindSurface] würde werfen. Ein `dispose`, das den Überlagerungsteil
  /// vergisst, wäre ohne ihn unprüfbar.
  @visibleForTesting
  MapOverlayHost get debugOverlays => _overlays;

  /// Die Karte steht: ab jetzt gibt es eine Kamera und einen Weg zum SDK.
  ///
  /// Ruft das Kartenwidget aus `onMapCreated`. [camera] ist die Startkamera,
  /// die dem Widget mitgegeben wurde: `maplibre_gl` meldet ohne eine Bewegung
  /// nichts, und ohne einen Startwert wäre [camera] bis zur ersten Geste des
  /// Nutzers `null`, obwohl die Karte längst steht.
  ///
  /// [overlays] ist die zweite Naht zum SDK und bewusst optional: ein Test, der
  /// nur die Kamera prüft, soll keinen Überlagerungs-Doppelgänger mitbringen
  /// müssen. Fehlt sie, bleiben gesetzte Überlagerungen liegen, bis eine Karte
  /// mit Naht kommt; verloren geht nichts.
  ///
  /// **Und deshalb löst ein Binden ohne [overlays] die alte Naht ausdrücklich.**
  /// Ohne diese Zeile gälte die Zusage oben nur beim ersten Mal: ein zweites
  /// [bindSurface] ohne Überlagerungen tauschte den Kamera-Treiber aus und
  /// ließe die Naht der **alten** Karte stehen, der Host schriebe also weiter
  /// in Quellen, die zu einer Karte gehören, die es nicht mehr gibt. Der Fall
  /// ist heute nicht erreichbar, `MapSurface` gibt immer beides mit; er steht
  /// hier, weil eine Zusage, die nur unter einer ungeschriebenen Bedingung
  /// gilt, später als belegt gelesen wird.
  void bindSurface({
    required MapCameraDriver driver,
    required MapCameraView camera,
    MapOverlayDriver? overlays,
    MapProjectionDriver? projections,
  }) {
    _driver = driver;
    _camera = camera;
    _zoomAtLastRest = camera.zoom;
    if (overlays != null) {
      _overlays.bindSurface(overlays);
    } else {
      _overlays.unbindSurface();
    }
    // Dieselbe Zusage wie bei [overlays] und aus demselben Grund: ein zweites
    // Binden ohne Projektionsnaht darf nicht die Naht der **alten** Karte
    // stehen lassen.
    _projections = projections;
    _topInset = null;
    _applyTopInset();
    _cameraChanges.add(camera);
  }

  /// Der Stil wurde ausgetauscht (P36, Tag und Nacht): Bilder, Überlagerungen
  /// und Linien neu auflegen.
  ///
  /// Ein neuer Stil verwirft im SDK alle Quellen und Ebenen, die nicht in ihm
  /// stehen; die Quelle legt deshalb nach jedem `style.load` ihre Spur neu an
  /// (`screen-map.jsx:3680-3682`). Die Kamera bleibt, wo sie ist; nur der
  /// Überlagerungsteil bindet neu, und er hat alles Gesetzte noch.
  void handleStyleReplaced(MapOverlayDriver overlays) {
    _overlays
      ..unbindSurface()
      ..bindSurface(overlays);
  }

  /// Die Karte ist weg. Der Host lebt weiter und verwirft Absichten wieder.
  ///
  /// **Löscht auch [_viewport], anders als [bindSurface].** Eine Fläche ohne
  /// Karte ist keine Aussage über irgendetwas: die nächste Karte kann in einem
  /// ganz anderen Teil des Baums entstehen. `MapSurface` meldet die zuletzt
  /// gemessene Größe deshalb beim nächsten Binden erneut, aus ihrem eigenen
  /// `State` heraus und nicht aus einem `LayoutBuilder`-Aufbau, der zwischen
  /// Entsorgen und Neuaufbau gar nicht erneut läuft.
  void unbindSurface() {
    _resizeTimer?.cancel();
    _driver = null;
    _camera = null;
    _viewport = null;
    _devicePixelRatio = null;
    _zoomAtLastRest = null;
    _clearAnimation();
    _fingers = 0;
    _handDrags = false;
    _handCoasts = false;
    _handTurns = false;
    _userIsGesturing = false;
    _projections = null;
    _overlays.unbindSurface();
  }

  /// Schließt den Kamerastrom. Ruft das Kartenwidget beim Entsorgen.
  void dispose() {
    unbindSurface();
    _overlays.dispose();
    unawaited(_cameraChanges.close());
    unawaited(_cameraFreedByUser.close());
    unawaited(_longPresses.close());
  }

  // ---------------------------------------------------------------------------
  // Rückrufe des SDK
  // ---------------------------------------------------------------------------

  /// Ein Finger setzt auf der Karte auf. Ruft [MapFingerWatch].
  ///
  /// Das allein bewegt nichts, hält aber das Folgen der Blickrichtung an, wie
  /// `touchstart` in der Quelle (`screen-map.jsx:2810`).
  void handleFingerDown() {
    if (_fingers == 0) {
      _handDrags = false;
      _handTurns = false;
    }
    _fingers++;
    if (_fingers > 1) {
      _handTurns = true;
    }
  }

  /// Ein Finger auf der Karte ist weiter gewandert als bei einem Tipp.
  void handleFingerDrag() {
    if (_fingers > 0) {
      _handDrags = true;
    }
  }

  /// Ein Finger ist von der Karte weg, auch wenn das System ihn abbricht.
  void handleFingerUp() {
    if (_fingers == 0) {
      return;
    }
    _fingers--;
    if (_fingers == 0 && _handDrags) {
      _handDrags = false;
      _handCoasts = true;
    }
  }

  /// Das SDK meldet eine Kamerabewegung.
  ///
  /// ## Woher der Host weiß, ob das die Hand war (P121)
  ///
  /// `maplibre_gl 0.26.2` nennt keine Ursache: `OnCameraMoveCallback` ist
  /// `void Function(CameraPosition)`, und die Ursache, die Android auf dem
  /// Kanal wirklich sendet, wirft `method_channel_maplibre_gl.dart:48-49` weg.
  /// iOS sendet sie gar nicht erst.
  ///
  /// Früher schloss der Host aus der Zeit: Was später als 200 ms nach der
  /// eigenen Fahrt eintraf, galt als Hand. Auf einem langsamen Gerät kommt das
  /// letzte Bild der eigenen Fahrt später, und dann blieb die Karte stehen,
  /// während die Figur hinauslief. Zwei Kompasswerte kurz nacheinander lösten
  /// dasselbe aus. **Jetzt zählt der Finger selbst:** Flutter sieht jede
  /// Berührung der Karte, auch die, die an die native Ansicht weitergehen. Ohne
  /// ziehenden Finger ist jede Bewegung die eigene, wie spät sie auch kommt.
  void handleCameraMove(MapCameraView view) {
    final MapCameraView? previous = _camera;
    _camera = view;
    _cameraChanges.add(view);
    _expireAnimation(view);

    if (!_handDrags && !_handCoasts) {
      return;
    }

    // Löschweg 3 des Animationszustands: die Hand hat die Karte, die eigene
    // Bewegung ist damit abgebrochen.
    _clearAnimation();
    _userIsGesturing = true;
    _userWasInPicture = false;
    _lastUnexplainedMoveAt = _now();

    if (previous != null &&
        isManualBearingChange(
          previousBearing: previous.bearing,
          newBearing: view.bearing,
          hostIsSteering: !_handTurns,
        )) {
      _bearingLocked = true;
    }
    if (previous != null && isManualPan(previous: previous, next: view)) {
      // P27e: gemeldet nur beim Übergang, wie `dragstart` mit der Sperre
      // `camModeRef.current === 'free'` (`screen-map.jsx:2948-2952`). Damit
      // genau einmal je Geste und nicht bei jedem Bild, und auf einer schon
      // freigeschobenen Kamera gar nicht.
      final bool alreadyFreedByUser = _cameraFree && _freedByUser;
      _cameraFree = true;
      _freedByUser = true;
      if (!alreadyFreedByUser) {
        _cameraFreedByUser.add(null);
      }
    }
  }

  /// Das SDK meldet, dass die Kamera zur Ruhe gekommen ist.
  ///
  /// Der Rückruf trägt keine Kameraangabe: `OnCameraIdleCallback` ist
  /// `void Function()` (`maplibre_gl 0.26.2`, `lib/src/controller.dart:61`).
  /// Der Host arbeitet deshalb mit der zuletzt gemeldeten Kamera, die vor
  /// jedem Stillstand über [handleCameraMove] eingetroffen ist.
  void handleCameraIdle() {
    // Löschweg 2: die Karte steht still, also läuft auch keine eigene
    // Animation mehr, egal was ihr geplantes Ende sagt.
    _clearAnimation();
    // Liegt der Finger noch und ruht nur, geht die Geste weiter: `_handDrags`
    // bleibt stehen.
    _userIsGesturing = false;
    _handCoasts = false;

    final MapCameraView? view = _camera;
    if (view == null) {
      return;
    }

    final double? previousRestZoom = _zoomAtLastRest;
    final bool isPitchDue = _isPitchDue;
    _zoomAtLastRest = view.zoom;
    _isPitchDue = false;
    if (_keepsPitch) {
      return;
    }
    if (!isPitchDue &&
        (previousRestZoom == null || previousRestZoom == view.zoom)) {
      // Kein Zoom-Ende, sondern ein Schwenk oder eine Drehung.
      return;
    }

    _tilt(view);
  }

  void _tilt(MapCameraView view) {
    if (mapAutoPitchIntent(view) case final MapCameraOneShot autoPitch) {
      submitIntent(autoPitch);
    }
  }

  /// `MapSurface` meldet die gemessene Größe der Kartenfläche.
  ///
  /// Ruft `MapSurface` aus dem `builder` seines `LayoutBuilder`, **nicht** nur
  /// aus `_onMapCreated`: das Layout der Fläche steht schon, bevor die Karte
  /// gemountet ist, und ändert sich unabhängig von jeder Kamerabewegung, etwa
  /// bei einer Drehung des Geräts.
  ///
  /// **Hält den Wert nur, ohne selbst zu vergleichen.** Ob sich die Größe
  /// wirklich geändert hat, entscheidet `MapSurface`, bevor sie ruft: sie hält
  /// die zuletzt gemeldete Größe in ihrem eigenen `State`, weil sie sie auch
  /// beim erneuten Binden ohne neuen Aufbau braucht (siehe dort). Eine zweite
  /// Prüfung hier wäre nur eine zweite Kopie desselben Vergleichs.
  ///
  /// ## Warum der Skalierungsfaktor mitkommt, und warum er hier Pflicht ist
  ///
  /// [MapViewport] misst in **Stilpixeln**, die Projektion antwortet in
  /// **Geräte-Pixeln** (`map_screen_point.dart`, am Gerät gemessen). Der
  /// Horizont der geneigten Karte braucht beide Größen in **einer** Formel,
  /// nämlich die Flächenhöhe im Geräteraster (`map_camera_horizon.dart`,
  /// D-17). Diese Umrechnung ist damit die eine Stelle, an der die beiden
  /// Bildschirmeinheiten aufeinandertreffen, und sie liegt hier und nicht in
  /// `map/domain/`, weil der Vertrag die Einheiten getrennt hält, siehe den
  /// Kopfkommentar von [MapViewport].
  ///
  /// **Ein Pflichtparameter und kein Standardwert von 1.** Ein Standard wäre
  /// auf jedem Telefon falsch (2,625 auf dem Messgerät), und der Fehler wäre
  /// lautlos: der Horizont läge um denselben Faktor daneben, also weit
  /// oberhalb des Bildes, und jeder gespiegelte Punkt käme wieder als „liegt
  /// vor der Kamera" durch. Genau der Zustand, den D-17 beendet hat, wäre
  /// zurück, ohne dass irgendetwas rot würde.
  ///
  /// [devicePixelRatio] gehört zur Fläche und nicht zur Kamera: er ändert sich
  /// mit dem Gerät und dem Fenster, nicht mit dem Blick. Deshalb kommt er auf
  /// demselben Weg herein wie die Größe und nicht über `bindSurface`.
  void handleViewportChange(
    MapViewport viewport, {
    required double devicePixelRatio,
  }) {
    final bool isResized =
        _camera != null &&
        _viewport != null &&
        (_viewport != viewport || _devicePixelRatio != devicePixelRatio);
    _viewport = viewport;
    _devicePixelRatio = devicePixelRatio;
    _applyTopInset();
    if (isResized) {
      _repeatCameraSoon();
    }
  }

  /// Wann nach einer neuen Größe noch einmal gefragt wird. Vorher antwortet
  /// die Karte des Systems mit den alten Plätzen.
  ///
  /// Wie lange sie braucht, sagt sie nicht. Am Emulator reichten 300 ms bei
  /// drei von 18 Drehungen ins Querformat nicht, und die Figur stand
  /// sekundenlang unter der Tab-Leiste (P145, E-872). Deshalb mehrmals, jedes
  /// Mal nur eine Umrechnung.
  static const List<Duration> resizeSettles = <Duration>[
    Duration(milliseconds: 300),
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];

  Timer? _resizeTimer;

  /// Meldet die Kamera nach einer neuen Größe noch einmal, obwohl sie steht
  /// (P121, E-682).
  ///
  /// Figur, nahe Ballons und Ziel erfragen ihren Platz nur, wenn die Kamera
  /// sich bewegt. Nach dem Drehen eines Tablets oder auf einem geteilten
  /// Bildschirm stünden sie sonst, wo sie vorher waren, etwa am unteren Rand.
  void _repeatCameraSoon([int round = 0]) {
    _resizeTimer?.cancel();
    if (round >= resizeSettles.length) {
      return;
    }
    final Duration already = round == 0
        ? Duration.zero
        : resizeSettles[round - 1];
    _resizeTimer = Timer(resizeSettles[round] - already, () {
      if (_camera case final MapCameraView camera) {
        _cameraChanges.add(camera);
      }
      _repeatCameraSoon(round + 1);
    });
  }

  /// Der zuletzt an die laufende Karte gegebene obere Rand.
  double? _topInset;

  /// Rückt den Punkt, auf den die Kamera schaut, auf
  /// [mapFocusHeightShare] der Höhe (P123).
  ///
  /// Läuft, sobald Karte und Größe da sind, und wieder, wenn sich die Größe
  /// ändert.
  void _applyTopInset() {
    final MapCameraDriver? driver = _driver;
    final MapViewport? viewport = _viewport;
    if (driver == null || viewport == null || _camera == null) {
      return;
    }
    final double inset = viewport.topInsetInScreenPixels;
    if (inset == _topInset) {
      return;
    }
    _topInset = inset;
    reportDetached(driver.setTopInset(inset), origin: 'map.host.top_inset');
  }

  /// Das SDK meldet einen Tipp. Ruft die Kartenfläche aus
  /// `controller.onFeatureTapped.add(...)`.
  ///
  /// Reicht durch, siehe Klassenkommentar: die Zuordnung des getroffenen
  /// Layers zu einer Überlagerung gehört [MapOverlayHost], der besitzt die
  /// Kennungen.
  void handleFeatureTapped({
    required String featureId,
    required String layerId,
    required LatLng at,
  }) => _overlays.handleFeatureTapped(
    featureId: featureId,
    layerId: layerId,
    at: at,
  );

  /// Das SDK meldet einen langen Druck. Ruft die Kartenfläche aus
  /// `onMapLongClick`.
  void handleLongPress(LatLng at) => _longPresses.add(
    MapPosition(latitude: at.latitude, longitude: at.longitude),
  );

  // ---------------------------------------------------------------------------
  // MapHost
  // ---------------------------------------------------------------------------

  @override
  MapCameraView? get camera => _camera;

  @override
  Stream<MapCameraView> get cameraChanges => _cameraChanges.stream;

  @override
  Stream<void> get cameraFreedByUser => _cameraFreedByUser.stream;

  @override
  MapViewport? get viewport => _viewport;

  @override
  Stream<MapOverlayGroupTap> get groupTaps => _overlays.groupTaps;

  @override
  Stream<MapOverlayPointTap> get pointTaps => _overlays.pointTaps;

  @override
  Stream<MapPosition> get longPresses => _longPresses.stream;

  /// Nimmt eine Absicht an, fragt das Gate und führt aus oder meldet.
  ///
  /// ## Absichten vor der ersten Karte werden fallen gelassen
  ///
  /// Der Vertrag in `map_host.dart` überlässt diese Frage dem Host. Drei
  /// Antworten sind möglich: fallen lassen, die letzte aufheben und
  /// nachholen, oder alle aufheben. **Hier ist es „fallen lassen", mit
  /// eigenem Diagnose-Ereignis.**
  ///
  /// Der Grund ist der Bestand an Aufrufern: „aufheben und nachholen" brauchen
  /// nur der Sky-Fall, den sich die Quelle in einem Ref merkt
  /// (`screen-map.jsx:1743-1747`), und ein Flugwunsch von außerhalb der Karte.
  /// Beide hält das Feature selbst zurück, bis die Karte steuerbar ist
  /// (`map_page.dart`, `_deliverPendingSkyFall`;
  /// `fact_collect_overlay.dart`, `_deliverPendingFlight`). Eine Warteschlange auf
  /// Vorrat wäre Zustand, den niemand prüft, und ADR-002 lässt die Struktur
  /// mit dem belegten Bedarf wachsen.
  ///
  /// **Der Auslöser, ab dem das zu ändern ist:** eine Absicht vor der ersten
  /// Karte, die kein Feature selbst zurückhalten kann. Dann ist die Antwort
  /// „die letzte aufheben und beim Binden nachholen", und die Stelle dafür ist
  /// [bindSurface].
  @override
  void submitIntent(MapCameraIntent intent) {
    final MapCameraDriver? driver = _driver;
    final MapCameraView? view = _camera;
    if (driver == null || view == null) {
      _report(droppedEvent, intent, <String, String>{'cause': 'no_surface'});
      return;
    }

    _expireAnimation(view);
    _resumeWhenUserWalkedOut(intent, view);

    final MapCameraVerdict verdict = decideMapCameraIntent(
      intent: intent,
      situation: _situationFor(view, intent),
      thresholds: _thresholds,
    );

    final MapCameraSuppressionReason? reason = verdict.reason;
    if (reason != null) {
      _report(MapHostRegistry.suppressedEvent, intent, <String, String>{
        'reason': reason.name,
      });
      return;
    }

    _execute(driver, intent, view, verdict);
  }

  /// Reicht durch, siehe Klassenkommentar.
  @override
  void registerOverlayImages(List<MapOverlayImage> images) =>
      _overlays.registerImages(images);

  /// Reicht durch, siehe Klassenkommentar.
  @override
  void setOverlay(MapOverlay overlay) => _overlays.setOverlay(overlay);

  /// Reicht durch, siehe Klassenkommentar.
  @override
  void removeOverlay(String overlayId) => _overlays.removeOverlay(overlayId);

  /// Reicht durch, siehe Klassenkommentar.
  @override
  void setRouteLine(MapRouteLine line) => _overlays.setRouteLine(line);

  /// Reicht durch, siehe Klassenkommentar.
  @override
  void removeRouteLine(String lineId) => _overlays.removeRouteLine(lineId);

  /// Rechnet Koordinaten in Bildschirmlagen um. Siehe `MapHost`.
  ///
  /// ## Vier Fälle, und drei davon sind Ausfälle des Pakets
  ///
  /// 1. **Keine Karte.** Ohne Naht gibt es keine Kamera, also auch keine
  ///    Bildschirmlage. Kommt als lauter `null` zurück, ohne Meldung: das ist
  ///    der Normalfall jedes Startvorgangs, genau wie bei einer Überlagerung,
  ///    die vor der Karte eintrifft.
  /// 2. **Die Antwort ist zu kurz.** Die Kanalfassung baut ihre Liste stumpf
  ///    aus einer `Float64List`, zwei Zahlen je Punkt
  ///    (`method_channel_maplibre_gl.dart:598-613`). Kommt von der Plattform
  ///    ein kürzeres Feld, wäre eine elementweise Zuordnung **verschoben**,
  ///    und jeder Ballon säße auf der Koordinate seines Nachbarn. Deshalb wird
  ///    die ganze Antwort verworfen und gemeldet, statt sie halb zu benutzen.
  /// 3. **Eine Zahl, die keine ist.** Ein Punkt hinter dem Horizont ist bei
  ///    58 Grad Neigung ein realer Fall, und das Paket widerspricht sich, was
  ///    dann kommt (`controller.dart:1784` gegen `:1785`). `NaN` und
  ///    `Infinity` fallen deshalb einzeln als `null` heraus.
  /// 4. **Der Kanal wirft.** Kommt als lauter `null` zurück und wird gemeldet.
  ///
  /// **Gemeldet und nicht geworfen.** Ein Aufrufer, der 60-mal je Sekunde
  /// projiziert, kann mit einer Ausnahme nichts anfangen; er zeichnet dann
  /// eben nichts, und der nächste Kameratakt versucht es erneut.
  @override
  Future<List<MapScreenPoint?>> projectToScreen(
    List<MapPosition> positions,
  ) async {
    final List<MapScreenPoint?> nothing = List<MapScreenPoint?>.filled(
      positions.length,
      null,
    );
    final MapProjectionDriver? projections = _projections;
    if (projections == null || positions.isEmpty) {
      return nothing;
    }

    // **Vor dem Kanalaufruf gelesen und nicht danach.** Die Neigung, die zur
    // Projektion gehört, ist die zum Zeitpunkt des Aufrufs; die Antwort trifft
    // eine Runde später ein, und eine dann gelesene Kamera wäre unter
    // Umständen jünger als das, was das SDK gerechnet hat. Zur Latenz siehe
    // [_horizonYInDevicePixels].
    final double horizonY = _horizonYInDevicePixels();

    final List<Point<num>> screen;
    try {
      screen = await projections.toScreenLocationBatch(
        positions.map(
          (MapPosition position) =>
              LatLng(position.latitude, position.longitude),
        ),
      );
    } on Object catch (error, stackTrace) {
      _diagnostics.report(
        DiagnosticEvent(projectionFailedEvent, <String, String>{
          'count': '${positions.length}',
          'reason': error.runtimeType.toString(),
        }, stackTrace),
      );
      return nothing;
    }

    if (screen.length != positions.length) {
      _diagnostics.report(
        DiagnosticEvent(projectionFailedEvent, <String, String>{
          'count': '${positions.length}',
          'reason': 'length:${screen.length}',
        }),
      );
      return nothing;
    }

    return <MapScreenPoint?>[
      for (final Point<num> point in screen)
        if (point.x.isFinite && point.y.isFinite)
          MapScreenPoint(
            xInScreenPixels: point.x.toDouble(),
            yInScreenPixels: point.y.toDouble(),
            isInFrontOfCamera: liesInFrontOfCamera(
              yInDevicePixels: point.y.toDouble(),
              horizonYInDevicePixels: horizonY,
            ),
          )
        else
          null,
    ];
  }

  /// Wo der Horizont der geneigten Karte gerade liegt, in Geräte-Pixeln.
  ///
  /// Die Herleitung, die Gerätemessung und die eine offene Annahme stehen in
  /// `map_camera_horizon.dart`. Hier steht nur, woher die zwei Eingaben kommen
  /// und was fehlende Eingaben bedeuten.
  ///
  /// **Ohne gemessene Fläche gibt es keinen Horizont**, und dann gilt jeder
  /// Punkt als vor der Kamera liegend, siehe [cameraHorizonYInDevicePixels]
  /// für die Begründung dieser Richtung. Erreichbar ist das nur im
  /// Startvorgang: `MapSurface` meldet die Fläche aus dem `builder` ihres
  /// `LayoutBuilder`, also vor dem Mounten der Karte, und noch einmal beim
  /// Binden.
  ///
  /// **Die Neigung ist die zuletzt gemeldete, und die ist gemessen bis zu
  /// 140 ms alt.** Belegt in `REBUILD_STATUS.md` („Die vier
  /// Gerätemessungen", Messung 4): `cameraPosition` ist ein in Dart
  /// zwischengespeicherter Wert aus `onCameraMove` und wird nur alle 70 bis
  /// 140 ms nachgeführt, während `toScreenLocation` jedes Mal wirklich fragt.
  /// Wer beides verrechnet, mischt zwei Zeitpunkte, und genau das passiert
  /// hier.
  ///
  /// **Warum das trotzdem der richtige Bau ist.** Der Fehler tritt nur
  /// auf, solange sich die **Neigung** ändert, nicht bei Schwenk und Zoom: der
  /// Mittelpunkt kommt in dieser Rechnung nicht vor. Neigungswechsel gibt es
  /// zwei, die Auto-Neigung über 300 ms und die Zwei-Finger-Geste. Und die
  /// Richtung des Fehlers ist die harmlose: eine zu kleine gemeldete Neigung
  /// schiebt den Horizont nach oben aus dem Bild, also gelten mehr Punkte als
  /// „vor der Kamera", und das ist genau der Zustand vor D-17. Eine frischere
  /// Neigung gibt das Paket nicht heraus, ohne einen zweiten Kanalaufruf je
  /// Projektion zu kosten.
  double _horizonYInDevicePixels() {
    final MapViewport? viewport = _viewport;
    final double? ratio = _devicePixelRatio;
    final MapCameraView? view = _camera;
    if (viewport == null || ratio == null || view == null) {
      return double.negativeInfinity;
    }
    return cameraHorizonYInDevicePixels(
      viewportHeightInDevicePixels: viewport.heightInScreenPixels * ratio,
      topInsetInDevicePixels: viewport.topInsetInScreenPixels * ratio,
      pitchInDegrees: view.pitch,
    );
  }

  // ---------------------------------------------------------------------------
  // Innenleben
  // ---------------------------------------------------------------------------

  void _execute(
    MapCameraDriver driver,
    MapCameraIntent intent,
    MapCameraView view,
    MapCameraVerdict verdict,
  ) {
    if (releasesBearingLock(intent)) {
      _bearingLocked = false;
    }
    if (intent.resumesFollow) {
      _cameraFree = false;
      _freedByUser = false;
    }
    // P27b: „Weg zeigen“ stellt die Kamera frei, damit der nächste Fix die
    // Übersicht nicht zurückzieht. Erst hier und nicht beim Eingang: eine
    // Absicht, die das Gate verwirft, hat auch nichts freigestellt.
    if (intent.freesCamera) {
      _cameraFree = true;
      _freedByUser = false;
      _userWasInPicture = false;
    }
    if (clearsFollowAnchor(intent)) {
      _clearFollowAnchors();
    }
    // Eine Dauerabsicht wie der Kompass ändert daran nichts.
    if (intent is! MapCameraFollow) {
      final bool keptPitch = _keepsPitch;
      _keepsPitch = intent is MapCameraOneShot && intent.keepsPitch;
      _isPitchDue = keptPitch && !_keepsPitch;
    }

    if (_touchesNothing(intent.change)) {
      if (_isPitchDue) {
        _isPitchDue = false;
        _tilt(view);
      }
      // **Eine Änderung, die nichts ändert, fasst die Kamera nicht an.** Das
      // ist keine Abkürzung, sondern der Vertrag: `MapCameraChange` sagt
      // ausdrücklich, alle vier Felder `null` heiße „nichts tun", und „der
      // Host hat nichts zu tun" (`map/domain/map_camera.dart`).
      //
      // **Was ein Aufruf hier anrichtet, und zwar ohne jede Ortung.** Ein
      // `jump` auf `_resolve(leere Änderung, view)` setzt die Kamera auf die
      // zuletzt gemeldete Stellung. Läuft gerade eine Animation, ist das ihre
      // **Zwischenstellung**, und die Bewegung friert dort ein. Der belegte
      // Fall ist der Kompass-Tipp ohne Ortungsfreigabe: der Nutzer zoomt,
      // `handleCameraIdle` gibt die Auto-Neigung ab (300 ms, ohne jeden
      // Ortsbezug), er tippt in diesem Fenster den Kompass, und die Neigung
      // bliebe auf halbem Weg stehen. Die Quelle macht dort **gar keinen**
      // Kameraaufruf (`screen-map.jsx:3175-3185`, `recenter` kehrt ohne
      // Position sofort zurück), ihr `easeTo` läuft zu Ende.
      //
      // **Vorrangregel 1 bleibt unangetastet.** Der Befehl wird ausgeführt,
      // seine Nebenwirkungen sind oben schon passiert; es gibt nur nichts zu
      // bewegen. Deshalb bleibt hier auch der Animationszustand stehen: das
      // Verwerfen ist die Ersatzhandlung für das fehlende `stop()` des
      // Pakets, und wo keine neue Bewegung gesetzt wird, ist auch nichts
      // abgebrochen worden. Ein gelöschter Zustand hieße dagegen „es läuft
      // nichts", während das SDK weiter animiert, und die nächste
      // Dauerabsicht liefe mitten hinein.
      //
      // Aus demselben Grund entsteht kein [_FollowRun]: eine Dauerabsicht,
      // die nichts bewegt hat, darf die nächste nicht mit ihrer Mindestpause
      // ausbremsen. Erreichbar ist das heute nicht, beide Sorten bringen eine
      // Änderung mit.
      return;
    }

    if (verdict.interruptsRunningAnimation) {
      // `maplibre_gl 0.26.2` hat weder `stop()` noch `cancel()`. Der Abbruch
      // besteht darin, die neue Bewegung zu setzen und den eigenen
      // Animationszustand zu verwerfen; bliebe er stehen, hielte der Host die
      // abgebrochene Animation für laufend und unterdrückte grundlos.
      _clearAnimation();
    }

    // Eine neue Fahrt beendet das Auslaufen, was danach kommt, ist ihre.
    _handCoasts = false;
    final MapCameraView target = _resolve(intent.change, view);
    final Duration now = _now();

    switch (reducesMotion ? const MapCameraImmediate() : intent.motion) {
      case MapCameraAnimated(:final Duration duration):
        _animationStartedAt = now;
        _animationEndsAt = now + duration;
        final int token = ++_animationToken;
        reportDetached(
          driver
              .animate(target, duration)
              .then((bool? result) => _onAnimationResult(token, result)),
          origin: 'map.host.animate',
        );
      case MapCameraImmediate():
        // Ein Sprung ist sofort da, seine Meldung nicht. Ohne diese Zeile füllte
        // ein Kompasswert in der Lücke seine Teiländerung mit dem alten
        // Mittelpunkt auf und zöge die Karte dorthin zurück. Bei einer Fahrt
        // kann das nicht geschehen, solange läuft kein Folgen (E-276).
        _camera = target;
        reportDetached(driver.jump(target), origin: 'map.host.jump');
    }

    if (intent is MapCameraFollow) {
      _followRuns[intent.kind] = _FollowRun(
        at: now,
        // Nur eine Dauerabsicht, die den Mittelpunkt wirklich anfasst, setzt
        // den Anker. Sonst bliebe der alte stehen, wie in der Quelle.
        //
        // **Mit den heutigen zwei Sorten ist der Rückfall nicht erreichbar**,
        // und das steht hier, damit niemand ihn für geprüft hält: das
        // GPS-Folgen bringt immer einen Mittelpunkt mit, das Folgen der
        // Blickrichtung nie, sein Anker ist also stets schon `null`. Der Fall
        // „dieselbe Sorte einmal mit und einmal ohne Mittelpunkt" entsteht
        // erst mit einer dritten Dauerabsicht. Der Rückfall bleibt trotzdem
        // stehen, weil ihn zu entfernen die Regel der Quelle aus dem Code
        // nähme und der nächste Aufrufer sie neu erfinden müsste.
        center: intent.change.center ?? _followRuns[intent.kind]?.center,
      );
    }
  }

  /// Die Antwort von [MapCameraDriver.animate] ist da.
  ///
  /// **`null` löscht nichts.** Auf iOS liefert `animateCamera` immer sofort
  /// `null` (`maplibre_gl 0.26.2`, `lib/src/controller.dart:409-416`), das ist
  /// also keine Aussage über die Animation, sondern ihre Abwesenheit. Wer
  /// `null` wie `false` behandelt, löscht auf iOS den Animationszustand im
  /// selben Atemzug, in dem er ihn gesetzt hat: jede Dauerabsicht liefe dann
  /// mitten in die laufende Bewegung.
  ///
  /// `true` und `false` löschen beide, denn beide heißen „nicht mehr am
  /// Laufen": erfolgreich beendet oder abgebrochen.
  void _onAnimationResult(int token, bool? result) {
    if (result == null || token != _animationToken) {
      return;
    }
    _clearAnimation();
  }

  MapCameraSituation _situationFor(
    MapCameraView view,
    MapCameraIntent? intent,
  ) {
    final _FollowRun? run = intent is MapCameraFollow
        ? _followRuns[intent.kind]
        : null;
    return MapCameraSituation(
      view: view,
      now: _now(),
      animationStartedAt: _animationStartedAt,
      animationEndsAt: _animationEndsAt,
      userIsGesturing: _userIsGesturing || _fingers > 0,
      lastUnexplainedMoveAt: _lastUnexplainedMoveAt,
      bearingLocked: _bearingLocked,
      cameraFree: _cameraFree,
      lastFollowAt: run?.at,
      lastFollowCenter: run?.center,
    );
  }

  /// Holt das Folgen zurück, wenn die Figur aus der Übersicht hinausläuft
  /// (P121).
  ///
  /// „Weg zeigen“ stellt die Kamera frei, damit Figur und Ziel im Bild stehen
  /// bleiben. Dieser Grund ist weg, sobald die Figur den Rand erreicht: Vorher
  /// lief sie hinaus, und zwei Geschichten später war sie immer noch fort.
  ///
  /// **Nur wer im Bild stand, kann hinauslaufen.** Ein Flug in eine andere
  /// Stadt oder zu einem fernen Stopp zeigt die Figur gar nicht, dort bleibt
  /// die Kamera stehen. Und nach einem Verschieben mit der Hand bleibt sie
  /// ohnehin, wo sie ist (P26b).
  void _resumeWhenUserWalkedOut(MapCameraIntent intent, MapCameraView view) {
    final MapPosition? user = intent.change.center;
    final MapViewport? viewport = _viewport;
    if (!_cameraFree ||
        _freedByUser ||
        intent is! MapCameraFollow ||
        intent.kind != MapCameraFollowKind.userPosition ||
        user == null ||
        viewport == null ||
        _situationFor(view, null).isAnimating) {
      return;
    }
    if (isInPicture(position: user, view: view, viewport: viewport)) {
      _userWasInPicture = true;
      return;
    }
    if (_userWasInPicture) {
      _cameraFree = false;
      _userWasInPicture = false;
    }
  }

  /// Löschweg 1: die mitgegebene Dauer ist um.
  void _expireAnimation(MapCameraView view) {
    if (_animationEndsAt == null) {
      return;
    }
    if (!_situationFor(view, null).isAnimating) {
      _clearAnimation();
    }
  }

  void _clearAnimation() {
    _animationStartedAt = null;
    _animationEndsAt = null;
  }

  /// Leert die Anker aller Dauerabsichten, lässt die Zeitpunkte stehen.
  ///
  /// Genau das tut der lange Druck auf den Kompass: `screen-map.jsx:3165`
  /// setzt `lastCameraPosRef.current = null` und fasst `lastCameraAtRef` nicht
  /// an. Ohne das unterdrückte das Gate den nächsten GPS-Fix mit der
  /// Strecken-Totzone, während die Quelle ihn ausführt.
  void _clearFollowAnchors() {
    for (final MapCameraFollowKind kind in _followRuns.keys.toList()) {
      _followRuns[kind] = _FollowRun(at: _followRuns[kind]!.at);
    }
  }

  /// Ob diese Änderung die Kamera überhaupt anfasst.
  ///
  /// Die Frage steht hier und nicht in der Domäne: sie ist keine Regel über
  /// Absichten, sondern die Antwort des Hosts darauf, wann er das SDK ruft.
  /// [MapCameraChange] selbst hält den Fall bereits fest, siehe dort.
  static bool _touchesNothing(MapCameraChange change) =>
      change.center == null &&
      change.zoom == null &&
      change.bearing == null &&
      change.pitch == null;

  /// Füllt die Lücken einer [MapCameraChange] mit dem Ist-Zustand.
  ///
  /// `null` heißt „unverändert lassen", nicht „auf null setzen". Der Fehler
  /// wäre lautlos: eine Absicht, die nur die Neigung angibt, zöge die Karte
  /// sonst zusätzlich auf Zoom 0 und Norden.
  static MapCameraView _resolve(MapCameraChange change, MapCameraView view) =>
      MapCameraView(
        center: change.center ?? view.center,
        zoom: change.zoom ?? view.zoom,
        bearing: change.bearing ?? view.bearing,
        pitch: change.pitch ?? view.pitch,
      );

  /// Meldet eine verlorene oder unterdrückte Absicht.
  ///
  /// Nur flache Zeichenketten, und **keine Koordinaten**:
  /// `docs/engineering/security.md` §6 verbietet genaue Standortangaben im
  /// Log, und der Mittelpunkt einer Absicht ist regelmäßig die Nutzerposition.
  void _report(
    String name,
    MapCameraIntent intent,
    Map<String, String> attributes,
  ) {
    _diagnostics.report(
      DiagnosticEvent(name, <String, String>{
        'origin': intent.origin.name,
        'rank': '${intent.rank}',
        if (intent is MapCameraFollow) 'follow': intent.kind.name,
        ...attributes,
      }),
    );
  }

  /// Die Standarduhr: eine laufende [Stopwatch], die dieses Objekt selbst
  /// anlegt.
  static Duration Function() _stopwatchClock() {
    final Stopwatch watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}
