import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/number_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zahlen, wie man sie in der Sprache schreibt (P121, E-560).
void main() {
  test('Tausender und Dezimalstellen', () {
    expect(numberText(1500, AppLanguage.de), '1.500');
    expect(numberText(1500, AppLanguage.en), '1,500');
    expect(numberText(999, AppLanguage.en), '999');
    expect(numberText(1234567, AppLanguage.en), '1,234,567');
    expect(numberText(-1500.5, AppLanguage.de), '-1.500,5');
    expect(numberText(0, AppLanguage.en), '0');
  });

  test('das Prozentzeichen klebt auf Englisch an der Zahl', () {
    expect(percentText(100, AppLanguage.de), '100 %');
    expect(percentText(100, AppLanguage.en), '100%');
  });

  test('gezählte Texte schreiben große Zahlen genauso', () {
    expect(
      AppStrings.of(AppLanguage.en).plural('kiosk.coinLine', 1500),
      'You have 1,500 coins.',
    );
    expect(
      AppStrings.of(AppLanguage.de).plural('kiosk.coinLine', 1500),
      'Du hast 1.500 Coins.',
    );
  });
}
