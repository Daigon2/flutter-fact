import 'dart:math' as math;

import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/discovery/application/fact_collect_limits.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/discovery/presentation/fact_proximity.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Regel hinter einem Tipp auf einen Fakt-Ballon.
///
/// **Reine Funktion, ohne Widget und ohne Karte.** Das ist ihr Zweck: die
/// Anti-Sofa-Regel ist die Vor-Ort-Mechanik der ganzen App, und sie darf nicht
/// nur mittelbar über einen Widget-Baum geprüft sein.
void main() {
  const MapPosition user = MapPosition(latitude: 48.1351, longitude: 11.582);

  /// Ein Punkt in [meters] Metern nördlich von [user].
  ///
  /// Dieselbe Umrechnung wie in `fact_proximity_test.dart`: ein Grad Breite
  /// misst `π / 180 * 6371000 = 111194,93` Meter, der Erdradius ist der der
  /// Quelle (`screen-map.jsx:297`).
  MapPosition northOf(double meters) => MapPosition(
    latitude: user.latitude + meters * 180 / (math.pi * 6371000),
    longitude: user.longitude,
  );

  group('Der Hilfsaufbau', () {
    test('trifft die gemeinte Entfernung', () {
      // **Ohne diese Prüfung misst jeder Test darunter etwas anderes, als er
      // behauptet.** Träfe die Umrechnung daneben, wären „149 Meter" in
      // Wahrheit 160, und der Kantenfall wäre keiner.
      expect(user.distanceInMetersTo(northOf(100)), closeTo(100, 0.001));
      expect(user.distanceInMetersTo(northOf(149)), closeTo(149, 0.001));
    });
  });

  group('Die Anti-Sofa-Regel', () {
    test('ohne Ortung wird nicht gesammelt, sondern die Vorschau gezeigt', () {
      // **Der Kern der Regel und kein Randfall.** `screen-map.jsx:2137-2142`
      // hält den Fix wörtlich fest: „ohne GPS NIE die Fakt-Detail-Seite
      // direkt oeffnen". Vorher gab es dort ein `!dist || dist <= 50`, und
      // ein Nutzer in Italien bekam damit einen Münchner Fakt vollständig
      // angezeigt.
      final FactTapDecision decision = decideFactTap(
        user: null,
        accuracyInMeters: null,
        // Direkt auf dem Fakt: **die Entfernung ist nicht das Argument**,
        // sondern die fehlende Ortung. Ein Aufbau mit einem weit entfernten
        // Fakt wäre aus dem falschen Grund grün.
        fact: user,
      );

      expect(decision.action, FactTapAction.teaser);
      expect(decision.collects, isFalse);
      expect(
        decision.distanceInMeters,
        isNull,
        reason: 'ohne Ortung gibt es keine Entfernung, auch nicht null Meter',
      );
      expect(decision.metersToCollect, isNull);
    });

    test('innerhalb von 50 m wird gesammelt', () {
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 8,
        fact: northOf(49),
      );

      expect(decision.action, FactTapAction.collect);
      expect(decision.distanceInMeters, closeTo(49, 0.001));
    });

    test('zwischen 50 und 150 m leuchtet der Ballon, sammelt aber nicht', () {
      // E2 vom 15.12.2026: 150 m bleiben der Hinweis „in der Nähe",
      // gesammelt wird erst unter 50 m, wie es `collect_fact` verlangt. Die
      // Vorschau nennt den Rest bis zur Sammelzone.
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 8,
        fact: northOf(120),
      );

      expect(decision.action, FactTapAction.teaser);
      expect(decision.distanceInMeters, closeTo(120, 0.001));
      expect(decision.metersToCollect, closeTo(70, 0.001));
      expect(decision.gpsTooInaccurate, isFalse);
    });

    test('weit weg wird nicht gesammelt', () {
      // Der Fall aus dem Kommentar der Quelle: 1000 Kilometer entfernt.
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 8,
        fact: northOf(1000000),
      );

      expect(decision.action, FactTapAction.teaser);
    });

    test('auf dem Fakt selbst wird gesammelt', () {
      // Null Meter: der naheliegendste übersehene Rückgabe-Zweig, weil 0 der
      // Nullwert vieler Typen ist.
      expect(
        decideFactTap(user: user, accuracyInMeters: 8, fact: user).collects,
        isTrue,
      );
    });
  });

  group('Die Genauigkeit, E2', () {
    test('30 m Genauigkeit sammeln', () {
      expect(
        decideFactTap(
          user: user,
          accuracyInMeters: 30,
          fact: northOf(10),
        ).collects,
        isTrue,
      );
    });

    test('schlechter als 30 m: Vorschau mit Hinweis statt Sammeln', () {
      // Der Server lehnt solche Messungen ab. Ein Münzflug, auf den keine
      // Gutschrift folgt, wäre schlimmer als ein ehrlicher Hinweis.
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 30.5,
        fact: northOf(10),
      );

      expect(decision.action, FactTapAction.teaser);
      expect(decision.gpsTooInaccurate, isTrue);
      expect(decision.metersToCollect, 0);
    });

    test('außerhalb der Sammelzone zählt die Genauigkeit nicht', () {
      // Dort ist die Restdistanz die nützlichere Auskunft.
      expect(
        decideFactTap(
          user: user,
          accuracyInMeters: 34,
          fact: northOf(120),
        ).gpsTooInaccurate,
        isFalse,
      );
    });

    test('E-154: negative Genauigkeit sammelt nicht, wie im Precheck', () {
      // iOS meldet eine ungültige Ortung mit negativer Genauigkeit. Bis P17
      // hätte der Tipp sie als „genauer als 30 m“ gesammelt und den Münzflug
      // gezeigt, den `CollectAttempt.precheck` danach abgelehnt hätte.
      final DateTime now = DateTime.utc(2026, 12, 18, 12);
      final CollectAttempt attempt = CollectAttempt(
        factId: 1,
        latitude: user.latitude,
        longitude: user.longitude,
        accuracyMeters: -1,
        measuredAtUtc: now,
        operationId: '00000000-0000-4000-8000-000000000000',
      );
      expect(attempt.precheck(nowUtc: now), isNotNull);

      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: -1,
        fact: northOf(10),
      );

      expect(decision.collects, isFalse);
      expect(decision.gpsTooInaccurate, isTrue);
    });

    test('die Grenzen der Domäne sind die Zahlen des Servers', () {
      expect(
        factCollectLimits.radiusInMeters,
        CollectAttempt.collectRadiusMeters,
      );
      expect(
        factCollectLimits.maxAccuracyInMeters,
        CollectAttempt.maxAccuracyMeters,
      );
    });
  });

  group('Der Rand, E-67', () {
    test('genau am Sammelradius wird nicht gesammelt', () {
      // **Das ist der Test, ohne den `<` von `<=` nicht unterscheidbar
      // ist**, und er geht bewusst nicht über Koordinaten, siehe
      // `factTapCollectsAt`. E-67 legt „ausschließend" fest; mit E2 gilt das
      // für 50 m statt für 150 m.
      expect(CollectAttempt.collectRadiusMeters, 50);
      expect(factTapCollectsAt(50), isFalse);
    });

    test('einen Millimeter davor wird gesammelt', () {
      // Die Gegenprobe: ohne sie wäre auch ein `false` für alles grün.
      expect(factTapCollectsAt(49.999), isTrue);
    });

    test('einen Millimeter dahinter nicht', () {
      expect(factTapCollectsAt(50.001), isFalse);
    });

    test('der Rand über Koordinaten liegt zwischen den beiden Millimetern', () {
      expect(
        decideFactTap(
          user: user,
          accuracyInMeters: 8,
          fact: northOf(49.999),
        ).collects,
        isTrue,
      );
      expect(
        decideFactTap(
          user: user,
          accuracyInMeters: 8,
          fact: northOf(50.001),
        ).collects,
        isFalse,
      );
    });

    test('die Regel benutzt den Radius des Servers, nicht den der Ballons', () {
      // **Bis E2 stand hier das Gegenteil**: „keine vierte Wahrheit, sonst
      // gibt es Ballons, die leuchten, aber nicht sammeln". Seit E2 ist genau
      // das gewollt. Die eine Wahrheit für das Sammeln ist jetzt die des
      // Servers (`st_dwithin(..., 50)`), gespiegelt in `CollectAttempt`.
      expect(
        factTapCollectsAt(CollectAttempt.collectRadiusMeters - 0.001),
        isTrue,
      );
      expect(factTapCollectsAt(CollectAttempt.collectRadiusMeters), isFalse);
      expect(
        factProximityRadiusInMeters,
        greaterThan(CollectAttempt.collectRadiusMeters),
      );
    });
  });

  group('Die Tempo-Sperre beim Tipp (P36, `sm:4882-4886`)', () {
    test('über 2 m/s sammelt ein Tipp nicht und nennt den Grund', () {
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 8,
        speedInMetersPerSecond: 2.01,
        fact: northOf(10),
      );

      expect(decision.collects, isFalse);
      expect(decision.tooFast, isTrue);
      expect(decision.isLocked, isTrue);
      expect(decision.distanceInMeters, closeTo(10, 0.001));
    });

    test('genau 2 m/s und unbekannt gelten als Schritttempo', () {
      for (final double? speed in <double?>[2, 0, null]) {
        final FactTapDecision decision = decideFactTap(
          user: user,
          accuracyInMeters: 8,
          speedInMetersPerSecond: speed,
          fact: northOf(10),
        );
        expect(decision.collects, isTrue, reason: '$speed');
        expect(decision.tooFast, isFalse, reason: '$speed');
      }
    });

    test('außerhalb der Sammelzone spielt das Tempo keine Rolle', () {
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 8,
        speedInMetersPerSecond: 15,
        fact: northOf(400),
      );

      expect(decision.tooFast, isFalse);
      expect(decision.isLocked, isFalse);
    });

    test('ungenaues GPS geht vor dem Tempo', () {
      // Eine Geschwindigkeit aus einer Ortung über 30 m ist selbst kaum
      // belastbar; der Grund, den die Karte nennt, ist das GPS.
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 60,
        speedInMetersPerSecond: 15,
        fact: northOf(10),
      );

      expect(decision.gpsTooInaccurate, isTrue);
      expect(decision.tooFast, isFalse);
      expect(decision.isLocked, isTrue);
    });
  });

  group('toString', () {
    test('nennt keine Entfernung', () {
      // `security.md` §6: die Entfernung legt zusammen mit der öffentlich
      // bekannten Fakt-Koordinate den Aufenthaltsort auf einen Kreis fest.
      final FactTapDecision decision = decideFactTap(
        user: user,
        accuracyInMeters: 8,
        fact: northOf(37),
      );

      expect(decision.toString(), isNot(contains('37')));
      expect(decision.toString(), contains('collect'));
    });
  });
}
