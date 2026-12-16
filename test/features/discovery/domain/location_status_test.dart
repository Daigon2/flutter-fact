import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:flutter_test/flutter_test.dart';

/// P36, `docs/rebuild/p36-gps.md`: Start der Ortung, Pille und Erklärkarte.
void main() {
  group('Der Start (`sm:4151-4175`)', () {
    test('mit Freigabe läuft die Ortung, egal was gemerkt ist', () {
      for (final LocationPrimeChoice choice in LocationPrimeChoice.values) {
        expect(
          locationStartOf(LocationAccess.granted, choice),
          LocationPhase.active,
          reason: choice.name,
        );
      }
    });

    test('abgelehnt bleibt abgelehnt, auch nach „Später“', () {
      for (final LocationPrimeChoice choice in LocationPrimeChoice.values) {
        expect(
          locationStartOf(LocationAccess.denied, choice),
          LocationPhase.denied,
        );
      }
    });

    test('Ortung am Gerät aus ist ein eigener Zustand', () {
      expect(
        locationStartOf(LocationAccess.serviceOff, LocationPrimeChoice.none),
        LocationPhase.serviceOff,
      );
    });

    test('offen und nie gefragt: die Erklärkarte', () {
      expect(
        locationStartOf(LocationAccess.askable, LocationPrimeChoice.none),
        LocationPhase.primeCard,
      );
    });

    test('offen nach „Später“: die Pille zum Antippen', () {
      expect(
        locationStartOf(LocationAccess.askable, LocationPrimeChoice.later),
        LocationPhase.later,
      );
    });

    test('offen, Erklärung schon gesehen: gleich das System fragen', () {
      expect(
        locationStartOf(LocationAccess.askable, LocationPrimeChoice.asked),
        LocationPhase.requesting,
      );
    });
  });

  group('Nach der Systemabfrage', () {
    test('erlaubt läuft, alles andere ist abgelehnt oder aus', () {
      expect(
        locationAfterRequest(LocationAccess.granted),
        LocationPhase.active,
      );
      expect(locationAfterRequest(LocationAccess.denied), LocationPhase.denied);
      // Android meldet nach einem einzelnen Nein wieder „fragbar“. Für die
      // Pille ist es trotzdem ein Nein, wie `err.code === 1` (`sm:4129`).
      expect(
        locationAfterRequest(LocationAccess.askable),
        LocationPhase.denied,
      );
      expect(
        locationAfterRequest(LocationAccess.serviceOff),
        LocationPhase.serviceOff,
      );
    });
  });

  group('Beim Zurückkommen in die App', () {
    test('in den Einstellungen erlaubt: die Ortung läuft', () {
      for (final LocationPhase current in LocationPhase.values) {
        expect(
          locationAfterRecheck(current, LocationAccess.granted),
          LocationPhase.active,
          reason: current.name,
        );
      }
    });

    test('noch fragbar: der bisherige Zustand bleibt, keine neue Abfrage', () {
      for (final LocationPhase current in <LocationPhase>[
        LocationPhase.primeCard,
        LocationPhase.later,
        LocationPhase.denied,
      ]) {
        expect(
          locationAfterRecheck(current, LocationAccess.askable),
          current,
          reason: current.name,
        );
      }
    });

    test('dauerhaft abgelehnt und Ortung aus kommen durch', () {
      expect(
        locationAfterRecheck(LocationPhase.active, LocationAccess.denied),
        LocationPhase.denied,
      );
      expect(
        locationAfterRecheck(LocationPhase.denied, LocationAccess.serviceOff),
        LocationPhase.serviceOff,
      );
    });
  });

  group('Die Pille (`sm:5825-5853`)', () {
    GpsPill pill(
      LocationPhase phase, {
      bool hasFix = false,
      bool huntActive = false,
    }) => gpsPillOf(phase: phase, hasFix: hasFix, huntActive: huntActive);

    test('mit Position gibt es keine Pille, in keinem Zustand', () {
      for (final LocationPhase phase in LocationPhase.values) {
        expect(pill(phase, hasFix: true), GpsPill.none, reason: phase.name);
      }
    });

    test('während einer Jagd gibt es keine Pille', () {
      expect(pill(LocationPhase.active, huntActive: true), GpsPill.none);
      expect(pill(LocationPhase.denied, huntActive: true), GpsPill.none);
    });

    test('während die Erklärkarte dran ist, gibt es keine Pille', () {
      expect(pill(LocationPhase.primeCard), GpsPill.none);
    });

    test('Suche, solange die Ortung läuft oder angefragt wird', () {
      expect(pill(LocationPhase.checking), GpsPill.searching);
      expect(pill(LocationPhase.requesting), GpsPill.searching);
      expect(pill(LocationPhase.active), GpsPill.searching);
    });

    test('„Später“ ist die Pille zum Antippen', () {
      expect(pill(LocationPhase.later), GpsPill.offTap);
    });

    test('abgelehnt und Ortung aus haben je ihre Pille', () {
      expect(pill(LocationPhase.denied), GpsPill.denied);
      expect(pill(LocationPhase.serviceOff), GpsPill.serviceOff);
    });
  });

  group('Die Erklärkarte (`sm:5856`)', () {
    test('nur im Zustand Erklärkarte und nur ohne Tutorial und Jagd', () {
      expect(
        showsLocationPrimeCard(
          phase: LocationPhase.primeCard,
          held: false,
          huntActive: false,
        ),
        isTrue,
      );
      expect(
        showsLocationPrimeCard(
          phase: LocationPhase.primeCard,
          held: true,
          huntActive: false,
        ),
        isFalse,
      );
      expect(
        showsLocationPrimeCard(
          phase: LocationPhase.primeCard,
          held: false,
          huntActive: true,
        ),
        isFalse,
      );
      for (final LocationPhase phase in LocationPhase.values.where(
        (LocationPhase p) => p != LocationPhase.primeCard,
      )) {
        expect(
          showsLocationPrimeCard(phase: phase, held: false, huntActive: false),
          isFalse,
          reason: phase.name,
        );
      }
    });
  });

  group('Die Merkung `fact_loc_primed`', () {
    test('liest die Werte der Quelle und fällt sonst auf „nie gefragt“', () {
      expect(
        LocationPrimeChoice.fromStorage('asked'),
        LocationPrimeChoice.asked,
      );
      expect(
        LocationPrimeChoice.fromStorage('later'),
        LocationPrimeChoice.later,
      );
      expect(LocationPrimeChoice.fromStorage(null), LocationPrimeChoice.none);
      expect(LocationPrimeChoice.fromStorage('x'), LocationPrimeChoice.none);
    });
  });

  group('Die Genauigkeit (`sm:4105-4119`)', () {
    test('bis 35 m sofort', () {
      expect(acceptsFixAccuracy(35, sinceLastAccepted: Duration.zero), isTrue);
      expect(
        acceptsFixAccuracy(35.1, sinceLastAccepted: Duration.zero),
        isFalse,
      );
    });

    test('nach mehr als 8 s ohne gute Ortung bis 100 m', () {
      expect(
        acceptsFixAccuracy(
          100,
          sinceLastAccepted: const Duration(milliseconds: 8001),
        ),
        isTrue,
      );
      expect(
        acceptsFixAccuracy(
          100.1,
          sinceLastAccepted: const Duration(seconds: 20),
        ),
        isFalse,
      );
      // Genau 8 s ist noch nicht „länger als“: `Date.now() - last > 8000`.
      expect(
        acceptsFixAccuracy(60, sinceLastAccepted: const Duration(seconds: 8)),
        isFalse,
      );
    });
  });
}
