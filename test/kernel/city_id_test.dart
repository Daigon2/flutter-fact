import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('zwei Kennungen sind gleich, wenn ihr Wert gleich ist', () {
    // Zur Laufzeit gebaut: zwei gleiche `const` wären dasselbe Objekt, und der
    // Test prüfte dann nur `identical`.
    final CityId left = CityId(<String>['a', 'b'].join());
    final CityId right = CityId(String.fromCharCodes('ab'.runes));

    expect(identical(left, right), isFalse);
    expect(left, right);
    expect(left.hashCode, right.hashCode);
    expect(left, isNot(const CityId('ac')));
  });
}
