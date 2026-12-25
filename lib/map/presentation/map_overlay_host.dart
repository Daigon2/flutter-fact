/// Der Teil des Karten-Hosts, der Überlagerungen führt: welche Bilder
/// registriert sind, welche Überlagerungen liegen, und wie beides in Quellen
/// und Layer des SDK übersetzt wird.
///
/// ## Warum das ein eigenes Objekt ist
///
/// Derselbe Grund wie bei `MapCameraHost`: **im Widget-Test entsteht nie ein
/// `MapLibreMapController`**, und alles, was in einem `State` läge, wäre
/// ausschließlich auf einem Gerät prüfbar. Hier wiegt das schwerer als bei der
/// Kamera, denn die Fehler dieses Schritts sind lautlos. Eine Quelle ohne
/// Gruppierung sieht aus wie eine mit vielen Punkten. Eine Kennung unter
/// `properties` statt oben sieht aus wie gar nichts, bis jemand tippt. Ein
/// fehlendes `minzoom` sieht aus wie eine Karte, die beim Herauszoomen
/// zuwuchert.
///
/// ## Zustand, nicht Ereignis
///
/// Eine Kameraabsicht, die vor der Karte eintrifft, lässt der Host fallen und
/// meldet das. Eine Überlagerung, die vor der Karte eintrifft, **bleibt
/// liegen** und wird beim Binden aufgelegt. Der Unterschied steht im Vertrag
/// (`map/domain/map_overlay.dart`) und ist der Grund, warum dieses Objekt
/// überhaupt Zustand hält: die Fakten kommen aus dem Netz, die Karte aus dem
/// Baum, und welches von beidem zuerst da ist, entscheidet niemand.
///
/// ## Warum das Aussehen der Gruppen hier liegt und nicht im Vertrag
///
/// Es gibt heute genau eine gruppierte Überlagerung, und in der
/// Verhaltensquelle genau ein Aussehen für Gruppen
/// (`02_Frontend/app/screen-map.jsx:1954-2029`). Stünden die Farben im
/// Vertrag, trüge `map/domain/` Design, und das nächste Feature müsste eine
/// Palette mitliefern, um überhaupt einen Punkt setzen zu können.
///
/// **Der Auslöser, ab dem das nicht mehr trägt:** eine zweite gruppierte
/// Überlagerung, die anders aussehen soll. Dann gehört das Aussehen in den
/// Vertrag oder in eine benannte Vorlage, und nicht in ein `if` über die
/// Überlagerungskennung.
library;

import 'dart:async';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/map/presentation/map_overlay_driver.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Führt Bilder und Überlagerungen einer Karte.
class MapOverlayHost {
  /// Erzeugt einen Führer ohne Karte.
  MapOverlayHost({this._diagnostics = const SilentDiagnosticSink()});

  /// Gemeldet, wenn ein Punkt auf ein Bild zeigt, das niemand registriert hat.
  ///
  /// **Das ist der einzige Schutz, den ein Vertrag mit freien Zeichenketten
  /// haben kann.** MapLibre zeichnet für eine unbekannte `icon-image`-Kennung
  /// gar nichts, ohne Fehler und ohne Warnung; ohne diese Meldung wäre eine
  /// vertippte Kategorie eine leere Karte ohne jeden Hinweis.
  static const String unknownStyleEvent = 'map.overlay.unknown_style';

  /// Gemeldet, wenn ein Tipp einen Layer trifft, den keine installierte
  /// Überlagerung kennt.
  ///
  /// **Nur vom Host angelegte Layer können hier überhaupt feuern.** Der
  /// gebackene Stil trägt 111 eigene Layer, aber keiner davon steht in
  /// `interactiveFeatureLayerIds`, denn diese Liste befüllt allein
  /// `addCircleLayer`/`addSymbolLayer` mit ihrem Standard `enableInteraction:
  /// true` (`maplibre_gl 0.26.2`, `controller.dart:810`, `:620`), und die
  /// nutzt ausschließlich dieser Host. Eine unbekannte
  /// Kennung ist deshalb ein Verdrahtungsfehler und kein Normalfall, anders
  /// als [unknownStyleEvent], der aus einer echten Fakt-Kategorie entstehen
  /// kann.
  static const String unknownLayerTapEvent = 'map.overlay.unknown_layer_tap';

  final DiagnosticSink _diagnostics;

  /// Die registrierten Bilder, nach [MapOverlayImage.styleId].
  final Map<String, MapOverlayImage> _images = <String, MapOverlayImage>{};

  /// Die gesetzten Überlagerungen, nach [MapOverlay.id].
  final Map<String, MapOverlay> _overlays = <String, MapOverlay>{};

  /// Für welche Überlagerungen Quelle und Layer im SDK wirklich stehen.
  ///
  /// Getrennt von [_overlays], weil die beiden auseinanderfallen dürfen: eine
  /// Überlagerung, die vor der Karte gesetzt wurde, steht in [_overlays] und
  /// nicht hier. Ohne die Trennung müsste `setOverlay` raten, ob es die Quelle
  /// anlegen oder nur ihre Daten austauschen soll.
  ///
  /// **Und genau diese Menge entscheidet auch [handleFeatureTapped]:** nur
  /// eine installierte Überlagerung hat wirklich Layer im SDK, die einen Tipp
  /// auslösen könnten.
  final Set<String> _installed = <String>{};

  /// Die gesetzten Linien, nach [MapRouteLine.id] (P27d). Siehe [_overlays].
  final Map<String, MapRouteLine> _routeLines = <String, MapRouteLine>{};

  /// Für welche Linien Quelle und Ebenen im SDK stehen, mit der Linie, deren
  /// Ebenen dort liegen (P44d: das Aussehen entscheidet über die Ebenen).
  /// Siehe [_installed].
  final Map<String, MapRouteLine> _installedRouteLines =
      <String, MapRouteLine>{};

  /// Meldet jeden Tipp auf eine Gruppe. Siehe [groupTaps].
  ///
  /// `broadcast`, aber nicht, weil mehrere zusähen: diesen Strom abonniert
  /// zur Laufzeit genau ein Hörer, `MapHostRegistry.attach`
  /// (`map_host_providers.dart:150`).
  ///
  /// **Der wirkliche Grund:** `MapHostRegistry.attach` kehrt nur bei einem
  /// bereits eingeklinkten, identischen Host früh zurück
  /// (`map_host_providers.dart:143`), `MapHostRegistry.detach` löst dagegen
  /// nur die Kennung (`:181`), ohne den abgemeldeten Host selbst
  /// anzufassen. Die Folge `attach(a)`, `detach(a)`, `attach(a)` hört damit
  /// **zweimal** auf denselben Strom, und ein Strom ohne `broadcast` wirft
  /// beim zweiten `listen`, auch nach einem `cancel` des ersten.
  ///
  /// **Nachgesehen und nicht nur behauptet:** `MapSurface.initState` baut
  /// heute bei jedem Aufbau einen frischen `MapCameraHost`
  /// (`map_surface.dart:175-177`), diese eine Folge entsteht über den
  /// einzigen Aufrufer also nicht. Der Vertrag von `attach`/`detach` selbst
  /// verhindert sie aber nicht, und nichts hindert einen künftigen Aufrufer
  /// daran, einen einmal abgeklinkten, weiterlebenden Host erneut
  /// einzuklinken. Siehe die Probe „überlebt attach, detach, attach mit
  /// demselben Host" in `map_host_providers_test.dart`.
  final StreamController<MapOverlayGroupTap> _groupTaps =
      StreamController<MapOverlayGroupTap>.broadcast();

  /// Meldet jeden Tipp auf einen einzelnen Punkt. Siehe [pointTaps].
  ///
  /// `broadcast` aus genau derselben, oben ausgeführten Begründung wie
  /// [_groupTaps]: die Folge `attach`, `detach`, `attach` mit demselben Host
  /// hört zweimal auf denselben Strom.
  final StreamController<MapOverlayPointTap> _pointTaps =
      StreamController<MapOverlayPointTap>.broadcast();

  MapOverlayDriver? _driver;

  /// Zählt jedes Binden und Lösen der Karte mit.
  ///
  /// Eine Installation merkt sich den Stand beim Einreihen. Ist er beim
  /// Ausführen ein anderer, gehört sie zu einer Karte, die es nicht mehr gibt:
  /// [bindSurface] hat für die neue schon eine eigene eingereiht. Liefe die
  /// alte trotzdem, legte sie die Quelle ein zweites Mal an, und das zweite
  /// Anlegen scheiterte.
  int _surfaceGeneration = 0;

  /// Die Kette der SDK-Aufrufe, siehe [_enqueue].
  Future<void> _work = Future<void>.value();

  /// Welche Bilder registriert sind. Nur für Tests.
  @visibleForTesting
  List<String> get debugRegisteredStyleIds => _images.keys.toList();

  /// Welche Überlagerungen im SDK stehen. Nur für Tests.
  @visibleForTesting
  List<String> get debugInstalledOverlayIds => _installed.toList();

  /// Wartet, bis alle abgekoppelten SDK-Aufrufe durch sind. Nur für Tests.
  ///
  /// Es gibt diesen Zugang, weil die Reihenfolge der Aufrufe die eigentliche
  /// Zusicherung ist: eine Quelle muss vor ihren Layern stehen. Ohne ihn
  /// müsste ein Test auf `pumpEventQueue` hoffen und wäre von der Anzahl der
  /// Mikrotasks abhängig, also von einem Implementierungsdetail.
  @visibleForTesting
  Future<void> get debugSettled => _work;

  /// Die Karte steht: ab jetzt geht alles ans SDK.
  ///
  /// Zuerst die Bilder, dann die Überlagerungen. Die Reihenfolge ist tragend:
  /// ein Symbol-Layer ohne sein Bild zeichnet nichts.
  void bindSurface(MapOverlayDriver driver) {
    _driver = driver;
    _surfaceGeneration++;
    _installed.clear();
    for (final MapOverlayImage image in _images.values) {
      _pushImage(image);
    }
    for (final MapOverlay overlay in _overlays.values) {
      _install(overlay);
    }
    // Linien zuletzt: sie legen sich unter die unterste Überlagerung, und
    // deren Ebenen müssen dafür in der Kette vor ihnen stehen.
    for (final MapRouteLine line in _routeLines.values) {
      _installRouteLine(line);
    }
  }

  /// Die Karte ist weg. Bilder und Überlagerungen bleiben, das SDK nicht.
  ///
  /// [_installed] wird geleert, weil die Quellen mit der Karte verschwinden.
  /// Bliebe der Eintrag stehen, hielte der nächste [setOverlay] die Quelle für
  /// vorhanden und schöbe Daten in etwas, das es nicht gibt. Dasselbe gilt
  /// für [_installedRouteLines].
  void unbindSurface() {
    _driver = null;
    _surfaceGeneration++;
    _installed.clear();
    _installedRouteLines.clear();
  }

  /// Welche Linien im SDK stehen. Nur für Tests.
  @visibleForTesting
  List<String> get debugInstalledRouteLineIds =>
      _installedRouteLines.keys.toList();

  /// Zeichnet [line] oder tauscht die Punkte einer schon liegenden aus.
  ///
  /// Dieselbe Bauart wie [setOverlay]: ohne Karte wird nur gemerkt, eine
  /// liegende Linie bekommt nur neue Daten. Das ist der Normalfall, denn
  /// „Weg zeigen“ setzt die Linie mit jeder Ortung neu
  /// (`screen-map.jsx:4008-4017`, `src.setData(data)` in `:2633`).
  void setRouteLine(MapRouteLine line) {
    _routeLines[line.id] = line;
    if (_driver == null) {
      return;
    }
    final MapRouteLine? installed = _installedRouteLines[line.id];
    if (installed != null && installed.looksLike(line)) {
      _installedRouteLines[line.id] = line;
      _enqueue('map.route_line.update', (MapOverlayDriver driver) async {
        await driver.setGeoJsonSource(
          routeLineSourceId(line.id),
          routeLineGeoJson(line),
        );
      });
      return;
    }
    // P44d: ein anderes Aussehen (Spur gewechselt, Theme gewechselt) braucht
    // andere Ebenen. MapLibre kann Malwerte über `maplibre_gl` nicht zur
    // Laufzeit ändern (P65), also herunter und neu.
    if (installed != null) {
      _uninstallRouteLine(installed);
    }
    _installRouteLine(line);
  }

  /// Nimmt die Linie [lineId] herunter. Unbekannt heißt: nichts tun.
  ///
  /// Erst die Ebenen, dann die Quelle, wie bei [removeOverlay] und wie in
  /// `mapClearOverview` (`screen-map.jsx:2686-2688`).
  void removeRouteLine(String lineId) {
    _routeLines.remove(lineId);
    final MapRouteLine? installed = _installedRouteLines[lineId];
    if (installed == null) {
      return;
    }
    _uninstallRouteLine(installed);
  }

  void _uninstallRouteLine(MapRouteLine line) {
    _installedRouteLines.remove(line.id);
    _enqueue('map.route_line.remove', (MapOverlayDriver driver) async {
      for (final String layerId in routeLineLayerIdsOf(line).reversed) {
        await driver.removeLayer(layerId);
      }
      await driver.removeSource(routeLineSourceId(line.id));
    });
  }

  /// Registriert Bilder und schiebt sie zur Karte, wenn eine steht.
  void registerImages(List<MapOverlayImage> images) {
    for (final MapOverlayImage image in images) {
      _images[image.styleId] = image;
      _pushImage(image);
    }
  }

  /// Legt [overlay] auf oder tauscht die Daten einer schon liegenden aus.
  void setOverlay(MapOverlay overlay) {
    _reportUnknownStyles(overlay);
    _overlays[overlay.id] = overlay;
    if (_driver == null) {
      return;
    }
    if (_installed.contains(overlay.id)) {
      _enqueue('map.overlay.update', (MapOverlayDriver driver) async {
        await driver.setGeoJsonSource(
          overlaySourceId(overlay.id),
          overlayGeoJson(overlay),
        );
      });
      return;
    }
    _install(overlay);
  }

  /// Nimmt die Überlagerung [overlayId] herunter. Unbekannt heißt: nichts tun.
  void removeOverlay(String overlayId) {
    _overlays.remove(overlayId);
    if (!_installed.remove(overlayId)) {
      return;
    }
    _enqueue('map.overlay.remove', (MapOverlayDriver driver) async {
      // Erst die Layer, dann die Quelle. Umgekehrt hinge ein Layer an einer
      // Quelle, die es nicht mehr gibt.
      for (final String layerId in overlayLayerIds(overlayId)) {
        await driver.removeLayer(layerId);
      }
      await driver.removeSource(overlaySourceId(overlayId));
    });
  }

  /// Meldet jeden Tipp auf eine Gruppe. Der Karten-Host reicht das nur durch.
  Stream<MapOverlayGroupTap> get groupTaps => _groupTaps.stream;

  /// Meldet jeden Tipp auf einen einzelnen Punkt. Reicht ebenfalls nur durch.
  Stream<MapOverlayPointTap> get pointTaps => _pointTaps.stream;

  /// Das SDK meldet einen Tipp. Ruft die Kartenfläche aus
  /// `controller.onFeatureTapped.add(...)`.
  ///
  /// Ordnet [layerId] über Mitgliedschaft einer installierten Überlagerung zu,
  /// siehe [mapOverlayLayerTapOf]. Drei Fälle:
  ///
  /// 1. **Ein Gruppen-Layer:** [groupTaps] meldet einen Tipp mit der Kennung
  ///    der Überlagerung.
  /// 2. **Der Punkt-Layer:** [pointTaps] meldet einen Tipp mit der Kennung der
  ///    Überlagerung **und** der des Punktes.
  /// 3. **Eine unbekannte Kennung:** [unknownLayerTapEvent], siehe dort.
  ///
  /// [featureId] ist die Kennung, die das SDK am getroffenen Merkmal meldet.
  /// **Für einen Gruppen-Tipp wird sie bewusst nicht benutzt**, siehe
  /// [mapOverlayLayerTapOf], Abschnitt „Nur `lng`/`lat` und `layerId`": bei
  /// einem von MapLibre erzeugten Gruppen-Merkmal ist sie nicht nachweislich
  /// vorhanden, und alle Gruppen trügen dann dieselbe. Für einen einzelnen
  /// Punkt ist sie verlässlich, weil `overlayGeoJson` sie selbst oben ins
  /// Merkmal schreibt.
  void handleFeatureTapped({
    required String featureId,
    required String layerId,
    required LatLng at,
  }) {
    switch (mapOverlayLayerTapOf(
      featureId: featureId,
      layerId: layerId,
      coordinates: at,
      installedOverlayIds: _installed,
    )) {
      case MapOverlayLayerTapGroup(:final MapOverlayGroupTap tap):
        _groupTaps.add(tap);
      case MapOverlayLayerTapPoint(:final MapOverlayPointTap tap):
        _pointTaps.add(tap);
      case MapOverlayLayerTapUnknown():
        _diagnostics.report(
          DiagnosticEvent(unknownLayerTapEvent, <String, String>{
            'layerId': layerId,
          }),
        );
    }
  }

  /// Vergisst alles. Ruft der Karten-Host beim Entsorgen.
  void dispose() {
    unbindSurface();
    _images.clear();
    _overlays.clear();
    _routeLines.clear();
    unawaited(_groupTaps.close());
    unawaited(_pointTaps.close());
  }

  // ---------------------------------------------------------------------------
  // Innenleben
  // ---------------------------------------------------------------------------

  void _pushImage(MapOverlayImage image) {
    if (_driver == null) {
      return;
    }
    _enqueue('map.overlay.image', (MapOverlayDriver driver) async {
      await driver.addImage(image.styleId, image.bytes);
    });
  }

  /// Legt Quelle und Layer an.
  ///
  /// Die Reihenfolge der Layer ist die Zeichenreihenfolge: der zuletzt
  /// angelegte liegt oben. Sie folgt der Quelle
  /// (`screen-map.jsx:1954-2029`): Grundkreis, weicher Mittelkreis, Glanz,
  /// Zahl. Die einzelnen Punkte kommen zuletzt, damit ein Ballon nicht hinter
  /// einer Gruppe verschwindet.
  ///
  /// **Als installiert gilt die Überlagerung sofort**, damit ein zweiter
  /// [setOverlay], der vor dem Ende der Kette kommt, nicht ein zweites Mal
  /// anlegt. Scheitert das Anlegen der Quelle, wird die Markierung wieder
  /// zurückgenommen: sonst nähme jeder spätere [setOverlay] den Weg über
  /// `setGeoJsonSource` in eine Quelle, die es nicht gibt, und die
  /// Überlagerung fehlte bis zum nächsten Binden. Scheitert erst ein Layer,
  /// steht die Quelle, und die Markierung bleibt.
  ///
  /// Worunter die Ebenen kommen ([MapOverlay.below]), wird wie bei
  /// [_installRouteLine] beim Einreihen gefragt. Kommt die andere erst danach,
  /// legt sie sich von selbst darüber.
  void _install(MapOverlay overlay) {
    final String? above = _installed.contains(overlay.below)
        ? overlay.below
        : null;
    _installed.add(overlay.id);
    final int generation = _surfaceGeneration;
    _enqueue('map.overlay.install', (MapOverlayDriver driver) async {
      if (generation != _surfaceGeneration) {
        return;
      }
      final String sourceId = overlaySourceId(overlay.id);
      try {
        await driver.addSource(sourceId, overlaySourceProperties(overlay));
      } on Object {
        // Nur zurücknehmen, wenn die Karte noch dieselbe ist. Wurde während
        // des Wartens neu gebunden, gehört die Markierung schon der neuen
        // Installation.
        if (generation == _surfaceGeneration) {
          _installed.remove(overlay.id);
        }
        rethrow;
      }

      // Ihre Quelle kann inzwischen gescheitert sein, dann fehlt die Ebene.
      final String? below = above != null && _installed.contains(above)
          ? _lowestLayerIdOf(above)
          : null;
      if (overlay.grouping != null) {
        for (final MapOverlayGroupLayer layer in overlayGroupCircleLayers(
          overlay.id,
        )) {
          await driver.addCircleLayer(
            sourceId,
            layer.layerId,
            layer.properties,
            minzoom: overlay.minZoom,
            maxzoom: overlay.maxZoom,
            filter: groupFilter,
            belowLayerId: below,
          );
        }
        await driver.addSymbolLayer(
          sourceId,
          overlayGroupCountLayerId(overlay.id),
          overlayGroupCountProperties(),
          minzoom: overlay.minZoom,
          maxzoom: overlay.maxZoom,
          filter: groupFilter,
          belowLayerId: below,
        );
      }

      await driver.addSymbolLayer(
        sourceId,
        overlayPointLayerId(overlay.id),
        overlayPointProperties(hasFixedSize: overlay.hasFixedSize),
        minzoom: overlay.minZoom,
        maxzoom: overlay.maxZoom,
        belowLayerId: below,
        // Ohne Gruppierung trägt kein Feature `point_count`, der Filter ist
        // dann für jedes wahr. Er steht trotzdem, weil er sonst genau in dem
        // Moment fehlte, in dem eine Überlagerung gruppiert wird.
        filter: singlePointFilter,
      );
    });
  }

  /// Legt Quelle und beide Ebenen einer Linie an, Rand unter Punkten.
  ///
  /// ## Unter die unterste Überlagerung, und warum das beim Einreihen gefragt
  /// wird
  ///
  /// In der Quelle liegen die Ballons als DOM-Marker **über** der Karte und
  /// damit über jeder Linie. Hier sind die fernen Ballons Symbole in der
  /// Karte; eine obenauf gelegte Linie zöge ihre Punkte über jeden Ballon,
  /// der auf ihrem Weg steht. Deshalb kommt sie unter die unterste liegende
  /// Überlagerung.
  ///
  /// **Gefragt wird beim Einreihen und nicht beim Ausführen.** Was in diesem
  /// Augenblick in [_installed] steht, ist in der Kette **vor** diesem Schritt
  /// angelegt worden, seine Ebenen stehen also, wenn er läuft. Beim Ausführen
  /// gefragt, könnte [_installed] schon eine Überlagerung enthalten, deren
  /// Anlegen erst **hinter** diesem Schritt eingereiht ist; `belowLayerId`
  /// zeigte dann auf eine Ebene, die es noch nicht gibt.
  ///
  /// Die Markierung als installiert und ihr Zurücknehmen folgen [_install].
  void _installRouteLine(MapRouteLine line) {
    _installedRouteLines[line.id] = line;
    final int generation = _surfaceGeneration;
    final String? below = _lowestOverlayLayerId();
    _enqueue('map.route_line.install', (MapOverlayDriver driver) async {
      if (generation != _surfaceGeneration) {
        return;
      }
      final String sourceId = routeLineSourceId(line.id);
      try {
        await driver.addSource(
          sourceId,
          GeojsonSourceProperties(data: routeLineGeoJson(line)),
        );
      } on Object {
        if (generation == _surfaceGeneration) {
          _installedRouteLines.remove(line.id);
        }
        rethrow;
      }
      final List<MapLineStroke>? strokes = line.strokes;
      if (strokes != null) {
        for (final MapLineStroke stroke in strokes) {
          await driver.addLineLayer(
            sourceId,
            routeLineStrokeLayerId(line.id, stroke),
            routeLineStrokeProperties(stroke),
            belowLayerId: below,
            enableInteraction: false,
          );
        }
        return;
      }
      await driver.addLineLayer(
        sourceId,
        routeLineCasingLayerId(line.id),
        routeLineCasingProperties,
        belowLayerId: below,
        enableInteraction: false,
      );
      await driver.addLineLayer(
        sourceId,
        routeLineDotsLayerId(line.id),
        routeLineDotsProperties,
        belowLayerId: below,
        enableInteraction: false,
      );
    });
  }

  /// Die unterste Ebene der zuerst installierten Überlagerung, oder `null`.
  ///
  /// [_installed] ist eine Menge mit Einfügereihenfolge, und die zuerst
  /// angelegte Überlagerung liegt im SDK zuunterst. Ihre unterste Ebene ist
  /// der Grundkreis der Gruppen, ohne Gruppierung der Punkt-Layer, siehe
  /// [_install]. Eine, die später mit [MapOverlay.below] darunter kam, zählt
  /// nicht; die Linie liegt dann über ihr.
  String? _lowestOverlayLayerId() {
    for (final String overlayId in _installed) {
      final String? layerId = _lowestLayerIdOf(overlayId);
      if (layerId != null) {
        return layerId;
      }
    }
    return null;
  }

  String? _lowestLayerIdOf(String overlayId) => switch (_overlays[overlayId]) {
    null => null,
    MapOverlay(grouping: null) => overlayPointLayerId(overlayId),
    MapOverlay() => overlayGroupCircleLayerIds(overlayId).first,
  };

  /// Meldet jeden Punkt, dessen Bild niemand registriert hat.
  ///
  /// Gemeldet wird **je Kennung einmal** und nicht je Punkt: 600 Fakten
  /// derselben unbekannten Kategorie sind ein Fehler, nicht 600.
  void _reportUnknownStyles(MapOverlay overlay) {
    final Set<String> unknown = <String>{};
    for (final MapOverlayPoint point in overlay.points) {
      if (!_images.containsKey(point.styleId)) {
        unknown.add(point.styleId);
      }
    }
    if (unknown.isEmpty) {
      return;
    }
    final List<String> sorted = unknown.toList()..sort();
    _diagnostics.report(
      DiagnosticEvent(unknownStyleEvent, <String, String>{
        'overlay': overlay.id,
        'styles': sorted.join(','),
      }),
    );
  }

  /// Hängt einen SDK-Vorgang hinten an die Kette.
  ///
  /// ## Warum eine Kette und nicht einfach `await`
  ///
  /// Die öffentlichen Methoden sind synchron, weil ihre Aufrufer es sind: ein
  /// Feature setzt eine Überlagerung und wartet nicht. Die SDK-Aufrufe darunter
  /// sind es nicht, und ihre **Reihenfolge ist tragend**: eine Quelle muss vor
  /// ihren Layern stehen, ein Bild vor dem Layer, der es benutzt. Zwei
  /// unabhängig gestartete Ketten könnten sich überholen, und das Ergebnis
  /// wäre eine Karte, die je nach Laufzeit anders aussieht.
  ///
  /// **Ein Fehlschlag beendet die Kette nicht.** Er wird über
  /// [reportDetached] gemeldet und danach abgefangen: bliebe er stehen, wäre
  /// jeder spätere Vorgang mit ihm gescheitert, und ein einziger fehlerhafter
  /// Layer legte die Karte für den Rest der Sitzung still.
  void _enqueue(String origin, Future<void> Function(MapOverlayDriver) step) {
    final Future<void> next = _work.then<void>((_) async {
      final MapOverlayDriver? driver = _driver;
      if (driver == null) {
        // Die Karte ist verschwunden, während der Vorgang in der Kette stand.
        return;
      }
      try {
        await step(driver);
      } on Object {
        // E-1012: Verschwand die Karte mitten im Vorgang, etwa beim Abmelden,
        // ist mit ihr auch weg, was hier scheiterte.
        if (identical(_driver, driver)) {
          rethrow;
        }
      }
    });
    _work = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    reportDetached(next, origin: origin);
  }
}

// -----------------------------------------------------------------------------
// Kennungen
// -----------------------------------------------------------------------------

/// Die Kennung der Quelle einer Überlagerung.
///
/// Abgeleitet und nicht frei wählbar: zwei Namen für dieselbe Sache sind zwei
/// Gelegenheiten, sich zu vertippen, und ein vertippter Quellenname fällt erst
/// als leere Karte auf.
String overlaySourceId(String overlayId) => '$overlayId.source';

/// Die Kennungen der Gruppen-Layer, in Zeichenreihenfolge.
///
/// Entspricht `fact-clusters`, `fact-clusters-mid` und `fact-clusters-shine`
/// (`screen-map.jsx:1956`, `:1972`, `:1988`).
List<String> overlayGroupCircleLayerIds(String overlayId) => <String>[
  '$overlayId.groups',
  '$overlayId.groups-mid',
  '$overlayId.groups-shine',
];

/// Die Kennung des Layers mit der Anzahl je Gruppe (`fact-cluster-count`).
String overlayGroupCountLayerId(String overlayId) => '$overlayId.group-count';

/// Die Kennung des Layers mit den einzelnen Punkten.
String overlayPointLayerId(String overlayId) => '$overlayId.points';

/// Alle Layer einer Überlagerung, in Zeichenreihenfolge.
List<String> overlayLayerIds(String overlayId) => <String>[
  ...overlayGroupCircleLayerIds(overlayId),
  overlayGroupCountLayerId(overlayId),
  overlayPointLayerId(overlayId),
];

// -----------------------------------------------------------------------------
// Antippen
// -----------------------------------------------------------------------------

/// Was ein getroffener Layer für [MapOverlayHost.handleFeatureTapped] bedeutet.
///
/// `sealed`, damit `switch` in [MapOverlayHost.handleFeatureTapped] ohne
/// `default` auskommt: ein vierter Fall, den niemand bedient, fällt dem
/// Übersetzer auf und nicht erst am Gerät.
@visibleForTesting
sealed class MapOverlayLayerTap {
  const MapOverlayLayerTap();
}

/// Der Layer gehört zu einer Gruppe: einem der drei Kreise oder der Zahl.
@visibleForTesting
final class MapOverlayLayerTapGroup extends MapOverlayLayerTap {
  /// Erzeugt den Fall mit dem fertigen Tipp.
  const MapOverlayLayerTapGroup(this.tap);

  /// Der Tipp, wie er über [MapOverlayHost.groupTaps] gemeldet wird.
  final MapOverlayGroupTap tap;
}

/// Der Layer ist der Punkt-Layer einer installierten Überlagerung.
///
/// Der Fall trägt einen Tipp, weil er einen belegten Empfänger hat
/// (ADR-002): das Sammel-Erlebnis öffnet einen einzelnen Fakt.
@visibleForTesting
final class MapOverlayLayerTapPoint extends MapOverlayLayerTap {
  /// Erzeugt den Fall mit dem fertigen Tipp.
  const MapOverlayLayerTapPoint(this.tap);

  /// Der Tipp, wie er über [MapOverlayHost.pointTaps] gemeldet wird.
  final MapOverlayPointTap tap;
}

/// Kein installierter Layer einer bekannten Überlagerung trägt diese Kennung.
///
/// Siehe [MapOverlayHost.unknownLayerTapEvent] für die Begründung, warum das
/// ein Verdrahtungsfehler ist und kein Normalfall.
@visibleForTesting
final class MapOverlayLayerTapUnknown extends MapOverlayLayerTap {
  /// Erzeugt den Fall.
  const MapOverlayLayerTapUnknown();
}

/// Übersetzt den Rückruf des SDK in einen [MapOverlayLayerTap].
///
/// ## Warum das eine benannte, reine Funktion ist und keine private Zeile
///
/// Nach dem Vorbild von `mapCameraViewOf` (`map_surface.dart`): die Anmeldung
/// `controller.onFeatureTapped.add(...)` läuft in `_onMapCreated` und damit im
/// Widget-Test **nie**, weil ohne Plattformkanal kein Controller entsteht.
/// Vertauschte `lat` und `lng` gingen sonst durch jede Suite und fielen erst
/// am Gerät auf, als Ballon-Tipp, der eine Stelle in Somalia liefert. Als
/// eigene, reine Funktion ist genau diese Übersetzung ohne Karte und ohne SDK
/// prüfbar.
///
/// ## Nur `lng`/`lat` und `layerId`, nichts sonst aus dem Payload
///
/// Der Rückruf des SDK trägt außerdem `x`/`y` (als `Point<double>`) und `id`.
/// Beide sind hier absichtlich nicht gefragt: `x`/`y` sind plattformasymmetrisch,
/// Android liefert rohe Gerätepixel, iOS UIKit-Punkte
/// (`maplibre_gl 0.26.2`, `MapLibreMapController.java:2128-2131` gegen
/// `MapLibreMapController.swift:1425-1432`), und
/// dieser Pfad braucht sie nicht. `id` ist für ein von MapLibre erzeugtes
/// Gruppen-Merkmal im Pub-Cache nicht als vorhanden nachweisbar (der Typ liegt
/// in `maplibre-native`); ist sie `null`, macht `payload["id"].toString()`
/// (`controller.dart:121`) daraus die Zeichenkette `"null"`, und **alle**
/// Gruppen trügen dieselbe Kennung, lautlos.
///
/// **Für einen einzelnen Punkt gilt das nicht, und dort wird sie
/// gebraucht.** Diese Kennung stammt nicht von MapLibre, sondern von
/// `overlayGeoJson`, das sie **oben** ins Merkmal schreibt und nicht unter
/// `properties`; der Kopfkommentar dort begründet genau diese Zeile. Sie
/// kommt deshalb als [featureId] herein und geht ausschließlich in einen
/// Punkt-Tipp. Ein Gruppen-Tipp bekommt sie weiterhin nicht zu sehen.
///
/// ## Die Zuordnung ist Mitgliedschaft, keine Zerlegung der Zeichenkette
///
/// Für jede installierte Überlagerung wird geprüft, ob [layerId] zu ihren
/// Gruppen-Layern oder ihrem Punkt-Layer gehört. Ein Zerlegen an `.` wäre eine
/// zweite, stille Kopie des Kennungsschemas aus `overlaySourceId` und den
/// Funktionen darüber.
@visibleForTesting
MapOverlayLayerTap mapOverlayLayerTapOf({
  required String featureId,
  required String layerId,
  required LatLng coordinates,
  required Iterable<String> installedOverlayIds,
}) {
  for (final String overlayId in installedOverlayIds) {
    final bool isGroupLayer =
        overlayGroupCircleLayerIds(overlayId).contains(layerId) ||
        layerId == overlayGroupCountLayerId(overlayId);
    if (isGroupLayer) {
      return MapOverlayLayerTapGroup(
        MapOverlayGroupTap(
          overlayId: overlayId,
          position: MapPosition(
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
          ),
        ),
      );
    }
    if (layerId == overlayPointLayerId(overlayId)) {
      return MapOverlayLayerTapPoint(
        MapOverlayPointTap(
          overlayId: overlayId,
          pointId: featureId,
          position: MapPosition(
            latitude: coordinates.latitude,
            longitude: coordinates.longitude,
          ),
        ),
      );
    }
  }
  return const MapOverlayLayerTapUnknown();
}

// -----------------------------------------------------------------------------
// GeoJSON und Quelle
// -----------------------------------------------------------------------------

/// Die Eigenschaft, unter der der Zustand eines Punktes im GeoJSON steht.
const String overlayStateProperty = 'state';

/// Die Eigenschaft, unter der die Stil-Kennung eines Punktes im GeoJSON steht.
const String overlayStyleProperty = 'style';

/// Übersetzt eine Überlagerung in eine GeoJSON-`FeatureCollection`.
///
/// ## Die Kennung steht oben und nicht unter `properties`
///
/// Das ist die eine Zeile dieses Schritts, die man nicht sehen kann und die
/// später teuer wird. Der Antipp-Rückruf von `maplibre_gl 0.26.2` liefert dem
/// Aufrufer nur `id`, `layerId` und die beiden Positionen; die `properties`
/// des Features kommen gar nicht mit. Eine Kennung unter
/// `properties.id` ist damit beim Antippen **nicht erreichbar**, und was
/// ankommt, ist die Zeichenkette `"null"`, ohne Ausnahme und ohne Warnung.
///
/// Die Verhaltensquelle legt sie genau dorthin (`screen-map.jsx:1896`:
/// `properties: { id: f.id ?? f.nr, ... }`), weil sie ihre Ballons als
/// DOM-Elemente baut und die Eigenschaften selbst in der Hand hat. Wer das
/// GeoJSON eins zu eins übernimmt, erbt den Fehler.
///
/// `promoteId` löst das nicht: es wirkt laut eigener Doku des Pakets nur im
/// Web (`controller.dart:440-444`).
///
/// **Das Antippen selbst ist in diesem Schritt ausdrücklich nicht gebaut.**
/// Die Kennung liegt trotzdem von Anfang an richtig, weil sie später zu
/// verschieben hieße, die Daten aller Punkte neu zu schreiben, während der
/// Fehler sich als „das Antippen geht nicht" zeigt und nicht als „die Kennung
/// liegt falsch".
Map<String, dynamic> overlayGeoJson(MapOverlay overlay) => <String, dynamic>{
  'type': 'FeatureCollection',
  'features': <Map<String, dynamic>>[
    for (final MapOverlayPoint point in overlay.points)
      <String, dynamic>{
        'type': 'Feature',
        'id': point.id,
        'geometry': <String, dynamic>{
          'type': 'Point',
          // GeoJSON zählt Länge vor Breite (RFC 7946 §3.1.1), die Domäne
          // umgekehrt. Das ist die eine Stelle, an der die Vertauschung
          // lautlos wäre: Punkte lägen dann irgendwo in Somalia, und im
          // Widget-Test sähe niemand etwas davon.
          'coordinates': <double>[
            point.position.longitude,
            point.position.latitude,
          ],
        },
        'properties': <String, dynamic>{
          overlayStyleProperty: point.styleId,
          overlayStateProperty: point.state,
        },
      },
  ],
};

/// Die Quelleneigenschaften einer Überlagerung.
///
/// **`cluster`, `clusterMaxZoom` und `clusterRadius` gibt es nur auf diesem
/// Weg.** `addGeoJsonSource` reicht auf Android allein `withSynchronousUpdate`
/// durch (`MapLibreMapController.java:448`) und gruppiert deshalb **nie**,
/// ohne Fehlermeldung. Der `SourcePropertyConverter` setzt die drei Felder auf
/// beiden Plattformen um (`SourcePropertyConverter.java:82-95`).
///
/// **`clusterMaxZoom` verliert auf Android seine Nachkommastellen.**
/// `Convert.toInt` ist `((Number) o).intValue()` (`Convert.java:101-103`), also
/// Abschneiden und nicht Runden. Der Typ hier ist [double], weil das Paket ihn
/// so führt; ankommen dürfen trotzdem nur ganze Zoomstufen. Steht bei
/// [MapOverlayGrouping.maxZoom].
GeojsonSourceProperties overlaySourceProperties(MapOverlay overlay) {
  final MapOverlayGrouping? grouping = overlay.grouping;
  return GeojsonSourceProperties(
    data: overlayGeoJson(overlay),
    cluster: grouping != null,
    clusterMaxZoom: grouping?.maxZoom,
    // Der Standard des Pakets ist 50 (`source_properties.dart:517`; `:514`
    // ist `buffer = 128`). Ohne
    // Gruppierung ist der Wert bedeutungslos, und ihn dann zu setzen wäre eine
    // Zahl ohne Aussage.
    clusterRadius: grouping?.radiusInScreenPixels ?? 50,
  );
}

// -----------------------------------------------------------------------------
// Layer
// -----------------------------------------------------------------------------

/// Filtert auf Gruppen: nur Features, die eine Anzahl tragen.
///
/// `point_count` setzt MapLibre selbst an jede Gruppe
/// (`source_properties.dart:445-452`). Gleiche Bedingung wie
/// `screen-map.jsx:1960`.
const List<Object> groupFilter = <Object>['has', 'point_count'];

/// Filtert auf einzelne Punkte: alles, was keine Gruppe ist.
///
/// Gegenstück zu [groupFilter], gleiche Bedingung wie `screen-map.jsx:2044`.
const List<Object> singlePointFilter = <Object>[
  '!',
  <Object>['has', 'point_count'],
];

/// Der Radius einer Gruppe, gestuft nach ihrer Anzahl.
///
/// `screen-map.jsx:1918-1925`, unverändert übernommen.
const List<Object> _groupRadius = <Object>[
  'step',
  <Object>['get', 'point_count'],
  24,
  20,
  30,
  50,
  38,
  100,
  46,
  200,
  54,
];

/// Ein Kreis-Layer einer Gruppe: seine Kennung und sein Aussehen.
///
/// Zusammen und nicht als zwei parallele Listen, damit eine hinzugefügte Stufe
/// nicht an einer Stelle vergessen werden kann.
@immutable
class MapOverlayGroupLayer {
  /// Erzeugt die Zuordnung.
  const MapOverlayGroupLayer(this.layerId, this.properties);

  /// Die Kennung des Layers.
  final String layerId;

  /// Sein Aussehen.
  final CircleLayerProperties properties;
}

/// Die drei Kreis-Layer einer Gruppe, in Zeichenreihenfolge.
///
/// Übernommen aus `screen-map.jsx:1954-2002`. Die Farbstufen bleiben in der
/// FACT-Palette, und `addCircleLayer` bildet `circle-blur`,
/// `circle-translate` und `circle-stroke-*` eins zu eins ab
/// (`layer_properties.dart`, `CircleLayerProperties`).
List<MapOverlayGroupLayer> overlayGroupCircleLayers(String overlayId) {
  final List<String> ids = overlayGroupCircleLayerIds(overlayId);
  return <MapOverlayGroupLayer>[
    MapOverlayGroupLayer(
      ids[0],
      const CircleLayerProperties(
        circleColor: <Object>[
          'step',
          <Object>['get', 'point_count'],
          '#C9740A',
          20,
          '#A04210',
          50,
          '#7A1B0A',
          100,
          '#5A1208',
          200,
          '#3A0A04',
        ],
        circleRadius: _groupRadius,
        circleStrokeWidth: 4,
        circleStrokeColor: 'rgba(255,255,255,0.95)',
        circleOpacity: 1,
      ),
    ),
    MapOverlayGroupLayer(
      ids[1],
      const CircleLayerProperties(
        circleColor: <Object>[
          'step',
          <Object>['get', 'point_count'],
          '#F39C0E',
          20,
          '#E8380D',
          50,
          '#B83A2E',
          100,
          '#8E1F0A',
          200,
          '#6B1A0A',
        ],
        circleRadius: <Object>['*', _groupRadius, 0.92],
        circleBlur: 0.35,
        circleStrokeWidth: 0,
        circleOpacity: 1,
      ),
    ),
    MapOverlayGroupLayer(
      ids[2],
      const CircleLayerProperties(
        circleColor: <Object>[
          'step',
          <Object>['get', 'point_count'],
          '#FFD27A',
          20,
          '#F39C0E',
          50,
          '#E8380D',
          100,
          '#C82A0A',
          200,
          '#A82508',
        ],
        circleRadius: <Object>['*', _groupRadius, 0.72],
        circleTranslate: <double>[-2, -3],
        circleBlur: 0.9,
        circleStrokeWidth: 0,
        circleOpacity: 1,
      ),
    ),
  ];
}

/// Die Beschriftung mit der Anzahl je Gruppe.
///
/// `screen-map.jsx:2003-2029`, nur der Rand um die Ziffern ist kräftiger: Die
/// kleinen Haufen sind innen hellgelb, dort war die weiße Zahl blass (E-877).
///
/// **Ungeprüft und deshalb hier vermerkt:** diese Beschriftung ist die erste
/// im ganzen Projekt, die wirklich Glyphen anfordert. Der gebackene Stil hat
/// dafür einen Endpunkt (`assets/map/fact_map_style.json:18`), der bisher nie
/// beansprucht wurde, weil in ihm alle Beschriftungen ausgeblendet sind. Ob
/// `Noto Sans Bold` dort ausgeliefert wird, ist ohne Gerät nicht zu
/// beantworten; fehlt die Schrift, bleiben die Kreise stehen und die Zahlen
/// weg.
SymbolLayerProperties overlayGroupCountProperties() =>
    const SymbolLayerProperties(
      textField: '{point_count_abbreviated}',
      textFont: <String>['Noto Sans Bold'],
      textSize: <Object>[
        'step',
        <Object>['get', 'point_count'],
        14,
        20,
        16,
        50,
        18,
        100,
        20,
        200,
        22,
      ],
      textAllowOverlap: true,
      textColor: '#ffffff',
      textHaloColor: 'rgba(58,10,4,0.8)',
      textHaloWidth: 1.5,
    );

/// Die Zoom-Skalierung der einzelnen Punkte, als Ausdruck.
///
/// Die Quelle rechnet sie in JavaScript aus (`screen-map.jsx:1799`):
///
/// ```js
/// const mapGetScale = z => Math.max(0.42, Math.min(1.25, (z - 11) / 6));
/// ```
///
/// Das ist eine reine Funktion des Zooms, also genau das, was ein
/// `interpolate`-Ausdruck ohne einen einzigen Kanalaufruf leistet. Die beiden
/// Stützstellen sind die Knickpunkte der Klammer und nicht gewählt:
/// `(z - 11) / 6` erreicht 0,42 bei `z = 13,52` und 1,25 bei `z = 18,5`.
/// Außerhalb der Stützstellen hält MapLibre den jeweiligen Randwert, und
/// genau das tun `Math.max` und `Math.min` auch.
///
/// ## Die Zahl stimmt, der Operand ist ein anderer
///
/// **`icon-size` skaliert das ganze Bild, die Quelle skaliert nur den Kopf.**
/// `screen-map.jsx:2185` setzt `scale()` auf `.coin-float-wrap`, und die
/// umschließt in `coinMakeEl` allein den Kopf (`:1844-1861`); Stiel und
/// Bodenschatten liegen außerhalb und behalten ihre 50 beziehungsweise 7
/// Pixel. Hier trägt ein Bild alle drei Teile, der Faktor greift also auf
/// alles.
///
/// Sichtbar wird der Unterschied beim Herauszoomen: auf Zoom 13,5 hängt in der
/// Quelle ein kleiner Kopf an einem vollen Stiel, hier schrumpft der Stiel mit.
/// Das ist eine bewusst in Kauf genommene Abweichung und keine Übernahme: den
/// Kopf allein zu skalieren hieße, je Zoomstufe ein eigenes Bild zu zeichnen.
const List<Object> overlayPointSizeExpression = <Object>[
  'interpolate',
  <Object>['linear'],
  <Object>['zoom'],
  13.52,
  0.42,
  18.5,
  1.25,
];

/// Das Aussehen der einzelnen Punkte.
///
/// ## `icon-image` liest die Eigenschaft, statt sie abzubilden
///
/// **Bewusste Abweichung von der Vorgabe, einen `match`-Ausdruck zu benutzen.**
/// Der tragende Grund ist einer und nur einer: ein `match` kostet eine Liste
/// aller Kategorien, und die müsste in `lib/map/` stehen und mit jeder neuen
/// Kategorie mitwachsen. Genau diese Grenze hält Regel 18 frei; eine Liste
/// hier wäre der Griff darüber, und sie wäre die Sorte Doppelpflege, die man
/// beim nächsten Mal vergisst.
///
/// **Ein `match` mit leerem Standardausgang verhält sich nicht genau wie
/// dieses `get`.** Für eine unbekannte Kennung liefert `get` die Zeichenkette
/// selbst, `match` die leere; gleich ist allein, dass MapLibre in beiden Fällen
/// nichts zeichnet. Der Unterschied ist sogar einer zugunsten des `get`: die
/// native Meldung nennt dann die gesuchte Kennung beim Namen.
///
/// Der Schutz gegen eine unbekannte Kennung ist deshalb nicht der Ausdruck,
/// sondern [MapOverlayHost.unknownStyleEvent]. Das Feature bildet unbekannte
/// Kategorien seinerseits schon auf `hist` ab und meldet das ebenfalls; der
/// Ausdruck sieht sie also gar nicht.
///
/// ## `icon-allow-overlap` ist Parität und keine Bequemlichkeit
///
/// Die Quelle setzt für jeden einzelnen Punkt einen DOM-Marker
/// (`screen-map.jsx:2187`), und DOM-Marker verdrängen einander nie. Ohne
/// diesen Schalter blendet MapLibre kollidierende Symbole aus, und in einer
/// dicht besetzten Altstadt verschwände die Hälfte der Ballons, ohne dass
/// jemand einen Fehler sähe.
///
/// ## Der Punkt sitzt unten
///
/// `icon-anchor: bottom` setzt die Unterkante des Bildes auf die Koordinate,
/// wie `new mapboxgl.Marker({ element: el, anchor: 'bottom' })` in
/// `screen-map.jsx:2187`.
/// Der Kopf des Ballons schwebt darüber, am Boden steht sein Schatten.
///
/// [hasFixedSize] siehe [MapOverlay.hasFixedSize].
SymbolLayerProperties overlayPointProperties({bool hasFixedSize = false}) =>
    SymbolLayerProperties(
      iconImage: const <Object>['get', overlayStyleProperty],
      iconSize: hasFixedSize ? 1 : overlayPointSizeExpression,
      iconAnchor: 'bottom',
      iconAllowOverlap: true,
    );

// -----------------------------------------------------------------------------
// Linien (P27d)
// -----------------------------------------------------------------------------

/// Die Kennung der Quelle einer Linie.
///
/// Mit eigenem Zusatz und nicht [overlaySourceId]: eine Linie und eine
/// Überlagerung mit derselben Kennung bekämen sonst dieselbe Quelle, und das
/// zweite `addSource` scheiterte.
String routeLineSourceId(String lineId) => '$lineId.line-source';

/// Der weiße Rand unter den Punkten (`fact-way-line-casing`,
/// `screen-map.jsx:2636`).
String routeLineCasingLayerId(String lineId) => '$lineId.line-casing';

/// Die orangen Punkte (`fact-way-line`, `screen-map.jsx:2638`).
String routeLineDotsLayerId(String lineId) => '$lineId.line-dots';

/// Beide Ebenen einer Linie, in Zeichenreihenfolge.
List<String> routeLineLayerIds(String lineId) => <String>[
  routeLineCasingLayerId(lineId),
  routeLineDotsLayerId(lineId),
];

/// Die Ebene eines Strichs einer Linie mit eigenem Aussehen (P44d).
String routeLineStrokeLayerId(String lineId, MapLineStroke stroke) =>
    '$lineId.line-${stroke.name}';

/// Die Ebenen von [line] in Zeichenreihenfolge, für Weg und Spur.
List<String> routeLineLayerIdsOf(MapRouteLine line) {
  final List<MapLineStroke>? strokes = line.strokes;
  return strokes == null
      ? routeLineLayerIds(line.id)
      : <String>[
          for (final MapLineStroke stroke in strokes)
            routeLineStrokeLayerId(line.id, stroke),
        ];
}

/// Ein Strich als Ebene (P44d), `screen-map.jsx:2815-2842`.
///
/// Die Breite wächst mit dem Zoom wie `width(base)` der Quelle: 60 Prozent
/// bei 13, ganz bei 17, 160 Prozent bei 20. Runde Enden und Ecken wie beim
/// Weg; bei einer Strichelung `[0, n]` werden daraus Punkte, siehe
/// [routeLineCasingProperties].
LineLayerProperties routeLineStrokeProperties(MapLineStroke stroke) {
  final String hex = (stroke.color & 0xFFFFFF)
      .toRadixString(16)
      .padLeft(6, '0')
      .toUpperCase();
  return LineLayerProperties(
    lineColor: '#$hex',
    lineWidth: <Object>[
      'interpolate',
      <Object>['linear'],
      <Object>['zoom'],
      13,
      stroke.width * 0.6,
      17,
      stroke.width,
      20,
      stroke.width * 1.6,
    ],
    lineOpacity: stroke.opacity,
    lineBlur: stroke.blur == 0 ? null : stroke.blur,
    lineDasharray: stroke.dash,
    lineCap: 'round',
    lineJoin: 'round',
  );
}

/// Übersetzt eine Linie in eine GeoJSON-`FeatureCollection` mit einem
/// `LineString` (`mapDrawWayLine`, `screen-map.jsx:2631`), bei mehreren
/// Teilstücken einem `MultiLineString` (die Spur, `screen-map.jsx:2808`).
/// Länge vor Breite, siehe [overlayGeoJson].
///
/// **Nie ein einzelnes `Feature`**, obwohl die Quelle das tut: Android liest
/// die Daten einer neuen Quelle mit `FeatureCollection.fromJson`
/// (`SourcePropertyConverter.java`, `maplibre_gl` 0.26.2). Ohne `features`
/// bricht MapLibre den ganzen Prozess ab (E-109).
Map<String, dynamic> routeLineGeoJson(MapRouteLine line) {
  List<List<double>> coordinatesOf(List<MapPosition> segment) => <List<double>>[
    for (final MapPosition position in segment)
      <double>[position.longitude, position.latitude],
  ];
  final bool single = line.segments.length == 1;
  return <String, dynamic>{
    'type': 'FeatureCollection',
    'features': <Map<String, dynamic>>[
      <String, dynamic>{
        'type': 'Feature',
        'properties': <String, dynamic>{},
        'geometry': <String, dynamic>{
          'type': single ? 'LineString' : 'MultiLineString',
          'coordinates': single
              ? coordinatesOf(line.path)
              : <List<List<double>>>[
                  for (final List<MapPosition> segment in line.segments)
                    coordinatesOf(segment),
                ],
        },
      },
    ],
  };
}

/// Der Rand: `MAP_ROUTE_CASING_PAINT` (`screen-map.jsx:773`) mit dem Layout
/// aus `:2637`, alles eins zu eins.
///
/// **Die Punkte entstehen aus einem Strich der Länge null mit runden
/// Enden.** `line-dasharray` zählt in Linienbreiten; `[0, 1.8]` heißt „kein
/// Strich, dann 1,8 Breiten Lücke“, und `line-cap: round` setzt an jedes
/// Strichende einen Halbkreis, zusammen also einen Kreis je Takt. Ob MapLibre
/// Native einen Strich der Länge null genauso zeichnet wie MapLibre GL JS im
/// Browser, ist **ohne Gerät nicht geprüft**; die Eigenschaften selbst bildet
/// `LineLayerProperties` vollständig ab.
const LineLayerProperties routeLineCasingProperties = LineLayerProperties(
  lineColor: '#FFFFFF',
  lineWidth: 16,
  lineDasharray: <double>[0, 1.8],
  lineOpacity: 0.95,
  lineCap: 'round',
  lineJoin: 'round',
);

/// Die Punkte: `MAP_ROUTE_DOT_PAINT` (`screen-map.jsx:774`), runde Enden wie
/// beim Rand. Der längere Takt (2,88 bei Breite 10 gegen 1,8 bei Breite 16)
/// ergibt denselben Abstand in Pixeln, 28,8, damit jeder orange Punkt auf
/// einem weißen sitzt.
const LineLayerProperties routeLineDotsProperties = LineLayerProperties(
  lineColor: '#E8380D',
  lineWidth: 10,
  lineDasharray: <double>[0, 2.88],
  lineOpacity: 1,
  lineCap: 'round',
  lineJoin: 'round',
);
