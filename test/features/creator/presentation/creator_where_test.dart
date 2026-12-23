import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/application/place_search_providers.dart';
import 'package:fact_app/features/creator/domain/place_search.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/creator_place_text.dart';
import 'package:fact_app/features/creator/presentation/notifiers/creator_position_provider.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_finish.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_name.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_search.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_where.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_write.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/map/domain/map_credit_button.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import 'creator_harness.dart';

/// „Wo ist es passiert?“: suchen, schieben, tippen (P99, P107).
void main() {
  setUpAll(loadAppFonts);

  late CreatorHarness phone;
  setUp(() => phone = CreatorHarness());

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(CreatorSearch.fieldKey), text);
    await tester.pump(placeSearchDebounce);
    await tester.pumpAndSettle();
  }

  testWidgets('P109: unter dem Feld steht der Dienst, der wirklich sucht', (
    tester,
  ) async {
    phone.searchCredit = 'creator.where.creditOrs';
    await phone.pump(tester);
    await type(tester, 'Kloster Andechs');
    expect(find.textContaining('© openrouteservice by HeiGIT'), findsOneWidget);
    expect(find.textContaining('komoot'), findsNothing);
  });

  testWidgets('Adresse tippen, Vorschlag wählen: die Karte steht dort, und der '
      'Ort heißt wie der Treffer', (tester) async {
    await phone.pump(tester);
    await type(tester, 'Kloster Andechs');
    expect(find.text('Bergstraße 2, 82346 Andechs'), findsOneWidget);
    expect(find.textContaining('Photon von komoot'), findsOneWidget);
    // Nur Text, Sprache und die grobe Gegend der Karte gehen hinaus.
    final PlaceQuery sent = phone.search.asked.single;
    expect(sent.text, 'Kloster Andechs');
    expect(sent.near, (latitude: 41.9, longitude: 12.5));

    await tester.tap(find.text('Bergstraße 2, 82346 Andechs'));
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 47.97444);
    expect(phone.picker.view.zoom, creatorZoomFor(FoundPlaceKind.spot));
    // Aus Rom bis Andechs springt sie, statt über Land zu fahren.
    expect(phone.rides.last, isFalse);
    expect(find.text('Kloster Andechs'), findsOneWidget);
    expect(find.text('Bergstraße 2, 82346 Andechs'), findsNothing);

    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(
      phone.storedPlace,
      const StoryPlace(
        latitude: 47.97444,
        longitude: 11.18313,
        name: 'Kloster Andechs',
      ),
    );
    expect(find.byKey(CreatorWrite.bodyKey), findsOneWidget);
  });

  testWidgets('die Suchtaste der Tastatur nimmt den ersten Vorschlag', (
    tester,
  ) async {
    await phone.pump(tester);
    await type(tester, 'Kloster');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 47.97444);
  });

  testWidgets('eine Stadt ist noch kein Ort: der Knopf führt heran', (
    tester,
  ) async {
    await phone.pump(tester);
    await type(tester, 'Andechs');
    await tester.tap(find.text('Landkreis Starnberg, Deutschland'));
    await tester.pumpAndSettle();
    expect(find.text('Diesen Ort nehmen'), findsNothing);
    expect(phone.storedPlace, isNull);
    await tester.tap(find.text('Näher heran'));
    await tester.pumpAndSettle();
    expect(find.text('Diesen Ort nehmen'), findsOneWidget);
  });

  for (final (PlaceSearchFailureKind? kind, String text, bool retry)
      in <(PlaceSearchFailureKind?, String, bool)>[
        (null, 'Dazu finden wir nichts', false),
        (PlaceSearchFailureKind.offline, 'Ohne Netz', true),
        (
          PlaceSearchFailureKind.unavailable,
          'Die Suche ist gerade nicht erreichbar.',
          false,
        ),
      ]) {
    testWidgets('$text: ein Satz, und die Karte geht weiter', (tester) async {
      phone.search
        ..fails = kind
        ..answer = const <FoundPlace>[];
      await phone.pump(tester);
      await type(tester, 'xqzwvkj');
      expect(find.textContaining(text), findsOneWidget);
      expect(
        find.text('Erneut versuchen'),
        retry ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.byKey(CreatorTopBar.backKey));
      await tester.pumpAndSettle();
      expect(find.textContaining(text), findsNothing);
      expect(phone.events, isEmpty);
      await phone.drag(tester, CreatorHarness.cameraAt(48.2, 11.6));
      expect(phone.storedPlace?.latitude, 48.2);
    });
  }

  testWidgets('ohne Anbieter fehlt das Feld, die Frage steht oben', (
    tester,
  ) async {
    await phone.pump(tester, hasSearch: false);
    expect(find.byKey(CreatorSearch.fieldKey), findsNothing);
    expect(find.text('Wo ist es passiert?'), findsWidgets);
    expect(find.byKey(CreatorSearch.ownKey), findsOneWidget);
  });

  testWidgets('der eigene Standort übersteht einen Neustart nach verlorener '
      'Antwort: auf dem Server bleibt eine Geschichte (E-278)', (tester) async {
    await phone.pump(tester);
    phone.locate(48.13716, 11.57549);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(CreatorWrite.bodyKey), 'x' * 80);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorWrite.nextKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(CreatorName.titleKey), 'Klavier');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorName.nextKey));
    await tester.pumpAndSettle();
    // Gespeichert ist sie, nur weiß die App das nicht.
    phone.server.failSave = SubmissionFailureKind.unavailable;
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.created, 1);
    phone.server.failSave = null;

    // Die App startet neu und steht zehn Zentimeter weiter.
    await tester.pumpWidget(const SizedBox());
    phone.locate(48.137161, 11.57549);
    await phone.pump(tester);
    phone.locate(48.137161, 11.57549);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorPreview.sendKey));
    await tester.pumpAndSettle();
    expect(phone.server.created, 1);
    expect(phone.server.submitted, 1);
    expect(phone.server.payloads.single, contains('48.13716,'));
    final List<String> saves = <String>[
      for (final String call in phone.server.calls)
        if (call.startsWith('save')) call,
    ];
    expect(saves, hasLength(2));
    expect(saves.toSet(), hasLength(1));
  });

  testWidgets('beginnt am eigenen Standort, legt ihn aber erst mit dem Knopf '
      'in den Entwurf', (tester) async {
    phone.spotName = (name: 'Klenzestraße', kind: MapSpotNameKind.street);
    await phone.pump(tester);
    phone.locate(48.13716, 11.57549);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(phone.picker.view.center.latitude, 48.13716);
    expect(phone.picker.view.zoom, creatorPlaceCloseZoom);
    expect(find.text('Klenzestraße'), findsOneWidget);
    expect(find.textContaining('München'), findsOneWidget);
    expect(find.byType(MapAttribution).hitTestable(), findsOneWidget);
    expect(phone.storedPlace, isNull);
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(phone.storedPlace?.name, 'Klenzestraße');
  });

  testWidgets('eine geschobene Stelle übersteht die Zurück-Geste am Rand', (
    tester,
  ) async {
    await phone.pump(tester);
    await phone.drag(tester, CreatorHarness.cameraAt(48.2, 11.6));
    await phone.systemBack(tester);
    expect(find.text('davor'), findsOneWidget);
    expect(
      phone.storedPlace,
      const StoryPlace(latitude: 48.2, longitude: 11.6),
    );
  });

  testWidgets('eine späte Ortung reißt niemanden von seiner Stelle weg', (
    tester,
  ) async {
    await phone.pump(tester);
    await phone.drag(tester, CreatorHarness.cameraAt(39.5, 2.7));
    phone.locate(48.1, 11.5);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 39.5);
    // Außerhalb jeder Stadt: ein Satz, keine Sperre.
    expect(find.textContaining('noch keine FACT-Stadt'), findsOneWidget);
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(CreatorWrite.bodyKey), findsOneWidget);
  });

  testWidgets('ohne Städteliste behauptet die App nicht, hier sei keine '
      'Stadt', (tester) async {
    await phone.pump(tester, citiesKnown: false);
    await phone.drag(tester, CreatorHarness.cameraAt(39.5, 2.7));
    expect(find.textContaining('noch keine FACT-Stadt'), findsNothing);
  });

  testWidgets('ohne Standortzugriff geht alles, „Mein Standort“ sagt es und '
      'fragt noch einmal', (tester) async {
    phone.permission
      ..access = DeviceLocationAccess.denied
      ..answer = DeviceLocationAccess.denied;
    await phone.pump(tester);
    await tester.pumpAndSettle();
    expect(phone.picker.view, CreatorHarness.start);
    await tester.tap(find.byKey(CreatorSearch.ownKey));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Dein Standort ist gerade nicht zu finden'),
      findsOneWidget,
    );
    phone.permission.access = DeviceLocationAccess.granted;
    await tester.tap(find.byKey(CreatorSearch.ownKey));
    await tester.pump();
    phone.locate(48.1, 11.5);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 48.1);
  });

  testWidgets('„Mein Standort“ misst bei jedem Tipp neu und zeigt solange die '
      'letzte Messung', (tester) async {
    await phone.pump(tester);
    phone.locate(48.1, 11.5);
    await tester.pumpAndSettle();
    expect(phone.gps.hasListener, isFalse);
    await phone.drag(tester, CreatorHarness.cameraAt(48.2, 11.6));
    await tester.tap(find.byKey(CreatorSearch.ownKey));
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 48.1);
    expect(phone.gps.hasListener, isTrue);
    expect(find.text('Standort wird ermittelt …'), findsOneWidget);
    phone.locate(48.105, 11.505);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 48.105);
    expect(find.text('Standort wird ermittelt …'), findsNothing);
    expect(phone.gps.hasListener, isFalse);
  });

  testWidgets('eine grobe Ortung zählt erst, wenn zehn Sekunden lang keine '
      'bessere kommt', (tester) async {
    await phone.pump(tester);
    phone.locate(48.4, 11.9, accuracy: 900);
    await tester.pumpAndSettle();
    expect(phone.picker.view, CreatorHarness.start);
    phone.locate(48.1, 11.5, accuracy: 35);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 48.1);

    await tester.tap(find.byKey(CreatorSearch.ownKey));
    await tester.pump();
    phone
      ..locate(48.21, 11.5, accuracy: 60)
      ..locate(48.22, 11.5, accuracy: 40)
      ..locate(48.23, 11.5, accuracy: 80);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 48.1);
    await tester.pump(creatorFixTimeout);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 48.22);
    expect(phone.gps.hasListener, isFalse);
  });

  testWidgets('der Name eines gespeicherten Orts gilt nur, wenn der Ballon '
      'dort steht', (tester) async {
    phone
      ..write()
      ..spotName = (name: 'Zeil', kind: MapSpotNameKind.street);
    final MapSpotPicker elsewhere = MapSpotPicker(
      CreatorHarness.cameraAt(50.11, 8.68),
    );
    addTearDown(elsewhere.dispose);
    phone.picker = elsewhere;
    await phone.pump(
      tester,
      child: Stack(
        children: <Widget>[
          FakeSpotMap(harness: phone, picker: elsewhere),
          CreatorWhere(
            picker: elsewhere,
            attribution: const MapAttribution(),
            onBack: () {},
            onDone: () => phone.events.add('done'),
          ),
        ],
      ),
    );
    expect(find.text('Klenzestraße'), findsNothing);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(
      phone.storedPlace,
      const StoryPlace(latitude: 50.11, longitude: 8.68, name: 'Zeil'),
    );
  });

  testWidgets('die Frage steht klein über dem Namen, auch bei großer '
      'Schrift', (tester) async {
    phone.write();
    for (final (Size size, double scale) in <(Size, double)>[
      (const Size(390, 844), 1),
      (const Size(320, 568), 2),
    ]) {
      await phone.pump(tester, size: size, textScale: scale);
      await tester.pumpAndSettle();
      final Finder question = find.text('Wo ist es passiert?');
      expect(question.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(question).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Klenzestraße')).dy),
      );
      // Und der Name ist ganz zu sehen, nicht halb hinter dem Knopf.
      expect(
        tester.getBottomLeft(find.text('Klenzestraße')).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.byKey(CreatorWhere.confirmKey)).dy,
        ),
        reason: '$size',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('der Ortsname verkleinert sich, statt im Wort zu brechen', (
    tester,
  ) async {
    phone.write();
    await phone.pump(tester);
    await tester.pumpAndSettle();
    final CreatorHeadline name = tester.widget(
      find.widgetWithText(CreatorHeadline, 'Klenzestraße'),
    );
    expect(name.keepsWords, isTrue);
  });

  testWidgets('ein langer Straßenname bricht bei großer Schrift nicht mitten '
      'im Wort', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FactTheme.light(),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              // So breit ist die Karte innen bei 320 Punkten.
              width: 264,
              child: CreatorHeadline(
                'Reichenbachstraße',
                size: 24,
                keepsWords: true,
              ),
            ),
          ),
        ),
      ),
    );
    final RenderParagraph name = tester.renderObject(
      find.text('Reichenbachstraße', findRichText: true),
    );
    final double line = name.getFullHeightForCaret(
      const TextPosition(offset: 0),
    );
    expect(name.size.height, lessThan(line * 1.9));
    // Größer als ohne die Einstellung bleibt er trotzdem.
    expect(name.textScaler.scale(24), greaterThan(24));
  });

  testWidgets('kennt die Karte die Hausnummer nicht, steht es in der Liste und '
      'auf der Karte, bis der Ballon am Haus steht', (tester) async {
    const String hint =
        'Die Nummer 9 kennt die Karte nicht. Schieb den Ballon ans richtige '
        'Haus.';
    phone.search.answer = const <FoundPlace>[
      FoundPlace(
        name: 'Sendlinger Straße',
        detail: '80331 München',
        kind: FoundPlaceKind.street,
        latitude: 48.13525,
        longitude: 11.56905,
      ),
    ];
    await phone.pump(tester);
    await type(tester, 'Sendlinger Straße 9');
    expect(find.text(hint), findsOneWidget);
    await tester.tap(find.text('80331 München'));
    await tester.pumpAndSettle();
    expect(find.text('Sendlinger Straße'), findsOneWidget);
    expect(find.text(hint), findsOneWidget);
    await phone.drag(tester, CreatorHarness.cameraAt(48.1355, 11.5692));
    expect(find.text(hint), findsNothing);
    // Ohne Hausnummer im Text gibt es nichts zu melden.
    await type(tester, 'Sendlinger Straße');
    expect(find.textContaining('kennt die Karte nicht'), findsNothing);
  });

  testWidgets('ohne bekannten Ort führt der Knopf in die Suche, heranzoomen '
      'steht darunter', (tester) async {
    await phone.pump(tester);
    expect(find.text('Näher heran'), findsOneWidget);
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(CreatorSearch.fieldKey))
          .focusNode!
          .hasFocus,
      isTrue,
    );
    expect(phone.storedPlace, isNull);
    await tester.tap(find.byKey(CreatorTopBar.backKey));
    await tester.pumpAndSettle();
    expect(find.text('Adresse suchen'), findsOneWidget);
    await tester.tap(find.text('Näher heran'));
    await tester.pumpAndSettle();
    expect(phone.picker.view.zoom, greaterThan(13));
    expect(find.text('Adresse suchen'), findsNothing);
  });

  testWidgets('wer die weite Karte schon geschoben hat, sucht selbst: der '
      'Knopf zoomt heran', (tester) async {
    await phone.pump(tester);
    expect(find.text('Adresse suchen'), findsOneWidget);
    await phone.drag(tester, CreatorHarness.cameraAt(48.1, 11.5, 13));
    expect(find.text('Adresse suchen'), findsNothing);
    expect(find.text('Näher heran'), findsOneWidget);
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(phone.picker.view.zoom, greaterThan(13));
  });

  group('E-332: wer bei offener Suche die Karte anfasst, will die Karte', () {
    const Offset onMap = Offset(195, 640);

    Future<void> search(WidgetTester tester) async {
      phone.write(step: StoryStep.place);
      await phone.pump(tester);
      await type(tester, 'Kloster');
      expect(find.byKey(CreatorWhere.confirmKey), findsNothing);
      expect(tester.testTextInput.isVisible, isTrue);
    }

    void expectClosed(WidgetTester tester) {
      expect(find.text('Diesen Ort nehmen').hitTestable(), findsOneWidget);
      expect(find.text('Bergstraße 2, 82346 Andechs'), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester
            .widget<TextField>(find.byKey(CreatorSearch.fieldKey))
            .controller!
            .text,
        isEmpty,
      );
    }

    testWidgets('ein Tipp schließt Suche und Tastatur, und die Karte bekommt '
        'ihn trotzdem', (tester) async {
      await search(tester);
      await tester.tapAt(onMap);
      await tester.pumpAndSettle();
      expectClosed(tester);
      expect(phone.events, <String>['map-tap']);
    });

    testWidgets('Schieben auch, und zwar gleich beim Anfassen', (tester) async {
      await search(tester);
      final TestGesture finger = await tester.startGesture(onMap);
      await finger.moveBy(const Offset(0, 60));
      await tester.pumpAndSettle();
      expectClosed(tester);
      await finger.up();
    });

    testWidgets('auch ein leeres Feld mit offener Tastatur', (tester) async {
      phone.write(step: StoryStep.place);
      await phone.pump(tester);
      await tester.tap(find.byKey(CreatorSearch.fieldKey));
      await tester.pumpAndSettle();
      expect(find.byKey(CreatorWhere.confirmKey), findsNothing);
      await tester.tapAt(onMap);
      await tester.pumpAndSettle();
      expectClosed(tester);
    });

    testWidgets('auch die Schritte des Vorlesers', (tester) async {
      await search(tester);
      tester
          .widget<Semantics>(find.byKey(CreatorWhere.mapKey))
          .properties
          .customSemanticsActions!
          .values
          .first();
      await tester.pumpAndSettle();
      expectClosed(tester);
    });

    testWidgets('fährt die Karte von selbst, bleibt die Suche offen', (
      tester,
    ) async {
      await phone.pump(tester);
      await type(tester, 'Kloster');
      phone.locate(48.1, 11.5);
      await tester.pumpAndSettle();
      expect(phone.picker.view.center.latitude, 48.1);
      expect(find.text('Bergstraße 2, 82346 Andechs'), findsOneWidget);
    });

    testWidgets('ein Tipp neben die Vorschläge in der Liste schließt nichts', (
      tester,
    ) async {
      await search(tester);
      await tester.tap(find.textContaining('Photon von komoot'));
      await tester.pumpAndSettle();
      expect(find.text('Bergstraße 2, 82346 Andechs'), findsOneWidget);
    });
  });

  for (final (Size size, double scale) in <(Size, double)>[
    (const Size(390, 844), 1),
    (const Size(320, 568), 1),
    (const Size(320, 568), 2),
  ]) {
    testWidgets('E-248: der Knopf der Karte mit dem Nachweis liegt frei, '
        '${size.width.toInt()} breit, Schrift $scale', (tester) async {
      phone.write(step: StoryStep.place);
      await phone.pump(tester, size: size, textScale: scale);
      final double top = MediaQuery.paddingOf(
        tester.element(find.byType(CreatorWhere)),
      ).top;
      final Rect button = Rect.fromLTWH(
        size.width - mapCreditButtonInset - mapCreditButtonSize,
        top + mapSpotCreditButtonTop(mapSpotFieldTextSize * scale),
        mapCreditButtonSize,
        mapCreditButtonSize,
      );
      // Ecken und Mitte: jeder Tipp dort landet auf der Karte.
      for (final Offset at in <Offset>[
        button.center,
        button.topLeft + const Offset(1, 1),
        button.bottomRight - const Offset(1, 1),
      ]) {
        phone.events.clear();
        await tester.tapAt(at);
        expect(phone.events, <String>['map-tap'], reason: '$at');
      }
    });
  }

  testWidgets('ein Vorleser erfährt, dass Vorschläge da sind', (tester) async {
    await phone.pump(tester);
    await type(tester, 'Kloster');
    expect(
      tester.getSemantics(find.bySemanticsLabel('2 Vorschläge')),
      isSemantics(isLiveRegion: true),
    );
  });

  testWidgets('wer weitergeht, bevor die Ortung antwortet, lässt sie nicht '
      'laufen', (tester) async {
    await phone.pump(tester);
    expect(phone.gps.hasListener, isTrue);
    await phone.drag(tester, CreatorHarness.cameraAt(50, 8));
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(phone.gps.hasListener, isFalse);
  });

  testWidgets('nach zehn Sekunden ohne Ortung geht alles weiter, und sie '
      'fängt nicht von selbst wieder an', (tester) async {
    await phone.pump(tester);
    await tester.pump(creatorFixTimeout);
    expect(phone.gps.hasListener, isFalse);
    await tester.pump(const Duration(minutes: 1));
    expect(phone.gps.hasListener, isFalse);
    await phone.drag(tester, CreatorHarness.cameraAt(50, 8));
    await tester.tap(find.byKey(CreatorWhere.confirmKey));
    await tester.pumpAndSettle();
    expect(phone.storedPlace?.latitude, 50);
  });

  testWidgets('ein schon gewählter Ort ist der Anfang, ohne nach dem Standort '
      'zu fragen', (tester) async {
    phone.permission.access = DeviceLocationAccess.askable;
    phone.write(place: const StoryPlace(latitude: 47.5, longitude: 9.7));
    await phone.pump(tester);
    expect(phone.picker.view.center.latitude, 47.5);
    expect(phone.permission.requests, 0);
    await tester.tap(find.byKey(CreatorSearch.ownKey));
    await tester.pump();
    expect(find.text('Standort wird ermittelt …'), findsOneWidget);
    expect(phone.permission.requests, 1);
    // Wer weiterschiebt, wird nicht zurückgeholt.
    await phone.drag(tester, CreatorHarness.cameraAt(47.6, 9.7));
    expect(find.text('Standort wird ermittelt …'), findsNothing);
    phone.locate(48.1, 11.5);
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, 47.6);
  });

  testWidgets('sichtbare Pfeiltasten gibt es nicht, ein Vorleser kann die '
      'Karte trotzdem in Schritten bewegen', (tester) async {
    await phone.pump(tester);
    phone.locate(48, 11);
    await tester.pumpAndSettle();
    expect(find.byTooltip('20 m nach Norden'), findsNothing);
    final SemanticsNode map = tester.getSemantics(
      find.byKey(CreatorWhere.mapKey),
    );
    final Map<String?, int> actions = <String?, int>{
      for (final int id in map.getSemanticsData().customSemanticsActionIds!)
        CustomSemanticsAction.getAction(id)!.label: id,
    };
    expect(actions.keys, <String>{
      '20 m nach Norden',
      '20 m nach Osten',
      '20 m nach Süden',
      '20 m nach Westen',
      'Vergrößern',
      'Verkleinern',
    });
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        nodeId: map.id,
        viewId: tester.view.viewId,
        arguments: actions['20 m nach Norden'],
      ),
    );
    await tester.pumpAndSettle();
    expect(phone.picker.view.center.latitude, closeTo(48.00018, 0.00001));
    expect(
      tester.getSemantics(find.byKey(CreatorWhere.placeKey)),
      isSemantics(isLiveRegion: true),
    );
  });

  testWidgets('bei reduzierter Bewegung springt die Karte', (tester) async {
    await phone.pump(tester, stillness: true);
    await phone.drag(tester, CreatorHarness.cameraAt(48, 11, 14));
    await tester.tap(find.text('Näher heran'));
    await tester.pumpAndSettle();
    expect(phone.rides, <bool>[false]);
  });

  testWidgets('Zurück schließt erst die Suche, dann den Schritt', (
    tester,
  ) async {
    phone.write(step: StoryStep.preview, title: 'T', body: 'x' * 80);
    await phone.pump(tester);
    await tester.scrollUntilVisible(find.text('Ort ändern'), 100);
    await tester.tap(find.text('Ort ändern'));
    await tester.pumpAndSettle();
    await type(tester, 'Kloster');
    await phone.systemBack(tester);
    expect(find.text('Bergstraße 2, 82346 Andechs'), findsNothing);
    expect(find.byKey(CreatorWhere.confirmKey), findsOneWidget);
    expect(find.text('Diesen Ort nehmen'), findsOneWidget);
    // Und dann zurück in die Vorschau, nicht aus dem Creator hinaus.
    await phone.systemBack(tester);
    expect(find.text('Abschicken'), findsOneWidget);
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('320 Punkte mit doppelter Schrift, $name, ${language.code}: '
          'nichts läuft über, alles bleibt erreichbar', (tester) async {
        await phone.pump(
          tester,
          theme: theme,
          language: language,
          size: const Size(320, 568),
          textScale: 2,
        );
        phone.locate(39, 11);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final Key key in <Key>[
          CreatorWhere.confirmKey,
          CreatorSearch.ownKey,
          CreatorSearch.fieldKey,
          CreatorTopBar.backKey,
        ]) {
          expect(find.byKey(key).hitTestable(), findsOneWidget, reason: '$key');
        }
        expect(find.byType(MapAttribution).hitTestable(), findsOneWidget);
        await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
        await type(tester, 'Kloster');
        expect(tester.takeException(), isNull);
        expect(find.text('Kloster Andechs').hitTestable(), findsOneWidget);
      });
    }

    testWidgets('Barrierefreiheit $name, mit Vorschlägen und mit Fehler', (
      tester,
    ) async {
      await phone.pump(tester, theme: theme);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      phone.locate(39, 11);
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      await type(tester, 'Kloster');
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      phone.search.fails = PlaceSearchFailureKind.offline;
      await type(tester, 'Andechs');
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  }

  test('Koordinaten mit Himmelsrichtung, auch südlich und westlich', () {
    expect(creatorCoordinates(48.13716, 11.57549), '48.1372° N · 11.5755° E');
    expect(creatorCoordinates(-33.9249, -18.4241), '33.9249° S · 18.4241° W');
  });

  test('Entfernungen: gerundet, mit Komma nur im Deutschen', () {
    expect(formatCreatorDistance(319.6, AppLanguage.de), '320 m');
    expect(formatCreatorDistance(999.6, AppLanguage.de), '1 km');
    expect(formatCreatorDistance(1440, AppLanguage.de), '1,4 km');
    expect(formatCreatorDistance(1440, AppLanguage.en), '1.4 km');
    expect(formatCreatorDistance(100500, AppLanguage.en), '101 km');
  });
}
