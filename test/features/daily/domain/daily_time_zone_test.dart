import 'package:fact_app/features/daily/domain/daily_time_zone.dart';
import 'package:fact_app/features/daily/domain/trip_wishlist.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zeitzone des Kontos und Reiseliste (P64).
void main() {
  group('Zeitzone', () {
    test('die IANA-Zone des Geräts geht unverändert hoch, wenn der Server '
        'eine andere kennt', () {
      expect(
        dailyZoneToSet(
          deviceZone: 'America/New_York',
          serverZone: 'Europe/Berlin',
        ),
        'America/New_York',
      );
      expect(
        dailyZoneToSet(deviceZone: 'UTC', serverZone: 'Europe/Berlin'),
        'UTC',
      );
    });

    test('dieselbe Zone, keine Zone oder eine, die der Server ablehnt: '
        'kein Aufruf', () {
      for (final String? zone in <String?>[
        null,
        '',
        'Europe/Berlin',
        // `daily_valid_timezone`: nur Namen mit Schrägstrich oder UTC, ohne
        // die Verzeichnisse `posix/` und `right/`.
        'CET',
        'GMT+01:00',
        'posix/Europe/Berlin',
        'right/Europe/Berlin',
        'Europe/Berlin ',
      ]) {
        expect(
          dailyZoneToSet(deviceZone: zone, serverZone: 'Europe/Berlin'),
          isNull,
          reason: '$zone',
        );
      }
    });

    test('kennt der Server keine Zone, geht die des Geräts hoch', () {
      expect(
        dailyZoneToSet(deviceZone: 'Asia/Tokyo', serverZone: null),
        'Asia/Tokyo',
      );
    });
  });

  group('Reiseliste', () {
    test('merken hängt hinten an, noch einmal nimmt heraus', () {
      expect(toggleTripCity(<String>['rom'], 'paris'), <String>[
        'rom',
        'paris',
      ]);
      expect(toggleTripCity(<String>['rom', 'paris'], 'rom'), <String>[
        'paris',
      ]);
    });

    test('beim Anmelden kommt die Liste des Gastes dazu, ohne Doppelte', () {
      expect(
        mergeTripLists(
          account: <String>['rom', 'paris'],
          guest: <String>['wien', 'rom'],
        ),
        <String>['rom', 'paris', 'wien'],
      );
    });
  });
}
