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
    test('erlaubt läuft, jede andere Antwort hat ihren Zustand', () {
      expect(
        locationAfterRequest(LocationAccess.granted),
        LocationPhase.active,
      );
      expect(locationAfterRequest(LocationAccess.denied), LocationPhase.denied);
      // P121, E-678: Android würde nach einem einzelnen Nein noch einmal
      // fragen. Dann führt der Weg dorthin und nicht in die Einstellungen.
      expect(locationAfterRequest(LocationAccess.askable), LocationPhase.later);
      expect(
        locationAfterRequest(LocationAccess.approximate),
        LocationPhase.approximate,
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
          locationAfterRecheck(
            current,
            LocationAccess.granted,
            LocationPrimeChoice.asked,
          ),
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
          locationAfterRecheck(
            current,
            LocationAccess.askable,
            LocationPrimeChoice.asked,
          ),
          current,
          reason: current.name,
        );
      }
    });

    test('dauerhaft abgelehnt und Ortung aus kommen durch', () {
      expect(
        locationAfterRecheck(
          LocationPhase.active,
          LocationAccess.denied,
          LocationPrimeChoice.asked,
        ),
        LocationPhase.denied,
      );
      expect(
        locationAfterRecheck(
          LocationPhase.denied,
          LocationAccess.serviceOff,
          LocationPrimeChoice.asked,
        ),
        LocationPhase.serviceOff,
      );
    });

    test('nur noch ungefähr erlaubt kommt durch (E-676)', () {
      for (final LocationPhase current in LocationPhase.values) {
        expect(
          locationAfterRecheck(
            current,
            LocationAccess.approximate,
            LocationPrimeChoice.asked,
          ),
          LocationPhase.approximate,
          reason: current.name,
        );
      }
    });

    test('Ortung wieder an, Frage noch offen: weiter wie beim Start', () {
      // Sonst bliebe „ausgeschaltet“ stehen, obwohl sie an ist (E-677).
      for (final (LocationPrimeChoice choice, LocationPhase next)
          in <(LocationPrimeChoice, LocationPhase)>[
            (LocationPrimeChoice.none, LocationPhase.primeCard),
            (LocationPrimeChoice.later, LocationPhase.later),
            (LocationPrimeChoice.asked, LocationPhase.requesting),
          ]) {
        expect(
          locationAfterRecheck(
            LocationPhase.serviceOff,
            LocationAccess.askable,
            choice,
          ),
          next,
          reason: choice.name,
        );
      }
    });

    test('Freigabe weg, Frage wieder offen: niemand sucht weiter', () {
      for (final LocationPhase current in <LocationPhase>[
        LocationPhase.active,
        LocationPhase.approximate,
      ]) {
        expect(
          locationAfterRecheck(
            current,
            LocationAccess.askable,
            LocationPrimeChoice.asked,
          ),
          LocationPhase.later,
          reason: current.name,
        );
      }
    });
  });

  group('Die Pille (`sm:5825-5853`)', () {
    GpsPill pill(
      LocationPhase phase, {
      bool hasFix = false,
      bool huntActive = false,
      bool hasTour = false,
    }) => gpsPillOf(
      phase: phase,
      hasFix: hasFix,
      huntActive: huntActive,
      hasTour: hasTour,
    );

    test('mit Position sucht niemand mehr', () {
      for (final LocationPhase phase in <LocationPhase>[
        LocationPhase.checking,
        LocationPhase.requesting,
        LocationPhase.active,
      ]) {
        expect(pill(phase, hasFix: true), GpsPill.none, reason: phase.name);
      }
    });

    test('fällt der Standort weg, hilft die alte Position nicht (E-677)', () {
      expect(pill(LocationPhase.serviceOff, hasFix: true), GpsPill.serviceOff);
      expect(pill(LocationPhase.denied, hasFix: true), GpsPill.denied);
      expect(
        pill(LocationPhase.approximate, hasFix: true),
        GpsPill.approximate,
      );
      expect(pill(LocationPhase.later, hasFix: true), GpsPill.offTap);
    });

    test('während einer Jagd nur, wenn der Standort fehlt', () {
      expect(pill(LocationPhase.active, huntActive: true), GpsPill.none);
      expect(pill(LocationPhase.later, huntActive: true), GpsPill.none);
      expect(
        pill(LocationPhase.serviceOff, huntActive: true),
        GpsPill.serviceOff,
      );
    });

    test('neben einem Rundgang nie, dessen Karte sagt es selbst', () {
      for (final LocationPhase phase in LocationPhase.values) {
        expect(pill(phase, hasTour: true), GpsPill.none, reason: phase.name);
      }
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
