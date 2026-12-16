import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/identity/presentation/state/home_city_choices.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_test/flutter_test.dart';

/// Welche Städte die Registrierung zur Auswahl zeigt (P12b).
void main() {
  City city(String slug, String name, {String? en}) => City(
    id: CityId(slug),
    slug: slug,
    name: name,
    names: <String, String>{'en': ?en},
  );

  final City munich = city('muenchen', 'München', en: 'Munich');
  final City rome = city('rom', 'Rom', en: 'Rome');
  final City passau = city('passau', 'Passau');
  final City regensburg = city('regensburg', 'Regensburg');
  final City weimar = city('weimar', 'Weimar');
  final City vienna = city('wien', 'Wien', en: 'Vienna');
  final List<City> all = <City>[
    munich,
    passau,
    regensburg,
    rome,
    weimar,
    vienna,
  ];

  List<City> choices(String query, {City? selected}) =>
      homeCityChoices(all, query: query, selected: selected);

  test('ohne Suche stehen die ersten fünf da', () {
    expect(choices(''), all.take(5));
    expect(choices('   '), all.take(5));
  });

  test('die Suche erreicht auch die sechste, ohne Groß und Klein', () {
    expect(choices('wIE'), <City>[vienna]);
  });

  test('Leerzeichen am Rand stören nicht', () {
    expect(choices(' wien '), <City>[vienna]);
  });

  test('eine Stadt wird unter jedem ihrer Namen gefunden', () {
    expect(choices('munich'), <City>[munich]);
    expect(choices('münch'), <City>[munich]);
  });

  test('kein Treffer ist eine leere Liste', () {
    expect(choices('Paris'), isEmpty);
  });

  test('die gewählte Stadt bleibt sichtbar, auch wenn sie nicht passt', () {
    expect(choices('', selected: vienna), <City>[vienna, ...all.take(5)]);
    expect(choices('Paris', selected: rome), <City>[rome]);
  });

  test('steht sie schon da, kommt sie nicht doppelt', () {
    expect(choices('', selected: rome), all.take(5));
  });
}
