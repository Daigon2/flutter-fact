import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/application/library_kiosk_look.dart';
import 'package:fact_app/features/collection/application/library_providers.dart';
import 'package:fact_app/features/collection/domain/entities/last_read.dart';
import 'package:fact_app/features/collection/domain/repositories/last_city_count_store.dart';
import 'package:fact_app/features/collection/domain/repositories/last_read_store.dart';
import 'package:fact_app/features/collection/presentation/pages/collection_page.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_gap_row.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_header_card.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_more_cities.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_footer.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_saved_section.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_shelf_view.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';

/// Der Reiseführer als ganzer Bildschirm.
///
/// Überschrieben werden die **Blätter** und nicht `libraryShelfProvider`:
/// `allFactsProvider` und `collectedFactsStoreProvider`. Sonst prüfte dieser
/// Test nur, dass drei Widgets nebeneinander stehen, und nicht, dass die
/// Verdrahtung von den Fakten bis zum Buchrücken trägt.
void main() {
  setUpAll(loadAppFonts);

  Fact factWith({
    required int id,
    String? city,
    String category = 'hist',
    String? title,
  }) => Fact(
    id: FactId(id),
    categoryId: category,
    content: FactText(title: title ?? 'Titel $id'),
    city: city == null ? null : FactCity(city),
  );

  Future<void> pumpPage(
    WidgetTester tester, {
    List<Fact> facts = const <Fact>[],
    List<int> collected = const <int>[],
    List<int> saved = const <int>[],
    ValueChanged<Fact>? onOpenUncollected,
    AppLanguage language = AppLanguage.de,
    Widget? medalSlot,
    int medalsEarned = 0,
    ThemeData? theme,
    ValueChanged<String>? onFindOnMap,
    Set<String> introCities = const <String>{},
    ValueChanged<String>? onReplayIntro,
    Widget? Function(String cityKey)? readSlotFor,
    LibraryCover? cover,
    LastReadStore? lastRead,
    String? currentCityKey,
    ValueChanged<bool>? onReadingChanged,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1800) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          allFactsProvider.overrideWith((ref) async => facts),
          libraryCoverProvider.overrideWithValue(cover),
          lastReadStoreProvider.overrideWithValue(
            lastRead ?? InMemoryLastReadStore(),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(collected.map(FactId.new).toList()),
          ),
          savedFactsStoreForAccountProvider.overrideWith(
            (ref, String? account) =>
                InMemoryCollectedFactsStore(saved.map(FactId.new).toList()),
          ),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: Scaffold(
            body: CollectionPage(
              onOpenUncollected: onOpenUncollected,
              medalSlot: medalSlot,
              medalsEarned: medalsEarned,
              onFindOnMap: onFindOnMap,
              introCities: introCities,
              onReplayIntro: onReplayIntro,
              readSlotFor: readSlotFor,
              currentCityKey: currentCityKey,
              onReadingChanged: onReadingChanged,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Öffnet einen Band, aus dem Regal oder unter „weitere Städte“.
  Future<void> openVolume(WidgetTester tester, String key) async {
    final Finder spine = find.byKey(LibraryBookSpine.spineKey(key));
    if (spine.evaluate().isEmpty) {
      await tester.tap(find.byKey(LibraryMoreCities.toggleKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryMoreCities.cityKey(key)));
    } else {
      await tester.tap(spine);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('E-330: ohne Netz steht die letzte Städtezahl im Kopf, sonst '
      'ein Strich', (tester) async {
    Future<void> pumpOffline(int? remembered) async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          retry: (int count, Object error) => null,
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
            allFactsProvider.overrideWith(
              (ref) async => throw StateError('offline'),
            ),
            collectedFactsStoreProvider.overrideWithValue(
              InMemoryCollectedFactsStore(<FactId>[FactId(1)]),
            ),
            lastCityCountStoreProvider.overrideWithValue(
              _RememberedCities(remembered),
            ),
          ],
          child: MaterialApp(
            theme: FactTheme.light(),
            home: const Scaffold(body: CollectionPage(medalsEarned: null)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpOffline(3);
    expect(find.text('3 Städte'), findsOneWidget);
    expect(find.text('– Medaillen'), findsOneWidget);

    await pumpOffline(null);
    expect(find.text('– Städte'), findsOneWidget);
  });

  testWidgets('während des Ladens steht nur der Ladekreis da', (tester) async {
    // **Ein `Completer`, der nie erfüllt wird**, und nicht `settle: false`:
    // ein `async`-Override ist nach dem ersten Mikrotask fertig, und
    // `pumpWidget` führt Mikrotasks aus. Der Ladezustand wäre schon im ersten
    // Bild vorbei. Dasselbe Vorgehen wie in `fact_page_test.dart`.
    tester.view
      ..physicalSize = const Size(390, 1800) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          allFactsProvider.overrideWith(
            (ref) => Completer<List<Fact>>().future,
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(body: CollectionPage()),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(CollectionPage.loadingKey), findsOneWidget);
    expect(find.byType(LibraryShelfView), findsNothing);
  });

  testWidgets('E-337: der Kopf zählt wie die Bücher, auch wenn ein '
      'gesammelter Fakt nicht mehr zu sehen ist', (tester) async {
    // Nummer 9 ist da, aber sein Autor blockiert: kein Buch zeigt ihn.
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München', title: 'Der Löwe'),
        factWith(id: 2, city: 'Rom', title: 'Die Wölfin'),
      ],
      collected: <int>[1, 2, 9],
    );
    expect(
      tester
          .widget<LibraryHeaderCard>(find.byType(LibraryHeaderCard))
          .collectedCount,
      2,
    );
  });

  group('Gemerkt (P09c)', () {
    final List<Fact> facts = <Fact>[
      factWith(id: 1, city: 'München', title: 'Der Löwe'),
      factWith(id: 2, city: 'München', title: 'Das Tor'),
      factWith(id: 3, city: 'Rom', title: 'Die Wölfin'),
    ];

    testWidgets('ohne Gemerktes steht da, wie es geht', (tester) async {
      await pumpPage(tester, facts: facts);
      expect(find.byKey(LibrarySavedSection.emptyKey), findsOneWidget);
    });

    testWidgets('die Reihenfolge ist die des Merkens, Unbekanntes fehlt '
        'still', (tester) async {
      await pumpPage(tester, facts: facts, saved: <int>[3, 99, 1]);

      expect(find.byKey(LibrarySavedSection.emptyKey), findsNothing);
      expect(find.byKey(LibrarySavedSection.rowKey(99)), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(LibrarySavedSection.rowKey(3))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(LibrarySavedSection.rowKey(1))).dy,
        ),
      );
    });

    testWidgets('auf Englisch heißt die Stadt Munich', (tester) async {
      await pumpPage(
        tester,
        facts: facts,
        saved: <int>[1],
        language: AppLanguage.en,
      );
      expect(
        find.descendant(
          of: find.byKey(LibrarySavedSection.rowKey(1)),
          matching: find.textContaining('Munich · '),
        ),
        findsOneWidget,
      );
    });

    testWidgets('gesammelt öffnet das Buch, zurück geht es in die '
        'Bibliothek', (tester) async {
      await pumpPage(
        tester,
        facts: facts,
        saved: <int>[2],
        collected: <int>[1, 2],
        onOpenUncollected: (_) => fail('gehört ins Buch'),
      );
      await tester.tap(find.byKey(LibrarySavedSection.rowKey(2)));
      await tester.pumpAndSettle();

      expect(find.byType(LibraryReaderView), findsOneWidget);
      expect(
        tester
            .widget<LibraryReaderView>(find.byType(LibraryReaderView))
            .page
            .fact
            .id,
        const FactId(2),
      );
      tester
          .widget<LibraryReaderView>(find.byType(LibraryReaderView))
          .onBack!();
      await tester.pumpAndSettle();
      expect(find.byType(LibraryShelfView), findsOneWidget);
    });

    testWidgets('nicht gesammelt öffnet die Akte über der Karte', (
      tester,
    ) async {
      final List<Fact> opened = <Fact>[];
      await pumpPage(
        tester,
        facts: facts,
        saved: <int>[2],
        collected: <int>[1],
        onOpenUncollected: opened.add,
      );
      await tester.tap(find.byKey(LibrarySavedSection.rowKey(2)));
      await tester.pumpAndSettle();

      expect(opened.single.id, const FactId(2));
      expect(find.byType(LibraryReaderView), findsNothing);
    });
  });

  testWidgets('„nächste“ im Mini-Player blättert mit, Blättern beendet die '
      'Stimme (P131b)', (tester) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München', title: 'Der Löwe'),
        factWith(id: 2, city: 'München', title: 'Der Turm'),
        factWith(id: 4, city: 'München', title: 'Das Tor', category: 'myth'),
        factWith(id: 3, city: 'Rom', title: 'Die Wölfin'),
      ],
      saved: <int>[1],
      collected: <int>[1, 2, 3, 4],
    );
    FactId shown() => tester
        .widget<LibraryReaderView>(find.byType(LibraryReaderView))
        .page
        .fact
        .id;
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(CollectionPage)),
    );
    final FactSpeechNotifier story = container.read(
      factSpeechProvider.notifier,
    );
    FactSpeechStatus status() => container.read(factSpeechProvider);

    await tester.tap(find.byKey(LibrarySavedSection.rowKey(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryReaderView.listenKey));
    await tester.pumpAndSettle();
    expect(status().factId, const FactId(1));

    // Durch alle Kapitel der Stadt, aber nicht in die nächste Stadt.
    await story.next();
    await tester.pumpAndSettle();
    expect(shown(), const FactId(2));
    expect(status().isSpeaking(const FactId(2)), isTrue);
    await story.next();
    await tester.pumpAndSettle();
    expect(shown(), const FactId(4));
    expect(status().hasNext, isFalse);

    // Wer von Hand blättert, will die Seite davor nicht mehr hören.
    final LibraryReaderView reader = tester.widget(
      find.byType(LibraryReaderView),
    );
    reader.onOpenFact(const FactId(2));
    await tester.pumpAndSettle();
    expect(shown(), const FactId(2));
    expect(status().isOpen, isFalse);

    // Liegt eine andere Seite offen, bleibt sie liegen.
    await tester.tap(find.byKey(LibraryReaderView.listenKey));
    await tester.pumpAndSettle();
    tester.widget<LibraryReaderView>(find.byType(LibraryReaderView)).onBack!();
    await tester.pumpAndSettle();
    await story.next();
    await tester.pumpAndSettle();
    expect(status().factId, const FactId(4));
    expect(find.byType(LibraryReaderView), findsNothing);
  });

  // P131e, R9: die Quelle zeigt bei einer falschen Kennung „Diese Seite fehlt“.
  // Hier öffnet nur eine geladene Geschichte den Leser. Übrig bleibt, dass sie
  // verschwindet, während sie offen ist.
  testWidgets('verschwindet die offene Seite, steht das Verzeichnis da', (
    tester,
  ) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München', title: 'Der Löwe'),
        factWith(id: 2, city: 'München', title: 'Der Turm'),
      ],
      saved: <int>[1],
      collected: <int>[1, 2],
    );
    await tester.tap(find.byKey(LibrarySavedSection.rowKey(1)));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryReaderView), findsOneWidget);

    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(CollectionPage)),
    );
    container.read(collectedFactsProvider.notifier).state = const <FactId>[
      FactId(2),
    ];
    await tester.pumpAndSettle();

    expect(find.byType(LibraryReaderView), findsNothing);
    expect(find.byType(LibraryChaptersView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // P123, E-80.
  group('Weiterlesen', () {
    final List<Fact> facts = <Fact>[
      factWith(id: 1, city: 'München', title: 'Der Löwe'),
      factWith(id: 2, city: 'München', title: 'Das Tor', category: 'myth'),
      factWith(id: 3, city: 'Rom', title: 'Die Wölfin'),
    ];

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    FactId shown(WidgetTester tester) => tester
        .widget<LibraryReaderView>(find.byType(LibraryReaderView))
        .page
        .fact
        .id;

    testWidgets('fehlt, solange nichts gelesen ist', (tester) async {
      await pumpPage(tester, facts: facts, collected: <int>[1, 2, 3]);
      expect(find.byKey(CollectionPage.continueKey), findsNothing);
      await openVolume(tester, 'muenchen');
      expect(find.byKey(LibraryCoverView.continueKey), findsNothing);
    });

    testWidgets('im Regal öffnet es die Seite und führt '
        'dorthin zurück', (tester) async {
      final InMemoryLastReadStore store = InMemoryLastReadStore();
      await store.write(null, const LastRead(2, offset: 40));
      await pumpPage(
        tester,
        facts: facts,
        collected: <int>[1, 2, 3],
        lastRead: store,
      );
      final Finder row = find.byKey(CollectionPage.continueKey);
      expect(
        find.descendant(of: row, matching: find.text('Das Tor')),
        findsOneWidget,
      );
      expect(find.text('WEITERLESEN'), findsOneWidget);
      expect(
        tester.getBottomLeft(row).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(LibraryShelfView)).dy),
      );
      await expectMeetsGuidelines(tester);

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(shown(tester), const FactId(2));
      expect(
        tester
            .widget<LibraryReaderView>(find.byType(LibraryReaderView))
            .initialOffset,
        40,
      );
      expect(find.text('S. 2 / 2'), findsOneWidget);

      await back(tester);
      expect(find.byType(LibraryShelfView), findsOneWidget);
    });

    testWidgets('auf dem Deckel nur für die eigene Stadt, zurück geht es auf '
        'den Deckel', (tester) async {
      final InMemoryLastReadStore store = InMemoryLastReadStore();
      await store.write(null, const LastRead(2));
      await pumpPage(
        tester,
        facts: facts,
        collected: <int>[1, 2, 3],
        lastRead: store,
      );
      await openVolume(tester, 'rom');
      expect(find.byKey(LibraryCoverView.continueKey), findsNothing);
      await back(tester);

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.continueKey));
      await tester.pumpAndSettle();
      expect(shown(tester), const FactId(2));
      await back(tester);
      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
    });

    testWidgets('jede aufgeschlagene Seite ist die neue Stelle', (
      tester,
    ) async {
      final InMemoryLastReadStore store = InMemoryLastReadStore();
      await store.write(null, const LastRead(1, offset: 30));
      await pumpPage(
        tester,
        facts: facts,
        collected: <int>[1, 2, 3],
        lastRead: store,
      );
      await tester.tap(find.byKey(CollectionPage.continueKey));
      await tester.pumpAndSettle();
      expect(store.read(null)?.factId, 1);

      await tester.tap(find.byKey(LibraryReaderFooter.nextKey));
      await tester.pumpAndSettle();
      expect(store.read(null), const LastRead(2));

      await back(tester);
      expect(
        find.descendant(
          of: find.byKey(CollectionPage.continueKey),
          matching: find.text('Das Tor'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('P123: ohne Sammlung steht das Buch der Stadt auf der Karte im '
      'Regal', (tester) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'Rom'),
      ],
      currentCityKey: 'rom',
    );
    expect(find.byKey(LibraryBookSpine.spineKey('rom')), findsOneWidget);
    expect(find.byKey(LibraryBookSpine.spineKey('muenchen')), findsNothing);
    expect(find.text('0 Städte'), findsOneWidget);
  });

  testWidgets('E-82: die Seite meldet, wann gelesen wird', (tester) async {
    final List<bool> reading = <bool>[];
    await pumpPage(
      tester,
      facts: <Fact>[factWith(id: 1, city: 'München')],
      collected: <int>[1],
      onReadingChanged: reading.add,
    );
    await openVolume(tester, 'muenchen');
    await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
    await tester.pumpAndSettle();
    expect(reading, <bool>[false]);

    await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
    await tester.pumpAndSettle();
    expect(reading, <bool>[false, true]);

    await tester.tap(find.byKey(LibraryReaderView.backKey));
    await tester.pumpAndSettle();
    expect(reading, <bool>[false, true, false]);
    expect(find.byType(LibraryChaptersView), findsOneWidget);
  });

  testWidgets('danach stehen Kopfkarte, Regal und die Medaillen', (
    tester,
  ) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'München'),
        factWith(id: 3, city: 'Rom'),
      ],
      collected: <int>[1],
      medalSlot: const Text('MEDAILLEN-PLATZ'),
      medalsEarned: 2,
    );

    expect(find.byKey(CollectionPage.loadingKey), findsNothing);
    expect(find.byKey(LibraryHeaderCard.cardKey), findsOneWidget);
    expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
    // Die Medaillen ersetzen die Trophäenzeile (P23, E-95).
    expect(
      find.descendant(
        of: find.byKey(CollectionPage.medalsKey),
        matching: find.text('MEDAILLEN-PLATZ'),
      ),
      findsOneWidget,
    );
    expect(find.text('2 Medaillen'), findsOneWidget);
  });

  testWidgets('Barrierefreiheit: Kopfkarte und Regal (P20)', (tester) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'München'),
        factWith(id: 3, city: 'Rom'),
      ],
      collected: <int>[1],
      medalsEarned: 2,
    );
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  testWidgets('Barrierefreiheit dunkel, mit Weimar (J47)', (tester) async {
    // Weimar ist die eine Stadt mit dunkler Schrift auf dem Rücken.
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'Weimar'),
        factWith(id: 3, city: 'Rom'),
      ],
      collected: <int>[1, 2],
      medalsEarned: 2,
      theme: FactTheme.dark(),
    );
    expect(find.byKey(LibraryBookSpine.spineKey('weimar')), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  testWidgets('ohne Medaillen-Platz kein leerer Rahmen', (tester) async {
    await pumpPage(tester);

    expect(find.byKey(CollectionPage.medalsKey), findsNothing);
  });

  testWidgets('die Zahlen der Kopfkarte kommen aus den Daten', (tester) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'München'),
        factWith(id: 3, city: 'Rom'),
      ],
      collected: <int>[1, 3],
    );

    expect(find.text('2 Geschichten\naus deinen Städten'), findsOneWidget);
    expect(find.text('2 Städte'), findsOneWidget);
  });

  testWidgets('jede Stadt mit Gesammeltem bekommt einen Band, in Regalfolge', (
    tester,
  ) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'Rom'),
        factWith(id: 2, city: 'München'),
        factWith(id: 3, city: 'Bologna'),
        factWith(id: 4, city: 'Weimar'),
      ],
      collected: <int>[1, 2, 3],
    );

    expect(find.byType(LibraryBookSpine), findsNWidgets(3));
    expect(find.text('1 weitere Stadt entdecken'), findsOneWidget);
    expect(find.text('3 Städte'), findsOneWidget);
    // Die Regalfolge der Quelle: München ist Band 1, Rom Band 2, Bologna
    // Band 8.
    final double muenchen = tester
        .getTopLeft(find.byKey(LibraryBookSpine.spineKey('muenchen')))
        .dx;
    final double rom = tester
        .getTopLeft(find.byKey(LibraryBookSpine.spineKey('rom')))
        .dx;
    final double bologna = tester
        .getTopLeft(find.byKey(LibraryBookSpine.spineKey('bologna')))
        .dx;

    expect(muenchen, lessThan(rom));
    expect(rom, lessThan(bologna));
  });

  testWidgets('P44d: der Einband färbt jeden Band im Regal', (tester) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 3, city: 'Rom'),
      ],
      collected: <int>[1, 3],
      cover: const LibraryCover(from: '#1F2A44', to: '#0E1424'),
    );

    for (final String key in <String>['muenchen', 'rom']) {
      final BoxDecoration box =
          tester
                  .widget<Container>(find.byKey(LibraryBookSpine.spineKey(key)))
                  .decoration!
              as BoxDecoration;
      expect((box.gradient! as LinearGradient).colors, const <Color>[
        Color(0xFF0E1424),
        Color(0xFF1F2A44),
        Color(0xFF1F2A44),
        Color(0xFF1F2A44),
      ], reason: key);
    }
  });

  testWidgets('der Zähler auf dem Rücken zählt nur die eigene Stadt', (
    tester,
  ) async {
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2, city: 'München'),
        factWith(id: 3, city: 'Rom'),
      ],
      collected: <int>[1, 3],
    );

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('ein Fakt ohne Stadt steht in keinem Band, zählt aber mit', (
    tester,
  ) async {
    // Die Kopfzahl ist die Zahl der gesammelten Fakten, nicht die Summe der
    // Bände. Ein Fakt ohne Stadt ist gesammelt und hat trotzdem kein Regal.
    await pumpPage(
      tester,
      facts: <Fact>[
        factWith(id: 1, city: 'München'),
        factWith(id: 2),
      ],
      collected: <int>[1, 2],
    );

    expect(find.byType(LibraryBookSpine), findsOneWidget);
    expect(find.text('2 Geschichten\naus deinen Städten'), findsOneWidget);
    expect(find.text('1 Stadt'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
  });

  testWidgets('ohne Fakten steht ein leeres Regal, kein Fehlertext', (
    tester,
  ) async {
    await pumpPage(tester);

    expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
    expect(find.byType(LibraryBookSpine), findsNothing);
    expect(find.byKey(LibraryShelfView.emptySlotKey(0, 0)), findsOneWidget);
    expect(find.text('0 Geschichten\naus deinen Städten'), findsOneWidget);
    expect(find.text('0 Städte'), findsOneWidget);
  });

  testWidgets('ohne Netz endet das Laden im Fehler mit Knopf (E-141)', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 1800) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    bool online = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          // Eine `Exception`, damit Riverpod wie am Gerät wiederholt.
          allFactsProvider.overrideWith(
            (ref) async => online
                ? <Fact>[factWith(id: 1, city: 'München')]
                : throw const FactBackendUnreachable(code: 'offline'),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(body: CollectionPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.byKey(CollectionPage.loadingKey), findsNothing);
    expect(
      find.textContaining(
        AppStrings.of(AppLanguage.de).text('library.loadFailed'),
      ),
      findsOneWidget,
    );
    // Wie viele es sind, weiß hier niemand (E-681).
    final String tapHint = AppStrings.of(
      AppLanguage.de,
    ).text('wallet.shelfTap');
    expect(find.text('0 Bände'), findsNothing);
    expect(find.text(tapHint), findsNothing);

    online = true;
    await tester.tap(find.byKey(CollectionPage.retryKey));
    await tester.pumpAndSettle();

    expect(find.byType(LibraryBookSpine), findsOneWidget);
    expect(find.text('1 Band'), findsOneWidget);
    expect(find.text(tapHint), findsOneWidget);
    expect(find.byKey(CollectionPage.retryKey), findsNothing);
  });

  testWidgets('ein Fehlschlag zeigt das leere Regal', (tester) async {
    // Parität: scheitert in der PWA das Laden, bleibt `window.FACTS` leer
    // (`app.jsx:227`) und das Regal zeigt Leerplätze.
    //
    // **Der Fehler ist bewusst ein `StateError` und keine `Exception`.**
    // `ProviderContainer.defaultRetry` wiederholt einen gescheiterten
    // `FutureProvider` zehnmal über rund 38 Sekunden und nimmt dabei nur
    // `Error` und `ProviderException` aus. Mit einer `Exception` stünde der
    // Zustand nicht still: er wechselte zwischen Fehler und Ladekreis, und
    // jeder Zeitgeber überlebte das Ende des Tests. Ein `Error` hält ihn
    // fest, und geprüft wird genau das, was der Bildschirm im Fehlerzustand
    // zeigt.
    //
    // Am Gerät gilt die andere Seite: `FactFailure implements Exception`,
    // dort flackert es eine halbe Minute. Das steht bei
    // `factOverlayProvider` und gilt hier genauso.
    tester.view
      ..physicalSize = const Size(390, 1800) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          allFactsProvider.overrideWith(
            (ref) => Future<List<Fact>>.error(StateError('kaputt')),
          ),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(),
          ),
        ],
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(body: CollectionPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
    expect(find.byType(LibraryBookSpine), findsNothing);
  });

  testWidgets('ein Sammelvorgang setzt Kopfzahl und Zähler hoch', (
    tester,
  ) async {
    // **Die Wache über `watch` statt `read`.** Ohne sie bliebe das Regal auf
    // dem Stand des ersten Aufbaus stehen, und der Nutzer sähe seinen eben
    // gesammelten Fakt nicht.
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        allFactsProvider.overrideWith(
          (ref) async => <Fact>[
            factWith(id: 1, city: 'München'),
            factWith(id: 2, city: 'München'),
          ],
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(),
        ),
      ],
    );
    addTearDown(container.dispose);

    tester.view
      ..physicalSize = const Size(390, 1800) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: FactTheme.light(),
          home: const Scaffold(body: CollectionPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('0 Geschichten\naus deinen Städten'), findsOneWidget);

    await container.read(collectedFactsProvider.notifier).collect(FactId(1));
    await tester.pumpAndSettle();

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('1 Geschichte\naus deinen Städten'), findsOneWidget);
  });

  group('Der Weg zum Cover, Schritt 46', () {
    testWidgets('ein Tipp auf einen Rücken schlägt den Band auf', (
      tester,
    ) async {
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'München'),
          factWith(id: 2, city: 'Rom'),
        ],
      );

      expect(find.byKey(LibraryCoverView.coverKey), findsNothing);

      await openVolume(tester, 'rom');

      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
      // Der aufgeschlagene Band ist der angetippte und nicht der erste.
      expect(find.text('Rom'), findsOneWidget);
      expect(find.byKey(LibraryShelfView.boxKey), findsNothing);
    });

    testWidgets('der Zurück-Weg führt in die Bibliothek', (tester) async {
      await pumpPage(tester, facts: <Fact>[factWith(id: 1, city: 'München')]);

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.backKey));
      await tester.pumpAndSettle();

      expect(find.byKey(LibraryCoverView.coverKey), findsNothing);
      expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
    });

    testWidgets('die Kapitelzahl des Covers kommt aus den Fakten', (
      tester,
    ) async {
      // Drei Kategorien in München, zwei davon angefangen. Gezählt wird, was
      // angefangen ist, nicht was existiert.
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'München', category: 'hist'),
          factWith(id: 2, city: 'München', category: 'arch'),
          factWith(id: 3, city: 'München', category: 'myth'),
          factWith(id: 4, city: 'Rom', category: 'fun'),
        ],
        collected: <int>[1, 2, 4],
      );

      await openVolume(tester, 'muenchen');

      expect(
        find.descendant(
          of: find.byKey(LibraryCoverView.statKey('chapters')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      // Die Geschichten-Kachel zählt die Stadt und nicht die ganze Sammlung:
      // Rom hat einen dritten gesammelten Fakt, der hier nicht mitzählt.
      expect(
        find.descendant(
          of: find.byKey(LibraryCoverView.statKey('stories')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ein Band ohne Kapiteldaten zeigt eine Null und wartet nicht', (
      tester,
    ) async {
      // Die Kapitelzahl ist eine zweite Abfrage. Wartete das Cover auf sie,
      // flackerte der ganze Deckel für eine von drei Zahlen.
      await pumpPage(tester, facts: <Fact>[factWith(id: 1, city: 'München')]);

      await openVolume(tester, 'muenchen');

      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(LibraryCoverView.statKey('chapters')),
          matching: find.text('0'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Reisebuch-Reste (P63)', () {
    testWidgets('die Lücke im leeren Band und im Inhaltsverzeichnis nennt '
        'den Band', (tester) async {
      final List<String> asked = <String>[];
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'Rom'),
          factWith(id: 2, city: 'München'),
          factWith(id: 3, city: 'München'),
        ],
        collected: <int>[2],
        onFindOnMap: asked.add,
      );

      await openVolume(tester, 'rom');
      expect(find.byKey(LibraryCoverView.chaptersKey), findsNothing);
      await tester.tap(find.byKey(LibraryGapRow.buttonKey));
      expect(asked, <String>['rom']);

      await tester.tap(find.byKey(LibraryCoverView.backKey));
      await tester.pumpAndSettle();
      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      expect(
        find.text('1 Geschichte in München wartet noch auf dich'),
        findsOneWidget,
      );
      expect(find.text('2 in der Stadt'), findsOneWidget);
      await tester.tap(find.byKey(LibraryGapRow.buttonKey));
      expect(asked, <String>['rom', 'muenchen']);
    });

    testWidgets('Intro und „Schon gelesen“ nur für ihre Stadt', (tester) async {
      final List<String> intros = <String>[];
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'Rom'),
          factWith(id: 2, city: 'München'),
        ],
        collected: <int>[1, 2],
        introCities: <String>{'muenchen'},
        onReplayIntro: intros.add,
        readSlotFor: (String key) =>
            key == 'muenchen' ? const Text('gelesen in München') : null,
      );

      await openVolume(tester, 'rom');
      expect(find.byKey(LibraryCoverView.introKey), findsNothing);
      expect(find.text('gelesen in München'), findsNothing);

      await tester.tap(find.byKey(LibraryCoverView.backKey));
      await tester.pumpAndSettle();
      await openVolume(tester, 'muenchen');
      expect(find.text('gelesen in München'), findsOneWidget);
      await tester.tap(find.byKey(LibraryCoverView.introKey));
      expect(intros, <String>['muenchen']);
    });
  });

  group('Der Weg zum Inhaltsverzeichnis, Schritt 47', () {
    testWidgets('vom Deckel führt „Buch aufschlagen“ in die Kapitelliste', (
      tester,
    ) async {
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'München', category: 'hist'),
          factWith(id: 2, city: 'München', category: 'arch'),
        ],
        collected: <int>[1],
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();

      expect(find.byKey(LibraryChaptersView.headerKey), findsOneWidget);
      expect(find.byKey(LibraryCoverView.coverKey), findsNothing);
      // Das Kapitel mit dem gesammelten Fakt ist offen, das andere nicht.
      expect(find.text('Historisch'), findsOneWidget);
      expect(
        find.text('Noch nicht entdeckt · 1 Geschichte wartet'),
        findsOneWidget,
      );
    });

    testWidgets('vom Inhaltsverzeichnis führt der Weg auf denselben Deckel', (
      tester,
    ) async {
      // **Deshalb hält der Bildschirm zwei Felder und nicht eins.** Mit einem
      // einzigen Zustand landete man hier im Regal statt auf dem Buchdeckel
      // der Stadt, die man eben offen hatte.
      await pumpPage(tester, facts: <Fact>[factWith(id: 1, city: 'Rom')]);

      await openVolume(tester, 'rom');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.backKey));
      await tester.pumpAndSettle();

      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
      expect(find.byKey(LibraryShelfView.boxKey), findsNothing);
      expect(find.text('Rom'), findsOneWidget);
    });

    testWidgets('die Kapitel gehören der Stadt, nicht der ganzen Sammlung', (
      tester,
    ) async {
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'München', category: 'hist'),
          factWith(id: 2, city: 'Rom', category: 'myth'),
          factWith(id: 3, city: 'Rom', category: 'fun'),
        ],
        collected: <int>[1, 2],
      );

      await openVolume(tester, 'rom');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();

      // Rom hat Mythos und Fun, aber kein Historisch.
      expect(
        find.byKey(LibraryChaptersView.chapterKey('myth')),
        findsOneWidget,
      );
      expect(find.byKey(LibraryChaptersView.chapterKey('fun')), findsOneWidget);
      expect(find.byKey(LibraryChaptersView.chapterKey('hist')), findsNothing);
      // Und das Kapitel „Fun" ist verschlossen, weil sein Fakt nicht
      // gesammelt ist.
      expect(find.text('Mythos'), findsOneWidget);
      expect(
        find.text('Noch nicht entdeckt · 1 Geschichte wartet'),
        findsOneWidget,
      );
    });

    testWidgets('eine Kapitelkarte öffnet den Lesemodus', (tester) async {
      await pumpPage(
        tester,
        facts: <Fact>[factWith(id: 1, city: 'München', title: 'Alter Peter')],
        collected: <int>[1],
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
      await tester.pumpAndSettle();

      expect(find.byType(LibraryReaderView), findsOneWidget);
      expect(find.text('Alter Peter'), findsOneWidget);
      expect(find.byKey(LibraryChaptersView.headerKey), findsNothing);
    });

    testWidgets('P60: eine aufgeschlagene Seite zählt für die Lese-Serie, '
        'das Inhaltsverzeichnis nicht', (tester) async {
      await pumpPage(
        tester,
        facts: <Fact>[factWith(id: 1, city: 'München', title: 'Alter Peter')],
        collected: <int>[1],
      );
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(CollectionPage)),
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      expect(container.read(readDaysProvider), isEmpty);

      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
      await tester.pumpAndSettle();
      expect(container.read(readDaysProvider), hasLength(1));
    });

    testWidgets('J130: ein Kapitel öffnet seine erste Seite, und zwar die '
        'zuerst gesammelte', (tester) async {
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 7, city: 'München', title: 'Später gesammelt'),
          factWith(id: 41, city: 'München', title: 'Zuerst gesammelt'),
        ],
        collected: <int>[41, 7],
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
      await tester.pumpAndSettle();

      expect(find.text('Zuerst gesammelt'), findsOneWidget);
      expect(find.text('S. 1 / 2'), findsOneWidget);
    });

    testWidgets('J130: Blättern geht über das Kapitel hinaus, die Seitenzahl '
        'ist die aus dem Inhaltsverzeichnis', (tester) async {
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(
            id: 1,
            city: 'München',
            title: 'Mythos eins',
            category: 'myth',
          ),
          factWith(id: 2, city: 'München', title: 'Hist eins'),
          factWith(
            id: 3,
            city: 'München',
            title: 'Mythos zwei',
            category: 'myth',
          ),
          factWith(id: 4, city: 'München', title: 'Hist zwei'),
        ],
        collected: <int>[1, 2, 3, 4],
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      final Finder myth = find.byKey(LibraryChaptersView.chapterKey('myth'));
      expect(
        find.descendant(of: myth, matching: find.textContaining('S. 3')),
        findsOneWidget,
      );
      await tester.tap(myth);
      await tester.pumpAndSettle();
      expect(find.text('Mythos eins'), findsOneWidget);
      expect(find.text('S. 3 / 4'), findsOneWidget);

      await tester.tap(find.byKey(LibraryReaderFooter.previousKey));
      await tester.pumpAndSettle();
      expect(find.text('Hist zwei'), findsOneWidget);
      expect(find.text('S. 2 / 4'), findsOneWidget);
    });

    testWidgets('der Weg aus dem Lesemodus führt auf die Kapitelliste', (
      tester,
    ) async {
      await pumpPage(
        tester,
        facts: <Fact>[factWith(id: 1, city: 'München')],
        collected: <int>[1],
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryReaderView.backKey));
      await tester.pumpAndSettle();

      expect(find.byKey(LibraryChaptersView.headerKey), findsOneWidget);
      expect(find.byType(LibraryReaderView), findsNothing);
    });

    testWidgets('ein verschlossenes Kapitel öffnet nichts', (tester) async {
      // `onOpenChapter` ist dort `null`, die Karte nimmt keinen Tipp an.
      await pumpPage(
        tester,
        facts: <Fact>[
          factWith(id: 1, city: 'München'),
          factWith(id: 2, city: 'München', category: 'myth'),
        ],
        collected: <int>[1],
      );

      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('myth')));
      await tester.pumpAndSettle();

      expect(find.byType(LibraryReaderView), findsNothing);
      expect(find.byKey(LibraryChaptersView.headerKey), findsOneWidget);
    });
  });

  // P32: der Reisebuch-Tab wird erneut angetippt. Die Shell zählt das und
  // reicht die Zahl als `overviewRequests` herein; die Seite kennt die Shell
  // nicht. `screen-wallet.jsx:1744-1754`: Leser zu, `view = 'library'`.
  // P115, am Emulator gesehen: die Zurück-Taste schloss aus jeder Stufe des
  // Buchs die ganze App. Sie geht jetzt denselben Weg wie „Zurück“ im Bild.
  group('Die Zurück-Taste von Android (P115)', () {
    late List<String> platformCalls;

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    setUp(() {
      platformCalls = <String>[];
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

    testWidgets('geht Stufe für Stufe bis ins Regal und dann aus der App', (
      tester,
    ) async {
      await pumpPage(
        tester,
        facts: <Fact>[factWith(id: 1, city: 'München')],
        collected: <int>[1],
      );
      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryReaderView), findsOneWidget);

      await back(tester);
      expect(find.byKey(LibraryChaptersView.headerKey), findsOneWidget);
      await back(tester);
      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
      await back(tester);
      expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
      expect(platformCalls, isNot(contains('SystemNavigator.pop')));

      await back(tester);
      expect(platformCalls, contains('SystemNavigator.pop'));
    });

    testWidgets('aus „Gemerkt“ geht es zurück ins Regal', (tester) async {
      await pumpPage(
        tester,
        facts: <Fact>[factWith(id: 1, city: 'München')],
        collected: <int>[1],
        saved: <int>[1],
      );
      await tester.tap(find.byKey(LibrarySavedSection.rowKey(1)));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryReaderView), findsOneWidget);

      await back(tester);
      expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
    });
  });

  group('Erneuter Tipp auf den Tab führt in die Bibliothek', () {
    late _OverviewCounter requests;

    Future<void> pumpCounted(WidgetTester tester) async {
      requests = _OverviewCounter();
      addTearDown(requests.dispose);
      tester.view
        ..physicalSize = const Size(390, 1800) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(AppLanguage.de),
            ),
            allFactsProvider.overrideWith(
              (ref) async => <Fact>[factWith(id: 1, city: 'München')],
            ),
            collectedFactsStoreProvider.overrideWithValue(
              InMemoryCollectedFactsStore(<FactId>[FactId(1)]),
            ),
          ],
          child: MaterialApp(
            theme: FactTheme.light(),
            home: Scaffold(
              body: ListenableBuilder(
                listenable: requests,
                builder: (context, _) =>
                    CollectionPage(overviewRequests: requests.value),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('vom Deckel', (tester) async {
      await pumpCounted(tester);
      await openVolume(tester, 'muenchen');
      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);

      requests.bump();
      await tester.pumpAndSettle();

      expect(find.byKey(LibraryCoverView.coverKey), findsNothing);
      expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);
    });

    testWidgets('aus dem Lesemodus, und der nächste Band beginnt vorn', (
      tester,
    ) async {
      await pumpCounted(tester);
      await openVolume(tester, 'muenchen');
      await tester.tap(find.byKey(LibraryCoverView.chaptersKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryChaptersView.chapterKey('hist')));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryReaderView), findsOneWidget);

      requests.bump();
      await tester.pumpAndSettle();

      expect(find.byType(LibraryReaderView), findsNothing);
      expect(find.byKey(LibraryShelfView.boxKey), findsOneWidget);

      // Der Leser ist ganz zu, nicht nur verdeckt: derselbe Band öffnet
      // wieder auf dem Deckel.
      await openVolume(tester, 'muenchen');
      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
    });

    testWidgets('ein Neuaufbau mit demselben Zähler lässt den Band offen', (
      tester,
    ) async {
      await pumpCounted(tester);
      await openVolume(tester, 'muenchen');

      // Derselbe Wert, also kein erneuter Tipp: zum Beispiel ein Neuaufbau
      // nach einem Sprachwechsel.
      requests.rebuild();
      await tester.pumpAndSettle();

      expect(find.byKey(LibraryCoverView.coverKey), findsOneWidget);
    });
  });
}

/// Der Zähler der Shell im Kleinen: [bump] ist ein erneuter Tipp, [rebuild]
/// ein Neuaufbau ohne Tipp.
class _OverviewCounter extends ChangeNotifier {
  int value = 0;

  void bump() {
    value++;
    notifyListeners();
  }

  void rebuild() => notifyListeners();
}

class _RememberedCities implements LastCityCountStore {
  const _RememberedCities(this.count);

  final int? count;

  @override
  int? read(String? account) => count;

  @override
  Future<void> write(String? account, int count) async {}
}
