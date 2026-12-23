import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_options.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_wish_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/unbroken_words.dart';
import '../tour_fixtures.dart';
import 'tour_harness.dart';

/// Das Planungsblatt (RG5), B1 bis B15.
void main() {
  late TourHarness phone;

  setUpAll(loadAppFonts);
  setUp(() => phone = TourHarness());

  bool isChosen(WidgetTester tester, String label) => tester
      .widget<TourChoice>(find.widgetWithText(TourChoice, label))
      .isChosen;

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
  }

  Future<void> plan(WidgetTester tester) async {
    await scrollTo(tester, find.byKey(TourWishSheet.planKey));
    await tester.tap(find.byKey(TourWishSheet.planKey));
    await tester.pump();
  }

  TourProposed proposal() => phone.state! as TourProposed;

  testWidgets('B1: eigener Standort, 90 Minuten, alle Themen', (tester) async {
    phone.firstFix = phone.fixAt(0, accuracy: 100);
    await phone.pump(tester);
    expect(isChosen(tester, '📍 Mein Standort'), isTrue);
    expect(isChosen(tester, '90'), isTrue);
    expect(find.textContaining('alles'), findsOneWidget);
    expect(find.byType(TourStartOptions), findsNothing);
    await plan(tester);
    expect(proposal().plan.stops, hasLength(7));
  });

  for (final (String what, TourFix? Function(TourHarness) fix) in [
    ('101 m genau', (TourHarness p) => p.fixAt(0, accuracy: 101)),
    ('keine Ortung', (TourHarness p) => null),
  ]) {
    testWidgets('B2: $what wählt nichts vor und fragt nicht', (tester) async {
      phone.firstFix = fix(phone);
      await phone.pump(tester);
      expect(isChosen(tester, '📍 Mein Standort'), isFalse);
      expect(find.byKey(TourStartOptions.searchKey), findsOneWidget);
      expect(find.text('Auf der Karte antippen'), findsOneWidget);
      expect(find.byType(TourSpotTiles), findsOneWidget);
      expect(find.byKey(TourWishSheet.planKey), findsNothing);
      expect(phone.events, isEmpty);
    });
  }

  testWidgets('B2: nach 61 Sekunden gilt der Standort nicht mehr', (
    tester,
  ) async {
    phone.firstFix = phone.fixAt(0);
    await phone.pump(tester);
    expect(isChosen(tester, '📍 Mein Standort'), isTrue);
    phone.now = phone.now.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 61));
    await tester.pump();
    expect(isChosen(tester, '📍 Mein Standort'), isFalse);
    expect(find.byKey(TourStartOptions.searchKey), findsOneWidget);
  });

  testWidgets('B2: ohne Zugriff fragt erst der Tipp', (tester) async {
    phone.access = TourLocationAccess.askable;
    await phone.pump(tester);
    expect(phone.events, isEmpty);
    await tester.tap(find.text('📍 Mein Standort'));
    expect(phone.events, <String>['ask']);
  });

  testWidgets('B3: in dünner Gegend stehen Orte da, die gehen', (tester) async {
    phone
      ..firstFix = phone.fixAt(40000)
      ..facts = () async => referenceFacts(300, 2500, seed: 7);
    await phone.pump(tester);
    await plan(tester);
    expect(phone.state, isNull);
    expect(find.textContaining('zu wenige Geschichten'), findsOneWidget);
    final Finder tiles = find.byType(TourSpotTiles);
    expect(tester.widget<TourSpotTiles>(tiles).spots, hasLength(3));
    await scrollTo(tester, tiles);
    await tester.tap(
      find.descendant(of: tiles, matching: find.byType(InkWell)).first,
    );
    await tester.pump();
    expect(proposal().plan.start.kind, TourStartKind.spot);
  });

  testWidgets('B4: „60 Minuten“ ist ein Tipp weit weg', (tester) async {
    phone
      ..firstFix = phone.fixAt(0)
      ..facts = () async => <Fact>[
        for (int n = 1; n <= 4; n++) factAt(n, north: 330.0 * n),
      ];
    await phone.pump(tester);
    phone.planning.setMinutes(30);
    await tester.pump();
    await plan(tester);
    expect(
      find.text('In 30 Minuten geht hier kein Rundgang. Ab 60 Minuten schon.'),
      findsOneWidget,
    );
    await tester.tap(find.text('60 Minuten'));
    await tester.pump();
    expect(proposal().plan.minutes, 60);
  });

  group('Suche', () {
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(TourStartOptions.searchKey), text);
      await tester.pump(const Duration(milliseconds: 450));
    }

    testWidgets('B6: die Antwort auf die alte Frage zählt nicht', (
      tester,
    ) async {
      await phone.pump(tester);
      await type(tester, 'Klenze');
      await type(tester, 'Klenzestraße');
      phone.search.answers.last.complete(<FoundPlace>[
        TourSearch.place('Klenzestraße'),
      ]);
      await tester.pump();
      phone.search.answers.first.complete(<FoundPlace>[
        TourSearch.place('Klenzepark'),
      ]);
      await tester.pump();
      expect(find.widgetWithText(InkWell, 'Klenzestraße'), findsOneWidget);
      expect(find.text('Klenzepark'), findsNothing);

      await tester.tap(find.widgetWithText(InkWell, 'Klenzestraße'));
      await tester.pump();
      expect(isChosen(tester, '🏁 Klenzestraße'), isTrue);
    });

    testWidgets('B7: zwei Zeichen fragen niemanden, drei schon', (
      tester,
    ) async {
      await phone.pump(tester);
      await type(tester, 'Kl');
      expect(phone.search.asked, isEmpty);
      await type(tester, 'Kle');
      expect(phone.search.asked, hasLength(1));
      phone.search.answers.single.completeError(
        const PlaceSearchFailure(PlaceSearchFailureKind.offline),
      );
      await tester.pump();
      expect(find.text('Erneut versuchen'), findsOneWidget);
      // Die bekannten Orte gehen weiter.
      expect(find.byType(TourSpotTiles), findsOneWidget);
    });

    testWidgets('ohne Suchdienst fehlt das Feld', (tester) async {
      await phone.pump(tester, hasSearch: false);
      expect(find.byKey(TourStartOptions.searchKey), findsNothing);
      expect(find.byType(TourSpotTiles), findsOneWidget);
    });
  });

  testWidgets('B8: Fakten laden, scheitern, kommen doch', (tester) async {
    final Completer<List<Fact>> first = Completer<List<Fact>>();
    Future<List<Fact>> answer = first.future;
    phone
      ..firstFix = phone.fixAt(0)
      ..facts = () => answer;
    await phone.pump(tester);
    expect(find.text('Geschichten werden geladen …'), findsOneWidget);
    expect(find.byKey(TourWishSheet.planKey), findsNothing);

    first.completeError(StateError('kein Netz'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('nicht laden'), findsOneWidget);
    expect(find.textContaining('zu wenige'), findsNothing);

    answer = Future<List<Fact>>.value(referenceFacts(300, 2500, seed: 7));
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(TourWishSheet.planKey), findsOneWidget);
  });

  testWidgets('B9: zweimal getippt ist ein Vorschlag', (tester) async {
    phone.firstFix = phone.fixAt(0);
    await phone.pump(tester);
    final Offset button = tester.getCenter(find.byKey(TourWishSheet.planKey));
    await tester.tapAt(button);
    await tester.tapAt(button);
    await tester.pump();
    expect(phone.state, isA<TourProposed>());
    await tester.tapAt(button);
    await tester.pump();
    expect(phone.state, isA<TourProposed>());
  });

  testWidgets('B10: Zurück behält den alten Startpunkt', (tester) async {
    phone.firstFix = phone.fixAt(0);
    await phone.pump(tester);
    await tester.tap(find.text('🚩 Anderer Ort'));
    await tester.pump();
    expect(find.text('Wo soll es losgehen?'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(isChosen(tester, '📍 Mein Standort'), isTrue);
    await tester.binding.handlePopRoute();
    expect(phone.events, <String>['close']);
  });

  testWidgets('ein Punkt auf der Karte wird der Start', (tester) async {
    phone.picked = (
      start: const TourStart(
        latitude: 48.14,
        longitude: 11.58,
        kind: TourStartKind.mapPoint,
      ),
      name: null,
    );
    await phone.pump(tester);
    await scrollTo(tester, find.text('Auf der Karte antippen'));
    await tester.tap(find.text('Auf der Karte antippen'));
    await tester.pump();
    expect(isChosen(tester, '🏁 Punkt auf der Karte'), isTrue);

    // Abgebrochen bleibt es dabei.
    phone.picked = null;
    phone.planning.openStart();
    await tester.pump();
    await tester.tap(find.text('Auf der Karte antippen'));
    await tester.pump();
    phone.planning.back();
    await tester.pump();
    expect(isChosen(tester, '🏁 Punkt auf der Karte'), isTrue);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('B12: 320 dp, Schrift 3,0, ${language.code}', (tester) async {
      phone.firstFix = phone.fixAt(0);
      await phone.pump(
        tester,
        size: const Size(320, 640),
        textScale: 3,
        language: language,
      );
      expect(tester.takeException(), isNull);
      await plan(tester);
      expect(phone.state, isA<TourProposed>());
      phone.planning.openStart();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('B12: auf 320 dp bricht kein Wort', (tester) async {
    phone.firstFix = phone.fixAt(0);
    await phone.pump(tester, size: const Size(320, 640));
    await tester.tap(find.textContaining('Was passt heute?'));
    await tester.pump();
    expectNoBrokenWords(tester);
  });

  testWidgets('B14: „Neu planen“ steht nur da, wenn es etwas bringt', (
    tester,
  ) async {
    phone.firstFix = phone.fixAt(0);
    await phone.pump(tester);
    await plan(tester);
    phone.planning.back();
    await tester.pump();
    expect(find.text('Neu planen'), findsNothing);
    expect(find.text('Route ansehen'), findsOneWidget);
    phone.planning.remove(proposal().plan.stops.first.id);
    phone.planning.back();
    await tester.pump();
    expect(find.byKey(TourWishSheet.replanKey), findsOneWidget);
  });

  testWidgets('K12: die Frage steht auf dem Blatt', (tester) async {
    phone.firstFix = phone.fixAt(0);
    await phone.pump(tester);
    await plan(tester);
    phone.planning
      ..remove(proposal().plan.stops.first.id)
      ..back();
    await tester.pump();
    await tester.tap(find.widgetWithText(TourChoice, '120'));
    await tester.pump();
    expect(find.textContaining('Neu planen?'), findsOneWidget);
    await tester.tap(find.text('Stopps behalten'));
    await tester.pump();
    expect(isChosen(tester, '90'), isTrue);
    expect(proposal().plan.stops, hasLength(6));
  });

  testWidgets('B15: auf Englisch steht nichts Deutsches da', (tester) async {
    await phone.pump(tester, language: AppLanguage.en);
    expect(find.text('Fancy a tour?'), findsOneWidget);
    final RegExp german = RegExp(
      '[äöüß]|Rundgang|Minuten|Geschicht|Standort|Karte',
    );
    final String all = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((RichText text) => text.text.toPlainText())
        .join('\n');
    // Eigennamen wie „Müller'sches Volksbad“ sind keine Übersetzungslücke.
    final Iterable<String> found = all
        .split('\n')
        .where(german.hasMatch)
        .where(
          (String line) => !phone.container
              .read(tourSpotChoicesProvider)
              .any((TourSpotChoice c) => c.spot.nameIn('en') == line),
        );
    expect(found, isEmpty);
  });

  for (final bool isDark in <bool>[false, true]) {
    testWidgets('lesbar und treffbar, ${isDark ? 'dunkel' : 'hell'}', (
      tester,
    ) async {
      await phone.pump(tester, isDark: isDark, size: const Size(390, 1600));
      await tester.tap(find.textContaining('Was passt heute?'));
      await tester.pump();
      await expectMeetsGuidelines(tester);
      phone.planning.openStart();
      await tester.pump();
      await expectMeetsGuidelines(tester);
    });
  }
}
