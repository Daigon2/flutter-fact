import 'dart:async';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:fact_app/map/presentation/map_camera_driver.dart';
import 'package:fact_app/map/presentation/map_camera_host.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/map_hand.dart';
import '../../../support/recording_diagnostic_sink.dart';
import '../../../support/test_clock.dart';

/// Die vier Absichten des Kartenbildschirms **durch das echte Gate und den
/// echten Host**.
///
/// ## Warum es diese Datei gibt
///
/// Ohne diese Datei läuft keine Prüfung diesen Weg zu Ende.
/// `map_camera_intents_test.dart` prüft reine Funktionen, also was in einer
/// Absicht steht. `map_page_test.dart` prüft, welche Absicht bei welcher Geste
/// entsteht, und benutzt dafür einen Doppelgänger des Hosts. Und
/// `test/map/presentation/map_camera_host_test.dart` kennt diese vier
/// Absichten überhaupt nicht, es baut sich eigene. **Zwischen „die Absicht ist
/// richtig" und „der Host tut damit das Richtige" lag also nichts**, und genau
/// dort saß der eine echte Fehler aus Schritt 13: ein Kompass-Tipp ohne
/// Ortung fror eine laufende Auto-Neigung ein.
///
/// Ohne Widget und ohne Karte: die Uhr ist gestellt, das SDK ist gefälscht.
/// Im Widget-Test entstünde nie ein `MapLibreMapController`
/// (`maplibre_map.dart:390-418` läuft ohne Plattformkanal nicht).
///
/// **Die Doppelgänger stehen hier noch einmal und nicht in `test/support/`.**
/// Sie sind drei kurze Klassen, und der einzige andere Aufrufer ist eine
/// Testdatei mit eigenem `main()`, die man nicht importieren kann, ohne sie zu
/// verstecken. Fällt ein dritter Aufrufer an, ist eine gemeinsame Datei
/// richtig; heute wäre sie Vorrat.
const MapPosition munich = MapPosition(latitude: 48.1351, longitude: 11.582);

/// Meter je Grad Breite, unabhängig hergeleitet in `map_position_test.dart`.
const double metersPerDegreeLatitude = 111194.92664455873;

MapPosition northOf(MapPosition from, double meters) => MapPosition(
  latitude: from.latitude + meters / metersPerDegreeLatitude,
  longitude: from.longitude,
);

MapCameraView viewAt({
  MapPosition center = munich,
  double zoom = 15,
  double bearing = 0,
  double pitch = 58,
}) => MapCameraView(center: center, zoom: zoom, bearing: bearing, pitch: pitch);

/// Ein Aufruf, der beim gefälschten SDK angekommen ist.
class DriverCall {
  DriverCall(this.target, this.duration);

  final MapCameraView target;

  /// `null` bei einem Sprung ohne Animation.
  final Duration? duration;
}

/// Das SDK, so schmal wie die Naht [MapCameraDriver].
class FakeCameraDriver implements MapCameraDriver {
  final List<DriverCall> calls = <DriverCall>[];
  final List<Completer<bool?>> pending = <Completer<bool?>>[];

  @override
  Future<bool?> animate(MapCameraView target, Duration duration) {
    calls.add(DriverCall(target, duration));
    final Completer<bool?> completer = Completer<bool?>();
    pending.add(completer);
    return completer.future;
  }

  @override
  Future<bool?> jump(MapCameraView target) {
    calls.add(DriverCall(target, null));
    return Future<bool?>.value(true);
  }

  @override
  Future<void> setTopInset(double insetInScreenPixels) async {}
}

void main() {
  late FakeCameraDriver driver;
  late RecordingDiagnosticSink sink;
  late TestClock clock;
  late MapCameraHost host;

  setUp(() {
    driver = FakeCameraDriver();
    sink = RecordingDiagnosticSink();
    clock = TestClock();
    host = MapCameraHost(diagnostics: sink, now: clock.call);
  });

  tearDown(() => host.dispose());

  void bind({MapCameraView? camera}) =>
      host.bindSurface(driver: driver, camera: camera ?? viewAt());

  /// Bringt die Blickrichtung zum Einrasten, so wie eine Zwei-Finger-Drehung
  /// es tut.
  void userRotatesTo(double bearing, {double zoom = 15, double pitch = 58}) {
    handMoves(
      host,
      viewAt(bearing: bearing, zoom: zoom, pitch: pitch),
      fingers: 2,
    );
    expect(host.debugBearingLocked, isTrue, reason: 'Vorbedingung');
  }

  /// Der letzte Grund, aus dem eine Absicht unterdrückt wurde.
  String? lastSuppression() {
    for (final DiagnosticEvent event in sink.events.reversed) {
      if (event.name == MapHostRegistry.suppressedEvent) {
        return event.attributes['reason'];
      }
    }
    return null;
  }

  group('Sky-Fall', () {
    test('fliegt in einem einzigen Aufruf auf alle vier Werte', () {
      bind(camera: viewAt(zoom: 14, pitch: 35));

      host.submitIntent(skyFallIntent(northOf(munich, 400)));

      final DriverCall call = driver.calls.single;
      expect(call.duration, skyFallDuration);
      expect(call.target.zoom, skyFallZoom);
      expect(call.target.pitch, skyFallPitch);
      expect(call.target.bearing, skyFallBearing);
      expect(call.target.center, northOf(munich, 400));
    });

    test('überschreibt, was gerade läuft', () {
      // Er weicht keiner Animation, und das ist am Host das einzige, woran
      // man es sehen kann: die Auto-Neigung liefe hier weiter.
      bind(camera: viewAt(zoom: 11, pitch: 0));
      host.handleCameraMove(viewAt(zoom: 16, pitch: 0));
      host.handleCameraIdle();
      expect(driver.calls, hasLength(1), reason: 'die Auto-Neigung läuft');

      host.submitIntent(skyFallIntent(munich));

      expect(driver.calls, hasLength(2));
      expect(driver.calls.last.target.zoom, skyFallZoom);
    });
  });

  group('GPS-Folgen', () {
    test('folgt, wenn die Strecke reicht, und schweigt, wenn nicht', () {
      bind();

      host.submitIntent(userPositionFollowIntent(northOf(munich, 100)));
      expect(driver.calls, hasLength(1));
      expect(driver.calls.single.duration, followDuration);
      expect(driver.calls.single.target.center, northOf(munich, 100));
      expect(
        driver.calls.single.target.zoom,
        15,
        reason: 'die Absicht fasst den Zoom nicht an, der Host füllt ihn auf',
      );

      // Die Animation ist um, und die Mindestpause von 800 Millisekunden auch.
      clock.advance(const Duration(milliseconds: 1000));
      host.submitIntent(userPositionFollowIntent(northOf(munich, 102)));

      expect(driver.calls, hasLength(1), reason: 'zwei Meter sind zu wenig');
      expect(lastSuppression(), 'distanceDeadZone');

      clock.advance(const Duration(milliseconds: 1000));
      host.submitIntent(userPositionFollowIntent(northOf(munich, 220)));

      expect(driver.calls, hasLength(2));
    });

    test(
      'die Mindestpause bremst, sobald das SDK die Animation abmeldet',
      () async {
        // **Mit den Zahlen der Quelle greift die Pause nur dort, wo das SDK
        // antwortet.** Die Animation dauert 900 Millisekunden, die Pause misst
        // 800: solange der Host die Animation für laufend hält, unterdrückt
        // bereits Vorrangregel 3, und wenn sie abgelaufen ist, ist auch die
        // Pause um. Erst die Rückmeldung `true`, die es nach eigener Doku des
        // Pakets nur auf Android gibt, löscht den Animationszustand früher, und
        // dann ist die Pause die Grenze, die zählt. Auf iOS (`null`, „keine
        // Auskunft") ist dieser Zweig unerreichbar.
        bind();
        host.submitIntent(userPositionFollowIntent(northOf(munich, 100)));
        driver.pending.last.complete(true);
        await pumpEventQueue();
        clock.advance(const Duration(milliseconds: 500));

        host.submitIntent(userPositionFollowIntent(northOf(munich, 400)));

        expect(driver.calls, hasLength(1));
        expect(lastSuppression(), 'minPause');
      },
    );
  });

  group('Bewegung reduzieren (E-276)', () {
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );
    final MapPosition there = northOf(munich, 1200);
    final Map<String, MapCameraIntent> all = <String, MapCameraIntent>{
      'Sky-Fall': skyFallIntent(there),
      'GPS-Folgen': userPositionFollowIntent(there),
      'Folgen der Blickrichtung': compassBearingFollowIntent(bearing: 90),
      'Neuzentrieren': recenterIntent(target: there, currentZoom: 15),
      'Kompass-Tipp': compassTapIntent(currentZoom: 15, target: there),
      'Ausrichtung umschalten': orientationToggleIntent(bearing: 90),
      'Gruppe öffnen': groupExpandIntent(
        rect: MapPositionRect.enclosingOrNull(<MapPosition>[munich, there])!,
        viewport: phone,
      ),
      'Weg zeigen': wayOverviewIntent(
        user: munich,
        target: there,
        viewport: phone,
        currentPitch: 58,
        coveredBelow: 280,
      ),
      'Flug zur Stadt': cityFlightIntent(there),
      'Flug zum Fakt': factFlightIntent(there),
    };

    for (final MapEntry<String, MapCameraIntent> entry in all.entries) {
      test('${entry.key}: springt, und zwar ans selbe Ziel', () {
        bind();
        host.submitIntent(entry.value);
        final MapCameraView usual = driver.calls.single.target;
        driver.calls.clear();
        // Ein frischer Host, damit keine Totzone vom ersten Mal übrig ist.
        final MapCameraHost still = MapCameraHost(now: clock.call)
          ..reducesMotion = true
          ..bindSurface(driver: driver, camera: viewAt());
        addTearDown(still.dispose);

        still.submitIntent(entry.value);

        expect(driver.calls.single.duration, isNull);
        expect(driver.calls.single.target, usual);
        expect(still.debugAnimationEndsAt, isNull);
      });
    }

    test('auch die Auto-Neigung nach dem Zoomen springt', () {
      bind(camera: viewAt(zoom: 11, pitch: 0));
      host
        ..reducesMotion = true
        ..handleCameraMove(viewAt(zoom: 16, pitch: 0))
        ..handleCameraIdle();
      expect(driver.calls.single.duration, isNull);
      expect(driver.calls.single.target.pitch, greaterThan(0));
    });

    test('schaltet jemand mitten in einer Fahrt um, bricht der nächste Befehl '
        'sie ab', () {
      bind();
      host.submitIntent(cityFlightIntent(there));
      expect(host.debugAnimationEndsAt, isNotNull);
      host
        ..reducesMotion = true
        ..submitIntent(recenterIntent(target: munich, currentZoom: 15));
      expect(driver.calls.last.duration, isNull);
      expect(host.debugAnimationEndsAt, isNull);
    });

    test('nach dem Sprung zu mir dreht der Kompass am neuen Ort weiter, auch '
        'bevor die Karte den Sprung gemeldet hat', () {
      // Während einer Fahrt wartet das Folgen der Blickrichtung. Ein Sprung
      // hat keine Dauer, der nächste Kompasswert kommt also sofort.
      bind(camera: viewAt(center: there));
      host
        ..reducesMotion = true
        ..submitIntent(recenterIntent(target: munich, currentZoom: 15))
        ..submitIntent(compassBearingFollowIntent(bearing: 20));
      expect(driver.calls, hasLength(2));
      expect(driver.calls.last.target.bearing, 20);
      expect(driver.calls.last.target.center, munich);
    });

    test('meldet die Karte den Sprung spät, gilt er nicht als Verschieben mit '
        'dem Finger', () {
      bind(camera: viewAt(center: there));
      host
        ..reducesMotion = true
        ..submitIntent(recenterIntent(target: munich, currentZoom: 15));
      clock.advance(const Duration(seconds: 3));
      host.handleCameraMove(driver.calls.single.target);
      expect(host.debugCameraFree, isFalse);
    });
  });

  group('Neuzentrieren über die Stadt-Pille', () {
    test('läuft mitten im Sky-Fall', () {
      // **Die Zusicherung, die dem Neuzentrieren gefehlt hat.** Wäre es eine
      // Absicht, die einer laufenden Animation weicht, verschluckte der Tipp
      // sich lautlos, und zwar genau dann, wenn ein Nutzer „bring mich
      // zurück" drückt. Die Quelle ruft `recenter` (`:3106`) bedingungslos.
      bind(camera: viewAt(zoom: 14));
      host.submitIntent(skyFallIntent(northOf(munich, 400)));
      expect(driver.calls, hasLength(1));

      host.submitIntent(recenterIntent(target: munich, currentZoom: 14));

      expect(driver.calls, hasLength(2));
      final DriverCall call = driver.calls.last;
      expect(call.duration, recenterDuration);
      expect(call.target.center, munich);
      expect(call.target.zoom, mapHomeZoom);
    });

    test('lässt das Einrasten der Blickrichtung stehen', () {
      // Der ganze Unterschied zwischen Pille und Kompass, am Host gemessen:
      // die Pille fasst `manualBearingRef` nicht an.
      bind();
      userRotatesTo(50);

      host.submitIntent(recenterIntent(target: munich, currentZoom: 17));

      expect(driver.calls.last.target.zoom, mapHomeZoom);
      expect(host.debugBearingLocked, isTrue);
    });
  });

  group(
    'Freie Kamera nach dem Verschieben (P26b, screen-map.jsx:4008-4028)',
    () {
      // Seit `89921fd` reißt das GPS die Karte nicht mehr zurück, wenn der
      // Nutzer sie verschoben hat. Erst „zurück zu mir“ holt sie zurück.
      void userPansTo(MapPosition center) {
        handMoves(host, viewAt(center: center));
        host.handleCameraIdle();
      }

      test('nach dem Verschieben folgt die Kamera dem GPS nicht mehr', () {
        bind();
        userPansTo(northOf(munich, 300));
        driver.calls.clear();

        host.submitIntent(userPositionFollowIntent(northOf(munich, 40)));

        expect(driver.calls, isEmpty);
        expect(host.debugCameraFree, isTrue);
      });

      test('Zoomen mit zwei Fingern ist kein Verschieben', () {
        // Die PWA schaltet nur bei `dragstart` auf frei (`:2949`), nicht beim
        // Zoomen. Ein Pinch verschiebt die Mitte mit, ändert aber den Zoom.
        bind();
        handMoves(
          host,
          viewAt(center: northOf(munich, 30), zoom: 16),
          fingers: 2,
        );
        host.handleCameraIdle();

        expect(host.debugCameraFree, isFalse);
      });

      test('„zurück zu mir“ über die Stadt-Pille holt das Folgen zurück', () {
        bind();
        userPansTo(northOf(munich, 300));

        host.submitIntent(recenterIntent(target: munich, currentZoom: 15));

        expect(host.debugCameraFree, isFalse);
      });

      test('der Kompass-Tipp holt das Folgen zurück', () {
        bind();
        userPansTo(northOf(munich, 300));

        host.submitIntent(compassTapIntent(currentZoom: 15, target: munich));

        expect(host.debugCameraFree, isFalse);
      });

      test('ohne Ortung bleibt die Kamera frei, der Tipp bewegt ja nichts', () {
        bind();
        userPansTo(northOf(munich, 300));

        host.submitIntent(compassTapIntent(currentZoom: 15));

        expect(host.debugCameraFree, isTrue);
      });
    },
  );

  group('Weg zeigen (P27b, screen-map.jsx:4752-4785)', () {
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );

    test('fährt in 700 ms in die Übersicht und stellt die Kamera frei', () {
      bind();
      expect(host.followsUser, isTrue, reason: 'Vorbedingung');

      host.submitIntent(
        wayOverviewIntent(
          user: munich,
          target: northOf(munich, 1200),
          viewport: phone,
          currentPitch: 58,
          coveredBelow: 280,
        ),
      );

      final DriverCall call = driver.calls.single;
      expect(call.duration, wayOverviewDuration);
      expect(call.target.pitch, wayOverviewMaxPitch);
      expect(call.target.zoom, lessThanOrEqualTo(wayOverviewMaxZoom));
      expect(host.debugCameraFree, isTrue);
      expect(host.followsUser, isFalse);
    });

    test('der nächste GPS-Fix zieht die Übersicht nicht zurück', () {
      // **Der Grund für `freesCamera`.** Eine Einmal-Absicht stellte die
      // Kamera bis P27b nie frei, und das GPS-Folgen fuhr nach 900 ms zurück
      // auf den Nutzer: die Übersicht wäre ein Aufblitzen gewesen.
      bind();
      host.submitIntent(
        wayOverviewIntent(
          user: munich,
          target: northOf(munich, 1200),
          viewport: phone,
          currentPitch: 58,
          coveredBelow: 280,
        ),
      );
      // Die Fahrt ist vorbei, die Mindestpause auch.
      clock.advance(const Duration(seconds: 2));
      host.handleCameraIdle();

      host.submitIntent(userPositionFollowIntent(northOf(munich, 40)));

      expect(driver.calls, hasLength(1));
      expect(lastSuppression(), 'cameraFree');
    });

    /// „Weg zeigen“ zu einem Ziel im Norden, die Fahrt ist vorbei.
    void showWay() {
      bind();
      host
        ..handleViewportChange(phone, devicePixelRatio: 2)
        ..submitIntent(
          wayOverviewIntent(
            user: munich,
            target: northOf(munich, 1200),
            viewport: phone,
            currentPitch: 58,
            coveredBelow: 280,
          ),
        );
      clock.advance(const Duration(seconds: 2));
      host
        ..handleCameraMove(driver.calls.last.target)
        ..handleCameraIdle();
      clock.advance(const Duration(seconds: 2));
      driver.calls.clear();
    }

    test('läuft die Figur aus der Übersicht hinaus, folgt die Karte wieder '
        '(P121)', () {
      showWay();
      host.submitIntent(userPositionFollowIntent(northOf(munich, 200)));
      expect(driver.calls, isEmpty, reason: 'noch im Bild');

      final MapPosition outside = northOf(munich, -900);
      host.submitIntent(userPositionFollowIntent(outside));

      expect(driver.calls.single.target.center, outside);
      expect(host.followsUser, isTrue);
    });

    test('wer die Karte selbst verschoben hat, behält sie, auch wenn die Figur '
        'hinausläuft', () {
      showWay();
      host.submitIntent(userPositionFollowIntent(munich));
      final MapCameraView overview = host.camera!;
      handMoves(
        host,
        MapCameraView(
          center: northOf(overview.center, 60),
          zoom: overview.zoom,
          bearing: overview.bearing,
          pitch: overview.pitch,
        ),
      );
      host
        ..handleCameraIdle()
        ..submitIntent(userPositionFollowIntent(northOf(munich, -900)));

      expect(driver.calls, isEmpty);
      expect(host.followsUser, isFalse);
    });

    test('ein Flug in eine andere Stadt bleibt dort, die Figur war dort nie im '
        'Bild', () {
      bind();
      const MapPosition rome = MapPosition(latitude: 41.9, longitude: 12.5);
      host
        ..handleViewportChange(phone, devicePixelRatio: 2)
        ..submitIntent(userPositionFollowIntent(munich));
      clock.advance(const Duration(seconds: 2));
      host.submitIntent(cityFlightIntent(rome));
      clock.advance(const Duration(seconds: 3));
      host
        ..handleCameraMove(driver.calls.last.target)
        ..handleCameraIdle();
      clock.advance(const Duration(seconds: 1));
      driver.calls.clear();

      host
        ..submitIntent(userPositionFollowIntent(northOf(munich, 50)))
        ..submitIntent(userPositionFollowIntent(northOf(munich, 100)));

      expect(driver.calls, isEmpty);
      expect(host.followsUser, isFalse);
    });

    test('„zurück zu mir“ holt das Folgen zurück', () {
      bind();
      host.submitIntent(
        wayOverviewIntent(
          user: munich,
          target: northOf(munich, 1200),
          viewport: phone,
          currentPitch: 58,
          coveredBelow: 280,
        ),
      );
      clock.advance(const Duration(seconds: 2));
      host.handleCameraIdle();

      host.submitIntent(
        recenterIntent(target: munich, currentZoom: 14, zoomBeforeOverview: 15),
      );

      expect(host.debugCameraFree, isFalse);
      expect(driver.calls.last.target.zoom, 15);
    });
  });

  group('Verschieben meldet sich (P27e, screen-map.jsx:2948-2952)', () {
    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );

    /// Die Meldungen „vom Nutzer freigeschoben“, gezählt.
    late int pans;

    setUp(() {
      pans = 0;
    });

    Future<void> listen() async {
      final StreamSubscription<void> subscription = host.cameraFreedByUser
          .listen((_) => pans++);
      addTearDown(subscription.cancel);
    }

    void showOverview() => host.submitIntent(
      wayOverviewIntent(
        user: munich,
        target: northOf(munich, 1200),
        viewport: phone,
        currentPitch: 58,
        coveredBelow: 280,
      ),
    );

    test('aus dem Folgen: einmal je Geste, nicht je Bild', () async {
      bind();
      await listen();

      handMoves(host, viewAt(center: northOf(munich, 50)));
      handMoves(host, viewAt(center: northOf(munich, 100)));
      handMoves(host, viewAt(center: northOf(munich, 150)));
      host.handleCameraIdle();
      await pumpEventQueue();

      expect(pans, 1);
    });

    test('auf schon freigeschobener Kamera nicht noch einmal', () async {
      // `if (... camModeRef.current === 'free') return;` (`:2950`).
      bind();
      await listen();
      handMoves(host, viewAt(center: northOf(munich, 100)));
      host.handleCameraIdle();

      clock.advance(const Duration(seconds: 3));
      handMoves(host, viewAt(center: northOf(munich, 300)));
      host.handleCameraIdle();
      await pumpEventQueue();

      expect(pans, 1);
    });

    test('aus der Übersicht meldet es sich, obwohl die Kamera schon frei '
        'steht', () async {
      // Die Übersicht ist `camMode === 'overview'` und nicht `'free'`; der
      // Host stellt beide gleich frei, unterscheidet aber, wer es war.
      bind();
      await listen();
      showOverview();
      final MapCameraView overview = driver.calls.single.target;
      // Das SDK meldet das letzte Bild der Fahrt, wie auf dem Gerät; ohne
      // diese Zeile stünde im Host noch die Startkamera, und das Schieben
      // unten sähe aus wie ein Zoom.
      clock.advance(const Duration(milliseconds: 650));
      host.handleCameraMove(overview);
      clock.advance(const Duration(seconds: 2));
      host.handleCameraIdle();
      await pumpEventQueue();
      expect(pans, 0, reason: 'die Übersicht selbst ist kein Verschieben');
      handMoves(
        host,
        MapCameraView(
          center: northOf(overview.center, 200),
          zoom: overview.zoom,
          bearing: overview.bearing,
          pitch: overview.pitch,
        ),
      );
      await pumpEventQueue();

      expect(pans, 1);
    });

    test('wer erst schiebt, dann „Weg zeigen“ tippt, meldet sich beim '
        'nächsten Schieben wieder', () async {
      // `setCamMode('overview')` überschreibt `'free'` (`:4779`); danach
      // greift die Sperre von `dragstart` nicht mehr. Hier muss die
      // Übersicht vergessen, dass die Kamera vorher freigeschoben war.
      bind();
      await listen();
      handMoves(host, viewAt(center: northOf(munich, 100)));
      host.handleCameraIdle();
      await pumpEventQueue();
      expect(pans, 1, reason: 'Vorbedingung');
      clock.advance(const Duration(seconds: 2));

      showOverview();
      final MapCameraView overview = driver.calls.single.target;
      clock.advance(const Duration(milliseconds: 650));
      host.handleCameraMove(overview);
      clock.advance(const Duration(seconds: 2));
      host.handleCameraIdle();
      clock.advance(const Duration(seconds: 1));
      handMoves(
        host,
        MapCameraView(
          center: northOf(overview.center, 200),
          zoom: overview.zoom,
          bearing: overview.bearing,
          pitch: overview.pitch,
        ),
      );
      await pumpEventQueue();

      expect(pans, 2);
    });

    test('die Fahrt in die Übersicht zählt nicht, auch wenn ein Bild wie '
        'ein Verschieben aussieht', () async {
      // Ein Zwischenbild mit unverändertem Zoom und versetzter Mitte erfüllt
      // `isManualPan`. Dass es nicht zählt, liegt allein daran, dass kein
      // Finger auf der Karte liegt.
      bind();
      await listen();
      showOverview();

      clock.advance(const Duration(milliseconds: 300));
      host.handleCameraMove(viewAt(center: northOf(munich, 300)));
      clock.advance(const Duration(milliseconds: 300));
      host.handleCameraMove(viewAt(center: northOf(munich, 600)));
      await pumpEventQueue();

      expect(pans, 0);
    });

    test('„Zurück zu mir“ zählt nicht, danach zählt ein neues Verschieben '
        'wieder', () async {
      bind();
      await listen();
      handMoves(host, viewAt(center: northOf(munich, 300)));
      host.handleCameraIdle();
      clock.advance(const Duration(seconds: 2));

      host.submitIntent(recenterIntent(target: munich, currentZoom: 15));
      clock.advance(const Duration(milliseconds: 200));
      host.handleCameraMove(viewAt(center: northOf(munich, 150)));
      clock.advance(const Duration(seconds: 1));
      host.handleCameraIdle();
      await pumpEventQueue();
      expect(pans, 1, reason: 'die Rückfahrt ist die des Hosts');

      clock.advance(const Duration(seconds: 2));
      handMoves(host, viewAt(center: northOf(munich, 80)));
      await pumpEventQueue();

      expect(pans, 2);
    });

    test('Zoomen mit zwei Fingern meldet sich nicht', () async {
      bind();
      await listen();

      handMoves(
        host,
        viewAt(center: northOf(munich, 30), zoom: 16),
        fingers: 2,
      );
      host.handleCameraIdle();
      await pumpEventQueue();

      expect(pans, 0);
    });
  });

  group('Kompass, kurzer Druck', () {
    test('zentriert neu und löst das Einrasten', () {
      bind();
      userRotatesTo(50);

      host.submitIntent(compassTapIntent(currentZoom: 17, target: munich));

      expect(host.debugBearingLocked, isFalse);
      final DriverCall call = driver.calls.single;
      expect(call.duration, recenterDuration);
      expect(call.target.center, munich);
      expect(call.target.zoom, mapHomeZoom);
    });

    test('lässt ohne Ortung eine laufende Auto-Neigung zu Ende laufen', () {
      // **Der eine echte Fehler aus Schritt 13.** Der leere Befehl galt als
      // unsichtbar, weil es „ohne Position auch keinen Sky-Fall gab". Die
      // Auto-Neigung braucht aber keine Position: sie hängt am Zoom-Ende. Ein
      // Sprung auf die Zwischenstellung der laufenden Animation fror die
      // Neigung auf halbem Weg ein, und der Nutzer sah eine Karte, die mitten
      // in der Bewegung stehen bleibt.
      bind(camera: viewAt(zoom: 11, pitch: 0, bearing: 0));
      userRotatesTo(50, zoom: 11, pitch: 0);
      host.handleCameraIdle();
      host.handleCameraMove(viewAt(zoom: 16, pitch: 0, bearing: 50));
      host.handleCameraIdle();

      expect(driver.calls, hasLength(1), reason: 'die Auto-Neigung läuft');
      expect(driver.calls.single.duration, const Duration(milliseconds: 300));
      expect(driver.calls.single.target.pitch, 58);

      host.submitIntent(compassTapIntent(currentZoom: 16));

      expect(
        driver.calls,
        hasLength(1),
        reason: 'ohne Ortung gibt es nichts zu bewegen, also keinen Aufruf',
      );
      expect(
        host.debugAnimationEndsAt,
        isNotNull,
        reason: 'die Animation läuft weiter, sie wurde nicht abgebrochen',
      );
      expect(
        host.debugBearingLocked,
        isFalse,
        reason: 'gelöst wird das Einrasten trotzdem, unbedingt (:3182)',
      );
    });
  });
}
