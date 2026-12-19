import 'package:fact_app/app/collection/library_links.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/daily/presentation/daily_read_list.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Brücke vom Reisebuch zu Städten, Intros, Daily und Karte (P63).
void main() {
  const City munich = City(
    id: CityId('c-muc'),
    slug: 'muenchen',
    name: 'München',
    center: CityPoint(latitude: 48.137, longitude: 11.575),
  );
  const City testCity = City(
    id: CityId('c-test'),
    slug: 'teststadt',
    name: 'Teststadt',
  );
  const List<City> cities = <City>[munich, testCity];

  test('der Bandschlüssel findet seine Stadt, auch über den Slug', () {
    expect(cityOfLibraryKey(cities, 'muenchen'), munich);
    expect(cityOfLibraryKey(cities, 'rom'), isNull);
  });

  test('Intro nur für Städte mit Intro im Bündel', () {
    expect(libraryIntroKeys(cities), <String>{'muenchen'});
  });

  test('„Schon gelesen“ hängt an der Kennung der Stadt', () {
    final Widget? slot = libraryReadSlot(cities, 'muenchen');
    expect(slot, isA<DailyReadList>());
    expect((slot! as DailyReadList).cityId, 'c-muc');
    expect(libraryReadSlot(cities, 'rom'), isNull);
  });

  testWidgets('„Auf der Karte suchen“ fliegt zur Stadt und zeigt die Karte', (
    tester,
  ) async {
    int shown = 0;
    late WidgetRef captured;
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? child) {
            captured = ref;
            return const SizedBox();
          },
        ),
      ),
    );

    findVolumeOnMap(captured, cities, 'muenchen', showMap: () => shown++);
    final MapFlightRequest? flight = container.read(mapFlightRequestProvider);
    expect(flight, isA<MapFlightToPlace>());
    expect(flight!.position.latitude, 48.137);
    expect(shown, 1);

    // Ohne Mittelpunkt nur der Wechsel, kein Flug ins Nichts.
    container.invalidate(mapFlightRequestProvider);
    findVolumeOnMap(captured, cities, 'teststadt', showMap: () => shown++);
    expect(container.read(mapFlightRequestProvider), isNull);
    expect(shown, 2);
  });
}
