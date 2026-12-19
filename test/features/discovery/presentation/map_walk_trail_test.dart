import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/presentation/map_walk_trail.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_route_line.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const MapPosition start = MapPosition(latitude: 48.1374, longitude: 11.5755);

  DevicePosition fixNorth(double meters, {double accuracy = 10}) =>
      DevicePosition(
        latitude: start.latitude + meters / 111195,
        longitude: start.longitude,
        accuracyInMeters: accuracy,
        measuredAtUtc: DateTime.utc(2026, 12, 19),
      );

  late _LineHost host;
  late _ManualLocation location;
  late ValueNotifier<MapWalkTrailStyle?> style;

  setUp(() {
    host = _LineHost();
    location = _ManualLocation();
    style = ValueNotifier<MapWalkTrailStyle?>(MapWalkTrailStyle.footprints);
  });

  Future<void> pumpTrail(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
  }) async {
    await tester.pumpWidget(
      ValueListenableBuilder<MapWalkTrailStyle?>(
        valueListenable: style,
        builder: (BuildContext context, MapWalkTrailStyle? value, _) =>
            ProviderScope(
              overrides: [
                mapHostProvider.overrideWithValue(host),
                userLocationProvider.overrideWith(() => location),
                mapWalkTrailStyleProvider.overrideWithValue(value),
              ],
              child: MaterialApp(
                theme: ThemeData(brightness: brightness),
                // Wie auf dem Kartenbildschirm hört die Seite die Ortung
                // ohnehin; die Spur hängt sich nur dazu.
                home: Consumer(
                  builder: (BuildContext context, WidgetRef ref, _) {
                    ref.watch(userLocationProvider);
                    return const MapWalkTrailLine();
                  },
                ),
              ),
            ),
      ),
    );
  }

  testWidgets('mit Spur folgt die Linie dem gelaufenen Weg', (tester) async {
    await pumpTrail(tester);
    expect(host.lines, isEmpty, reason: 'ein Punkt ist noch keine Linie');

    location.emit(fixNorth(0));
    await tester.pump();
    location.emit(fixNorth(50));
    await tester.pump();

    final MapRouteLine line = host.lines.last;
    expect(line.id, mapWalkTrailLineId);
    expect(line.segments.single, hasLength(2));
    expect(line.strokes!.map((MapLineStroke s) => s.name), <String>[
      'glow',
      'line',
    ]);
  });

  testWidgets('ohne Spur keine Linie und kein Verlauf', (tester) async {
    style.value = null;
    await pumpTrail(tester);
    location.emit(fixNorth(0));
    await tester.pump();
    location.emit(fixNorth(50));
    await tester.pump();
    expect(host.lines, isEmpty);

    // Wer danach eine Spur anzieht, sieht nur, was ab jetzt gelaufen wird.
    style.value = MapWalkTrailStyle.gold;
    await tester.pump();
    location.emit(fixNorth(100));
    await tester.pump();
    expect(
      host.lines.last.segments.single.first.latitude,
      closeTo(fixNorth(50).latitude, 1e-9),
    );
  });

  testWidgets('Spur ablegen nimmt die Linie herunter', (tester) async {
    await pumpTrail(tester);
    location.emit(fixNorth(0));
    await tester.pump();
    location.emit(fixNorth(50));
    await tester.pump();

    style.value = null;
    await tester.pump();

    expect(host.removed, <String>[mapWalkTrailLineId]);
  });

  testWidgets('goldene Spur hat Schein, Linie und Kern', (tester) async {
    style.value = MapWalkTrailStyle.gold;
    await pumpTrail(tester);
    location.emit(fixNorth(0));
    await tester.pump();
    location.emit(fixNorth(50));
    await tester.pump();

    final List<MapLineStroke> strokes = host.lines.last.strokes!;
    expect(strokes.map((MapLineStroke s) => s.name), <String>[
      'glow',
      'line',
      'core',
    ]);
    expect(strokes.first.blur, 7);
    expect(strokes.first.opacity, 0.5);
  });

  testWidgets('dunkel: andere Farben, wie mapTrailSync', (tester) async {
    await pumpTrail(tester, brightness: Brightness.dark);
    location.emit(fixNorth(0));
    await tester.pump();
    location.emit(fixNorth(50));
    await tester.pump();

    final List<MapLineStroke> strokes = host.lines.last.strokes!;
    expect(strokes.first.color & 0xFFFFFF, 0x0E1116);
    expect(strokes.first.opacity, 0.55);
    expect(strokes.last.color & 0xFFFFFF, 0xFF6A3D);
  });

  test('hell: Saum weiß zu 0,7, Punkte E8380D zu 0,95', () {
    final List<MapLineStroke> strokes = mapWalkTrailStrokes(
      MapWalkTrailStyle.footprints,
      FactTrailColors.light,
    );
    expect(strokes.first.color & 0xFFFFFF, 0xFFFFFF);
    expect(strokes.first.opacity, 0.7);
    expect(strokes.first.dash, <double>[0, 1.25]);
    expect(strokes.last.color & 0xFFFFFF, 0xE8380D);
    expect(strokes.last.opacity, 0.95);
    expect(strokes.last.dash, <double>[0, 2]);
  });

  testWidgets('ein ungenauer Punkt bleibt weg', (tester) async {
    await pumpTrail(tester);
    location.emit(fixNorth(0));
    await tester.pump();
    location.emit(fixNorth(50, accuracy: 31));
    await tester.pump();
    expect(host.lines, isEmpty);
  });
}

/// Eine Ortung, die der Test von Hand setzt.
class _ManualLocation extends UserLocationNotifier {
  @override
  UserLocationState build() => const UserLocationState();

  void emit(DevicePosition fix) => state = UserLocationState(
    fix: fix,
    acceptedFixes: state.acceptedFixes + 1,
  );
}

/// Schreibt nur die Linien mit.
class _LineHost implements MapHost {
  final List<MapRouteLine> lines = <MapRouteLine>[];
  final List<String> removed = <String>[];

  @override
  void setRouteLine(MapRouteLine line) => lines.add(line);

  @override
  void removeRouteLine(String lineId) => removed.add(lineId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
