import 'dart:math' as math;

import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart';
import 'package:fact_app/features/discovery/presentation/map_camera_intents.dart'
    as intents;
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_fit.dart';
import 'package:fact_app/map/domain/map_camera_gate.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_picture.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_position_rect.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die vier Kameraabsichten des Kartenbildschirms gegen ihre Fundstellen.
///
/// Geprüft wird nicht „irgendeine Absicht entsteht", sondern jede Zahl und
/// jeder Rang einzeln. Der Rang ist dabei die Zusicherung mit der größten
/// Reichweite: ob eine Geste ein Nutzerbefehl ist, entscheidet, ob sie eine
/// laufende Animation abbricht und ob sie das Einrasten der Blickrichtung
/// löst.
void main() {
  const MapPosition target = MapPosition(latitude: 48.1351, longitude: 11.582);

  group('Sky-Fall, screen-map.jsx:1731-1739', () {
    test('setzt alle vier Felder der Kamera', () {
      final intent = skyFallIntent(target);

      expect(intent.change.center, target);
      // PWA heute: MAP_HOME_ZOOM = 17.4 (`screen-map.jsx:753`, `168abf0`).
      expect(intent.change.zoom, 17.4);
      expect(intent.change.pitch, 58, reason: 'nicht 65 und nicht 75');
      expect(
        intent.change.bearing,
        0,
        reason:
            'die Quelle schreibt bearing: 0; ein weggelassenes Feld hieße '
            '"Blickrichtung behalten" und drehte die Karte nicht nach Norden',
      );
    });

    test('ist eine Einmal-Absicht, die einer Animation nicht weicht', () {
      final intent = skyFallIntent(target);

      expect(intent, isA<MapCameraOneShot>());
      expect(intent.rank, 3);
      expect(intent.yieldsToRunningAnimation, isFalse);
      expect(intent.origin, MapCameraIntentOrigin.discovery);
    });

    test('animiert, und die Dauer ist der eine Schätzwert', () {
      expect(
        skyFallIntent(target).motion,
        const MapCameraAnimated(skyFallDuration),
      );
      expect(skyFallDuration, const Duration(milliseconds: 900));
    });

    test('löst weder das Einrasten noch den Anker', () {
      // Nur ein `MapCameraCommand` darf das, und der Sky-Fall ist keiner.
      final intent = skyFallIntent(target);

      expect(releasesBearingLock(intent), isFalse);
      expect(clearsFollowAnchor(intent), isFalse);
    });
  });

  group('GPS-Folgen, screen-map.jsx:2665-2675', () {
    test('verschiebt nur den Mittelpunkt', () {
      final intent = userPositionFollowIntent(target);

      expect(intent.change.center, target);
      expect(intent.change.zoom, isNull);
      expect(intent.change.bearing, isNull);
      expect(intent.change.pitch, isNull);
      expect(
        intent.change.changesBearing,
        isFalse,
        reason:
            'sonst hielte das Einrasten der Blickrichtung das GPS-Folgen auf',
      );
    });

    test('trägt Totzone und Mindestpause der Quelle', () {
      final intent = userPositionFollowIntent(target);

      expect(intent.deadZoneMeters, 12);
      expect(intent.minPause, const Duration(milliseconds: 800));
      expect(
        intent.bearingDeadZoneDegrees,
        isNull,
        reason: 'die Winkel-Totzone gehört der anderen Dauerabsicht',
      );
    });

    test('weicht keiner Geste', () {
      // `applyPos` prüft in `:2668` allein `!m.isEasing()`. `userInteracting`
      // ist dort gar nicht erreichbar, es ist eine lokale Variable im Closure
      // des Kompass-Effekts (`:2807`).
      expect(userPositionFollowIntent(target).yieldsToUserGesture, isFalse);
    });

    test('ist die Dauerabsicht userPosition mit 900 Millisekunden', () {
      final intent = userPositionFollowIntent(target);

      expect(intent.kind, MapCameraFollowKind.userPosition);
      expect(intent.rank, 4);
      expect(
        intent.motion,
        const MapCameraAnimated(Duration(milliseconds: 900)),
      );
      expect(intent.origin, MapCameraIntentOrigin.discovery);
    });
  });

  group('Blickrichtung folgt dem Kompass, screen-map.jsx:2834-2839', () {
    test('ändert nur die Blickrichtung', () {
      final intent = compassBearingFollowIntent(bearing: 77);

      expect(intent.change.bearing, 77);
      expect(intent.change.center, isNull);
      expect(intent.change.zoom, isNull);
      expect(intent.change.pitch, isNull);
      expect(intent.change.changesBearing, isTrue);
    });

    test('ist die Dauerabsicht compassBearing, weicht einer Geste und '
        'springt ohne Animation', () {
      final intent = compassBearingFollowIntent(bearing: 77);

      expect(intent.kind, MapCameraFollowKind.compassBearing);
      expect(intent.rank, 4);
      expect(intent.origin, MapCameraIntentOrigin.discovery);
      expect(
        intent.yieldsToUserGesture,
        isTrue,
        reason:
            '`!userInteracting` in der Bedingung (`:2837`), ohne das '
            'unterbräche ein 60-Hz-`setBearing` jede Geste des Nutzers',
      );
      expect(
        intent.motion,
        const MapCameraImmediate(),
        reason:
            'die Quelle ruft `m.setBearing(...)` (`:2838`), und '
            '`MapCameraImmediate` ist deren dokumentiertes Gegenstück, nicht '
            'geraten',
      );
    });

    test('trägt die Winkel-Totzone der Quelle und keine Strecken-Totzone '
        'oder Pause', () {
      final intent = compassBearingFollowIntent(bearing: 77);

      expect(intent.bearingDeadZoneDegrees, 1.5);
      expect(
        intent.deadZoneMeters,
        isNull,
        reason: 'die Streckenprüfung gehört dem GPS-Folgen',
      );
      expect(
        intent.minPause,
        isNull,
        reason:
            'die vier Bedingungen in `:2837` kennen keine Pause, anders als '
            'das GPS-Folgen mit seinen 800 ms',
      );
    });

    test('löst weder das Einrasten noch den Anker', () {
      // Nur ein `MapCameraCommand` darf das, und eine Dauerabsicht ist
      // keiner.
      final intent = compassBearingFollowIntent(bearing: 77);

      expect(releasesBearingLock(intent), isFalse);
      expect(clearsFollowAnchor(intent), isFalse);
    });
  });

  group('Neuzentrieren, screen-map.jsx:2983-2987', () {
    test('fliegt immer auf den Heimatzoom 17,4, egal wo man steht', () {
      // PWA heute (`screen-map.jsx:4717-4734`): früher `max(zoom, 15)`, seit
      // `7e9be61` immer MAP_HOME_ZOOM. Beide Seiten, damit weder das alte
      // `max` noch ein `min` durchkommt.
      expect(recenterIntent(target: target, currentZoom: 18).change.zoom, 17.4);
      expect(recenterIntent(target: target, currentZoom: 12).change.zoom, 17.4);
    });

    test('animiert 500 Millisekunden auf die Position, Norden oben', () {
      final intent = recenterIntent(target: target, currentZoom: 14);

      expect(intent.change.center, target);
      expect(
        intent.motion,
        const MapCameraAnimated(Duration(milliseconds: 500)),
      );
      // Ausrichtung Norden ist der Standard der PWA (`cd5b640`); die Wahl
      // Blickrichtung kommt mit P26c.
      expect(intent.change.bearing, 0);
      expect(intent.change.pitch, isNull);
    });

    test('weicht keiner laufenden Animation', () {
      // **Der Tipp auf die Stadt-Pille wird ausgeführt, immer.** Die Quelle
      // ruft `recenter` (`:3106`) bedingungslos; nichts dort fragt nach einer
      // laufenden Animation. Stünde hier `true`, verschluckte ein Tipp
      // während des Sky-Falls oder eines GPS-Folgens sich lautlos, und genau
      // in dem Moment drückt ein Nutzer auf „bring mich zurück".
      //
      // Der Sky-Fall hat diese Zusicherung seit dem ersten Tag, das
      // Neuzentrieren nicht: nachgemessen, `yieldsToRunningAnimation: true`
      // zu ergänzen, überlebte alle 1177 Tests.
      expect(
        recenterIntent(
          target: target,
          currentZoom: 14,
        ).yieldsToRunningAnimation,
        isFalse,
      );
    });

    test('ist eine Einmal-Absicht und löst das Einrasten nicht', () {
      // **Der Unterschied zur Stadt-Pille und zum Kompass in einem Satz.** Die
      // Pille ruft in der Quelle nur `recenter` (`:3106`) und fasst
      // `manualBearingRef` nicht an; der Kompass tut beides (`:3182-3183`).
      final intent = recenterIntent(target: target, currentZoom: 14);

      expect(intent, isA<MapCameraOneShot>());
      expect(intent.rank, 3);
      expect(releasesBearingLock(intent), isFalse);
      expect(clearsFollowAnchor(intent), isFalse);
    });
  });

  group('Kompass kurz, screen-map.jsx:3175-3185', () {
    test('ist ein Nutzerbefehl und löst das Einrasten', () {
      final intent = compassTapIntent(currentZoom: 14, target: target);

      expect(intent, isA<MapCameraCommand>());
      expect(intent.rank, 1);
      expect(releasesBearingLock(intent), isTrue);
      expect(
        clearsFollowAnchor(intent),
        isFalse,
        reason: 'nur der lange Druck setzt lastCameraPosRef auf null (:3165)',
      );
    });

    test('zentriert mit derselben Rechnung neu wie die Stadt-Pille', () {
      expect(
        compassTapIntent(currentZoom: 18, target: target).change.zoom,
        17.4,
      );
      expect(
        compassTapIntent(currentZoom: 12, target: target).motion,
        const MapCameraAnimated(Duration(milliseconds: 500)),
      );
    });

    test('löst das Einrasten auch ohne Ortung, ohne die Kamera zu bewegen', () {
      // `manualBearingRef.current = false` steht in `:3182` **vor** dem Aufruf
      // von `recenter`, und `recenter` kehrt ohne Position sofort zurück
      // (`:2978-2979`).
      final intent = compassTapIntent(currentZoom: 14);

      expect(releasesBearingLock(intent), isTrue);
      expect(intent.change.center, isNull);
      expect(intent.change.zoom, isNull);
      expect(intent.change.bearing, isNull);
      expect(intent.change.pitch, isNull);
      expect(intent.motion, const MapCameraImmediate());
    });
  });

  group('Gruppe aufklappen, screen-map.jsx:2439-2459', () {
    test('die beiden Zahlen der Quelle sind 700 ms und Obergrenze 18', () {
      // Gegen die Quelle geprüft, nicht gegen sich selbst: `zoom: Math.min(
      // zoom + 0.4, 18), duration: 700` (`:2449-2450`).
      expect(groupExpandDuration, const Duration(milliseconds: 700));
      expect(groupExpandMaxZoom, 18);
    });

    test('ein Rechteck der Fläche null ergibt die Obergrenze 18, nicht die '
        'Untergrenze 16', () {
      // Ein einzelner Punkt stellt an keine Richtung eine Bedingung
      // (`map_camera_fit_test.dart`, „Fläche null"): `rectFitZoom` liefert
      // dafür `maxZoom` unverändert, hier also 18. `math.max(18, 16) = 18`,
      // und genau das muss unten stehen; ein vertauschtes `math.min` läge
      // hier bei 16 und fiele durch.
      final MapPosition point = MapPosition(latitude: 48.14, longitude: 11.6);
      final MapPositionRect rect = MapPositionRect(
        southWest: point,
        northEast: point,
      );
      final MapViewport viewport = MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 800,
      );

      final intent = groupExpandIntent(rect: rect, viewport: viewport);

      expect(intent.change.center, point);
      expect(intent.change.zoom, 18);
    });

    test('eine geometrisch weite Zoomstufe wird auf die Untergrenze 16 '
        'angehoben', () {
      // Von Hand aus derselben Formel wie `map_camera_fit_test.dart`
      // hergeleitet: width=128, dLng=90° ergibt exakt Zoom 0
      // (`log2(128*360/(512*90)) = log2(1) = 0`), weit unter 16. Ein
      // fehlendes `math.max` mit der Untergrenze ließe das Ergebnis bei 0
      // stehen.
      final MapPositionRect rect = MapPositionRect(
        southWest: const MapPosition(latitude: 0, longitude: 0),
        northEast: const MapPosition(latitude: 0, longitude: 90),
      );
      final MapViewport viewport = MapViewport(
        widthInScreenPixels: 128,
        heightInScreenPixels: 999999,
      );

      final intent = groupExpandIntent(rect: rect, viewport: viewport);

      expect(intent.change.zoom, 16);
    });

    test(
      'eine mittlere Zoomstufe kommt unverändert durch, weder 16 noch 18',
      () {
        // Von Hand: width = 128 * 2^17, dLng = 90° ergibt exakt Zoom 17
        // (`log2(width*360/(512*90)) = log2(128/512 * 360/90 * 2^17)
        // = log2(1 * 2^17) = 17`), zwischen beiden Grenzen. Weder `math.max`
        // mit 16 noch `math.min` mit 18 (in `rectFitZoom`s `maxZoom`) dürfen
        // hier greifen.
        final MapPositionRect rect = MapPositionRect(
          southWest: const MapPosition(latitude: 0, longitude: 0),
          northEast: const MapPosition(latitude: 0, longitude: 90),
        );
        final MapViewport viewport = MapViewport(
          widthInScreenPixels: 128 * 131072,
          heightInScreenPixels: 999999,
        );

        final intent = groupExpandIntent(rect: rect, viewport: viewport);

        expect(intent.change.zoom, closeTo(17, 1e-6));
      },
    );

    test('die Gruppe passt in die Fläche unter dem oberen Rand (P123)', () {
      // Die Kamera schaut auf 64 % der Höhe. Bis zum unteren Rand sind es
      // 36 %, also passen nur 72 % der Höhe um die Mitte herum ins Bild.
      final MapPositionRect rect = MapPositionRect(
        southWest: const MapPosition(latitude: 48.14, longitude: 11.6),
        northEast: const MapPosition(latitude: 48.144, longitude: 11.6),
      );
      final MapCameraOneShot intent = groupExpandIntent(
        rect: rect,
        viewport: const MapViewport(
          widthInScreenPixels: 400,
          heightInScreenPixels: 1000,
        ),
      );

      expect(
        intent.change.zoom,
        closeTo(
          rectFitZoom(
            rect: rect,
            viewport: const MapViewport(
              widthInScreenPixels: 400,
              heightInScreenPixels: 720,
            ),
            maxZoom: 18,
          ),
          1e-9,
        ),
      );
      expect(intent.change.zoom, inExclusiveRange(16, 18));
    });

    test('animiert 700 Millisekunden und lässt Neigung und Blickrichtung '
        'unverändert', () {
      final MapPosition point = MapPosition(latitude: 48.14, longitude: 11.6);
      final MapPositionRect rect = MapPositionRect(
        southWest: point,
        northEast: point,
      );
      final MapViewport viewport = MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 800,
      );

      final intent = groupExpandIntent(rect: rect, viewport: viewport);

      expect(
        intent.motion,
        const MapCameraAnimated(Duration(milliseconds: 700)),
      );
      expect(
        intent.change.bearing,
        isNull,
        reason:
            '`CameraUpdate.newLatLngBounds` hätte sie auf 0 gezogen, diese '
            'Absicht rührt sie gar nicht erst an',
      );
      expect(intent.change.pitch, isNull);
    });

    test('ist eine Einmal-Absicht und löst das Einrasten nicht, anders als '
        'die beiden Kompass-Gesten', () {
      final MapPosition point = MapPosition(latitude: 48.14, longitude: 11.6);
      final MapPositionRect rect = MapPositionRect(
        southWest: point,
        northEast: point,
      );
      final MapViewport viewport = MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 800,
      );

      final intent = groupExpandIntent(rect: rect, viewport: viewport);

      expect(intent, isA<MapCameraOneShot>());
      expect(intent.rank, 3);
      expect(intent.origin, MapCameraIntentOrigin.discovery);
      expect(
        releasesBearingLock(intent),
        isFalse,
        reason: 'ein Tipp auf eine Gruppe ist keine der beiden Kompass-Gesten',
      );
      expect(clearsFollowAnchor(intent), isFalse);
    });
  });

  group('Zurück aus der Übersicht, screen-map.jsx:4724-4725', () {
    test('landet auf dem Zoom von vor der Übersicht', () {
      final intent = recenterIntent(
        target: target,
        currentZoom: 13.2,
        zoomBeforeOverview: 16.1,
      );

      expect(intent.change.zoom, 16.1);
      expect(intent.resumesFollow, isTrue);
    });

    test('ohne gemerkten Zoom bleibt es der Heimatzoom', () {
      expect(
        recenterIntent(
          target: target,
          currentZoom: 13.2,
          zoomBeforeOverview: null,
        ).change.zoom,
        mapHomeZoom,
      );
    });
  });

  group('Weg zeigen, mapFitOverview in screen-map.jsx:2610-2622', () {
    /// Meter je Grad Breite, unabhängig hergeleitet in
    /// `map_position_test.dart`.
    const double metersPerDegreeLatitude = 111194.92664455873;

    MapPosition northOf(double meters) => MapPosition(
      latitude: target.latitude + meters / metersPerDegreeLatitude,
      longitude: target.longitude,
    );

    const MapViewport phone = MapViewport(
      widthInScreenPixels: 400,
      heightInScreenPixels: 900,
    );

    test('die Zahlen der Quelle', () {
      expect(wayOverviewDuration, const Duration(milliseconds: 700));
      expect(wayOverviewMaxZoom, 17.5);
      expect(wayOverviewMaxPitch, 25);
      expect(wayOverviewPaddingTop, 290);
      expect(wayOverviewPaddingSide, 70);
      expect(wayOverviewMinDistanceMeters, 250);
    });

    test('bis einschließlich 250 m bewegt sich die Kamera nicht', () {
      // `haversine(...) <= 250` heißt in der Quelle „im Bild“, also keine
      // Fahrt (`:4776`). Beide Seiten der Grenze.
      expect(wayOverviewMovesCameraAt(100), isFalse);
      expect(wayOverviewMovesCameraAt(250), isFalse);
      expect(wayOverviewMovesCameraAt(250.5), isTrue);
      expect(wayOverviewMovesCameraAt(1200), isTrue);
    });

    group('Ziel frei im Bild (P27c, `sm:4767-4772`)', () {
      const MapViewport phone = MapViewport(
        widthInScreenPixels: 400,
        heightInScreenPixels: 900,
      );

      bool wayTargetFreeInView({
        required double x,
        required double y,
        required MapViewport viewport,
        double coveredBelow = 280,
      }) => intents.wayTargetFreeInView(
        x: x,
        y: y,
        viewport: viewport,
        coveredBelow: coveredBelow,
      );

      test('24 seitlich, 150 oben, unten die Karte zum Ballon und 40 Luft '
          '(E-547)', () {
        expect(wayTargetFreeInView(x: 200, y: 400, viewport: phone), isTrue);
        // Jede Grenze ist ausschließend (`pt.x > 24`).
        expect(wayTargetFreeInView(x: 24, y: 400, viewport: phone), isFalse);
        expect(wayTargetFreeInView(x: 24.5, y: 400, viewport: phone), isTrue);
        expect(wayTargetFreeInView(x: 376, y: 400, viewport: phone), isFalse);
        expect(wayTargetFreeInView(x: 375.5, y: 400, viewport: phone), isTrue);
        expect(wayTargetFreeInView(x: 200, y: 150, viewport: phone), isFalse);
        expect(wayTargetFreeInView(x: 200, y: 150.5, viewport: phone), isTrue);
        expect(wayTargetFreeInView(x: 200, y: 580, viewport: phone), isFalse);
        expect(wayTargetFreeInView(x: 200, y: 579.5, viewport: phone), isTrue);
      });

      test('eine höhere Karte lässt weniger frei, eine niedrige mehr', () {
        bool at(double y, double covered) => wayTargetFreeInView(
          x: 200,
          y: y,
          viewport: phone,
          coveredBelow: covered,
        );
        expect(at(500, 238), isTrue);
        expect(at(600, 238), isTrue);
        expect(at(500, 400), isFalse);
      });

      test('unter der Karte unten zählt nicht als im Bild', () {
        // Der Streifen, den die Karte „Nächster Fakt“ und die Tab-Leiste
        // verdecken.
        expect(wayTargetFreeInView(x: 200, y: 800, viewport: phone), isFalse);
        expect(wayTargetFreeInView(x: -50, y: 400, viewport: phone), isFalse);
      });
    });

    test('der Streifen endet immer über der Karte zum Ballon (E-547)', () {
      ({double top, double bottom}) strip(double height, double covered) =>
          wayOverviewStripFor(height: height, coveredBelow: covered);

      expect(strip(900, 240), (top: 290, bottom: 620));
      // Wird es eng, weichen zuerst die Knöpfe oben, dann die Kopfzeile.
      expect(strip(844, 480), (top: 224, bottom: 324));
      expect(strip(568, 298), (top: 150, bottom: 230));
      expect(strip(400, 240), (top: 20, bottom: 120));
      // Alles verdeckt: das ganze Bild statt einer Rechnung mit weniger als 0.
      expect(strip(300, 280), (top: 0, bottom: 300));
    });

    for (final double bearing in <double>[0, 45, 90, 200]) {
      for (final (double height, double covered) in <(double, double)>[
        (900, 240),
        (844, 480),
        (568, 298),
      ]) {
        test('Höhe $height, Karte $covered, Blick $bearing°: beide Enden '
            'liegen im Streifen (E-547)', () {
          final MapViewport viewport = MapViewport(
            widthInScreenPixels: 390,
            heightInScreenPixels: height,
          );
          final MapCameraChange change = wayOverviewIntent(
            user: target,
            target: northOf(1000),
            viewport: viewport,
            currentPitch: 58,
            currentBearing: bearing,
            coveredBelow: covered,
          ).change;
          final ({double top, double bottom}) strip = wayOverviewStripFor(
            height: height,
            coveredBelow: covered,
          );
          for (final MapPosition place in <MapPosition>[
            target,
            northOf(1000),
          ]) {
            final ({double x, double y}) at = picturePointOf(
              position: place,
              view: MapCameraView(
                center: change.center!,
                zoom: change.zoom!,
                bearing: bearing,
                pitch: change.pitch!,
              ),
              viewport: viewport,
            )!;
            expect(at.y, greaterThan(strip.top - 0.5));
            expect(at.y, lessThan(strip.bottom + 0.5));
            expect(at.x, inInclusiveRange(69.5, 320.5));
          }
        });
      }
    }

    test('der Zoom passt das Rechteck in die Fläche ohne die Ränder', () {
      // Nutzer und Ziel 1 km auseinander, senkrecht: die Höhe entscheidet.
      // Ohne Ränder wären es 900 Pixel, mit Rändern 290.
      final MapPosition far = northOf(1000);
      final intent = wayOverviewIntent(
        user: target,
        target: far,
        viewport: phone,
        currentPitch: 0,
        coveredBelow: 280,
      );

      final MapPositionRect rect = MapPositionRect(
        southWest: target,
        northEast: far,
      );
      final double padded = rectFitZoom(
        rect: rect,
        viewport: const MapViewport(
          widthInScreenPixels: 260,
          heightInScreenPixels: 290,
        ),
        maxZoom: 17.5,
      );
      final double unpadded = rectFitZoom(
        rect: rect,
        viewport: phone,
        maxZoom: 17.5,
      );
      expect(intent.change.zoom, closeTo(padded, 1e-9));
      // Gegenprobe: ohne Ränder läge der Zoom höher, 900 zu 290 Pixel sind
      // log2(3,1034) = 1,63 Stufen.
      expect(unpadded - intent.change.zoom!, closeTo(1.6339, 1e-3));
    });

    test('nah beieinander deckelt 17,5 den Zoom', () {
      final intent = wayOverviewIntent(
        user: target,
        target: northOf(260),
        viewport: const MapViewport(
          widthInScreenPixels: 2000,
          heightInScreenPixels: 3000,
        ),
        currentPitch: 58,
        coveredBelow: 280,
      );

      expect(intent.change.zoom, 17.5);
    });

    test('Nutzer und Ziel stehen in der Mitte der freien Fläche', () {
      // Ohne Neigung. Oben 290, unten 320 von 900: die Mitte der freien Fläche liegt bei
      // 435. Die Kamera schaut seit P123 auf 64 %, also auf 576. Sie sieht
      // deshalb 141 Pixel weiter südlich hin, dann steht das Rechteck bei
      // 435. Unabhängig gerechnet über Meter je Pixel am Äquatorumfang.
      final MapPosition far = northOf(1000);
      final intent = wayOverviewIntent(
        user: target,
        target: far,
        viewport: phone,
        currentPitch: 0,
        coveredBelow: 280,
      );

      final double zoom = intent.change.zoom!;
      final double middleLatitude = (target.latitude + far.latitude) / 2;
      final double metersPerPixel =
          40075016.686 *
          math.cos(middleLatitude * math.pi / 180) /
          (512 * math.pow(2, zoom));
      // Grad je Meter auf derselben Kugel wie der Umfang oben, sonst mischt
      // die Rechnung zwei Erdradien (6378137 gegen 6371000 m).
      const double metersPerDegreeOnMercatorSphere = 40075016.686 / 360;
      final double expectedLatitude =
          middleLatitude -
          141 * metersPerPixel / metersPerDegreeOnMercatorSphere;
      expect(intent.change.center!.latitude, closeTo(expectedLatitude, 1e-6));
      expect(intent.change.center!.longitude, target.longitude);
    });

    test('gedrehte Karte: verschoben wird entlang des Bildschirms', () {
      // Blick nach Osten: „weiter unten im Bild“ heißt dann westlich.
      final MapPosition far = northOf(1000);
      final MapPosition centre = wayOverviewIntent(
        user: target,
        target: far,
        viewport: phone,
        currentPitch: 58,
        coveredBelow: 280,
        currentBearing: 90,
      ).change.center!;

      expect(
        centre.latitude,
        closeTo((target.latitude + far.latitude) / 2, 1e-9),
      );
      expect(centre.longitude, lessThan(target.longitude));
    });

    test('Neigung höchstens 25, die Blickrichtung bleibt', () {
      final MapPosition far = northOf(1000);
      MapCameraChange at(double pitch) => wayOverviewIntent(
        user: target,
        target: far,
        viewport: phone,
        currentPitch: pitch,
        coveredBelow: 280,
      ).change;

      expect(at(58).pitch, 25);
      expect(at(10).pitch, 10);
      // `bearing: map.getBearing()`: `null` heißt hier „nicht anfassen“.
      expect(at(58).bearing, isNull);
    });

    test('ein Bildschirm kleiner als die Karte nimmt die ganze Höhe', () {
      // Ohne den Rückfall rechnete `rectFitZoom` mit einer Fläche ≤ 0 und gäbe
      // die Obergrenze zurück, also die engste statt der weitesten Ansicht.
      final MapPosition far = northOf(2000);
      final intent = wayOverviewIntent(
        user: target,
        target: far,
        viewport: const MapViewport(
          widthInScreenPixels: 900,
          heightInScreenPixels: 400,
        ),
        currentPitch: 0,
        coveredBelow: 380,
      );

      final double expected = rectFitZoom(
        rect: MapPositionRect(southWest: target, northEast: far),
        viewport: const MapViewport(
          widthInScreenPixels: 760,
          heightInScreenPixels: 400,
        ),
        maxZoom: 17.5,
      );
      expect(intent.change.zoom, closeTo(expected, 1e-9));
      expect(intent.change.zoom, lessThan(17.5));
      // Passen die Ränder nicht, steht das Rechteck in der Bildmitte. Die
      // Kamera schaut auf 64 % von 400, also 56 Pixel darunter.
      final double middle = (target.latitude + far.latitude) / 2;
      final double degreesPerPixel =
          360 *
          math.cos(middle * math.pi / 180) /
          (512 * math.pow(2, intent.change.zoom!));
      expect(
        intent.change.center!.latitude,
        closeTo(middle - 56 * degreesPerPixel, 1e-9),
      );
    });

    test('stellt die Kamera frei und holt das Folgen nicht zurück', () {
      final intent = wayOverviewIntent(
        user: target,
        target: northOf(1000),
        viewport: phone,
        currentPitch: 58,
        coveredBelow: 280,
      );

      expect(intent, isA<MapCameraOneShot>());
      expect(intent.freesCamera, isTrue);
      expect(intent.resumesFollow, isFalse);
      expect(intent.yieldsToRunningAnimation, isFalse);
      expect(intent.motion, const MapCameraAnimated(wayOverviewDuration));
      expect(releasesBearingLock(intent), isFalse);
    });
  });

  group('Flüge zu einem Ort (P42, P43)', () {
    const MapPosition rome = MapPosition(latitude: 41.896, longitude: 12.4822);

    test('in eine Stadt: Zoom 14,5 in 1600 ms, danach bleibt sie dort', () {
      final MapCameraOneShot intent = cityFlightIntent(rome);

      expect(intent.change.center, rome);
      expect(intent.change.zoom, 14.5);
      expect(
        intent.motion,
        const MapCameraAnimated(Duration(milliseconds: 1600)),
      );
      expect(intent.freesCamera, isTrue);
      expect(intent.resumesFollow, isFalse);
    });

    test('zu einem Fakt: Zoom 17 in 1200 ms', () {
      final MapCameraOneShot intent = factFlightIntent(rome);

      expect(intent.change.center, rome);
      expect(intent.change.zoom, 17);
      expect(
        intent.motion,
        const MapCameraAnimated(Duration(milliseconds: 1200)),
      );
      expect(intent.freesCamera, isTrue);
      expect(intent.resumesFollow, isFalse);
    });
  });
}
