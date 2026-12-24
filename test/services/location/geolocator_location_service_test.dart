import 'package:fact_app/services/location/geolocator_location_service.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

/// Die Einstellungen des Ortungsstroms und die Umrechnung aus dem Paket.
///
/// **Der Strom selbst kommt hier nicht vor.** Ohne Plattformkanal gibt es
/// keinen `geolocator`, und ein Test, der ihn abonnierte, prüfte eine
/// `MissingPluginException`. Prüfbar sind die beiden Teile, die keine
/// Plattform brauchen, und sie sind genau die, an denen ein Fehler lautlos
/// wäre.
void main() {
  // **Nötig, seit ein Test wirklich abonniert.** Hinter `getPositionStream`
  // steckt ein `EventChannel`, und der greift beim Zuhören auf den
  // `BinaryMessenger` der Bindung zu. Ohne diese Zeile bricht der Test mit
  // „Binding has not yet been initialized" ab, und zwar bevor er irgendetwas
  // über die Berechtigung aussagt. Ein Plugin wird damit nicht gefunden; der
  // Kanal antwortet nicht, und genau das ist hier richtig.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Die Einstellungen des Stroms', () {
    test('der Streckenfilter ist 0 und ausdrücklich nicht 12', () {
      // **Der teuerste denkbare Tippfehler in dieser Datei.** Die 12 Meter aus
      // `screen-map.jsx:2668` sind die Totzone der **Kamera**, nicht des
      // Ortungsdienstes; die Quelle setzt an `watchPosition`
      // (`:2742-2749`) überhaupt keinen Streckenfilter. Stünde hier 12, wirkte
      // dieselbe Schwelle zweimal, und Audio-Beacon und Geofencing bekämen
      // später einen ausgedünnten Strom, ohne dass jemand danach sucht.
      expect(GeolocatorLocationService.locationSettings.distanceFilter, 0);
      expect(
        GeolocatorLocationService.locationSettings.distanceFilter,
        isNot(12),
      );
    });

    test('höchste Genauigkeit, wie `enableHighAccuracy: true`', () {
      // `screen-map.jsx:2748`.
      expect(
        GeolocatorLocationService.locationSettings.accuracy,
        LocationAccuracy.best,
      );
    });

    test('kein Zeitlimit', () {
      // `timeout: 10000` der Quelle (`:2748`) ist **nicht** übernommen:
      // `timeLimit` beendet den Strom mit einer `TimeoutException`, während
      // die Quelle nur ihren Fehlerzweig ruft und weitersucht. Die Abweichung
      // ist in `geolocator_location_service.dart` begründet, und dieser Test
      // hält fest, dass sie eine Entscheidung war und kein Vergessen.
      expect(GeolocatorLocationService.locationSettings.timeLimit, isNull);
    });
  });

  group('Die Berechtigung (P36)', () {
    // **Ohne die Naht im Konstruktor wäre hier gar nichts prüfbar.**
    // `Geolocator` ist statisch, ein Test ohne Gerät kommt an
    // `checkPermission` nicht heran, und ohne die Naht überlebte das Löschen
    // der ganzen Freigabe die ganze Suite.
    late List<String> calls;

    GeolocatorLocationService serviceWith(
      LocationPermission current, {
      bool serviceOn = true,
      LocationPermission answer = LocationPermission.whileInUse,
      List<LocationAccuracyStatus> accuracy = const <LocationAccuracyStatus>[
        LocationAccuracyStatus.precise,
      ],
      Stream<ServiceStatus> status = const Stream<ServiceStatus>.empty(),
    }) {
      final List<LocationAccuracyStatus> answers = accuracy.toList();
      return GeolocatorLocationService(
        readAccuracy: () async {
          calls.add('accuracy');
          return answers.length > 1 ? answers.removeAt(0) : answers.first;
        },
        serviceStatus: () => status,
        checkPermission: () async {
          calls.add('check');
          return current;
        },
        requestPermission: () async {
          calls.add('request');
          return answer;
        },
        isServiceEnabled: () async {
          calls.add('service');
          return serviceOn;
        },
        openAppSettings: () async {
          calls.add('app-settings');
          return true;
        },
        openLocationSettings: () async {
          calls.add('location-settings');
          return true;
        },
      );
    }

    setUp(() => calls = <String>[]);

    test('der Strom fragt nie, auch nicht ohne Freigabe', () async {
      // Bis P36 fragte der Strom beim Abonnieren selbst, und die
      // Systemabfrage kam vor der Erklärkarte der Quelle (`sm:4142-4175`).
      final subscription = serviceWith(
        LocationPermission.denied,
      ).positionUpdates().listen((_) {}, onError: (Object _) {});
      await pumpEventQueue();

      expect(calls, isEmpty);

      await subscription.cancel();
    });

    test('lesen löst keine Abfrage aus', () async {
      final access = await serviceWith(LocationPermission.denied).checkAccess();

      expect(access, DeviceLocationAccess.askable);
      expect(calls, <String>['service', 'check']);
    });

    test('Ortung am Gerät aus geht vor jeder Freigabe', () async {
      final service = serviceWith(
        LocationPermission.whileInUse,
        serviceOn: false,
      );

      expect(await service.checkAccess(), DeviceLocationAccess.serviceOff);
      expect(await service.requestAccess(), DeviceLocationAccess.serviceOff);
      expect(calls, isNot(contains('request')));
    });

    test('eine offene Frage wird gestellt, und ihr Ergebnis zählt', () async {
      final access = await serviceWith(
        LocationPermission.denied,
        answer: LocationPermission.deniedForever,
      ).requestAccess();

      expect(calls, <String>['service', 'check', 'request']);
      expect(access, DeviceLocationAccess.denied);
    });

    test('eine beantwortete Frage wird nicht wiederholt', () async {
      // **`deniedForever` gehört ausdrücklich dazu.** Nach der dauerhaften
      // Ablehnung öffnet das Betriebssystem keinen Dialog mehr; ein Fragen
      // auf Verdacht wäre ein Aufruf, der nie etwas ändert.
      for (final permission in <LocationPermission>[
        LocationPermission.whileInUse,
        LocationPermission.always,
        LocationPermission.deniedForever,
      ]) {
        calls = <String>[];
        await serviceWith(permission).requestAccess();

        expect(calls, isNot(contains('request')), reason: permission.name);
      }
    });

    test('nur ungefähr erlaubt ist ein eigener Zustand (E-676)', () async {
      final service = serviceWith(
        LocationPermission.whileInUse,
        accuracy: <LocationAccuracyStatus>[LocationAccuracyStatus.reduced],
      );

      expect(await service.checkAccess(), DeviceLocationAccess.approximate);
      expect(calls, isNot(contains('request')));
    });

    test('ob genau oder ungefähr, wird nur mit Freigabe gefragt', () async {
      // Ohne Freigabe antwortet Android darauf mit einem Fehler
      // (`LocationAccuracyManager.java`).
      await serviceWith(LocationPermission.denied).checkAccess();
      await serviceWith(
        LocationPermission.whileInUse,
        serviceOn: false,
      ).checkAccess();

      expect(calls, isNot(contains('accuracy')));
    });

    test('weiß das System es nicht, gilt der Standort als genau', () async {
      final service = serviceWith(
        LocationPermission.whileInUse,
        accuracy: <LocationAccuracyStatus>[LocationAccuracyStatus.unknown],
      );

      expect(await service.checkAccess(), DeviceLocationAccess.granted);
    });

    test('mit „Ungefähr“ fragt das System noch einmal nach „Genau“', () async {
      // `requestPermissions` mit beiden Rechten, das ist unter Android 12 die
      // Frage „Zum genauen Standort wechseln?“.
      final service = serviceWith(
        LocationPermission.whileInUse,
        accuracy: <LocationAccuracyStatus>[
          LocationAccuracyStatus.reduced,
          LocationAccuracyStatus.precise,
        ],
      );

      expect(await service.requestAccess(), DeviceLocationAccess.granted);
      expect(calls, contains('request'));
    });

    test('„Ungefähr“ in der ersten Frage kommt als solches heraus', () async {
      final access = await serviceWith(
        LocationPermission.denied,
        accuracy: <LocationAccuracyStatus>[LocationAccuracyStatus.reduced],
      ).requestAccess();

      expect(access, DeviceLocationAccess.approximate);
    });

    test('an und aus der Ortung kommen als Meldung an (E-677)', () async {
      final service = serviceWith(
        LocationPermission.whileInUse,
        status: Stream<ServiceStatus>.fromIterable(<ServiceStatus>[
          ServiceStatus.disabled,
          ServiceStatus.enabled,
        ]),
      );

      expect(await service.serviceChanges().length, 2);
    });

    test('die Freigaben des Pakets landen richtig', () {
      expect(
        deviceLocationAccessOf(LocationPermission.whileInUse),
        DeviceLocationAccess.granted,
      );
      expect(
        deviceLocationAccessOf(LocationPermission.always),
        DeviceLocationAccess.granted,
      );
      expect(
        deviceLocationAccessOf(LocationPermission.denied),
        DeviceLocationAccess.askable,
      );
      expect(
        deviceLocationAccessOf(LocationPermission.unableToDetermine),
        DeviceLocationAccess.askable,
      );
      expect(
        deviceLocationAccessOf(LocationPermission.deniedForever),
        DeviceLocationAccess.denied,
      );
    });

    test('die Einstellungen passen zum Grund', () async {
      final service = serviceWith(LocationPermission.deniedForever);
      await service.openSettings(DeviceLocationAccess.serviceOff);
      await service.openSettings(DeviceLocationAccess.denied);
      await service.openSettings(DeviceLocationAccess.approximate);

      expect(calls, <String>[
        'location-settings',
        'app-settings',
        'app-settings',
      ]);
    });
  });

  group('Die Umrechnung aus dem Paket', () {
    test('Breite, Länge und Genauigkeit landen an ihrem Platz', () {
      // Drei Zahlen, die sich nicht ähneln: vertauschte Felder fallen damit
      // auf. Gleiche Werte prüften nichts.
      final position = Position(
        latitude: 48.1351,
        longitude: 11.582,
        timestamp: DateTime.utc(2026, 8, 29, 10, 11, 12),
        accuracy: 7.5,
        altitude: 519,
        altitudeAccuracy: 3,
        heading: 90,
        headingAccuracy: 5,
        speed: 1.4,
        speedAccuracy: 0.5,
      );

      final converted = devicePositionOf(position);

      expect(converted.latitude, 48.1351);
      expect(converted.longitude, 11.582);
      expect(converted.accuracyInMeters, 7.5);
      expect(converted.measuredAtUtc, DateTime.utc(2026, 8, 29, 10, 11, 12));
    });

    test('eine lokale Zeit des Pakets wird nach UTC umgerechnet', () {
      final local = DateTime(2026, 8, 29, 12);
      final position = Position(
        latitude: 1,
        longitude: 2,
        timestamp: local,
        accuracy: 3,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );

      final converted = devicePositionOf(position);

      expect(converted.measuredAtUtc.isUtc, isTrue);
      expect(converted.measuredAtUtc, local.toUtc());
    });

    group('die Geschwindigkeit (P29)', () {
      Position withSpeed(double speed, {required bool hasSpeed}) => Position(
        latitude: 1,
        longitude: 2,
        timestamp: DateTime.utc(2026, 12, 16),
        accuracy: 3,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: speed,
        speedAccuracy: 0,
        hasSpeed: hasSpeed,
      );

      test('eine gemeldete Geschwindigkeit kommt an', () {
        expect(
          devicePositionOf(
            withSpeed(1.4, hasSpeed: true),
          ).speedInMetersPerSecond,
          1.4,
        );
        expect(
          devicePositionOf(withSpeed(0, hasSpeed: true)).speedInMetersPerSecond,
          0,
          reason: 'ein echter Stillstand ist eine Messung',
        );
      });

      test('ohne Meldung ist sie unbekannt und nicht der Platzhalter 0', () {
        // Android setzt ohne `hasSpeed()` 0,0 ein. Als Wert genommen, hieße
        // das „steht still“; hier ist es „weiß nicht“.
        expect(
          devicePositionOf(
            withSpeed(0, hasSpeed: false),
          ).speedInMetersPerSecond,
          isNull,
        );
      });

      test('negativ oder nicht endlich ist unbekannt', () {
        // CoreLocation meldet eine ungültige Geschwindigkeit als −1.
        expect(
          devicePositionOf(
            withSpeed(-1, hasSpeed: true),
          ).speedInMetersPerSecond,
          isNull,
        );
        expect(
          devicePositionOf(
            withSpeed(double.nan, hasSpeed: true),
          ).speedInMetersPerSecond,
          isNull,
        );
        expect(
          devicePositionOf(
            withSpeed(double.infinity, hasSpeed: true),
          ).speedInMetersPerSecond,
          isNull,
        );
      });
    });
  });
}
