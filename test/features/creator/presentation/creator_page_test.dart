import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/creator/presentation/notifiers/creator_position_provider.dart';
import 'package:fact_app/features/creator/presentation/pages/creator_page.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_profile_hint.dart';
import 'package:fact_app/features/creator/presentation/widgets/my_stories_section.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/fake_location.dart';
import '../fake_submission_repository.dart';

/// Creator, „Meine Geschichten“ und der Hinweis im Profil (P66).
void main() {
  setUpAll(loadAppFonts);

  late FakeSubmissionRepository server;
  late StreamingFakeLocationService gps;
  late FakeLocationPermissionService permission;
  late List<String> events;

  setUp(() {
    server = FakeSubmissionRepository();
    gps = StreamingFakeLocationService();
    permission = FakeLocationPermissionService();
    events = <String>[];
  });

  DevicePosition at(double lat, double lng) => DevicePosition(
    latitude: lat,
    longitude: lng,
    accuracyInMeters: 12,
    measuredAtUtc: DateTime.utc(2026, 12, 19),
  );

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    String? account = 'anna',
    ThemeData? theme,
    AppLanguage language = AppLanguage.de,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1600) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          creatorAccountProvider.overrideWith((ref) => account),
          submissionRepositoryProvider.overrideWithValue(server),
          locationServiceProvider.overrideWithValue(gps),
          locationPermissionServiceProvider.overrideWithValue(permission),
          creatorCityAtProvider.overrideWithValue(
            (double lat, double lng) =>
                lat > 40 ? (cityId: 'muc', name: 'München') : null,
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: Scaffold(body: child),
        ),
      ),
    );
    await tester.pump();
  }

  Widget page() => CreatorPage(
    onClose: () => events.add('close'),
    onSignIn: () => events.add('sign-in'),
    onShowStories: () => events.add('stories'),
  );

  Future<void> fillStepOne(WidgetTester tester) async {
    await tester.enterText(find.byKey(CreatorPage.titleKey), 'Die Villa');
    await tester.tap(find.byKey(CreatorPage.categoryKey('arch')));
    await tester.enterText(find.byKey(CreatorPage.bodyKey), 'x' * 80);
    await tester.pump();
  }

  test('Koordinaten mit Himmelsrichtung, auch südlich und westlich', () {
    expect(creatorCoordinates(48.13716, 11.57549), '48.1372° N · 11.5755° E');
    expect(creatorCoordinates(-33.9249, -18.4241), '33.9249° S · 18.4241° W');
  });

  testWidgets('ein Gast sieht den Weg zur Anmeldung, sonst nichts', (
    tester,
  ) async {
    await pump(tester, page(), account: null);
    expect(
      find.text(
        'Freigeschaltet. Zum Schreiben brauchst du ein kostenloses Konto.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(CreatorPage.titleKey), findsNothing);
    await tester.tap(find.text('Anmelden / Konto erstellen →'));
    expect(events, <String>['sign-in']);
  });

  testWidgets('Ort, Wissen, Quelle, Vorschau, Einreichen', (tester) async {
    await pump(tester, page());
    expect(find.text('STANDORT WIRD ERMITTELT …'), findsOneWidget);
    gps.emit(at(48.13716, 11.57549));
    await tester.pump();
    await tester.pump();
    expect(find.text('München'), findsOneWidget);
    expect(find.text('48.1372° N · 11.5755° E · ±12 m'), findsOneWidget);

    // Ohne Text kein Weiter.
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pump();
    expect(find.byKey(CreatorPage.sourceKey), findsNothing);

    await fillStepOne(tester);
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pump();
    expect(find.textContaining('SCHRITT 2/3'), findsOneWidget);
    await tester.enterText(find.byKey(CreatorPage.sourceKey), 'Stadtarchiv');
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pump();

    expect(find.textContaining('SCHRITT 3/3'), findsOneWidget);
    expect(find.text('Quelle: Stadtarchiv'), findsOneWidget);
    // Keine Münzen, solange der Server keine vergibt.
    expect(find.textContaining('Coins'), findsNothing);
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pumpAndSettle();

    expect(server.calls.map((String c) => c.split(' ').first), <String>[
      'save',
      'submit',
    ]);
    expect(server.payloads.single, contains('"city_id":"muc"'));
    expect(server.payloads.single, contains('"citation":"Stadtarchiv"'));
    expect(
      find.text(
        'Danke! Deine Geschichte ist eingereicht und wird jetzt geprüft.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(CreatorPage.nextKey));
    expect(events, <String>['stories']);
  });

  testWidgets('scheitert das Senden, bleibt alles und es gibt einen Satz', (
    tester,
  ) async {
    server.failSubmit = SubmissionFailureKind.unavailable;
    await pump(tester, page());
    gps.emit(at(48.1, 11.5));
    await tester.pump();
    await tester.pump();
    await fillStepOne(tester);
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pump();
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pump();
    await tester.tap(find.byKey(CreatorPage.nextKey));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Das Senden hat nicht geklappt. Dein Entwurf bleibt gespeichert, '
        'versuch es gleich noch einmal.',
      ),
      findsOneWidget,
    );
    expect(find.text('Die Villa'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  testWidgets('ohne Standortzugriff: Satz und „Erneut versuchen“', (
    tester,
  ) async {
    permission
      ..access = DeviceLocationAccess.denied
      ..answer = DeviceLocationAccess.denied;
    await pump(tester, page());
    await tester.pump();
    expect(find.text('STANDORT NICHT VERFÜGBAR'), findsOneWidget);
    permission.access = DeviceLocationAccess.granted;
    await tester.tap(find.text('Erneut versuchen'));
    await tester.pump();
    gps.emit(at(10, -20));
    await tester.pump();
    await tester.pump();
    expect(find.text('Dein Standort'), findsOneWidget);
    expect(find.text('10.0000° N · 20.0000° W · ±12 m'), findsOneWidget);
  });

  testWidgets('ohne Ortung nach zehn Sekunden: nicht verfügbar', (
    tester,
  ) async {
    await pump(tester, page());
    await tester.pump(creatorFixTimeout);
    await tester.pump();
    expect(find.text('STANDORT NICHT VERFÜGBAR'), findsOneWidget);
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    testWidgets('Barrierefreiheit $name: Schritt 1 mit Wahl und Fehlertext', (
      tester,
    ) async {
      await pump(tester, page(), theme: theme);
      gps.emit(at(48.1, 11.5));
      await tester.pump();
      await tester.pump();
      await tester.enterText(find.byKey(CreatorPage.titleKey), 'T');
      await tester.tap(find.byKey(CreatorPage.categoryKey('fun')));
      await tester.pump();
      expect(
        find.text('Erzähl etwas mehr, mindestens 80 Zeichen.'),
        findsOneWidget,
      );
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('Barrierefreiheit $name: Meine Geschichten und Hinweis', (
      tester,
    ) async {
      server.list = <MySubmission>[
        for (final SubmissionState state in SubmissionState.values)
          MySubmission(
            id: state.name,
            state: state,
            createdAt: DateTime.utc(2026, 12, 19),
            title: state == SubmissionState.draft
                ? null
                : 'Titel ${state.name}',
            reviewNote: state == SubmissionState.rejected ? 'Ohne Beleg' : null,
          ),
      ];
      await pump(
        tester,
        ListView(
          children: <Widget>[
            CreatorProfileHint(
              collectedCount: 5,
              isSignedIn: true,
              onOpen: () => events.add('open'),
              onSignIn: () => events.add('sign-in'),
            ),
            const CreatorProfileHint(
              collectedCount: 2,
              isSignedIn: true,
              onOpen: _never,
              onSignIn: _never,
            ),
            const MyStoriesSection(),
          ],
        ),
        theme: theme,
      );
      await tester.pump();
      expect(find.text('Ohne Titel'), findsOneWidget);
      expect(find.text('Ohne Beleg'), findsOneWidget);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  }

  testWidgets('Meine Geschichten: jeder Zustand mit eigenem Wort', (
    tester,
  ) async {
    server.list = <MySubmission>[
      for (final SubmissionState state in SubmissionState.values)
        MySubmission(
          id: state.name,
          state: state,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'T ${state.name}',
        ),
    ];
    await pump(tester, const MyStoriesSection(), language: AppLanguage.en);
    await tester.pump();
    for (final String label in <String>[
      'Draft',
      'Under review',
      'Approved',
      'Not approved',
      'Withdrawn',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('MY STORIES'), findsOneWidget);
  });

  testWidgets('Meine Geschichten: leer und für den Gast unsichtbar', (
    tester,
  ) async {
    await pump(tester, const MyStoriesSection());
    await tester.pump();
    expect(find.text('MEINE GESCHICHTEN'), findsNothing);
    await pump(tester, const MyStoriesSection(), account: null);
    await tester.pump();
    expect(find.text('MEINE GESCHICHTEN'), findsNothing);
  });

  testWidgets('Hinweis im Profil: gesperrt, Gast, Konto', (tester) async {
    await pump(
      tester,
      Column(
        children: <Widget>[
          CreatorProfileHint(
            collectedCount: 4,
            isSignedIn: true,
            onOpen: () => events.add('locked'),
            onSignIn: () => events.add('locked'),
          ),
          CreatorProfileHint(
            collectedCount: 5,
            isSignedIn: false,
            onOpen: () => events.add('open-guest'),
            onSignIn: () => events.add('sign-in'),
          ),
          CreatorProfileHint(
            collectedCount: 9,
            isSignedIn: true,
            onOpen: () => events.add('open'),
            onSignIn: () => events.add('sign-in-member'),
          ),
        ],
      ),
    );
    expect(
      find.text(
        'Ab 5 gesammelten Geschichten kannst du eigene schreiben. '
        'Sammle noch 1 Geschichte zum Freischalten.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Eigene Geschichten schreiben'));
    await tester.tap(
      find.text(
        'Freigeschaltet. Zum Schreiben brauchst du ein kostenloses Konto.',
      ),
    );
    await tester.tap(
      find.text('Teile eigene Fakten über Orte, die du entdeckst.'),
    );
    expect(events, <String>['sign-in', 'open']);
  });
}

void _never() {}
