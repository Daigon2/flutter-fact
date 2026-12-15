import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime.utc(2026, 12, 15, 18);

  CollectAttempt attempt({
    double accuracy = 10,
    Duration age = Duration.zero,
    double latitude = 51.5,
    double longitude = 9.9,
  }) => CollectAttempt(
    factId: 11,
    latitude: latitude,
    longitude: longitude,
    accuracyMeters: accuracy,
    measuredAtUtc: now.subtract(age),
    operationId: 'aaaaaaaa-0000-4000-8000-000000000001',
  );

  group('Vorprüfung, die Regeln von collect_fact', () {
    test('eine gute Messung besteht', () {
      expect(attempt().precheck(nowUtc: now), isNull);
    });

    test('30 m Genauigkeit bestehen, 30,1 m nicht', () {
      expect(attempt(accuracy: 30).precheck(nowUtc: now), isNull);
      expect(
        attempt(accuracy: 30.1).precheck(nowUtc: now),
        isA<CollectGpsTooInaccurate>(),
      );
    });

    test('eine negative oder unendliche Genauigkeit ist zu ungenau', () {
      expect(
        attempt(accuracy: -1).precheck(nowUtc: now),
        isA<CollectGpsTooInaccurate>(),
      );
      expect(
        attempt(accuracy: double.infinity).precheck(nowUtc: now),
        isA<CollectGpsTooInaccurate>(),
      );
      expect(
        attempt(accuracy: double.nan).precheck(nowUtc: now),
        isA<CollectGpsTooInaccurate>(),
      );
    });

    test('30 s alt besteht, 31 s nicht', () {
      expect(
        attempt(age: const Duration(seconds: 30)).precheck(nowUtc: now),
        isNull,
      );
      expect(
        attempt(age: const Duration(seconds: 31)).precheck(nowUtc: now),
        isA<CollectMeasurementStale>(),
      );
    });

    test('mehr als 5 s aus der Zukunft ist ebenfalls veraltet', () {
      // Der Server erlaubt 5 s Uhrenversatz nach vorn, nicht mehr.
      expect(
        attempt(age: const Duration(seconds: -5)).precheck(nowUtc: now),
        isNull,
      );
      expect(
        attempt(age: const Duration(seconds: -6)).precheck(nowUtc: now),
        isA<CollectMeasurementStale>(),
      );
    });

    test('Koordinaten außerhalb der Erde werden nicht geschickt', () {
      expect(
        attempt(latitude: 91).precheck(nowUtc: now),
        isA<CollectInvalidPosition>(),
      );
      expect(
        attempt(longitude: double.nan).precheck(nowUtc: now),
        isA<CollectInvalidPosition>(),
      );
    });
  });

  test('der Messzeitpunkt muss UTC sein', () {
    expect(
      () => CollectAttempt(
        factId: 1,
        latitude: 0,
        longitude: 0,
        accuracyMeters: 1,
        measuredAtUtc: DateTime(2026),
        operationId: 'x',
      ),
      throwsArgumentError,
    );
  });
}
