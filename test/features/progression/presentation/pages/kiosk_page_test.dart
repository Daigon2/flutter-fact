import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../fake_kiosk_repository.dart';

/// Der Stand des Servers: das Guthaben, das der Kiosk-Fake nach einem Kauf
/// führt, sonst [coins]. Nach einem Kauf liest die App neu (P70).
class _Progress implements ProgressRepository {
  _Progress(this.coins, this.kiosk, {this.offline = false});

  int coins;
  final bool offline;
  final FakeKioskRepository kiosk;

  @override
  Future<ProgressSnapshot> read(String userId) async => offline
      ? throw const ProgressUnavailable('SocketException')
      : ProgressSnapshot(
          coinBalance: kiosk.catalogs[userId]?.coinBalance ?? coins,
          xp: 60,
          score: 0,
        );
}

/// Der Kiosk (P44b).
void main() {
  setUpAll(loadAppFonts);

  const String anna = 'anna';
  late FakeKioskRepository kiosk;
  late List<String> events;

  setUp(() {
    kiosk = FakeKioskRepository();
    events = <String>[];
  });

  Future<void> pump(
    WidgetTester tester, {
    String? account = anna,
    int coins = 1000,
    bool progressOffline = false,
    ThemeData? theme,
    AppLanguage language = AppLanguage.de,
    FakeKioskRepository? repository,
    KioskFigureBuilder? figureBuilder,
    Widget? Function(String itemKey)? effectPreview,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1800) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    kiosk.catalogs[anna] ??= FakeKioskRepository.accountCatalog(coins: coins);
    await tester.pumpWidget(
      ProviderScope(
        retry: (int count, Object error) => null,
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          loadRecoveryProbeProvider.overrideWithValue(() async => false),
          progressionAccountProvider.overrideWithValue(account),
          progressRepositoryProvider.overrideWithValue(
            _Progress(coins, repository ?? kiosk, offline: progressOffline),
          ),
          kioskRepositoryProvider.overrideWithValue(repository ?? kiosk),
          if (effectPreview != null)
            kioskEffectPreviewProvider.overrideWithValue(effectPreview),
        ],
        // Ein echter Router: das Kaufblatt schließt mit `context.pop()`
        // (ADR-004).
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  body: KioskPage(
                    onClose: () => events.add('close'),
                    onSignIn: () => events.add('sign-in'),
                    cityNames: const <String, String>{'muenchen': 'München'},
                    figureBuilder: figureBuilder,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String slot, String? key) async {
    final Finder button = find.byKey(KioskPage.rowButtonKey(slot, key));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('P44c: die 3D-Figur trägt das Angezogene und probiert an', (
    tester,
  ) async {
    kiosk.equipments[anna] = const KioskEquipment(
      version: 1,
      itemsBySlot: <String, String>{'head': 'head_cap_blue'},
    );
    final List<Map<String, String>> built = <Map<String, String>>[];
    await pump(
      tester,
      figureBuilder: (Map<String, String> itemsBySlot) {
        built.add(itemsBySlot);
        return SizedBox(key: ValueKey<String>('figur-${built.length}'));
      },
    );
    expect(built.last, <String, String>{'head': 'head_cap_blue'});
    // Ohne 3D steht hier das Symbol; mit ihr nicht.
    expect(findSymbol(BookSymbols.figureMale), findsNothing);

    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'shirt', 'shirt_navy');
    expect(find.text('SO SIEHT ES AUS'), findsOneWidget);
    expect(
      built,
      anyElement(
        equals(<String, String>{
          'head': 'head_cap_blue',
          'shirt': 'shirt_navy',
        }),
      ),
    );
    // Anprobieren zieht nichts an.
    expect(kiosk.calls.where((String c) => c.startsWith('equip:')), isEmpty);
  });

  testWidgets('ein Preis über tausend steht mit Komma da (P121, E-560)', (
    tester,
  ) async {
    kiosk.catalogs[anna] = const KioskCatalog(
      level: 1,
      coinBalance: 2000,
      items: <KioskItem>[
        KioskItem(
          id: 'id-shirt_gold',
          key: 'shirt_gold',
          slot: 'shirt',
          price: 1500,
          minLevel: 1,
        ),
      ],
    );
    await pump(tester, language: AppLanguage.en, coins: 2000);
    expect(findSymbolText('2,000'), findsOneWidget);
    expect(find.textContaining('1,500 coins'), findsOneWidget);
    await tapButton(tester, 'shirt', 'shirt_gold');
    expect(find.textContaining('for 1,500 coins?'), findsOneWidget);
    expect(find.textContaining('1500'), findsNothing);
  });

  testWidgets('der Rückknopf heißt „Zurück“, denn hierher führen viele Wege '
      '(P121, E-563)', (tester) async {
    await pump(tester);
    expect(find.text('‹ Profil'), findsNothing);
    await tester.tap(find.text('‹ Zurück'));
    expect(events, <String>['close']);
  });

  testWidgets('ein Knopf im Hinweiskasten ist ein eigener Knopf für '
      'Vorleser (P121, E-566)', (tester) async {
    await pump(tester, account: null);
    final SemanticsNode node = tester.getSemantics(find.text('Anmelden'));
    expect(node.label, 'Anmelden');
    tester.semantics.tap(find.semantics.byLabel('Anmelden'));
    await tester.pump();
    expect(events, <String>['sign-in']);
  });

  testWidgets('P44c: Einband und Rahmen probiert die Figur nicht an', (
    tester,
  ) async {
    final List<Map<String, String>> built = <Map<String, String>>[];
    await pump(
      tester,
      figureBuilder: (Map<String, String> itemsBySlot) {
        built.add(itemsBySlot);
        return const SizedBox();
      },
    );
    await tester.tap(find.byKey(KioskPage.tabKey('book')));
    await tester.pumpAndSettle();
    final int before = built.length;
    await tapButton(tester, 'cover', 'cover_linen');
    expect(find.text('SO SIEHT ES AUS'), findsOneWidget);
    expect(built.length, before);
  });

  testWidgets('P131e: wer im Kiosk war, bekommt den Hinweis auf der Karte '
      'nicht mehr', (tester) async {
    await pump(tester);
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(KioskPage)),
    );
    expect(container.read(kioskNudgeStoreProvider).wasShown(anna), isTrue);
  });

  testWidgets('P131h: ein Sticker sagt, auf welchen Band er kommt und auf '
      'welchem er klebt', (tester) async {
    kiosk.catalogs[anna] = const KioskCatalog(
      level: 1,
      coinBalance: 1000,
      items: <KioskItem>[
        KioskItem(
          id: 'id-sticker_muc',
          key: 'sticker_muc',
          slot: 'sticker',
          price: 80,
          minLevel: 1,
        ),
      ],
    );
    await pump(tester);
    await tester.tap(find.byKey(KioskPage.tabKey('book')));
    await tester.pumpAndSettle();
    final Finder row = find.byKey(KioskPage.rowKey('sticker_muc'));
    await tester.ensureVisible(row);
    Finder inRow(String text) =>
        find.descendant(of: row, matching: find.textContaining(text));
    expect(inRow('Für deinen Band München'), findsOneWidget);

    await tapButton(tester, 'sticker', 'sticker_muc');
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();
    expect(inRow('Klebt auf deinem Band München'), findsOneWidget);
  });

  testWidgets('das Kaufblatt zeigt Spur und Funkeln, wie die Karte sie '
      'zeichnet (E-639)', (tester) async {
    await pump(
      tester,
      effectPreview: (String key) =>
          key == 'shirt_navy' ? null : Text('Vorschau $key'),
    );
    await tester.tap(find.byKey(KioskPage.tabKey('map')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spur'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'trail', 'trail_dots');
    expect(find.text('Vorschau trail_dots'), findsOneWidget);
  });

  testWidgets('P44d: unter jeder Abteilung die Erklärung der PWA', (
    tester,
  ) async {
    String sub() =>
        tester.widget<WholeWordText>(find.byKey(KioskPage.categorySubKey)).text;
    await pump(tester);
    expect(
      sub(),
      'Was du hier kaufst, trägt dein Avatar auf der Karte bei jedem Schritt.',
    );
    for (final (String tab, String expected) in <(String, String)>[
      ('map', 'Spuren und Effekte, die beim Gehen und Sammeln erscheinen.'),
      (
        'book',
        // P121, E-639: Sticker sind noch Entwürfe, der Kiosk hat keine.
        'Ein Einband gilt für alle Bände.',
      ),
      ('profile', 'Rahmen und Titel stehen in deinem Profil.'),
    ]) {
      await tester.ensureVisible(find.byKey(KioskPage.tabKey(tab)));
      await tester.tap(find.byKey(KioskPage.tabKey(tab)));
      await tester.pumpAndSettle();
      expect(sub(), expected, reason: tab);
    }
    // Kein „später“ mehr, unter keiner Abteilung (J60, P44d).
    expect(find.textContaining('mit einem der nächsten Updates'), findsNothing);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  testWidgets('E-871: ein angeschnittener Reiter rollt beim Wählen ganz ins '
      'Bild, die Seite bleibt stehen', (tester) async {
    await pump(tester);
    tester.view.physicalSize = const Size(390, 700) * 3;
    await tester.pumpAndSettle();
    final Finder last = find.byKey(KioskPage.tabKey('profile'));
    final Rect cut = tester.getRect(last);
    expect(cut.left, lessThan(380));
    expect(cut.right, greaterThan(390));
    await tester.tapAt(Offset(cut.left + 5, cut.center.dy));
    await tester.pumpAndSettle();
    final Rect whole = tester.getRect(last);
    expect(whole.right, lessThanOrEqualTo(390));
    expect(whole.top, cut.top);
  });

  testWidgets('P44d: englisch ebenso', (tester) async {
    await pump(tester, language: AppLanguage.en);
    expect(
      tester.widget<WholeWordText>(find.byKey(KioskPage.categorySubKey)).text,
      'Your avatar wears whatever you buy here, everywhere you go on the map.',
    );
    await tester.tap(find.byKey(KioskPage.tabKey('map')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WholeWordText>(find.byKey(KioskPage.categorySubKey)).text,
      'Trails and effects that show up while you walk and collect.',
    );
    await tester.tap(find.byKey(KioskPage.tabKey('book')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WholeWordText>(find.byKey(KioskPage.categorySubKey)).text,
      'A cover applies to every volume.',
    );
  });

  testWidgets('ein Gast sieht alles, kaufen führt zur Anmeldung', (
    tester,
  ) async {
    await pump(tester, account: null);
    expect(
      find.text(
        'Kaufen geht mit einem Konto. Ansehen kannst du alles auch so.',
      ),
      findsOneWidget,
    );
    expect(findSymbolText('1.000'), findsNothing);
    expect(find.text('T-Shirt'), findsOneWidget);
    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('T-Shirt Waldgrün'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);

    await tapButton(tester, 'shirt', 'shirt_navy');
    expect(find.text('SO SIEHT ES AUS'), findsOneWidget);
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();
    expect(events, <String>['sign-in']);
    expect(kiosk.buys, isEmpty);
  });

  testWidgets('kaufen: Preis des Servers, Guthaben danach, Teil angezogen', (
    tester,
  ) async {
    await pump(tester);
    expect(findSymbolText('1.000'), findsOneWidget);
    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();

    await tapButton(tester, 'shirt', 'shirt_navy');
    expect(
      find.text('T-Shirt Marineblau für 100 Coins kaufen?'),
      findsOneWidget,
    );
    expect(find.text('Du hast 1.000 Coins.'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();

    expect(kiosk.buys.single.shownPrice, 100);
    expect(find.text('SO SIEHT ES AUS'), findsNothing);
    expect(
      findSymbolText('T-Shirt Marineblau gehört jetzt dir'),
      findsOneWidget,
    );
    expect(findSymbolText('900'), findsOneWidget);
    expect(kiosk.calls, contains('equip:$anna:shirt:id-shirt_navy'));
    expect(findSymbolText('Ausgewählt'), findsOneWidget);
  });

  testWidgets('ein geänderter Preis wird gezeigt, nichts gebucht', (
    tester,
  ) async {
    kiosk.onBuy = (_, int price) =>
        price == 100 ? const KioskPriceChanged(120) : null;
    await pump(tester);
    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();
    kiosk.catalogs[anna] = KioskCatalog(
      level: 1,
      coinBalance: 1000,
      items: <KioskItem>[
        for (final KioskItem item in FakeKioskRepository.accountCatalog().items)
          item.key == 'shirt_navy'
              ? KioskItem(
                  id: item.id,
                  key: item.key,
                  slot: item.slot,
                  price: 120,
                )
              : item,
      ],
    );
    await tapButton(tester, 'shirt', 'shirt_navy');
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Der Preis hat sich gerade geändert, er liegt jetzt bei 120 Coins. '
        'Abgebucht wurde nichts.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('T-Shirt Marineblau für 120 Coins kaufen?'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();
    expect(kiosk.buys.last.shownPrice, 120);
  });

  testWidgets('ohne Antwort: noch einmal mit derselben Operation', (
    tester,
  ) async {
    kiosk.onBuy = (_, _) => const KioskUnreachable('ClientException');
    await pump(tester);
    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'shirt', 'shirt_navy');
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Der Kauf kam nicht durch. Versuch es noch einmal, doppelt bezahlst '
        'du nicht.',
      ),
      findsOneWidget,
    );
    expect(find.text('Noch einmal versuchen'), findsOneWidget);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);

    kiosk.onBuy = null;
    await tester.tap(find.byKey(KioskPage.sheetActionKey));
    await tester.pumpAndSettle();
    expect(kiosk.buys, hasLength(2));
    expect(kiosk.buys[1].operationId, kiosk.buys[0].operationId);
  });

  testWidgets('zu wenig Münzen: was fehlt, ohne Kaufknopf', (tester) async {
    await pump(tester, coins: 120);
    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'shirt', 'shirt_gold');
    expect(
      find.text('Dir fehlen noch 1.380 Coins. Sammle 28 weitere Geschichten.'),
      findsOneWidget,
    );
    expect(find.byKey(KioskPage.sheetActionKey), findsNothing);
  });

  group('E-350: genau ein Coin (P123)', () {
    for (final (AppLanguage language, String heard, String line)
        in <(AppLanguage, String, String)>[
          (AppLanguage.de, 'Kontostand: 1 Coin', 'Du hast 1 Coin.'),
          (AppLanguage.en, 'Balance: 1 coin', 'You have 1 coin.'),
        ]) {
      testWidgets('Kopf und Kaufblatt in der Einzahl (${language.code})', (
        tester,
      ) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        kiosk.catalogs[anna] = _oneCoinCatalog(price: 1);
        await pump(tester, coins: 1, language: language);
        expect(find.bySemanticsLabel(heard), findsOneWidget);

        await tester.tap(
          find.text(AppStrings.of(language).text('kiosk.slot.shirt')),
        );
        await tester.pumpAndSettle();
        await tapButton(tester, 'shirt', 'shirt_navy');
        expect(find.text(line), findsOneWidget);
        semantics.dispose();
      });
    }

    testWidgets('fehlt genau einer, steht auch das in der Einzahl', (
      tester,
    ) async {
      kiosk.catalogs[anna] = _oneCoinCatalog(price: 2);
      await pump(tester, coins: 1);
      await tester.tap(find.text('T-Shirt'));
      await tester.pumpAndSettle();
      await tapButton(tester, 'shirt', 'shirt_navy');
      expect(
        find.text('Dir fehlt noch 1 Coin. Sammle eine weitere Geschichte.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('die Bühne der Figur ist 290 Pixel hoch, die Figur füllt sie '
      '(P123)', (tester) async {
    await pump(
      tester,
      figureBuilder: (_) => const SizedBox.expand(key: Key('figur')),
    );
    final Size stage = tester.getSize(
      find.byKey(const Key('kiosk-figure-stage')),
    );
    expect(stage.height, 290);
    expect(stage.width, 340);
    final Size figure = tester.getSize(find.byKey(const Key('figur')));
    expect(figure.height, greaterThan(260));
    // Das Seitenverhältnis des Kartenmarkers, sonst steht sie gestaucht.
    expect(figure.width / figure.height, closeTo(0.72, 0.01));
  });

  testWidgets('E-330: ist der Münzstand unbekannt, rechnet das Blatt keinen '
      'Fehlbetrag aus', (tester) async {
    await pump(tester, coins: 120, progressOffline: true);
    expect(findSymbolText('0'), findsNothing);
    await tester.tap(find.text('T-Shirt'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'shirt', 'shirt_gold');
    expect(
      find.text('Wie viele Coins du hast, ist gerade nicht bekannt.'),
      findsOneWidget,
    );
    expect(find.textContaining('Dir fehlen'), findsNothing);
    expect(find.byKey(KioskPage.sheetActionKey), findsOneWidget);
  });

  testWidgets('unter dem Level gesperrt, mit Grund', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Mantel'));
    await tester.pumpAndSettle();
    expect(
      findSymbolText('Ab Level 5 · Einheimischer\n$symbolPlace 2.500'),
      findsOneWidget,
    );
    await tapButton(tester, 'coat', 'coat_explorer');
    expect(find.textContaining('Kaufbar ab Level 5'), findsOneWidget);
    expect(find.byKey(KioskPage.sheetActionKey), findsNothing);
  });

  testWidgets('ein eigenes Teil anziehen und zurück auf Standard', (
    tester,
  ) async {
    kiosk.catalogs[anna] = KioskCatalog(
      level: 1,
      coinBalance: 1000,
      items: <KioskItem>[
        for (final KioskItem item in FakeKioskRepository.accountCatalog().items)
          item.copyWith(owned: item.key == 'cover_ink'),
      ],
    );
    await pump(tester);
    await tester.tap(find.byKey(KioskPage.tabKey('book')));
    await tester.pumpAndSettle();
    expect(find.text('Gehört dir'), findsOneWidget);
    await tapButton(tester, 'cover', 'cover_ink');
    expect(kiosk.calls.last, 'equip:$anna:cover:id-cover_ink');
    await tapButton(tester, 'cover', null);
    expect(kiosk.calls.last, 'equip:$anna:cover:null');
  });

  testWidgets('englisch und dunkel', (tester) async {
    await pump(tester, language: AppLanguage.en, theme: FactTheme.dark());
    expect(find.text('Shop'), findsOneWidget);
    await tester.tap(find.text('T-shirt'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Navy T-shirt'), findsOneWidget);
    expect(
      find.text(
        'Your avatar wears whatever you buy here, everywhere you go on the map.',
      ),
      findsOneWidget,
    );
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  testWidgets('kein Netz beim Laden: Hinweis und neuer Versuch', (
    tester,
  ) async {
    final _FailingCatalog failing = _FailingCatalog(kiosk);
    await pump(tester, repository: failing);
    expect(
      find.text('Der Kiosk ließ sich nicht laden. Hast du gerade Netz?'),
      findsOneWidget,
    );
    failing.fail = false;
    await tester.tap(find.text('Noch einmal versuchen'));
    await tester.pumpAndSettle();
    expect(find.text('T-Shirt'), findsOneWidget);
  });
}

class _FailingCatalog extends FakeKioskRepository {
  _FailingCatalog(this._inner);

  final FakeKioskRepository _inner;
  bool fail = true;

  @override
  Future<KioskCatalog> catalog(String? account) async {
    if (fail) {
      throw const KioskUnreachable('SocketException');
    }
    return _inner.catalog(account);
  }
}

/// Ein Katalog mit einem einzigen Teil, das [price] kostet, und einem Coin.
KioskCatalog _oneCoinCatalog({required int price}) => KioskCatalog(
  level: 1,
  coinBalance: 1,
  items: <KioskItem>[
    for (final KioskItem item in FakeKioskRepository.accountCatalog().items)
      if (item.slot == 'shirt' || item.slot == 'head')
        KioskItem(id: item.id, key: item.key, slot: item.slot, price: price),
  ],
);
