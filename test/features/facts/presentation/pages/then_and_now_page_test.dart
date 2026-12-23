import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/pages/then_and_now_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/then_and_now_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/fake_then_and_now.dart';

/// Die Ansicht „Damals & Heute“ (H5 bis H14 in
/// `docs/rebuild/nv1-fotos-faelle.md`).
void main() {
  setUpAll(loadAppFonts);

  const FactId id = FactId(1);
  final Finder thenImage = find.byKey(ThenAndNowStage.thenKey);
  final Finder nowImage = find.byKey(ThenAndNowStage.nowKey);
  final Finder handle = find.byKey(ThenAndNowStage.handleKey);
  final Finder area = find.byKey(ThenAndNowPage.pictureAreaKey);

  Future<PictureServer> pump(
    WidgetTester tester, {
    ThenAndNow? shown,
    Set<String> failing = const <String>{},
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final PictureServer server = await PictureServer.start(tester);
    server.failing.addAll(failing);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          thenAndNowRepositoryProvider.overrideWithValue(
            FakeThenAndNowRepository(shown ?? ThenAndNow(then: thenPicture())),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(<FactId>[id]),
          ),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: ThenAndNowPage(
            factId: id,
            onClose: () {},
            onUnavailable: () => fail('es gibt ein Bild'),
          ),
        ),
      ),
    );
    await settlePictures(tester);
    return server;
  }

  ThenAndNow pair() => ThenAndNow(then: thenPicture(), now: nowPicture());

  double zoom(WidgetTester tester) => tester
      .widget<InteractiveViewer>(find.byType(InteractiveViewer))
      .transformationController!
      .value
      .getMaxScaleOnAxis();

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  testWithPictures('H5: Bild, Jahr, Bildtext und Nachweis, ohne Vorhang', (
    tester,
  ) async {
    final PictureServer server = await pump(tester);

    expect(thenImage, findsOneWidget);
    expect(handle, findsNothing);
    expect(find.text('Damals · um 1890'), findsOneWidget);
    expect(find.text('Der Markt vor dem Umbau.'), findsOneWidget);
    expect(find.text('„Marktplatz“ von Erika Beispiel'), findsOneWidget);
    expect(find.text('Lizenz: CC BY-SA 4.0'), findsOneWidget);
    expect(find.text('Quelle: Wikimedia Commons'), findsOneWidget);
    // Erst die kleine, dann die große Fassung.
    expect(server.asked.map((Uri u) => u.path), <String>[
      '/damals_480.png',
      '/damals_1600.png',
    ]);
  });

  testWithPictures('H6: der Griff schiebt den Vorhang, der Zoom bleibt', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pump(tester, shown: pair());
    await tap(tester, 'Vergrößern');
    expect(zoom(tester), closeTo(2, 0.01));

    // Das Bild ist 390 breit, die Mitte steht bei 50 Prozent.
    await tester.drag(handle, const Offset(-0.3 * 390, 0));
    await tester.pump();
    expect(tester.getCenter(handle).dx, closeTo(0.2 * 390, 1));
    expect(
      tester.getSemantics(handle),
      isSemantics(value: 'Damals 20 Prozent'),
    );
    expect(zoom(tester), closeTo(2, 0.01));

    // Neben dem Griff verschiebt man das Bild.
    await tester.dragFrom(
      tester.getCenter(area) + const Offset(60, 0),
      const Offset(-40, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(handle).dx, closeTo(0.2 * 390, 1));
    semantics.dispose();
  });

  testWithPictures(
    'H7: das Heute-Bild liegt im Rahmen des alten, beschnitten',
    (tester) async {
      await pump(tester, shown: pair());

      expect(tester.getRect(nowImage), tester.getRect(thenImage));
      final Size frame = tester.getSize(thenImage);
      expect(frame.width / frame.height, closeTo(4 / 3, 0.01));
      expect(tester.widget<Image>(nowImage).fit, BoxFit.cover);
      expect(find.textContaining('Ausschnitt'), findsOneWidget);
    },
  );

  testWithPictures('H8: lädt das Heute-Bild nicht, gibt es keinen Vorhang', (
    tester,
  ) async {
    await pump(tester, shown: pair(), failing: <String>{'heute'});

    expect(thenImage, findsOneWidget);
    expect(handle, findsNothing);
    expect(find.text('Das Bild lädt gerade nicht'), findsNothing);
  });

  testWithPictures('H9: „Nochmal“ holt das Bild, der Text steht schon da', (
    tester,
  ) async {
    final PictureServer server = await pump(
      tester,
      failing: <String>{'damals'},
    );
    expect(find.text('Das Bild lädt gerade nicht'), findsOneWidget);
    expect(find.text('Der Markt vor dem Umbau.'), findsOneWidget);
    expect(find.text('Lizenz: CC BY-SA 4.0'), findsOneWidget);

    server.failing.clear();
    await tester.tap(find.text('Nochmal'));
    await settlePictures(tester);
    expect(thenImage, findsOneWidget);
    expect(find.text('Das Bild lädt gerade nicht'), findsNothing);
  });

  testWithPictures(
    'scheitert nur die große Fassung, bleibt die kleine stehen',
    (tester) async {
      await pump(tester, failing: <String>{'damals_1600'});
      expect(thenImage, findsOneWidget);
      expect(find.text('Das Bild lädt gerade nicht'), findsNothing);
    },
  );

  testWithPictures('H10: „Drehen“ legt das Querbild auf die lange Seite', (
    tester,
  ) async {
    await pump(tester);
    final Rect before = tester.getRect(thenImage);

    await tap(tester, 'Drehen');
    final Rect after = tester.getRect(thenImage);
    expect(before.width, greaterThan(before.height));
    expect(after.height, greaterThan(after.width));
    expect(after.height, greaterThan(before.width));

    await tap(tester, 'Drehen');
    expect(tester.getRect(thenImage), before);
  });

  testWithPictures('auch gedreht folgt der Vorhang dem Finger', (tester) async {
    await pump(tester, shown: pair());
    await tap(tester, 'Drehen');
    final Offset before = tester.getCenter(handle);

    await tester.drag(handle, const Offset(0, 80));
    await tester.pump();
    expect(tester.getCenter(handle).dy, closeTo(before.dy + 80, 1));
    expect(tester.getCenter(handle).dx, closeTo(before.dx, 0.1));
  });

  testWithPictures('H11: bei Vierfach ist Schluss, Doppeltipp führt zurück', (
    tester,
  ) async {
    await pump(tester);
    for (int i = 0; i < 3; i++) {
      await tap(tester, 'Vergrößern');
    }
    expect(zoom(tester), closeTo(4, 0.01));

    Future<void> doubleTap() async {
      await tester.tapAt(tester.getCenter(area));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(tester.getCenter(area));
      await tester.pumpAndSettle();
    }

    await doubleTap();
    expect(zoom(tester), closeTo(1, 0.01));
    await doubleTap();
    expect(zoom(tester), closeTo(2, 0.01));
    await tap(tester, 'Verkleinern');
    await tap(tester, 'Verkleinern');
    expect(zoom(tester), closeTo(1, 0.01));
  });

  testWithPictures('H12: der Screenreader stellt den Vorhang in Zehnteln', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pump(tester, shown: pair());

    expect(
      tester.getSemantics(handle),
      isSemantics(
        label: 'Vorhang',
        value: 'Damals 50 Prozent',
        increasedValue: 'Damals 60 Prozent',
        decreasedValue: 'Damals 40 Prozent',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    tester.semantics.increase(find.semantics.byLabel('Vorhang'));
    await tester.pump();
    expect(
      tester.getSemantics(handle),
      isSemantics(value: 'Damals 60 Prozent'),
    );
    expect(find.bySemanticsLabel('Ein Platz mit Kutschen'), findsOneWidget);
    expect(find.bySemanticsLabel('Derselbe Platz mit Tram'), findsOneWidget);
    expect(find.byTooltip('Schließen'), findsOneWidget);
    semantics.dispose();
  });

  testWithPictures(
    'H13: 320 breit, Schrift 3.0, langer Text: 40 Prozent Bild',
    (tester) async {
      final PlacePicture long = PlacePicture(
        small: thenPicture().small,
        large: thenPicture().large,
        width: 1600,
        height: 1200,
        author: 'Eine sehr lange Angabe zum Urheber aus dem Stadtarchiv',
        license: 'CC BY-SA 4.0',
        texts: <String, PlacePictureText>{
          'de': PlacePictureText(
            year: 'um 1890',
            caption: 'Langer Text. ' * 40,
          ),
        },
      );
      for (final double scale in <double>[1, 3]) {
        await pump(
          tester,
          shown: ThenAndNow(then: long, now: nowPicture()),
          size: const Size(320, 568),
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(area).height, greaterThanOrEqualTo(568 * 0.4));
        await expectMeetsGuidelines(tester);
      }
    },
  );

  testWithPictures('H14: auf Englisch steht nichts Deutsches', (tester) async {
    await pump(tester, shown: pair(), language: AppLanguage.en);

    expect(find.text('Then & Now'), findsOneWidget);
    expect(find.text('Then · around 1890'), findsOneWidget);
    expect(find.text('Now · 2026'), findsOneWidget);
    expect(find.text('The market before it was rebuilt.'), findsOneWidget);
    expect(find.text('Licence: CC BY-SA 4.0'), findsOneWidget);
    for (final String label in <String>['Zoom in', 'Zoom out', 'Rotate']) {
      expect(find.byTooltip(label), findsOneWidget);
    }
  });
}
