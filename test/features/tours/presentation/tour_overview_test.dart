import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_overview.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../../../support/unbroken_words.dart';
import '../fake_tour_walks.dart';
import '../tour_answers.dart';
import '../tour_fixtures.dart';
import 'tour_harness.dart';

const String _longHook =
    'Über diesem Hof hing ein Brett, auf dem jeden Abend ein Name stand, und '
    'wer ihn las, musste schweigen, bis die Glocke zweimal schlug und der '
    'Müller seine Tür verriegelte, denn im Winter davor hatte niemand '
    'geschwiegen, und davon erzählt man sich bis heute eine Geschichte, die '
    'kaum jemand ganz kennt.';

/// Übersicht und Stopps: „Losgehen“ mit seinen Regeln und was in den Zeilen
/// steht. Die Fälle K2 bis K10 aus `docs/rebuild/nv1-rundgang-faelle.md`.
void main() {
  late TourHarness phone;

  setUpAll(loadAppFonts);
  setUp(() {
    phone = TourHarness();
    phone.firstFix = phone.fixAt(0);
  });

  const Duration change = Duration(milliseconds: 400);
  final Finder go = find.byKey(TourGoAction.goKey);

  TourProposed proposal() => phone.state! as TourProposed;

  Future<void> overview(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
  }) async {
    await phone.pump(tester, language: language, size: size);
    phone.planning.answerAll();
    await tester.pump();
    await tester.pump(change);
  }

  Future<void> openStops(WidgetTester tester) async {
    phone.planning.edit(TourStep.stops);
    await tester.pump();
    await tester.pump(change);
  }

  Fact story(int id, double north, {String? hook, String? english}) {
    final Fact fact = factAt(id, north: north);
    return Fact(
      id: fact.id,
      content: FactText(title: 'Geheim $id', hook: hook),
      translations: <String, FactText>{
        if (english != null) 'en': FactText(title: 'Secret', hook: english),
      },
      coordinates: fact.coordinates,
      categoryId: 'hist',
      isApproved: true,
    );
  }

  group('Stopps', () {
    testWidgets('K2: Anreißer oder Kategorie, nie der Titel', (tester) async {
      phone.facts = () async => <Fact>[
        story(1, 200, hook: _longHook),
        story(2, 420),
        story(3, 640, hook: 'Nur auf Deutsch', english: 'A bell nobody rang'),
        story(4, 860, hook: 'Auch nur auf Deutsch'),
      ];
      for (final AppLanguage language in AppLanguage.values) {
        await overview(tester, language: language);
        await openStops(tester);
        expect(find.textContaining('Geheim'), findsNothing);
        expect(find.textContaining('Secret'), findsNothing);
        expect(
          find.textContaining('auf Deutsch', skipOffstage: false),
          language == AppLanguage.de ? findsNWidgets(2) : findsNothing,
        );
        final Finder long = find.textContaining(
          'Über diesem Hof',
          skipOffstage: false,
        );
        if (language == AppLanguage.de) {
          expect(tester.widget<Text>(long).maxLines, 2);
        } else {
          expect(long, findsNothing);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('J311: jeder Stopp trägt das Zeichen seiner Kategorie', (
      tester,
    ) async {
      phone.facts = () async => <Fact>[
        for (final (int i, FactCategory category)
            in FactCategory.values.take(4).indexed)
          Fact(
            id: FactId(i + 1),
            content: const FactText(title: 'Geheim'),
            coordinates: factAt(i + 1, north: (i + 1) * 200).coordinates,
            categoryId: category.id,
            isApproved: true,
          ),
      ];
      await overview(tester, size: const Size(390, 1600));
      await openStops(tester);
      expect(proposal().plan.stops, hasLength(4));
      for (final FactCategory category in FactCategory.values.take(4)) {
        expect(findSymbol(category.symbol), findsOneWidget);
      }
    });

    testWidgets('ein Highlight ist so benannt, sonst niemand', (tester) async {
      phone
        ..facts = (() async => <Fact>[
          for (int i = 1; i <= 4; i++) factAt(i, north: i * 200),
        ])
        ..highlights = <int>[
          1,
          2,
          3,
        ].map((int i) => highlightAt(north: i * 200)).toList();
      await overview(tester);
      await openStops(tester);
      expect(proposal().plan.stops, hasLength(4));
      expect(find.text('Highlight', skipOffstage: false), findsNWidgets(3));
    });

    testWidgets('K8: jede Zeile sagt Nummer, Kategorie und Entfernung', (
      tester,
    ) async {
      await overview(tester, size: const Size(390, 1600));
      await openStops(tester);
      expect(
        find.semantics.byLabel(RegExp(r'^Stopp 2: .+, .+ m$')),
        findsOneWidget,
      );
      expect(find.byTooltip('Stopp 2 entfernen'), findsOneWidget);
    });
  });

  group('K4: wie weit der Start weg ist', () {
    Future<void> standAt(WidgetTester tester, double meters) async {
      await overview(tester);
      await phone.locate(tester, phone.fixAt(meters));
    }

    // Die Testfakten rechnen mit 111.320 m je Grad, die App mit 111.195.
    double measured(double meters) => meters * 111320 / 111194.93;

    testWidgets('799 m: nichts dazu', (tester) async {
      await standAt(tester, measured(799));
      expect(find.textContaining('Zum Startpunkt sind es'), findsNothing);
      expect(go, findsOneWidget);
    });

    testWidgets('801 m: die Entfernung steht da', (tester) async {
      await standAt(tester, measured(801.5));
      expect(find.textContaining('Zum Startpunkt sind es'), findsOneWidget);
      expect(go, findsOneWidget);
    });

    testWidgets('knapp unter 10 km geht es los', (tester) async {
      await standAt(tester, measured(9999));
      expect(go, findsOneWidget);
    });

    testWidgets('über 10 km nur neu planen', (tester) async {
      await standAt(tester, measured(10002));
      expect(go, findsNothing);
      await tester.tap(find.text('Hier neu planen'));
      await tester.pump();
      await tester.pump(change);
      // Dort liegt nichts, das sagt die Zeitfrage.
      expect(find.text('Wie viel Zeit hast du?'), findsOneWidget);
      expect(find.textContaining('zu wenige Geschichten'), findsOneWidget);
    });
  });

  group('K5: die Ortung', () {
    testWidgets('fehlt sie, steht der Grund da', (tester) async {
      await overview(tester);
      await phone.locate(tester, null);
      expect(go, findsNothing);
      expect(
        find.textContaining('brauchen wir deinen Standort'),
        findsOneWidget,
      );
      expect(find.textContaining('wird gesucht'), findsOneWidget);
    });

    testWidgets('sie gilt 60 Sekunden', (tester) async {
      await overview(tester);
      phone.now = phone.now.add(const Duration(seconds: 60));
      await tester.pump(const Duration(seconds: 59));
      expect(go, findsOneWidget);
      phone.now = phone.now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(go, findsNothing);
    });

    testWidgets('ohne Zugriff führt ein Knopf dorthin', (tester) async {
      phone
        ..access = TourLocationAccess.off
        ..firstFix = null;
      await phone.pump(tester);
      phone.planning
        ..next()
        ..choose(center)
        ..next();
      await tester.pump();
      await tester.pump(change);
      await tester.tap(find.text('Einstellungen öffnen'));
      expect(phone.events, <String>['ask']);
    });
  });

  testWidgets('K6: ein archivierter Stopp fällt heraus, und das Blatt sagt '
      'es', (tester) async {
    final List<Fact> all = referenceFacts(300, 2500, seed: 7);
    phone.facts = () async => all;
    await overview(tester);
    final int before = proposal().plan.stops.length;
    final FactId gone = proposal().plan.stops[2].id;
    phone.facts = () async => <Fact>[
      for (final Fact fact in all)
        if (fact.id != gone) fact,
    ];
    phone.container.invalidate(allFactsProvider);
    await tester.pump();
    await tester.pump();
    expect(proposal().plan.stops, hasLength(before - 1));
    expect(find.textContaining('Nicht mehr alle Geschichten'), findsOneWidget);
  });

  testWidgets('K10: zweimal schnell getippt ergibt einen Rundgang', (
    tester,
  ) async {
    await overview(tester);
    final Offset at = tester.getCenter(go);
    await tester.tapAt(at);
    await tester.tapAt(at);
    await tester.pump();
    expect(phone.state, isA<TourRunning>());
  });

  testWidgets('K10: der zweite Tipp auf „Weiter“ geht nicht gleich los', (
    tester,
  ) async {
    await phone.pump(tester);
    phone.planning
      ..next()
      ..chooseOwn();
    await tester.pump();
    await tester.pump(change);
    final Offset at = tester.getCenter(find.text('Weiter'));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(at);
    await tester.pump(change);
    expect(phone.state, isA<TourProposed>());
  });

  testWidgets('K10: ist alles gesammelt, steht eine neue Route da', (
    tester,
  ) async {
    await overview(tester);
    final Set<FactId> before = <FactId>{
      for (final Fact stop in proposal().plan.stops) stop.id,
    };
    phone.collect(before);
    await tester.pump();
    await tester.tap(go);
    await tester.pump();
    expect(
      proposal().plan.stops.map((Fact stop) => stop.id).toSet(),
      isNot(containsAll(before)),
    );
    expect(find.textContaining('Alle Stopps kanntest du'), findsOneWidget);
  });

  testWidgets('wird die Route kürzer als gewünscht, steht beides da', (
    tester,
  ) async {
    phone.facts = () async => <Fact>[
      for (int i = 1; i <= 4; i++) factAt(i, north: i * 100),
    ];
    await overview(tester);
    expect(find.text('39 von 60 Minuten'), findsOneWidget);
  });

  group('der echte Weg (P142)', () {
    late FakeTourWalks server;
    final Finder estimated = find.text(
      'Die Meter sind aus der Luftlinie geschätzt.',
    );
    final Finder real = find.text(
      'Strecke und Zeit gelten für den echten Fußweg.',
    );
    final Finder longer = find.textContaining('länger, als du wolltest');

    setUp(() {
      phone
        ..walks = server = FakeTourWalks()
        ..facts = (() async => <Fact>[
          for (int i = 1; i <= 4; i++) factAt(i, north: i * 200),
        ]);
    });

    /// Ein Weg, der [meters] lang ist: geradeaus und zurück.
    Future<void> answer(WidgetTester tester, double meters) async {
      await tester.pump(tourWalkPause);
      server.calls.last.answer(<MapPosition>[
        phone.fixAt(meters / 2 * 111320 / 111194.93).position,
      ]);
      await tester.pump();
      await tester.pump(change);
    }

    testWidgets('erst die Schätzung, dann Strecke und Zeit vom Weg', (
      tester,
    ) async {
      await overview(tester);
      expect(proposal().plan.stops, hasLength(4));
      // 1,6 Kilometer Luftlinie mal 1,35.
      expect(find.text('4 · 2,2 km'), findsOneWidget);
      expect(find.text('60 Minuten'), findsOneWidget);
      expect(estimated, findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(go, findsOneWidget);

      await answer(tester, 2730);
      expect(find.text('4 · 2,7 km'), findsOneWidget);
      // 2.730 m sind 39 Minuten, vier Stopps 24.
      expect(find.text('63 Minuten'), findsOneWidget);
      expect(estimated, findsNothing);
      expect(real, findsOneWidget);
      expect(longer, findsNothing);
      // Wer nicht sieht, was sich ändert, hört es, ohne unterbrochen zu
      // werden.
      expect(
        tester.getSemantics(real),
        isSemantics(isLiveRegion: true, label: tester.widget<Text>(real).data),
      );
    });

    testWidgets('dauert er deutlich länger, sagt das Blatt es und streicht '
        'nichts', (tester) async {
      await overview(tester);
      await answer(tester, 3920);
      expect(find.text('80 Minuten'), findsOneWidget);
      expect(longer, findsOneWidget);
      expect(find.textContaining('20 Minuten länger'), findsOneWidget);
      expect(real, findsNothing);
      expect(proposal().plan.stops, hasLength(4));
      expect(go, findsOneWidget);
    });

    testWidgets('ist er viel kürzer, steht beides da', (tester) async {
      await overview(tester);
      await answer(tester, 1120);
      expect(find.text('40 von 60 Minuten'), findsOneWidget);
    });

    testWidgets('kommt keiner, bleibt alles, wie es war', (tester) async {
      await overview(tester);
      await tester.pump(tourWalkPause);
      server.calls.single.answer(null);
      await tester.pump(change);
      expect(find.text('4 · 2,2 km'), findsOneWidget);
      expect(estimated, findsOneWidget);
    });

    testWidgets('ein Stopp weniger ist ein neuer Weg, beim Regler gilt die '
        'Schätzung', (tester) async {
      await overview(tester);
      await answer(tester, 2730);
      await openStops(tester);
      phone.planning.remove(const FactId(3));
      await tester.pump();
      await tester.pump(tourWalkPause);
      expect(server.calls, hasLength(2));
      phone.planning.next();
      await tester.pump(change);
      expect(estimated, findsOneWidget);
      server.calls.last.answer(<MapPosition>[phone.fixAt(1500).position]);
      await tester.pump(change);
      expect(real, findsOneWidget);
      expect(find.text('3 · 3,0 km'), findsOneWidget);

      phone.planning.edit(TourStep.minutes);
      await tester.pump(change);
      expect(find.textContaining('2,2 km'), findsOneWidget);
      phone.planning.setMinutes(90);
      await tester.pump(const Duration(seconds: 1));
      expect(server.calls, hasLength(2));
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('der lange Satz passt bei Schrift 3,0, ${language.code}', (
        tester,
      ) async {
        await phone.pump(
          tester,
          language: language,
          size: const Size(320, 568),
          textScale: 3,
        );
        phone.planning.answerAll();
        await tester.pump(change);
        await answer(tester, 3920);
        expect(
          find.textContaining('20 ', skipOffstage: false),
          findsAtLeast(1),
        );
        expect(tester.takeException(), isNull);
        expectNoBrokenWords(tester);
      });
    }
  });
}
