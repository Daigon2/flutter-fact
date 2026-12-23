import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unter einem Kilometer in ganzen Metern', () {
    expect(distanceText(0, AppLanguage.de), '0 m');
    expect(distanceText(57.4, AppLanguage.de), '57 m');
    expect(distanceText(999.4, AppLanguage.en), '999 m');
  });

  test('darüber mit einer Stelle, auf Deutsch mit Komma', () {
    expect(distanceText(1000, AppLanguage.de), '1,0 km');
    expect(distanceText(5230, AppLanguage.de), '5,2 km');
    expect(distanceText(5230, AppLanguage.en), '5.2 km');
  });
}
