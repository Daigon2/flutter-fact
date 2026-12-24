import 'package:fact_app/features/daily/domain/daily_time_zone.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wann der Daily-Tag endet: um vier in der Zone des Servers (E-679).
void main() {
  DateTime? berlin(DateTime day) => dailyDayEnd(
    serverDay: day,
    serverZone: 'Europe/Berlin',
    deviceZone: 'America/New_York',
  );

  test('Berlin im Winter und im Sommer, egal wo das Handy steht', () {
    expect(berlin(DateTime.utc(2026, 12, 24)), DateTime.utc(2026, 12, 25, 3));
    expect(berlin(DateTime.utc(2026, 7, 1)), DateTime.utc(2026, 7, 2, 2));
    expect(berlin(DateTime.utc(2026, 12, 31)), DateTime.utc(2027, 1, 1, 3));
  });

  test('in den Nächten der Zeitumstellung', () {
    // Sommerzeit ab Sonntag, 28.03.2027, Winterzeit ab Sonntag, 31.10.2027.
    expect(berlin(DateTime.utc(2027, 3, 26)), DateTime.utc(2027, 3, 27, 3));
    expect(berlin(DateTime.utc(2027, 3, 27)), DateTime.utc(2027, 3, 28, 2));
    expect(berlin(DateTime.utc(2027, 10, 29)), DateTime.utc(2027, 10, 30, 2));
    expect(berlin(DateTime.utc(2027, 10, 30)), DateTime.utc(2027, 10, 31, 3));
  });

  test('ohne Angabe rechnet der Server nach Berlin', () {
    expect(
      dailyDayEnd(
        serverDay: DateTime.utc(2026, 12, 24),
        serverZone: null,
        deviceZone: null,
      ),
      DateTime.utc(2026, 12, 25, 3),
    );
  });

  test('ist es die Zone des Handys, rechnet das Handy', () {
    expect(
      dailyDayEnd(
        serverDay: DateTime.utc(2026, 12, 24),
        serverZone: 'Pacific/Auckland',
        deviceZone: 'Pacific/Auckland',
      ),
      DateTime(2026, 12, 25, 4),
    );
  });

  test('eine fremde Zone kennt niemand', () {
    expect(
      dailyDayEnd(
        serverDay: DateTime.utc(2026, 12, 24),
        serverZone: 'Asia/Tokyo',
        deviceZone: 'Pacific/Auckland',
      ),
      isNull,
    );
  });
}
