import 'dart:async' show unawaited;

import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/shell/branch_cross_fade.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/app/shell/shell_tab_icon.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/challenges/presentation/pages/challenges_page.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_footer.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/story_player_bar.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Die App-Shell: schwebende Tab-Leiste, ein Navigationsstapel je Tab und
/// unterer Freiraum für scrollende Seiten.
///
/// Der Pfad hier spiegelt den Produktionspfad, wie
/// `docs/engineering/naming-and-files.md` es verlangt.
void main() {
  late _Deletion deletion;
  setUp(() => deletion = _Deletion());

  Future<void> pumpApp(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    List<Fact> facts = const <Fact>[],
    List<FactId> collected = const <FactId>[],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // P157: hier geht es um „Spielen“.
          newFeaturesProvider.overrideWithValue(const <NewFeature>{
            NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          // Vorbedingung, keine Erwartung: ohne diese Überschreibung ist der
          // Erstlauf offen, und die Weiche in `route_guards.dart` schickt die
          // App auf den Startbildschirm statt in die Shell. Die Tab-Leiste
          // gäbe es dann gar nicht.
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          // Vorbedingung, keine Erwartung: ohne diese Überschreibung
          // liegt das Tutorial-Overlay über der Shell und verschluckt jeden
          // Tipp auf die Tab-Leiste. Das Flag ist von `fact_has_launched`
          // unabhängig, ein zweites Override reicht also nicht.
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          // Reisebuch, Spielen und Akte lesen die Fakten. Ohne Override
          // wiederholt Riverpod den gescheiterten Abruf über Sekunden, und der
          // Test endet mit einem offenen Zeitgeber (siehe
          // `challenges_page_test.dart`).
          allFactsProvider.overrideWith((ref) async => facts),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(collected),
          ),
          accountDeletionProvider.overrideWith(() => deletion),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder tabLabel(String text) => find.descendant(
    of: find.byType(FloatingTabBar),
    matching: find.text(text),
  );

  int currentBranchIndex(WidgetTester tester) => tester
      .widget<StatefulNavigationShell>(find.byType(StatefulNavigationShell))
      .currentIndex;

  double layerOpacity(WidgetTester tester, ShellTab tab) => tester
      .widget<FadeTransition>(
        find
            .descendant(
              of: find.byKey(BranchCrossFade.layerKey(tab.index)),
              matching: find.byType(FadeTransition),
              skipOffstage: false,
            )
            .first,
      )
      .opacity
      .value;

  group('Tab-Leiste', () {
    testWidgets('zeigt die vier Beschriftungen aus chrome.jsx', (tester) async {
      await pumpApp(tester);

      // Seit dem Oktober-Stand der PWA (P37): `tab.facts` heißt
      // „Reisebuch", `tab.challenge` „Spielen" (`translations.jsx:13-16`,
      // gelesen in `chrome.jsx:65-66`).
      expect(find.byType(FloatingTabBar), findsOneWidget);
      for (final label in <String>['Karte', 'Reisebuch', 'Spielen', 'Profil']) {
        expect(tabLabel(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('folgt der gewählten Sprache statt fester Texte', (
      tester,
    ) async {
      await pumpApp(tester, language: AppLanguage.en);

      expect(tabLabel('Map'), findsOneWidget);
      expect(tabLabel('Travel book'), findsOneWidget);
      expect(tabLabel('Play'), findsOneWidget);
      expect(tabLabel('Profile'), findsOneWidget);
      expect(tabLabel('Karte'), findsNothing);
    });

    testWidgets('setzt den aktiven Eintrag auf Gewicht 900 und die übrigen '
        'auf 700', (tester) async {
      await pumpApp(tester);

      TextStyle styleOf(String label) =>
          tester.widget<Text>(tabLabel(label)).style!;

      // Glas-Leiste seit `286b4ab`, chrome.jsx:148 und :166-172.
      expect(styleOf('Karte').fontWeight, FontWeight.w900);
      // P57 (J45): Rot als Schrift ist `redText`, `red` misst 3,8 : 1.
      expect(styleOf('Karte').color, FactColors.light.redText);
      expect(styleOf('Karte').fontFamily, 'Nunito');
      expect(styleOf('Karte').fontSize, 11);

      for (final label in <String>['Reisebuch', 'Spielen', 'Profil']) {
        expect(styleOf(label).fontWeight, FontWeight.w700, reason: label);
        expect(styleOf(label).color, const Color(0xB3000000), reason: label);
      }
    });

    testWidgets('markiert genau das Icon des aktiven Tabs als gefüllt', (
      tester,
    ) async {
      await pumpApp(tester);

      final active = tester
          .widgetList<ShellTabIcon>(find.byType(ShellTabIcon))
          .map((icon) => icon.isActive)
          .toList();

      expect(active, <bool>[true, false, false, false]);
    });

    testWidgets('hält die Höhe aus chrome.jsx ein', (tester) async {
      // Flach wie ein Handy quer: im Standardfenster gälte die größere
      // Tabletschrift (P143), und schmal bräche die breite Testschrift um.
      tester.view
        ..physicalSize = const Size(800, 500)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(tester);

      // 6 + (2 + 30 + 3 + 12 + 2) + 6 Innenabstand, dazu 2x1 Rahmen ergibt
      // die Pille mit 63; die Spalte liegt mit 49 knapp über der Mindesthöhe
      // 48 (chrome.jsx:112, :145-147, :151, :168). Der Abstand nach unten
      // ist max(14, Safe Area), in der Testumgebung also 14.
      expect(
        tester.getSize(find.byType(FloatingTabBar)).height,
        moreOrLessEquals(77, epsilon: 0.01),
      );
      // Dieselbe Zahl noch einmal, diesmal gegen die beiden Konstanten. Sie
      // nagelt `nominalPillHeight` fest: dieser Wert ist der Ersatzwert des
      // Tutorial-Chrome, solange die Leiste noch nicht gemessen ist, und er
      // würde sonst still von der echten Pille wegdriften.
      expect(
        tester.getSize(find.byType(FloatingTabBar)).height,
        moreOrLessEquals(
          FloatingTabBar.minBottomInset + FloatingTabBar.nominalPillHeight,
          epsilon: 0.01,
        ),
      );
    });
  });

  group('Zweige', () {
    testWidgets('ein Tipp wechselt den Zweig und die gezeigte Seite', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(currentBranchIndex(tester), ShellTab.map.index);
      // Ein nie besuchter Zweig ist noch gar nicht aufgebaut.
      expect(find.byType(ProfilePage), findsNothing);

      await tester.tap(tabLabel('Profil'));
      await tester.pumpAndSettle();

      expect(currentBranchIndex(tester), ShellTab.profile.index);
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(
        tester.widget<Text>(tabLabel('Profil')).style!.fontWeight,
        FontWeight.w900,
      );
    });

    testWidgets('der Navigator eines Tabs überlebt den Wechsel', (
      tester,
    ) async {
      await pumpApp(tester);

      // Der nächstliegende Navigator über der Seite ist der des Zweigs. Bleibt
      // sein State über einen Tabwechsel derselbe, ist auch sein Routenstapel
      // derselbe: `StatefulShellRoute` hält die Zweige im IndexedStack am
      // Leben, statt sie neu aufzubauen.
      NavigatorState mapNavigator() => tester.state<NavigatorState>(
        find
            .ancestor(
              of: find.byType(MapPage),
              matching: find.byType(Navigator),
            )
            .first,
      );

      final before = mapNavigator();

      await tester.tap(tabLabel('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(tabLabel('Karte'));
      await tester.pumpAndSettle();

      expect(mapNavigator(), same(before));
      expect(currentBranchIndex(tester), ShellTab.map.index);
    });
  });

  // P32, `docs/rebuild/p32-tabs.md`: der aktive Tab wird erneut angetippt.
  group('Erneuter Tipp auf den aktiven Tab', () {
    testWidgets('Reisebuch: genau ein Tipp auf den aktiven Tab zählt', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(tabLabel('Reisebuch'));
      await tester.pumpAndSettle();
      int requests() => tester
          .widget<CollectionPage>(find.byType(CollectionPage))
          .overviewRequests;
      expect(requests(), 0, reason: 'der Wechsel selbst ist kein Tipp darauf');

      await tester.tap(tabLabel('Reisebuch'));
      await tester.pumpAndSettle();
      expect(requests(), 1);

      // Hin und zurück ist wieder ein Wechsel, kein erneuter Tipp.
      await tester.tap(tabLabel('Karte'));
      await tester.pumpAndSettle();
      await tester.tap(tabLabel('Reisebuch'));
      await tester.pumpAndSettle();
      expect(requests(), 1);
      expect(currentBranchIndex(tester), ShellTab.collection.index);
    });

    testWidgets('Spielen: der Zähler kommt bei der Seite an', (tester) async {
      await pumpApp(tester);

      await tester.tap(tabLabel('Spielen'));
      await tester.pumpAndSettle();
      await tester.tap(tabLabel('Spielen'));
      await tester.pumpAndSettle();
      await tester.tap(tabLabel('Spielen'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<ChallengesPage>(find.byType(ChallengesPage))
            .overviewRequests,
        2,
      );
    });

    testWidgets('Karte: eine offene Akte schließt, die Karte bleibt', (
      tester,
    ) async {
      await pumpApp(tester);
      GoRouter.of(tester.element(find.byType(MapPage))).go('/map/fact/1');
      await tester.pumpAndSettle();
      expect(find.byType(FactPage), findsOneWidget);

      await tester.tap(tabLabel('Karte'));
      await tester.pumpAndSettle();

      expect(find.byType(FactPage), findsNothing);
      expect(find.byType(MapPage), findsOneWidget);
      expect(currentBranchIndex(tester), ShellTab.map.index);
    });

    testWidgets('ein erneuter Tipp blendet nichts über', (tester) async {
      await pumpApp(tester);

      await tester.tap(tabLabel('Karte'));
      await tester.pump();
      await tester.pump(BranchCrossFade.duration ~/ 2);

      expect(layerOpacity(tester, ShellTab.map), 1);
    });
  });

  group('Überblenden beim Tabwechsel', () {
    testWidgets('der neue Tab blendet über dem alten ein', (tester) async {
      await pumpApp(tester);

      await tester.tap(tabLabel('Profil'));
      await tester.pump();
      await tester.pump(BranchCrossFade.duration ~/ 2);

      final double midway = layerOpacity(tester, ShellTab.profile);
      expect(midway, greaterThan(0));
      expect(midway, lessThan(1));
      // Der alte Tab liegt währenddessen voll deckend darunter, sonst
      // schiene der Hintergrund durch (das Aufblitzen, das `38a5ae3`
      // beseitigt hat).
      expect(find.byType(MapPage), findsOneWidget);
      expect(layerOpacity(tester, ShellTab.map), 1);

      await tester.pumpAndSettle();
      expect(layerOpacity(tester, ShellTab.profile), 1);
      expect(find.byType(MapPage), findsNothing, reason: 'jetzt offstage');
    });

    testWidgets('bei reduzierter Bewegung wechselt der Tab sofort', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpApp(tester);

      await tester.tap(tabLabel('Profil'));
      await tester.pump();

      expect(layerOpacity(tester, ShellTab.profile), 1);
      expect(find.byType(MapPage), findsNothing);
    });

    testWidgets('nach dem Überblenden nimmt nur der neue Tab Tipps an', (
      tester,
    ) async {
      await pumpApp(tester);

      await tester.tap(tabLabel('Profil'));
      await tester.pump();
      await tester.pump(BranchCrossFade.duration ~/ 2);

      // Schon während des Überblendens: der alte Tab ist nicht mehr
      // bedienbar.
      expect(find.byType(MapPage).hitTestable(), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePage).hitTestable(), findsOneWidget);
    });
  });

  // P115, am Emulator gesehen: Buch offen, im Profil eine Seite geöffnet und
  // geschlossen, zurück zum Buch. Flutter hatte Android zuletzt „hier gibt es
  // kein Zurück“ gemeldet, und die Taste schloss die App.
  testWidgets('Android fragt nach einem Tab-Wechsel weiter die App nach '
      'Zurück', (tester) async {
    final List<Object?> handlesBack = <Object?>[];
    final TestDefaultBinaryMessenger messenger =
        tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        handlesBack.add(call.arguments);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpApp(
      tester,
      facts: const <Fact>[
        Fact(
          id: FactId(1),
          content: FactText(title: 'Alter Peter'),
          city: FactCity('München'),
        ),
      ],
    );

    await tester.tap(tabLabel('Reisebuch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryBookSpine.spineKey('muenchen')));
    await tester.pumpAndSettle();
    await tester.tap(tabLabel('Profil'));
    await tester.pumpAndSettle();
    final NavigatorState profile = Navigator.of(
      tester.element(find.byType(ProfilePage)),
    );
    unawaited(
      profile.push(
        MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();
    profile.pop();
    await tester.pumpAndSettle();
    await tester.tap(tabLabel('Reisebuch'));
    await tester.pumpAndSettle();
    expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);

    expect(handlesBack.last, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(LibraryCoverView.coverKey), findsNothing);
  });

  // P123, E-82: der Lesemodus füllt den Bildschirm wie im Prototyp.
  testWidgets('beim Lesen sind die Reiter weg, die Zurück-Taste bringt sie '
      'wieder', (tester) async {
    await pumpApp(
      tester,
      facts: const <Fact>[
        Fact(
          id: FactId(1),
          content: FactText(title: 'Alter Peter'),
          city: FactCity('München'),
          categoryId: 'hist',
        ),
      ],
      collected: const <FactId>[FactId(1)],
    );
    // Eine Leiste mit Gestenstreifen: der Fuß der Seite bleibt darüber.
    tester.view.padding = FakeViewPadding(
      bottom: 34 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.reset);

    await tester.tap(tabLabel('Reisebuch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryBookSpine.spineKey('muenchen')));
    await tester.pumpAndSettle();
    final Finder toChapters = find.byKey(LibraryCoverView.chaptersKey);
    await tester.ensureVisible(toChapters);
    await tester.pumpAndSettle();
    await tester.tap(toChapters);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingTabBar), findsOneWidget);

    final Finder chapter = find.byKey(LibraryChaptersView.chapterKey('hist'));
    await tester.ensureVisible(chapter);
    await tester.pumpAndSettle();
    await tester.tap(chapter);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingTabBar), findsNothing);
    final double screen =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(tester.getRect(find.byType(LibraryReaderFooter)).bottom, screen);
    expect(
      tester.getRect(find.byKey(LibraryReaderFooter.nextKey)).bottom,
      lessThanOrEqualTo(screen - 34),
    );

    // P131b: der Mini-Player steht hier ohne Reiter darunter.
    expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
    await tester.tap(find.byKey(LibraryReaderView.listenKey));
    await tester.pumpAndSettle();
    final Rect player = tester.getRect(find.byKey(StoryPlayerBar.barKey));
    expect(player.bottom, lessThanOrEqualTo(screen - 34));
    expect(
      tester.getRect(find.byKey(LibraryReaderFooter.nextKey)).bottom,
      lessThanOrEqualTo(player.top),
    );
    await tester.tap(find.byKey(StoryPlayerBar.closeKey));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LibraryChaptersView), findsOneWidget);
    expect(find.byType(FloatingTabBar), findsOneWidget);
  });

  // P117, J116.
  group('Zurück-Taste an der Wurzel eines Tabs', () {
    final List<String> platformCalls = <String>[];

    setUp(() {
      platformCalls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            platformCalls.add(call.method);
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    bool leftTheApp() => platformCalls.contains('SystemNavigator.pop');

    for (final String tab in <String>['Reisebuch', 'Spielen', 'Profil']) {
      testWidgets('$tab: erst zur Karte, dann aus der App', (tester) async {
        await pumpApp(tester);
        await tester.tap(tabLabel(tab));
        await tester.pumpAndSettle();
        expect(currentBranchIndex(tester), isNot(ShellTab.map.index));

        await back(tester);
        expect(currentBranchIndex(tester), ShellTab.map.index);
        expect(find.byType(MapPage).hitTestable(), findsOneWidget);
        expect(leftTheApp(), isFalse);

        await back(tester);
        expect(leftTheApp(), isTrue);
      });
    }

    testWidgets('ein offenes Blatt geht zuerst zu, der Tab bleibt', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(tabLabel('Profil'));
      await tester.pumpAndSettle();
      unawaited(
        showModalBottomSheet<void>(
          context: tester.element(find.byType(ProfilePage)),
          useRootNavigator: true,
          builder: (_) => const Text('BLATT'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('BLATT'), findsOneWidget);

      await back(tester);
      expect(find.text('BLATT'), findsNothing);
      expect(currentBranchIndex(tester), ShellTab.profile.index);

      await back(tester);
      expect(currentBranchIndex(tester), ShellTab.map.index);
      expect(leftTheApp(), isFalse);
    });

    testWidgets('eine Seite im Tab geht zuerst zu', (tester) async {
      await pumpApp(tester);
      await tester.tap(tabLabel('Profil'));
      await tester.pumpAndSettle();
      unawaited(
        Navigator.of(
          tester.element(find.byType(ProfilePage)),
        ).push(MaterialPageRoute<void>(builder: (_) => const Text('SEITE'))),
      );
      await tester.pumpAndSettle();

      await back(tester);
      expect(find.text('SEITE'), findsNothing);
      expect(currentBranchIndex(tester), ShellTab.profile.index);
      await back(tester);
      expect(currentBranchIndex(tester), ShellTab.map.index);
    });

    testWidgets('das Buch geht erst zu, dann kommt die Karte', (tester) async {
      await pumpApp(
        tester,
        facts: const <Fact>[
          Fact(
            id: FactId(1),
            content: FactText(title: 'Alter Peter'),
            city: FactCity('München'),
          ),
        ],
      );
      await tester.tap(tabLabel('Reisebuch'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryBookSpine.spineKey('muenchen')));
      await tester.pumpAndSettle();

      await back(tester);
      expect(find.byKey(LibraryCoverView.coverKey), findsNothing);
      expect(currentBranchIndex(tester), ShellTab.collection.index);
      await back(tester);
      expect(currentBranchIndex(tester), ShellTab.map.index);
      expect(leftTheApp(), isFalse);
    });

    testWidgets('während das Konto gelöscht wird, tut die Taste nichts', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(tabLabel('Profil'));
      await tester.pumpAndSettle();
      deletion.show(AccountDeletionStatus.offline);
      await tester.pumpAndSettle();
      expect(find.text('Dein Konto besteht noch'), findsOneWidget);

      await back(tester);
      expect(currentBranchIndex(tester), ShellTab.profile.index);
      expect(leftTheApp(), isFalse);
    });

    testWidgets(
      'auf dem iPhone bleibt alles, wie es war',
      (tester) async {
        await pumpApp(tester);
        await tester.tap(tabLabel('Profil'));
        await tester.pumpAndSettle();

        await back(tester);
        expect(currentBranchIndex(tester), ShellTab.profile.index);
        expect(leftTheApp(), isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  group('Freiraum unter dem Inhalt', () {
    testWidgets('der Rumpf bekommt unten so viel Platz wie die Leiste hoch '
        'ist', (tester) async {
      await pumpApp(tester);

      final barHeight = tester.getSize(find.byType(FloatingTabBar)).height;
      final pageContext = tester.element(find.byType(MapPage));

      // Damit reicht eine ListView ohne eigenes `padding` von selbst bis über
      // die Leiste hinaus, ohne dass die Seite die Leiste kennen muss.
      expect(MediaQuery.paddingOf(pageContext).bottom, barHeight);
    });
  });
}

/// Ein Löschen, dessen Stand der Test vorgibt.
class _Deletion extends AccountDeletionNotifier {
  @override
  AccountDeletionStatus build() => AccountDeletionStatus.idle;

  void show(AccountDeletionStatus status) => state = status;

  @override
  Future<void> settlePending() async {}
}
