import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/quick_start_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_start_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_page.dart';
import '../support/rally_world.dart';
import '../support/setup_phone.dart';

/// Der Schnellstart (T58 bis T60, T84). Die Regeln dahinter prüft
/// `quick_start_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  late RallyGame game;
  late RallyPlayer host;
  late List<TestStation> stations;
  late SetupPhone phone;
  late FakeMap map;
  late List<String> events;

  const RoundPoint centre = RoundPoint(47.07, 15.44);

  setUp(() async {
    game = RallyGame(InMemoryRallyWorld());
    host = await game.account('Lea');
    stations = await game.world.stations(9);
    phone = SetupPhone.of(host)..buildFrom(stations);
    map = FakeMap();
    events = <String>[];
  });

  QuickStartPage page() => QuickStartPage(
    map: map.build,
    attribution: const Text(
      '© OpenStreetMap',
      style: TextStyle(color: Color(0xFF000000)),
    ),
    mapStart: centre,
    nameSuggestion: 'Lea',
    onClose: () => events.add('close'),
    onSignIn: () => events.add('signIn'),
    onAllowLocation: () => events.add('allow'),
    onShowRound: () => events.add('round'),
  );

  Future<ProviderContainer> show(
    WidgetTester tester, [
    PhoneLook look = const PhoneLook(),
  ]) => showRallyPage(tester, phone, page(), look: look);

  testWidgets('die Route steht da, bevor es die Runde gibt', (
    WidgetTester tester,
  ) async {
    await show(tester);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('1,8 km'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
    expect(find.text('Start: hier in der Nähe'), findsOneWidget);
    expect(
      find.text('Die anderen sehen ihn nur auf etwa 100 m genau.'),
      findsOneWidget,
    );
    expect(await host.phone.current(), isNull);
  });

  testWidgets('E-471: die Karte beginnt nie auf dem eigenen Standort', (
    WidgetTester tester,
  ) async {
    const RoundPoint home = RoundPoint(48.137154, 11.576124);
    phone.position = const PositionKnown(home, accuracyMeters: 8);
    final ProviderContainer container = await show(tester);
    await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
    // Bestätigt ohne zu schieben: Der Punkt ist trotzdem nicht der genaue.
    await tapRound(tester, find.byKey(RoundStartPicker.confirmKey));
    expect(phone.wishes.last.start, home.coarse);

    // Auch „In unsere Nähe“ führt nur dorthin.
    await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
    map.moveTo(centre);
    await tapRound(tester, find.byKey(RoundStartPicker.ownKey));
    await tapRound(tester, find.byKey(RoundStartPicker.confirmKey));
    expect(phone.wishes.last.start, home.coarse);

    await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(
      container.read(currentRoundProvider).snapshot!.startPoint,
      home.coarse,
    );
  });

  testWidgets('vom Antippen bis zur offenen Runde', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = await show(tester);
    await tapRound(
      tester,
      find.byKey(QuickStartPage.durationKey(RoundDuration.thirty)),
    );
    await tapRound(tester, find.byKey(QuickStartPage.teamsKey(2)));

    // Ohne Namen: Fehler am Feld, nichts geht raus.
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(find.text('Bitte gib deinen Namen ein.'), findsOneWidget);
    expect(events, isEmpty);

    await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
    expect(find.text('Bitte gib deinen Namen ein.'), findsNothing);
    expect(find.byKey(RoundNameField.suggestionKey), findsNothing);

    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(events, <String>['round']);
    final RoundSnapshot round = container.read(currentRoundProvider).snapshot!;
    expect(round.limit, const Duration(minutes: 30));
    expect(round.teamCount, 2);
    expect(round.me.name, 'Lea');
  });

  group('T58 der Startpunkt', () {
    for (final (String why, RoundPosition position, String text)
        in <(String, RoundPosition, String)>[
          (
            'keiner',
            const PositionMissing(canAsk: true),
            'Kein Standort gefunden. Wählt den Startpunkt auf der Karte.',
          ),
          (
            'verweigert',
            const PositionMissing(canAsk: false),
            'Kein Standort gefunden. Wählt den Startpunkt auf der Karte.',
          ),
          (
            'ungenau',
            const PositionKnown(testStart, accuracyMeters: 400),
            'Euer Standort ist gerade zu ungenau. '
                'Wählt den Startpunkt auf der Karte.',
          ),
          ('sucht', const PositionSearching(), 'Suche euren Standort …'),
        ]) {
      testWidgets('$why: auf der Karte wählen', (WidgetTester tester) async {
        phone.position = position;
        await show(tester);
        expect(find.text(text), findsOneWidget);
        expect(shownText(tester), isNot(contains('Marienplatz')));
        expect(
          find.byKey(QuickStartPage.allowKey),
          position is PositionMissing && position.canAsk
              ? findsOneWidget
              : findsNothing,
        );

        await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
        // Die Karte beginnt in der Stadt, gewählt ist damit noch nichts.
        expect(phone.wishes, isEmpty);
        map.moveTo(const RoundPoint(47.075, 15.45));
        await tapRound(tester, find.byKey(RoundStartPicker.confirmKey));
        expect(phone.wishes.single.start, const RoundPoint(47.075, 15.45));
        expect(find.text('Start: euer Punkt auf der Karte'), findsOneWidget);
      });
    }

    testWidgets('Zurück aus der Karte ändert nichts, danach geht es zurück '
        'zum Standort', (WidgetTester tester) async {
      await show(tester);
      await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Start: hier in der Nähe'), findsOneWidget);

      await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
      map.moveTo(centre);
      await tapRound(tester, find.byKey(RoundStartPicker.confirmKey));
      await tapRound(tester, find.byKey(QuickStartPage.ownStartKey));
      expect(phone.wishes.last.start, testStart);
      expect(find.text('Start: hier in der Nähe'), findsOneWidget);
    });

    testWidgets('ein verlegter Start nennt Ort, Entfernung und Gehzeit', (
      WidgetTester tester,
    ) async {
      phone.planner = AsyncData<RoundRoutePlanner>(
        (RouteWish wish) => RoundRoute(
          cityId: testCity,
          start: centre,
          startName: 'Hofgarten',
          walkMeters: 1230,
          walkTime: const Duration(minutes: 24),
          stations: const <RouteStation>[
            RouteStation(puzzleVersionId: 'a', point: centre),
          ],
          lengthMeters: 900,
          time: const Duration(minutes: 55),
        ),
      );
      await show(tester);
      expect(find.text('Start: Hofgarten, 1,2 km von euch'), findsOneWidget);
      expect(
        find.text('Etwa 24 Minuten zu Fuß, schon in eurer Zeit eingerechnet.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('T59: danach die freundliche Absage', (
    WidgetTester tester,
  ) async {
    phone.buildFrom(stations.take(3).toList());
    await show(tester);
    await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
    await game.world.archiveFactOf(stations.first);
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(events, isEmpty);
    expect(
      find.text(
        'Hier gibt es zu wenige Stationen für 60 Minuten. '
        'Wählt mehr Zeit oder einen anderen Startpunkt.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('T60: ein Gast meldet sich an und findet alles wieder', (
    WidgetTester tester,
  ) async {
    phone.account = null;
    final ProviderContainer container = await show(tester);
    await tapRound(tester, find.byKey(QuickStartPage.teamsKey(2)));
    await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
    expect(
      find.text('Dafür brauchst du ein Konto. Mitspielen geht auch ohne.'),
      findsOneWidget,
    );
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(events, <String>['signIn']);

    phone
      ..account = 'neu'
      ..refresh(container);
    await tester.pumpAndSettle();
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(events, <String>['signIn', 'round']);
    final RoundSnapshot round = container.read(currentRoundProvider).snapshot!;
    expect(round.teamCount, 2);
    expect(round.me.name, 'Lea');
  });

  testWidgets('ohne Netz: Satz, Auswahl bleibt, zweiter Druck legt an', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
    host.fake.isOnline = false;
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(
      find.text('Eine Runde braucht Netz. Es bleibt alles stehen.'),
      findsOneWidget,
    );
    host.fake.isOnline = true;
    await tapRound(tester, find.text('Noch mal versuchen'));
    expect(events, <String>['round']);
  });

  testWidgets('zu viele Runden: die Uhrzeit steht da', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await tapRound(tester, find.byKey(RoundNameField.suggestionKey));
    host.fake.failNext(TooManyAttempts(DateTime(2026, 12, 23, 14, 35).toUtc()));
    await tapRound(tester, find.byKey(QuickStartPage.goKey));
    expect(find.text('Versuch es um 14:35 noch mal.'), findsOneWidget);
  });

  testWidgets('das zweite Handy zeigt die offene Runde statt des Formulars', (
    WidgetTester tester,
  ) async {
    await game.open(host);
    await show(tester);
    expect(find.byKey(QuickStartPage.goKey), findsNothing);
    await tapRound(tester, find.byKey(QuickStartPage.existingKey));
    expect(events, <String>['round']);
  });

  testWidgets('die Fakten fehlen noch oder kommen nicht', (
    WidgetTester tester,
  ) async {
    phone.planner = const AsyncLoading<RoundRoutePlanner>();
    final ProviderContainer container = await show(tester);
    expect(find.text('Stationen werden geladen …'), findsOneWidget);
    phone
      ..planner = AsyncError<RoundRoutePlanner>('weg', StackTrace.empty)
      ..refresh(container);
    await tester.pumpAndSettle();
    expect(
      find.text('Die Stationen laden gerade nicht. Prüft eure Verbindung.'),
      findsOneWidget,
    );
  });

  group('T84 lesbar und bedienbar', () {
    for (final (String name, PhoneLook look) in <(String, PhoneLook)>[
      ('hell', const PhoneLook()),
      ('dunkel', const PhoneLook(isDark: true)),
      ('klein, größte Schrift, dunkel, Englisch', PhoneLook.worst),
      (
        'klein, größte Schrift',
        const PhoneLook(size: Size(320, 640), textScale: 3),
      ),
    ]) {
      testWidgets('Formular, $name', (WidgetTester tester) async {
        await show(tester, look);
        await expectReadable(tester);
      });

      testWidgets('Gast ohne Standort, $name', (WidgetTester tester) async {
        phone
          ..account = null
          ..position = const PositionMissing(canAsk: true);
        await show(tester, look);
        await expectReadable(tester);
      });

      testWidgets('Karte, $name', (WidgetTester tester) async {
        await show(tester, look);
        await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
        await expectReadable(tester);
      });

      testWidgets('schon in einer Runde, $name', (WidgetTester tester) async {
        await game.open(host);
        await show(tester, look);
        await expectReadable(tester);
      });
    }

    testWidgets('auf Englisch steht nichts Deutsches da', (
      WidgetTester tester,
    ) async {
      phone.account = null;
      await show(tester, PhoneLook.worst);
      expect(shownText(tester), isNot(matches(RegExp('[äöüßÄÖÜ]'))));
      expect(find.text('Start: around here'), findsOneWidget);
    });

    testWidgets('auch bei größter Schrift bleibt eine Karte übrig', (
      WidgetTester tester,
    ) async {
      await show(tester, PhoneLook.worst);
      await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
      expect(
        tester.getSize(find.byKey(RoundStartPicker.mapKey)).height,
        greaterThan(200),
      );
      expect(
        tester.getRect(find.byKey(RoundStartPicker.confirmKey)).bottom,
        lessThanOrEqualTo(640),
      );
    });

    testWidgets('der Vorleser schiebt die Karte', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await show(tester);
      await tapRound(tester, find.byKey(QuickStartPage.pickStartKey));
      expect(
        tester.getSemantics(find.byKey(RoundStartPicker.mapKey)),
        isSemantics(label: 'Karte mit dem Startpunkt in der Mitte'),
      );
      handle.dispose();
    });
  });
}
