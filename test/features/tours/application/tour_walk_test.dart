import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_tour_walks.dart';
import '../tour_fixtures.dart';

/// Wann der echte Weg geholt wird und was aus ihm folgt (P142).
void main() {
  late FakeTourWalks server;
  late ProviderContainer container;

  setUp(() {
    server = FakeTourWalks();
    container = ProviderContainer(
      overrides: [
        askTourWalkProvider.overrideWithValue(server.ask),
        tourAccountProvider.overrideWith((ref) => ref.watch(_account)),
      ],
    );
  });
  tearDown(() => container.dispose());

  TourPlan planOf(List<int> hundreds, {int minutes = 60}) => TourPlan(
    start: center,
    minutes: minutes,
    stops: <Fact>[for (final int n in hundreds) factAt(n, north: n * 100)],
  );

  final TourPlan plan = planOf(<int>[1, 2, 3, 4]);
  final TourPlan shorter = planOf(<int>[1, 2, 4]);

  TourWalks walks() => container.read(tourWalksProvider.notifier);
  TourWalk? walkOf(TourPlan plan) => container.read(tourWalksProvider).of(plan);

  Future<void> wait(WidgetTester tester, [Duration time = tourWalkPause]) =>
      tester.pump(time);

  testWidgets('eine Anfrage für Start, alle Stopps und Start', (tester) async {
    walks()
      ..begin()
      ..follow(plan);
    expect(server.calls, isEmpty);
    await wait(tester);
    expect(server.calls.single.ring, <MapPosition>[
      plan.start.position,
      for (final Fact stop in plan.stops) tourStopPosition(stop),
      plan.start.position,
    ]);
    expect(walkOf(plan), isNull);
    final MapPosition corner = tourStopPosition(factAt(9, east: 500));
    server.calls.single.answer(<MapPosition>[corner, corner]);
    await tester.pump();
    final TourWalk walk = walkOf(plan)!;
    expect(walk.path, <MapPosition>[
      plan.start.position,
      corner,
      corner,
      plan.start.position,
    ]);
    // 70 m je Minute und 6 Minuten je Stopp, wie im Planer.
    expect(walk.meters, closeTo(1000, 3));
    expect(walk.minutes, closeTo(1000 / 70 + 4 * 6, 0.1));
  });

  testWidgets('schnelle Änderungen ergeben eine Anfrage, die alte bricht ab', (
    tester,
  ) async {
    walks()
      ..begin()
      ..follow(plan);
    await wait(tester, tourWalkPause ~/ 2);
    walks().follow(shorter);
    await wait(tester, tourWalkPause ~/ 2);
    expect(server.calls, isEmpty);
    await wait(tester);
    expect(server.calls, hasLength(1));
    walks().follow(planOf(<int>[1, 2, 3]));
    expect(server.calls.first.isCancelled, isTrue);
    // Eine späte Antwort zählt nicht mehr.
    server.calls.first.answer(server.calls.first.ring);
    await wait(tester);
    expect(server.calls, hasLength(2));
    expect(container.read(tourWalksProvider), isEmpty);
  });

  testWidgets('denselben Ring fragt die App nicht zweimal', (tester) async {
    walks()
      ..begin()
      ..follow(plan);
    await wait(tester);
    // Eine Frage weiter und zurück, während die Antwort noch aussteht.
    walks()
      ..follow(null)
      ..follow(plan);
    await wait(tester);
    server.calls.single.answer(server.calls.single.ring);
    await tester.pump();
    walks().follow(shorter);
    await wait(tester);
    server.calls.last.answer(null);
    await tester.pump();
    expect(server.calls, hasLength(2));
    for (final TourPlan again in <TourPlan>[plan, shorter, plan, shorter]) {
      walks().follow(again);
      await wait(tester);
    }
    expect(server.calls, hasLength(2));
    // Auch beim nächsten Einrichten ist der erste Weg noch da.
    walks()
      ..follow(null)
      ..begin()
      ..follow(plan);
    await wait(tester);
    expect(server.calls, hasLength(2));
    expect(walkOf(plan), isNotNull);
    expect(walkOf(shorter), isNull);
  });

  testWidgets('verlässt jemand die Übersicht sofort, geht nichts hinaus', (
    tester,
  ) async {
    walks()
      ..begin()
      ..follow(plan)
      ..follow(null);
    await wait(tester);
    expect(server.calls, isEmpty);
    walks().follow(plan);
    await wait(tester);
    expect(server.calls, hasLength(1));
  });

  testWidgets('höchstens zehn Anfragen je Einrichten', (tester) async {
    walks().begin();
    for (int n = 5; n < 20; n++) {
      walks().follow(planOf(<int>[1, 2, n]));
      await wait(tester);
    }
    expect(server.calls, hasLength(tourWalkMaxQuestions));
    walks()
      ..begin()
      ..follow(planOf(<int>[1, 2, 30]));
    await wait(tester);
    expect(server.calls, hasLength(tourWalkMaxQuestions + 1));
  });

  testWidgets('geht gerade keine Frage hinaus, bleibt es bei der Schätzung', (
    tester,
  ) async {
    server.isPaused = true;
    walks()
      ..begin()
      ..follow(plan);
    await wait(tester);
    expect(container.read(tourWalksProvider), isEmpty);
  });

  testWidgets('ohne Dienst läuft nicht einmal eine Uhr', (tester) async {
    final ProviderContainer without = ProviderContainer();
    addTearDown(without.dispose);
    without.read(tourWalksProvider.notifier)
      ..begin()
      ..follow(plan);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(without.read(tourWalksProvider), isEmpty);
  });

  testWidgets('ein anderes Konto sieht den Weg nicht', (tester) async {
    walks()
      ..begin()
      ..follow(plan);
    await wait(tester);
    server.calls.single.answer(server.calls.single.ring);
    await tester.pump();
    expect(walkOf(plan), isNotNull);
    container.read(_account.notifier).set('jemand');
    expect(walkOf(plan), isNull);
  });

  test('deutlich länger heißt über 15 Prozent und über zehn Minuten', () {
    // Drei Stopps sind 18 Minuten, der Rest ist Weg.
    TourWalk lasting(double minutes) {
      final double out = (minutes - 18) * 70 / 2;
      return TourWalk(planOf(<int>[1, 2, 3]), <MapPosition>[
        tourStopPosition(factAt(9, north: out * 111320 / 111194.93)),
      ]);
    }

    expect(lasting(50.5).isMuchLongerThan(40), isTrue);
    expect(lasting(49.5).isMuchLongerThan(40), isFalse);
    expect(lasting(137).isMuchLongerThan(120), isFalse);
    expect(lasting(139).isMuchLongerThan(120), isTrue);
  });

  test('ein Weg verrät keine Koordinaten', () {
    expect('${TourWalk(plan, plan.ring)}', isNot(contains('48')));
  });
}

final NotifierProvider<_Account, String?> _account =
    NotifierProvider<_Account, String?>(_Account.new);

class _Account extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? account) => state = account;
}
