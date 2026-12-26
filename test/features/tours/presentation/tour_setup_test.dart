import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/widgets/page_column.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_minutes_question.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_overview.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_start_question.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../../../support/unbroken_words.dart';
import '../tour_answers.dart';
import '../tour_fixtures.dart';
import 'tour_harness.dart';

/// Den Rundgang einrichten, wie ihn jemand sieht (P133, Fälle F und G).
void main() {
  late TourHarness phone;

  setUpAll(loadAppFonts);
  setUp(() {
    phone = TourHarness();
    phone.firstFix = phone.fixAt(0);
  });

  const Duration change = Duration(milliseconds: 400);

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(change);
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tap(tester, find.text(text));

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(change);
  }

  bool canGoOn(WidgetTester tester) =>
      tester.widget<PrimaryButton>(find.byType(PrimaryButton).last).onPressed !=
      null;

  Slider slider(WidgetTester tester) =>
      tester.widget(find.byKey(TourMinutesQuestion.sliderKey));

  /// Stellt den Regler, als hätte ihn ein Finger dorthin gezogen.
  Future<void> drag(
    WidgetTester tester,
    int minutes, {
    bool isReleased = true,
  }) async {
    slider(tester).onChanged!(minutes.toDouble());
    if (isReleased) {
      slider(tester).onChangeEnd!(minutes.toDouble());
    }
    await tester.pump();
  }

  Future<void> toMinutes(WidgetTester tester) async {
    await tapText(tester, 'Weiter');
    await tapText(tester, 'Hier, wo ich bin');
  }

  TourProposed proposal() => phone.state! as TourProposed;

  testWidgets('F1: drei Fragen, dann die Übersicht, überall einmal zurück', (
    tester,
  ) async {
    await phone.pump(tester);
    expect(find.text('Worauf hast du Lust?'), findsOneWidget);
    await tapText(tester, 'Mythos');
    await tapText(tester, 'Weiter');
    expect(find.text('Wo geht’s los?'), findsOneWidget);
    await goBack(tester);
    expect(
      tester.getSemantics(find.text('Mythos')),
      isSemantics(isSelected: true, isButton: true),
    );
    await tapText(tester, 'Weiter');
    await tapText(tester, 'Hier, wo ich bin');
    expect(find.text('Wie viel Zeit hast du?'), findsOneWidget);
    await goBack(tester);
    expect(find.text('Wo geht’s los?'), findsOneWidget);
    await tapText(tester, 'Hier, wo ich bin');
    await drag(tester, 90);
    expect(phone.state, isNull, reason: 'gespeichert wird erst mit „Weiter“');
    await tapText(tester, 'Weiter');
    expect(find.text('Dein Rundgang'), findsOneWidget);
    expect(find.text('Mythos'), findsOneWidget);
    expect(find.text('Mein Standort'), findsOneWidget);
    expect(find.text('90 Minuten'), findsOneWidget);
    await goBack(tester);
    expect(find.text('Wie viel Zeit hast du?'), findsOneWidget);
    await tapText(tester, 'Weiter');
    await tap(tester, find.byKey(TourGoAction.goKey));
    expect(phone.state, isA<TourRunning>());
    expect(find.byType(StepSheet), findsNothing);
  });

  testWidgets('P143: Ein Tablet dreht sich mittendrin, die Antworten bleiben', (
    tester,
  ) async {
    await phone.pump(tester, size: const Size(800, 1280));
    await tapText(tester, 'Mythos');
    await toMinutes(tester);
    await drag(tester, 90);
    tester.view.physicalSize = const Size(1280, 800) * 3;
    await tester.pump();
    await tester.pump(change);
    expect(tester.takeException(), isNull);
    expect(find.text('Wie viel Zeit hast du?'), findsOneWidget);
    expect(slider(tester).value, 90);
    await tapText(tester, 'Weiter');
    expect(find.text('Mythos'), findsOneWidget);
    expect(find.text('90 Minuten'), findsOneWidget);
    expect(
      tester.getSize(find.text('Dein Rundgang')).width,
      lessThan(PageColumn.reading),
    );
  });

  testWidgets('bei der ersten Frage schließt die Zurück-Geste', (tester) async {
    await phone.pump(tester);
    await goBack(tester);
    expect(phone.events, <String>['close']);
  });

  group('F6: solange es keine Geschichten gibt', () {
    testWidgets('laden, scheitern, nochmal, da', (tester) async {
      final Completer<List<Fact>> slow = Completer<List<Fact>>();
      phone.facts = () => slow.future;
      await phone.pump(tester);
      expect(find.text('Geschichten werden geladen …'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(canGoOn(tester), isFalse);

      slow.completeError(Exception('kein Netz'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('nicht laden'), findsOneWidget);
      expect(find.textContaining('noch keine'), findsNothing);

      phone.facts = () async => referenceFacts(50, 1000, seed: 7);
      await tapText(tester, 'Nochmal');
      expect(find.text('Mythos'), findsOneWidget);
      expect(canGoOn(tester), isTrue);
    });

    testWidgets('eine Stadt mit zwei Geschichten hat keinen Rundgang', (
      tester,
    ) async {
      phone.facts = () async => <Fact>[factAt(1), factAt(2, north: 100)];
      await phone.pump(tester);
      expect(find.text('Hier gibt es noch keine Rundgänge.'), findsOneWidget);
      expect(canGoOn(tester), isFalse);
      await tapText(tester, 'Woanders');
      expect(phone.events, <String>['cities']);
    });

    testWidgets('alles gesammelt', (tester) async {
      final List<Fact> all = referenceFacts(5, 500, seed: 7);
      phone
        ..facts = (() async => all)
        ..collected = <int>[
          1,
          2,
          3,
          4,
          5,
        ].map(factAt).map((f) => f.id).toList();
      await phone.pump(tester);
      expect(find.text('Hier kennst du schon alles.'), findsOneWidget);
      expect(canGoOn(tester), isFalse);
    });
  });

  testWidgets('F8: zugemacht und wieder auf, die Antworten bleiben', (
    tester,
  ) async {
    await phone.pump(tester);
    await tapText(tester, 'Mythos');
    await toMinutes(tester);
    await drag(tester, 120);
    await tester.tap(find.byIcon(Icons.close));
    expect(phone.events, <String>['close']);
    phone.planning.open();
    await tester.pump();
    await tester.pump(change);
    expect(find.text('Worauf hast du Lust?'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Mythos')),
      isSemantics(isSelected: true),
    );
    await toMinutes(tester);
    expect(slider(tester).value, 120);
  });

  group('G1: Felder', () {
    testWidgets('nur Themen, die es hier gibt, und nirgends eine Anzahl', (
      tester,
    ) async {
      await phone.pump(tester);
      expect(find.text('Geschichte'), findsOneWidget);
      expect(find.text('Mythos'), findsOneWidget);
      expect(find.text('Natur'), findsNothing);
      expect(find.text('Highlights'), findsNothing);
      expect(find.textContaining(RegExp('[0-9]')), findsNothing);
      expect(find.textContaining('Fakt'), findsNothing);
    });

    testWidgets('gewählt trägt einen Haken, nicht nur eine Farbe', (
      tester,
    ) async {
      await phone.pump(tester);
      expect(find.byIcon(Icons.check), findsNothing);
      await tapText(tester, 'Mythos');
      expect(find.byIcon(Icons.check), findsOneWidget);
      await tapText(tester, 'Mythos');
      expect(find.byIcon(Icons.check), findsNothing);
    });

    testWidgets('mit einem bestätigten Ort gibt es Highlights', (tester) async {
      phone
        ..facts = (() async => <Fact>[
          for (int i = 1; i <= 8; i++) factAt(i, north: i * 150),
        ])
        ..highlights = <TourHighlightRecord>[highlightAt(north: 150)];
      await phone.pump(tester);
      // Vorgewählt ist es bei so wenigen nicht (P23).
      expect(
        tester.getSemantics(find.text('Highlights')),
        isSemantics(isSelected: false),
      );
    });

    testWidgets('drei bestätigte Orte in der Nähe sind vorgewählt', (
      tester,
    ) async {
      phone
        ..facts = (() async => <Fact>[
          for (int i = 1; i <= 8; i++) factAt(i, north: i * 150),
        ])
        ..highlights = <int>[
          1,
          2,
          3,
        ].map((int i) => highlightAt(north: i * 150)).toList();
      await phone.pump(tester);
      // Beim allerersten Mal schon gewählt (P23).
      expect(
        tester.getSemantics(find.text('Highlights')),
        isSemantics(isSelected: true),
      );
    });
  });

  group('Start', () {
    testWidgets('ohne Freigabe fragt erst der Tipp', (tester) async {
      phone
        ..firstFix = null
        ..access = TourLocationAccess.askable;
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      expect(phone.events, isEmpty);
      expect(find.text('Hier, wo ich bin'), findsNothing);
      await tapText(tester, 'Standort freigeben');
      expect(phone.events, <String>['ask']);
    });

    testWidgets('ohne Entfernung steht der Ort allein und mittig (E-751)', (
      tester,
    ) async {
      phone.firstFix = null;
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      final Finder icon = findSymbol(AppSymbols.pin).first;
      final StepChoice row = tester.widget<StepChoice>(
        find.ancestor(of: icon, matching: find.byType(StepChoice)),
      );
      expect(row.detail, isNull);
      expect(
        tester.getCenter(find.text(row.title)).dy,
        moreOrLessEquals(tester.getCenter(icon).dy, epsilon: 1),
      );
    });

    testWidgets('kommt die Ortung erst jetzt, wird die Zeile daraus', (
      tester,
    ) async {
      phone.firstFix = null;
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      expect(find.text('Standort wird gesucht …'), findsOneWidget);
      await tester.tap(find.text('Hier, wo ich bin'), warnIfMissed: false);
      await tester.pump(change);
      expect(find.text('Wo geht’s los?'), findsOneWidget);
      await phone.locate(tester, phone.fixAt(0));
      await tapText(tester, 'Hier, wo ich bin');
      expect(find.text('Wie viel Zeit hast du?'), findsOneWidget);
    });

    testWidgets('über 100 m ungenau ist gesperrt und sagt warum', (
      tester,
    ) async {
      phone.firstFix = phone.fixAt(0, accuracy: 101);
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      expect(find.text('Dein Standort ist gerade zu ungenau.'), findsOneWidget);
      await tester.tap(find.text('Hier, wo ich bin'), warnIfMissed: false);
      await tester.pump(change);
      expect(find.text('Wo geht’s los?'), findsOneWidget);
    });

    testWidgets('höchstens vier Zeilen, nahe Orte in Gehminuten', (
      tester,
    ) async {
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      expect(find.byType(StepChoice), findsNWidgets(4));
      expect(find.textContaining('zu Fuß'), findsNWidgets(2));
    });

    testWidgets('G3: Mitten in den Highlights steht oben', (tester) async {
      // Vom Marienplatz fünf Kilometer nach Norden gefahren.
      phone
        ..firstFix = phone.fixAt(5000)
        ..facts = (() async => <Fact>[
          for (int i = 1; i <= 8; i++) factAt(i, north: i * 30),
        ])
        ..highlights = <int>[
          1,
          3,
          6,
        ].map((int i) => highlightAt(north: i * 30)).toList();
      await phone.pump(tester);
      await tapText(tester, 'Highlights');
      await tapText(tester, 'Weiter');
      expect(
        tester.widgetList<StepChoice>(find.byType(StepChoice)).first.detail,
        matches(RegExp(r'^Mitten in den Highlights, [45],\d km von dir$')),
      );
    });
  });

  group('Startpunkte vom Server (D40)', () {
    const TourStartSpot served = TourStartSpot(
      id: 'muc-neu',
      names: <String, String>{'de': 'Neuer Ort', 'en': 'New place'},
      latitude: centerLatitude,
      longitude: centerLongitude,
    );

    testWidgets('sie stehen da, und die Übersicht kennt den Namen auch nach '
        'einem Neustart', (tester) async {
      phone.servedSpots = () async => <TourStartSpot>[served];
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      await tapText(tester, 'Neuer Ort');
      await tapText(tester, 'Weiter');
      expect(find.text('Neuer Ort'), findsOneWidget);
      expect(proposal().plan.start.spotId, 'muc-neu');

      await tester.pumpWidget(const SizedBox.shrink());
      await phone.pump(tester, language: AppLanguage.en);
      expect(find.text('New place'), findsOneWidget);
    });

    testWidgets('antwortet er erst, wenn die Frage offen ist, bleiben ihre '
        'Zeilen stehen', (tester) async {
      final Completer<List<TourStartSpot>> answer =
          Completer<List<TourStartSpot>>();
      phone.servedSpots = () => answer.future;
      await phone.pump(tester);
      await tapText(tester, 'Weiter');
      List<String> rows() => <String>[
        for (final StepChoice row in tester.widgetList<StepChoice>(
          find.byType(StepChoice),
        ))
          row.title,
      ];
      final List<String> before = rows();
      answer.complete(<TourStartSpot>[served]);
      await tester.pump();
      await tester.pump(change);
      expect(rows(), before);

      await goBack(tester);
      await tapText(tester, 'Weiter');
      expect(rows(), contains('Neuer Ort'));
    });
  });

  group('Suche', () {
    Future<void> open(WidgetTester tester, {bool hasSearch = true}) async {
      await phone.pump(tester, hasSearch: hasSearch);
      await tapText(tester, 'Weiter');
      await tapText(tester, 'Woanders');
    }

    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(TourStartSearch.fieldKey), text);
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('bekannte Orte findet sie ohne Netz', (tester) async {
      await open(tester);
      await type(tester, 'marien');
      expect(find.text('Marienplatz'), findsOneWidget);
      await tapText(tester, 'Marienplatz');
      expect(find.text('Wie viel Zeit hast du?'), findsOneWidget);
    });

    testWidgets('eine Adresse wird der Start und behält ihren Namen', (
      tester,
    ) async {
      await open(tester);
      await type(tester, 'Fraunhoferstr');
      phone.search.answers.last.complete(<FoundPlace>[
        TourSearch.place('Fraunhoferstraße 12'),
      ]);
      await tester.pump();
      await tester.pump();
      await tapText(tester, 'Fraunhoferstraße 12');
      await tapText(tester, 'Weiter');
      expect(find.text('Fraunhoferstraße 12'), findsOneWidget);
      expect(proposal().plan.start.kind, TourStartKind.search);
    });

    testWidgets('B6: die Antwort auf die alte Frage zählt nicht', (
      tester,
    ) async {
      await open(tester);
      await type(tester, 'Hans');
      await type(tester, 'Hansapl');
      phone.search.answers.first.complete(<FoundPlace>[
        TourSearch.place('Falsche Straße'),
      ]);
      phone.search.answers.last.complete(<FoundPlace>[
        TourSearch.place('Hansaplatz 1'),
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Falsche Straße'), findsNothing);
      expect(find.text('Hansaplatz 1'), findsOneWidget);
    });

    testWidgets('höchstens sechs Treffer', (tester) async {
      await open(tester);
      await type(tester, 'platz');
      phone.search.answers.last.complete(<FoundPlace>[
        for (int i = 0; i < 9; i++) TourSearch.place('Neuer Platz $i'),
      ]);
      await tester.pump();
      await tester.pump();
      expect(
        find.byType(StepChoice, skipOffstage: false),
        findsNWidgets(TourStartSearch.most),
      );
    });

    testWidgets('ohne Suchdienst fehlt das Feld, der Rest geht', (
      tester,
    ) async {
      await open(tester, hasSearch: false);
      expect(find.byKey(TourStartSearch.fieldKey), findsNothing);
      expect(find.text('Auf der Karte wählen'), findsOneWidget);
    });

    testWidgets('zurück geht es zur Startfrage', (tester) async {
      await open(tester);
      await goBack(tester);
      expect(find.text('Wo geht’s los?'), findsOneWidget);
    });
  });

  group('G5: genau ein Satz', () {
    Future<void> expectSentence(
      WidgetTester tester,
      String sentence, {
      required bool isLocked,
    }) async {
      expect(find.text(sentence), findsOneWidget);
      const List<String> others = <String>[
        'geht hier kein Rundgang',
        'zu wenige Geschichten',
        'am Weg.',
        'gibt deine Auswahl hier nicht her',
        'passen zu',
      ];
      expect(
        others
            .where((String part) => !sentence.contains(part))
            .where(
              (String part) => find.textContaining(part).evaluate().isNotEmpty,
            ),
        isEmpty,
      );
      expect(canGoOn(tester), !isLocked);
    }

    testWidgets('mehr Zeit hilft', (tester) async {
      phone.facts = () async => <Fact>[
        factAt(1, north: 900),
        factAt(2, north: 950),
        factAt(3, north: 1000),
      ];
      await phone.pump(tester);
      await toMinutes(tester);
      await drag(tester, 40);
      final Finder text = find.textContaining('geht hier kein Rundgang');
      expect(
        tester.widget<Text>(text).data,
        matches(
          RegExp(
            r'^In 40 Minuten geht hier kein Rundgang\. Ab \d+ Minuten schon\.$',
          ),
        ),
      );
      final int from = int.parse(
        RegExp(r'Ab (\d+)').firstMatch(tester.widget<Text>(text).data!)![1]!,
      );
      expect(canGoOn(tester), isFalse);
      // Der Satz stimmt auch: Zehn Minuten weniger reichen nicht, so viele
      // schon.
      await drag(tester, from - 10);
      expect(canGoOn(tester), isFalse);
      await drag(tester, from);
      expect(canGoOn(tester), isTrue);
    });

    testWidgets('nichts hilft', (tester) async {
      phone.facts = () async => <Fact>[
        for (int i = 1; i <= 4; i++) factAt(i, north: 9000.0 * i),
      ];
      await phone.pump(tester);
      await toMinutes(tester);
      await drag(tester, 240);
      await expectSentence(
        tester,
        'Hier gibt es noch zu wenige Geschichten. Wähl einen anderen Start.',
        isLocked: true,
      );
    });

    testWidgets('kein Stopp passt zum Thema: nicht „0 von 3“', (tester) async {
      phone.facts = () async => <Fact>[
        for (int i = 1; i <= 3; i++) factAt(i, north: i * 200),
        factAt(4, north: 9000, categoryId: 'myth'),
      ];
      await phone.pump(tester);
      await tapText(tester, 'Mythos');
      await toMinutes(tester);
      await expectSentence(
        tester,
        'Davon liegt hier nichts am Weg, dafür 3 andere Geschichten.',
        isLocked: false,
      );
    });

    testWidgets('mit Highlights aufgefüllt', (tester) async {
      phone
        ..facts = (() async => <Fact>[
          for (int i = 1; i <= 7; i++) factAt(i, north: i * 120),
        ])
        ..highlights = <int>[
          1,
          2,
          3,
        ].map((int i) => highlightAt(north: i * 120)).toList();
      await phone.pump(tester);
      await toMinutes(tester);
      final String sentence = tester
          .widget<Text>(find.textContaining('am Weg.'))
          .data!;
      await expectSentence(tester, sentence, isLocked: false);
      await tapText(tester, 'Weiter');
      final int highlights = proposal().plan.stops
          .where((Fact stop) => stop.id.value <= 3)
          .length;
      expect(
        sentence,
        '$highlights Highlights und '
        '${proposal().plan.stops.length - highlights} andere Geschichten am '
        'Weg.',
      );
    });

    testWidgets('die Zeit wird nicht voll', (tester) async {
      phone.facts = () async => <Fact>[
        for (int i = 1; i <= 4; i++) factAt(i, north: i * 100),
      ];
      await phone.pump(tester);
      await toMinutes(tester);
      await drag(tester, 90);
      // Vier Stopps auf 800 m Weg: mehr gibt es hier nicht zu gehen.
      await expectSentence(
        tester,
        'Mehr als 39 Minuten gibt deine Auswahl hier nicht her.',
        isLocked: false,
      );
    });

    testWidgets('alles passt, dann steht nichts da', (tester) async {
      await phone.pump(tester);
      await toMinutes(tester);
      await expectSentence(tester, '', isLocked: false);
    });
  });

  testWidgets('beim Ziehen folgen Zahl und Route, das Blatt steht still', (
    tester,
  ) async {
    await phone.pump(tester);
    await toMinutes(tester);
    final double height = tester
        .getSize(find.byKey(StepSheet.surfaceKey))
        .height;
    final Set<String> stops = <String>{};
    for (int minutes = 60; minutes <= 240; minutes += 10) {
      await drag(tester, minutes, isReleased: false);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('$minutes'), findsOneWidget);
      stops.add(
        tester.widget<Text>(find.textContaining(' Stopps').first).data!,
      );
      expect(tester.getSize(find.byKey(StepSheet.surfaceKey)).height, height);
    }
    expect(stops.length, greaterThan(4));
    slider(tester).onChangeEnd!(240);
    await tester.pump();
  });

  testWidgets('F4: der Regler sagt Minuten, Stopps und Kilometer, sonst '
      'niemand', (tester) async {
    await phone.pump(tester);
    await toMinutes(tester);
    expect(
      find.semantics.byValue(RegExp(r'^60 Minuten, \d+ Stopps, [\d,]+ km$')),
      findsOneWidget,
    );
    expect(
      find.semantics.byPredicate(
        (SemanticsNode other) => other.label.contains('Stopps'),
      ),
      findsNothing,
    );
  });

  testWidgets('den Regler nur angetippt: gestrichene Stopps bleiben weg', (
    tester,
  ) async {
    await phone.pump(tester);
    phone.planning.answerAll();
    phone.planning
      ..remove(proposal().plan.stops.first.id)
      ..edit(TourStep.minutes);
    await tester.pump();
    await tester.pump(change);
    final TourPlan before = proposal().plan;
    final Slider slider = tester.widget<Slider>(
      find.byKey(TourMinutesQuestion.sliderKey),
    );
    slider.onChangeEnd!(slider.value);
    await tester.pump();
    await tapText(tester, 'Fertig');
    expect(find.textContaining('Neu planen?'), findsNothing);
    expect(proposal().plan, same(before));
  });

  testWidgets('die Stopps nennen Menschen wie das Themenfeld', (tester) async {
    phone.facts = () async => <Fact>[
      for (int i = 1; i <= 4; i++)
        factAt(i, north: i * 200, categoryId: i == 1 ? 'pers' : 'hist'),
    ];
    await phone.pump(tester);
    phone.planning
      ..answerAll()
      ..edit(TourStep.stops);
    await tester.pump();
    await tester.pump(change);
    expect(find.textContaining('Menschen · '), findsOneWidget);
    expect(find.textContaining('Persönlichkeit'), findsNothing);
  });

  group('Übersicht', () {
    Future<void> toOverview(WidgetTester tester) async {
      phone.planning.answerAll();
      await tester.pump();
      await tester.pump(change);
    }

    testWidgets('G9: die drei Hinweise sind ohne Rollen zu sehen', (
      tester,
    ) async {
      for (final Size size in const <Size>[Size(390, 844), Size(375, 640)]) {
        await phone.pump(tester, size: size);
        await toOverview(tester);
        for (final String part in <String>[
          'Die Route ist ein Vorschlag',
          'aus der Luftlinie geschätzt',
          'Lass die App beim Gehen offen',
        ]) {
          expect(find.textContaining(part), findsOneWidget);
        }
        if (size.height > 700) {
          expect(
            tester.getBottomLeft(find.textContaining('Lass die App')).dy,
            lessThanOrEqualTo(
              tester.getTopLeft(find.byKey(TourGoAction.goKey)).dy,
            ),
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('G8: jede Zeile führt hin, „Zurück“ und „Fertig“ wieder her', (
      tester,
    ) async {
      await phone.pump(tester);
      await toOverview(tester);
      for (final (String row, String title, bool hasDone)
          in const <(String, String, bool)>[
            ('Themen', 'Worauf hast du Lust?', true),
            ('Start', 'Wo geht’s los?', false),
            ('Zeit', 'Wie viel Zeit hast du?', true),
            ('Stopps', 'Stopps', true),
          ]) {
        await tapText(tester, row);
        expect(find.text(title), findsOneWidget);
        expect(find.text('Dein Rundgang'), findsNothing);
        await goBack(tester);
        expect(find.text('Dein Rundgang'), findsOneWidget);
        await tapText(tester, row);
        await tapText(tester, hasDone ? 'Fertig' : 'Hier, wo ich bin');
        expect(find.text('Dein Rundgang'), findsOneWidget);
      }
    });

    testWidgets('G10: bei drei Stopps ist jedes ✕ gesperrt und ein Satz sagt '
        'warum', (tester) async {
      phone.facts = () async => <Fact>[
        for (int i = 1; i <= 4; i++) factAt(i, north: i * 200),
      ];
      await phone.pump(tester);
      await toOverview(tester);
      await tapText(tester, 'Stopps');
      expect(find.text('Drei Stopps bleiben mindestens.'), findsNothing);
      await tap(tester, find.byTooltip('Stopp 1 entfernen'));
      expect(proposal().plan.stops, hasLength(3));
      expect(find.text('Drei Stopps bleiben mindestens.'), findsOneWidget);
      await tester.tap(find.byTooltip('Stopp 1 entfernen'));
      await tester.pump();
      expect(proposal().plan.stops, hasLength(3));
    });

    testWidgets('K12: geänderte Stopps gehen nur auf ein Ja verloren', (
      tester,
    ) async {
      await phone.pump(tester);
      await toOverview(tester);
      phone.planning.remove(proposal().plan.stops.first.id);
      await tester.pump();
      final List<Fact> kept = proposal().plan.stops;
      Future<void> askFor(int minutes) async {
        await tapText(tester, 'Zeit');
        await drag(tester, minutes);
        await tapText(tester, 'Fertig');
      }

      await askFor(120);
      expect(find.textContaining('Neu planen?'), findsOneWidget);
      await tapText(tester, 'Stopps behalten');
      expect(find.text('Dein Rundgang'), findsOneWidget);
      expect(proposal().plan.stops, kept);
      expect(proposal().plan.minutes, 60);

      await askFor(120);
      await tapText(tester, 'Neu planen');
      expect(proposal().plan.minutes, 120);
      expect(find.text('120 Minuten'), findsOneWidget);
    });
  });

  group('Aussehen', () {
    /// Jeder Schritt einmal, [look] sieht ihn sich an.
    Future<void> eachStep(
      WidgetTester tester,
      Future<void> Function(String step) look,
    ) async {
      Future<void> show(String step, void Function() go) async {
        go();
        await tester.pump();
        await tester.pump(change);
        await look(step);
      }

      await show('Lust', () => phone.planning.toggleTopic(FactTopic.myth));
      await show('Start', phone.planning.next);
      await show('Suche', phone.planning.openSearch);
      await show('Nadel', phone.planning.openPin);
      await show('Zeit', () {
        phone.planning
          ..back()
          ..back()
          ..chooseOwn();
      });
      await show('Übersicht', phone.planning.next);
      await show('Stopps', () => phone.planning.edit(TourStep.stops));
    }

    for (final bool isDark in <bool>[false, true]) {
      testWidgets('lesbar und treffbar, ${isDark ? 'dunkel' : 'hell'}', (
        tester,
      ) async {
        phone.highlights = <int>[
          1,
          2,
          3,
        ].map((int i) => highlightAt(north: i * 150)).toList();
        await phone.pump(tester, isDark: isDark);
        await eachStep(tester, (_) => expectMeetsGuidelines(tester));
      });
    }

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('F3: 320 dp, Schrift 3,0, ${language.code}', (tester) async {
        await phone.pump(
          tester,
          language: language,
          size: const Size(320, 568),
          textScale: 3,
        );
        await eachStep(tester, (String step) async {
          expect(tester.takeException(), isNull, reason: step);
          expectNoBrokenWords(tester);
        });
      });
    }

    testWidgets('Schrift 3,0: der Hinweis im Suchfeld passt hinein', (
      tester,
    ) async {
      await phone.pump(tester, size: const Size(320, 568), textScale: 3);
      phone.planning
        ..next()
        ..openSearch();
      await tester.pump();
      await tester.pump(change);
      final Rect field = tester.getRect(find.byKey(TourStartSearch.fieldKey));
      final Rect hint = tester.getRect(
        find.text('Platz, Sehenswürdigkeit oder Adresse'),
      );
      expect(field.bottom - hint.bottom, greaterThanOrEqualTo(8));
      expect(hint.top - field.top, greaterThanOrEqualTo(8));
    });

    testWidgets('auf Englisch steht nichts Deutsches da', (tester) async {
      await phone.pump(tester, language: AppLanguage.en);
      await eachStep(tester, (String step) async {
        for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
          expect(
            text.data ?? '',
            isNot(
              matches(
                RegExp(
                  'Stopp|Rundgang|Weiter|Karte|Geschichte|Minuten|'
                  'Fertig|Standort| und | von ',
                ),
              ),
            ),
            reason: step,
          );
        }
      });
    });

    testWidgets('F5: weniger Bewegung, dann steht alles sofort', (
      tester,
    ) async {
      await phone.pump(tester, stillness: true);
      phone.planning.next();
      await tester.pump();
      expect(find.text('Wo geht’s los?'), findsOneWidget);
      // Noch ein Bild, dann kennt die Karte die Höhe des Blatts.
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('beim Losgehen blitzt die erste Frage nicht noch einmal auf', (
    tester,
  ) async {
    await phone.pump(tester);
    phone.planning.answerAll();
    await tester.pump();
    await tester.pump(change);
    await tester.tap(find.byKey(TourGoAction.goKey));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('Worauf hast du Lust?'), findsNothing);
    }
    expect(find.byType(StepSheet), findsNothing);
  });

  testWidgets('ohne Stadt gibt es keinen Rundgang', (tester) async {
    phone.city = null;
    await phone.pump(tester);
    expect(find.text('Hier gibt es noch keine Rundgänge.'), findsOneWidget);
  });

  testWidgets('kommen beim Planen neue Geschichten, bleibt die Wahl', (
    tester,
  ) async {
    await phone.pump(tester);
    await tapText(tester, 'Mythos');
    phone.facts = () async => referenceFacts(400, 2500, seed: 11);
    phone.container.invalidate(allFactsProvider);
    await tester.pump();
    await tester.pump();
    expect(
      tester.getSemantics(find.text('Mythos')),
      isSemantics(isSelected: true),
    );
  });
}
