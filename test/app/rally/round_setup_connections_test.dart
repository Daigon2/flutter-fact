import 'package:fact_app/app/rally/round_setup_connections.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/city_facts.dart';
import '../../support/fake_location.dart';

/// Die Seiten vor der Runde an der echten Ortung und den echten Fakten (T58).
void main() {
  late FakeLocationPermissionService permissions;
  late StreamingFakeLocationService gps;

  setUp(() {
    permissions = FakeLocationPermissionService();
    gps = StreamingFakeLocationService();
  });

  late WidgetRef page;

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          locationPermissionServiceProvider.overrideWithValue(permissions),
          locationServiceProvider.overrideWithValue(gps),
          allFactsProvider.overrideWith(
            (_) async => grid(reach: 2, spacing: 180),
          ),
          ...roundSetupConnections,
        ],
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, _) {
            page = ref
              ..watch(roundPositionProvider)
              ..watch(roundRoutePlannerProvider);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  RoundPosition position() => page.read(roundPositionProvider);

  void measure(double accuracy) => gps.emit(
    DevicePosition(
      latitude: home.latitude,
      longitude: home.longitude,
      accuracyInMeters: accuracy,
      measuredAtUtc: DateTime.utc(2026, 12, 23),
    ),
  );

  testWidgets('freigegeben: erst suchen, dann der Punkt', (
    WidgetTester tester,
  ) async {
    await open(tester);
    expect(position(), isA<PositionSearching>());
    measure(12);
    await tester.pump();
    expect(
      position(),
      isA<PositionKnown>()
          .having((PositionKnown it) => it.point, 'Punkt', home)
          .having((PositionKnown it) => it.isGoodEnough, 'taugt', isTrue),
    );
  });

  testWidgets('nie gefragt: die Seite darf fragen, auch nach „Später“', (
    WidgetTester tester,
  ) async {
    permissions.access = DeviceLocationAccess.askable;
    await open(tester);
    expect(
      position(),
      isA<PositionMissing>().having(
        (PositionMissing it) => it.canAsk,
        'darf fragen',
        isTrue,
      ),
    );
    askForRoundLocation(page);
    await tester.pump();
    await tester.pump();
    expect(permissions.requests, 1);
    expect(position(), isA<PositionSearching>());
  });

  for (final DeviceLocationAccess access in <DeviceLocationAccess>[
    DeviceLocationAccess.denied,
    DeviceLocationAccess.serviceOff,
  ]) {
    testWidgets('$access: kein Standort und keine Frage', (
      WidgetTester tester,
    ) async {
      permissions.access = access;
      await open(tester);
      expect(
        position(),
        isA<PositionMissing>().having(
          (PositionMissing it) => it.canAsk,
          'darf fragen',
          isFalse,
        ),
      );
    });
  }

  testWidgets('die Route kommt aus den Fakten der App', (
    WidgetTester tester,
  ) async {
    await open(tester);
    final RoundRoute? route = page
        .read(roundRoutePlannerProvider)
        .requireValue(
          const RouteWish(
            start: home,
            duration: RoundDuration.thirty,
            teamCount: 1,
          ),
        );
    expect(route!.stations, hasLength(3));
  });

  testWidgets('ohne Anmeldung kein Konto', (WidgetTester tester) async {
    await open(tester);
    expect(page.read(roundAccountProvider), isNull);
  });
}
