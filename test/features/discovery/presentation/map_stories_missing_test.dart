import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/presentation/location_status_layer.dart';
import 'package:fact_app/features/discovery/presentation/map_stories_missing.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_location.dart';
import '../../../support/unbroken_words.dart';

/// Lassen sich die Geschichten nicht laden, sagt die Karte es (E-553).
void main() {
  setUpAll(loadAppFonts);

  late bool online;
  late int loads;
  Completer<void>? answer;
  late ProviderContainer container;

  setUp(() {
    online = false;
    loads = 0;
    answer = null;
  });

  Future<void> pumpLayer(
    WidgetTester tester, {
    DeviceLocationAccess access = DeviceLocationAccess.granted,
    AppLanguage language = AppLanguage.de,
    Brightness brightness = Brightness.light,
    bool hasTour = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        appStringsProvider.overrideWithValue(AppStrings.of(language)),
        locationPermissionServiceProvider.overrideWithValue(
          FakeLocationPermissionService()..access = access,
        ),
        locationPrimeHeldProvider.overrideWithValue(false),
        mapHasTourProvider.overrideWithValue(hasTour),
        loadRecoveryProbeProvider.overrideWithValue(() async => online),
        allFactsProvider.overrideWith(
          (ref) => loadWithRecovery(ref, () async {
            loads++;
            await answer?.future;
            if (!online) {
              throw const SocketException('kein Netz');
            }
            return const <Fact>[];
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          darkTheme: FactTheme.dark(),
          themeMode: brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          // Hört zu wie die App-Wurzel.
          home: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) {
              ref.listen(loadRecoveryProvider, (_, _) {});
              return child!;
            },
            child: const RepaintBoundary(
              child: Scaffold(
                body: Stack(
                  children: <Widget>[
                    LocationStatusLayer(),
                    LocationPrimeLayer(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  final Finder notice = find.byType(MapStoriesMissing);
  final Finder retry = find.byKey(MapStoriesMissing.retryKey);

  testWidgets('ohne Netz: der Hinweis steht da und geht mit den Geschichten', (
    WidgetTester tester,
  ) async {
    await pumpLayer(tester);
    expect(notice, findsOneWidget);
    // E-722: er sagt auch, dass es am Netz liegt.
    final AppStrings de = AppStrings.of(AppLanguage.de);
    expect(
      find.text(
        '${de.text('map.stories.failed')} ${de.text('failed.offline')}',
      ),
      findsOneWidget,
    );
    expect(find.byType(GpsStatusPill), findsNothing);

    online = true;
    await tester.pump(LoadRecovery.longestPauseOffline);
    await tester.pump(const Duration(milliseconds: 50));
    expect(notice, findsNothing);
  });

  testWidgets('sind die Geschichten da, steht kein Hinweis', (
    WidgetTester tester,
  ) async {
    online = true;
    await pumpLayer(tester);
    expect(notice, findsNothing);
  });

  testWidgets('ein Tipp lädt sofort und nur einmal, der Hinweis bleibt dabei '
      'stehen', (WidgetTester tester) async {
    await pumpLayer(tester);
    final int before = loads;
    answer = Completer<void>();

    await tester.tap(retry);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(loads, before + 1);
    expect(notice, findsOneWidget);
    expect(
      find.text(AppStrings.of(AppLanguage.de).text('rally.ui.loading')),
      findsOneWidget,
    );
    await tester.tap(retry);
    await tester.pump();
    expect(loads, before + 1);

    online = true;
    answer!.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect(notice, findsNothing);
  });

  testWidgets('der Knopf ist für die Vorlesehilfe ein eigener Knopf', (
    WidgetTester tester,
  ) async {
    await pumpLayer(tester);
    expect(
      tester.getSemantics(retry),
      isSemantics(label: 'Nochmal versuchen', isButton: true),
    );
    await expectMeetsGuidelines(tester);
  });

  testWidgets('neben der Erklärkarte und im Rundgang wartet der Hinweis', (
    WidgetTester tester,
  ) async {
    await pumpLayer(tester, access: DeviceLocationAccess.askable);
    expect(find.byType(LocationPrimeCard), findsOneWidget);
    expect(notice, findsNothing);

    await pumpLayer(tester, hasTour: true);
    expect(notice, findsNothing);
  });

  testWidgets('unter der Pille „Standort aus“, nicht darauf', (
    WidgetTester tester,
  ) async {
    await pumpLayer(tester, access: DeviceLocationAccess.denied);
    expect(
      tester.getRect(notice).top,
      greaterThan(tester.getRect(find.byType(GpsStatusPill)).bottom),
    );
  });

  for (final AppLanguage language in AppLanguage.values) {
    for (final double scale in <double>[1, 3]) {
      testWidgets('320 px, Schrift $scale, ${language.code}: nichts läuft '
          'über, der Knopf ist erreichbar', (WidgetTester tester) async {
        await pumpLayer(
          tester,
          language: language,
          size: const Size(320, 640),
          textScale: scale,
          access: DeviceLocationAccess.denied,
        );
        expect(tester.takeException(), isNull);
        expectNoBrokenWords(tester, within: notice);
        final int before = loads;
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pump(const Duration(milliseconds: 1));
        expect(loads, before + 1);
      });
    }
  }

  // Bilder für die Abnahme, nur mit `--dart-define=PICTURES=<Ordner>`.
  const String pictures = String.fromEnvironment('PICTURES');
  for (final (
        String name,
        AppLanguage language,
        Brightness light,
        Size size,
        double scale,
      )
      in <(String, AppLanguage, Brightness, Size, double)>[
        ('hell', AppLanguage.de, Brightness.light, const Size(390, 844), 1),
        ('dunkel', AppLanguage.de, Brightness.dark, const Size(390, 844), 1),
        ('englisch', AppLanguage.en, Brightness.light, const Size(390, 844), 1),
        (
          'schrift3-320',
          AppLanguage.de,
          Brightness.light,
          const Size(320, 640),
          3,
        ),
      ]) {
    testWidgets('Bild: $name', (WidgetTester tester) async {
      await pumpLayer(
        tester,
        language: language,
        brightness: light,
        size: size,
        textScale: scale,
      );
      final RenderRepaintBoundary boundary = tester.renderObject(
        find
            .ancestor(
              of: find.byType(LocationStatusLayer),
              matching: find.byType(RepaintBoundary),
            )
            .last,
      );
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '$pictures/hinweis-$name.png',
        ).writeAsBytes(data!.buffer.asUint8List());
      });
    }, skip: pictures.isEmpty);
  }
}
