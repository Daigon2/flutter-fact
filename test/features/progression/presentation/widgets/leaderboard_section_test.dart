import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/presentation/widgets/leaderboard_section.dart';
import 'package:fact_app/features/progression/presentation/widgets/player_card_sheet.dart';
import 'package:fact_app/features/progression/presentation/widgets/ranked_medal_badge.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';
import '../../fake_kiosk_repository.dart';
import '../../fake_leaderboard_repository.dart';

/// Rangliste und Spielerkarte, `RnkLeaderboard` und `RnkPlayerCard` in
/// `screen-profil.jsx:17-226` (P10, Filter P24).
void main() {
  setUpAll(loadAppFonts);

  const RankedPlayer anna = RankedPlayer(
    handle: 'handle-anna',
    username: 'anna',
    score: 120,
    rank: 1,
    medals: <RankedMedal>[RankedMedal(key: 'nightowl', title: 'Nachtwächter')],
  );
  const RankedPlayer ben = RankedPlayer(
    handle: 'handle-ben',
    username: 'ben',
    score: 120,
    rank: 1,
  );
  const RankedPlayer cleo = RankedPlayer(
    handle: 'handle-cleo',
    username: 'cleo',
    score: 1,
    rank: 3,
  );
  const RankedPlayer far = RankedPlayer(
    handle: 'handle-far',
    username: 'weit_hinten',
    score: 10,
    rank: 12345,
  );

  late FakeLeaderboardRepository repository;
  late ProviderContainer container;
  String? account;

  setUp(() {
    account = 'konto-1';
    repository = FakeLeaderboardRepository()
      ..players = <RankedPlayer>[anna, ben, cleo];
  });

  Future<void> pumpSection(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    ThemeData? theme,
    List<RankingCity> cities = const <RankingCity>[],
    Map<String, String> worn = const <String, String>{},
    bool onSection = false,
    PlayerCardActions? playerActions,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        leaderboardRepositoryProvider.overrideWithValue(repository),
        progressionAccountProvider.overrideWith((ref) => account),
        kioskRepositoryProvider.overrideWithValue(
          FakeKioskRepository()
            ..equipments['konto-1'] = KioskEquipment(
              version: 1,
              itemsBySlot: worn,
            ),
        ),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  // P67: im Profil steht die Rangliste auf `surface2`
                  // (`ProfileSection`), ohne [onSection] auf `bg`.
                  backgroundColor: onSection
                      ? context.factColors.surface2
                      : null,
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(30),
                    child: LeaderboardSection(
                      cities: cities,
                      playerActions: playerActions,
                    ),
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

  void switchTo(String? next) {
    account = next;
    container.invalidate(progressionAccountProvider);
  }

  testWidgets('Plätze, Namen und Punkte, bei Gleichstand zweimal Platz 1', (
    tester,
  ) async {
    await pumpSection(tester);

    expect(find.text('anna'), findsOneWidget);
    expect(find.text('ben'), findsOneWidget);
    expect(find.text('🥇'), findsNWidgets(2));
    expect(find.text('🥈'), findsNothing);
    expect(find.text('🥉'), findsOneWidget);
    expect(find.text('120 Punkte'), findsNWidgets(2));
    expect(find.text('1 Punkt'), findsOneWidget);
    // `score` sind Punkte; „120 Geschichten“ wäre falsch.
    expect(find.textContaining('120 Geschichten'), findsNothing);
  });

  group('wofür es Punkte gibt (E-636)', () {
    const Map<AppLanguage, ({String points, String week, String all})> texts =
        <AppLanguage, ({String points, String week, String all})>{
          AppLanguage.de: (
            points:
                'Jede gesammelte Geschichte bringt 10 Punkte, Rätsel keine.',
            week: 'Jeden Montag beginnt die Woche für alle wieder bei null.',
            all: 'Gesamt',
          ),
          AppLanguage.en: (
            points:
                'Every story you collect earns 10 points. Puzzles don’t earn '
                'any.',
            week: 'Every Monday the weekly list starts again from zero.',
            all: 'All time',
          ),
        };
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('${language.code}: ein Satz, für die Woche einer mehr', (
        tester,
      ) async {
        final ({String points, String week, String all}) text =
            texts[language]!;
        await pumpSection(tester, language: language);
        expect(find.text('${text.points} ${text.week}'), findsOneWidget);

        await tester.tap(find.text(text.all));
        await tester.pumpAndSettle();
        expect(find.text(text.points), findsOneWidget);
        expect(find.textContaining(text.week), findsNothing);
      });
    }
  });

  group('Filter (P24)', () {
    const CityId berlinId = CityId('berlin');
    const List<RankingCity> cities = <RankingCity>[
      RankingCity(id: berlinId, name: 'Berlin'),
      RankingCity(id: CityId('rom'), name: 'Rom'),
    ];
    const LeaderboardFilter berlinAll = LeaderboardFilter(
      period: RankingPeriod.allTime,
      city: berlinId,
    );

    bool isSelected(WidgetTester tester, String label) =>
        tester
            .getSemantics(find.bySemanticsLabel(label))
            .flagsCollection
            .isSelected ==
        Tristate.isTrue;

    testWidgets('Woche und global sind vorgewählt, wie in der PWA', (
      tester,
    ) async {
      await pumpSection(tester, cities: cities);

      for (final String label in <String>[
        'Woche',
        'Gesamt',
        'Global',
        'Berlin',
        'Rom',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(isSelected(tester, 'Woche'), isTrue);
      expect(isSelected(tester, 'Global'), isTrue);
      expect(isSelected(tester, 'Gesamt'), isFalse);
      expect(repository.topFilters, <LeaderboardFilter>[
        LeaderboardFilter.initial,
      ]);
    });

    testWidgets('E-269: Woche und Gesamt stehen nebeneinander', (tester) async {
      await pumpSection(tester);

      final Rect week = tester.getRect(find.bySemanticsLabel('Woche'));
      final Rect allTime = tester.getRect(find.bySemanticsLabel('Gesamt'));
      expect(allTime.top, week.top);
      expect(allTime.left, greaterThan(week.right));
      expect(week.height, greaterThanOrEqualTo(48));
    });

    testWidgets('Stadt und Zeitraum laden ihre Liste und den eigenen Platz '
        'darin', (tester) async {
      repository
        ..boards[berlinAll] = <RankedPlayer>[cleo]
        ..ownBoards[('konto-1', berlinAll)] = far;
      await pumpSection(tester, cities: cities);

      await tester.tap(find.text('Berlin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gesamt'));
      await tester.pumpAndSettle();

      expect(repository.topFilters.last, berlinAll);
      expect(repository.ownFilters.last, berlinAll);
      expect(find.text('cleo'), findsOneWidget);
      expect(find.text('anna'), findsNothing);
      expect(find.text('Dein Rang'), findsOneWidget);
      expect(find.text('12345'), findsOneWidget);
      expect(isSelected(tester, 'Berlin'), isTrue);
      expect(isSelected(tester, 'Gesamt'), isTrue);
    });

    testWidgets('beim Wechsel steht nicht die alte Liste unter dem neuen '
        'Knopf', (tester) async {
      await pumpSection(tester, cities: cities);
      repository.holdTop = Completer<void>();

      await tester.tap(find.text('Berlin'));
      await tester.pump();

      expect(find.text('anna'), findsNothing);
      expect(find.text('Lädt …'), findsOneWidget);
      repository.holdTop!.complete();
      await tester.pumpAndSettle();
      expect(find.text('anna'), findsOneWidget);
    });

    testWidgets('eine leere Woche sagt das, ohne Fehler', (tester) async {
      repository.boards[const LeaderboardFilter(city: berlinId)] =
          <RankedPlayer>[];
      await pumpSection(tester, cities: cities);

      await tester.tap(find.text('Berlin'));
      await tester.pumpAndSettle();

      expect(find.text('Noch keine Einträge'), findsOneWidget);
      expect(find.text('Nochmal versuchen'), findsNothing);
    });

    testWidgets('ohne Städte gibt es nur Global', (tester) async {
      await pumpSection(tester);

      expect(find.text('Global'), findsOneWidget);
      expect(find.text('Berlin'), findsNothing);
    });
  });

  testWidgets('die eigene Zeile trägt „(Du)“ und steht nicht doppelt', (
    tester,
  ) async {
    repository.ownByAccount['konto-1'] = ben;
    await pumpSection(tester);

    expect(find.text('ben (Du)'), findsOneWidget);
    expect(find.text('anna'), findsOneWidget);
    expect(find.text('Dein Rang'), findsNothing);
  });

  testWidgets('P84: fremde Karten tragen die Aktionen, die eigene nicht', (
    tester,
  ) async {
    repository.ownByAccount['konto-1'] = ben;
    final List<String> built = <String>[];
    await pumpSection(
      tester,
      playerActions: (BuildContext context, RankedPlayer player) {
        built.add(player.handle);
        return Text('Aktionen ${player.username}');
      },
    );

    await tester.tap(find.text('anna'));
    await tester.pumpAndSettle();
    expect(find.text('Aktionen anna'), findsOneWidget);
    expect(find.textContaining('Das ist deine Spielerkarte'), findsNothing);
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ben (Du)'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerCardSheet), findsOneWidget);
    expect(find.textContaining('Aktionen'), findsNothing);
    expect(built, isNot(contains('handle-ben')));
    // P131e, `screen-profil.jsx:60-62`.
    expect(find.textContaining('Das ist deine Spielerkarte'), findsOneWidget);
  });

  testWidgets('P44c: der gekaufte Titel steht nur in der eigenen Zeile', (
    tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    repository.ownByAccount['konto-1'] = ben;
    await pumpSection(
      tester,
      worn: const <String, String>{'title': 'title_chronist'},
    );

    expect(find.text('Stadtchronist'), findsOneWidget);
    expect(find.byKey(Key('ranked-title-${ben.handle}')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('ben \\(Du\\), Stadtchronist,')),
      findsOneWidget,
    );
    // Seit P67 (E-186) besteht die ganze Rangliste, nicht nur der Titel.
    final Evaluation result = await specifiedTextContrastGuideline.evaluate(
      tester,
    );
    expect(result.passed, isTrue, reason: result.reason);
    semantics.dispose();
  });

  // P67, E-186: die gewählten Filterknöpfe fielen knapp unter 4,5 : 1, weil
  // `goldText` und `redText` gegen `surface2` gemessen sind und nicht gegen
  // den getönten Grund des gewählten Knopfs. Geprüft wird jede Wahl, auf
  // dem Grund im Profil (`surface2`) und auf `bg`, hell und dunkel.
  group('P67: die ganze Rangliste besteht die Kontrastprüfung', () {
    const List<RankingCity> cities = <RankingCity>[
      RankingCity(id: CityId('berlin'), name: 'Berlin'),
    ];
    for (final Brightness brightness in Brightness.values) {
      for (final bool onSection in <bool>[true, false]) {
        for (final (String period, String city) in <(String, String)>[
          ('Woche', 'Global'),
          ('Gesamt', 'Berlin'),
        ]) {
          testWidgets('${brightness.name}, ${onSection ? 'surface2' : 'bg'}, '
              '$period und $city gewählt', (tester) async {
            repository.ownByAccount['konto-1'] = far;
            await pumpSection(
              tester,
              cities: cities,
              onSection: onSection,
              theme: brightness == Brightness.light
                  ? FactTheme.light()
                  : FactTheme.dark(),
            );
            await tester.tap(find.text(period));
            await tester.tap(find.text(city));
            await tester.pumpAndSettle();

            final Evaluation result = await specifiedTextContrastGuideline
                .evaluate(tester);
            expect(result.passed, isTrue, reason: result.reason);
          });
        }
      }
    }
  });

  testWidgets('P44c: ohne Titel bleibt die eigene Zeile, wie sie war', (
    tester,
  ) async {
    repository.ownByAccount['konto-1'] = ben;
    await pumpSection(tester);
    expect(find.byKey(Key('ranked-title-${ben.handle}')), findsNothing);
  });

  testWidgets('wer weiter hinten steht, sieht seinen Platz darunter', (
    tester,
  ) async {
    repository.ownByAccount['konto-1'] = far;
    await pumpSection(tester);

    expect(find.text('Dein Rang'), findsOneWidget);
    expect(find.text('12345'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Dein Rang')).dy,
      greaterThan(tester.getBottomLeft(find.text('cleo')).dy),
    );

    await tester.tap(find.text('Dein Rang'));
    await tester.pumpAndSettle();
    expect(find.text('weit_hinten'), findsOneWidget);
    expect(find.text('Platz 12345 · 10 Punkte'), findsOneWidget);
  });

  testWidgets('leer ist leer, ohne Fehler und ohne Knopf', (tester) async {
    repository.players = <RankedPlayer>[];
    await pumpSection(tester);

    expect(find.text('Noch keine Einträge'), findsOneWidget);
    expect(find.text('Nochmal versuchen'), findsNothing);
  });

  testWidgets('solange geladen wird, steht das da', (tester) async {
    final Completer<void> hold = Completer<void>();
    repository.holdTop = hold;
    await pumpSection(tester);
    expect(find.text('Lädt …'), findsOneWidget);

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.text('Lädt …'), findsNothing);
    expect(find.text('anna'), findsOneWidget);
  });

  testWidgets('ohne Netz steht ein Fehler da, und der Knopf lädt neu', (
    tester,
  ) async {
    repository.offline = true;
    await pumpSection(tester);

    expect(find.textContaining('lässt sich gerade nicht laden'), findsOne);
    // E-97: die PWA zeigt hier „Noch keine Einträge“.
    expect(find.text('Noch keine Einträge'), findsNothing);

    repository.offline = false;
    await tester.tap(find.text('Nochmal versuchen'));
    await tester.pumpAndSettle();

    expect(find.text('anna'), findsOneWidget);
    expect(find.textContaining('lässt sich gerade nicht laden'), findsNothing);
  });

  testWidgets('ein Gast sieht nichts und fragt den Server nicht', (
    tester,
  ) async {
    account = null;
    await pumpSection(tester);

    expect(find.byType(Text), findsNothing);
    expect(repository.topReads, 0);
  });

  testWidgets('nach dem Kontowechsel ist „(Du)“ beim alten Konto weg, auch '
      'ohne Netz', (tester) async {
    repository.ownByAccount['konto-1'] = ben;
    await pumpSection(tester);
    expect(find.text('ben (Du)'), findsOneWidget);

    repository.offline = true;
    switchTo('konto-2');
    await tester.pumpAndSettle();

    expect(find.text('ben (Du)'), findsNothing);
    expect(find.text('anna'), findsNothing);
    expect(find.textContaining('lässt sich gerade nicht laden'), findsOne);
  });

  testWidgets('die Zeile zeigt die kleine Vitrine und liest sie vor (P62)', (
    tester,
  ) async {
    await pumpSection(tester);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Platz 1, anna, 120 Punkte, Vitrine: Nachteule$'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('ranked-medals-handle-anna')),
        matching: find.byType(RankedMedalBadge),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ranked-medals-handle-ben')), findsNothing);
  });

  group('Spielerkarte', () {
    testWidgets('zeigt Name, Platz, Punkte und Vitrine', (tester) async {
      await pumpSection(tester);
      await tester.tap(find.text('anna'));
      await tester.pumpAndSettle();

      expect(repository.cardReads, <String>['handle-anna']);
      expect(find.byType(PlayerCardSheet), findsOneWidget);
      expect(find.text('Platz 1 · 120 Punkte'), findsOneWidget);
      expect(find.text('Vitrine'), findsOneWidget);
      // P62: der Name in der App-Sprache, nicht der Titel der Datenbank.
      expect(find.text('Nachteule'), findsOneWidget);
      expect(find.text('Nachtwächter'), findsNothing);

      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerCardSheet), findsNothing);
    });

    testWidgets('ohne Medaillen keine leere Vitrine', (tester) async {
      await pumpSection(tester);
      await tester.tap(find.text('ben'));
      await tester.pumpAndSettle();

      expect(find.byType(PlayerCardSheet), findsOneWidget);
      expect(find.text('Vitrine'), findsNothing);
    });

    testWidgets('Platz und Punkte bleiben die der Liste, die Vitrine kommt '
        'frisch (P24)', (tester) async {
      // get_player_card kennt nur global und gesamt. Aus der Wochenliste
      // geöffnet, stünde sonst ein anderer Platz auf der Karte als in der
      // Zeile.
      repository.cards['handle-ben'] = const RankedPlayer(
        handle: 'handle-ben',
        username: 'ben',
        score: 200,
        rank: 7,
        medals: <RankedMedal>[
          RankedMedal(key: 'earlybird', title: 'Frühaufsteher'),
        ],
      );
      await pumpSection(tester);
      await tester.tap(find.text('ben'));
      await tester.pumpAndSettle();

      expect(find.text('Platz 1 · 120 Punkte'), findsOneWidget);
      expect(find.text('Frühaufsteher'), findsOneWidget);
    });

    testWidgets('ohne Netz bleiben die Werte der Zeile', (tester) async {
      await pumpSection(tester);
      repository.offline = true;
      await tester.tap(find.text('ben'));
      await tester.pumpAndSettle();

      expect(find.text('Platz 1 · 120 Punkte'), findsOneWidget);
    });

    testWidgets('wer sich ausgeblendet hat, verschwindet hier und in der '
        'Liste', (tester) async {
      await pumpSection(tester);
      repository
        ..cards['handle-ben'] = null
        ..players = <RankedPlayer>[anna, cleo];
      await tester.tap(find.text('ben'));
      await tester.pumpAndSettle();

      expect(
        find.text('Diese Person steht nicht mehr in der Rangliste.'),
        findsOneWidget,
      );
      expect(find.text('ben'), findsNothing);
      expect(find.text('anna'), findsOneWidget);
    });

    testWidgets('schließt sich beim Kontowechsel', (tester) async {
      repository.ownByAccount['konto-1'] = far;
      await pumpSection(tester);
      await tester.tap(find.text('Dein Rang'));
      await tester.pumpAndSettle();
      expect(find.text('weit_hinten'), findsOneWidget);

      switchTo('konto-2');
      await tester.pumpAndSettle();

      expect(find.byType(PlayerCardSheet), findsNothing);
      expect(find.text('weit_hinten'), findsNothing);
    });
  });

  group('Barrierefreiheit', () {
    testWidgets('eine Zeile sagt Platz, Name und Punkte und ist ein Knopf', (
      tester,
    ) async {
      repository.ownByAccount['konto-1'] = ben;
      await pumpSection(tester);

      // E-98: in der PWA ersetzt das `aria-label` Platz und Punkte.
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Platz 1, ben (Du), 120 Punkte'),
        ),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          hint: 'Spielerkarte von ben öffnen',
        ),
      );
      expect(find.bySemanticsLabel(RegExp('handle-|konto-')), findsNothing);
    });

    testWidgets('Tippflächen sind mindestens 44 hoch', (tester) async {
      repository.ownByAccount['konto-1'] = far;
      await pumpSection(tester);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await tester.tap(find.text('anna'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });

    for (final AppLanguage language in AppLanguage.values) {
      for (final (String name, ThemeData theme) in <(String, ThemeData)>[
        ('hell', FactTheme.light()),
        ('dunkel', FactTheme.dark()),
      ]) {
        testWidgets('320 px, Schrift 2.0, lange und Emoji-Namen '
            '(${language.code}, $name)', (tester) async {
          const RankedPlayer long = RankedPlayer(
            handle: 'h1',
            username: 'stadtfuchs_aus_muenchen_',
            score: 1234567,
            rank: 1,
            medals: <RankedMedal>[
              RankedMedal(
                key: 'x',
                title: 'Donaudampfschifffahrtsgesellschaft',
              ),
              RankedMedal(key: 'y', title: 'B'),
              RankedMedal(key: 'z', title: 'C'),
            ],
          );
          // Emoji lässt der Server heute nicht zu; ein Name darf die Zeile
          // trotzdem nie sprengen.
          final RankedPlayer emoji = RankedPlayer(
            handle: 'h2',
            username: '👩‍👩‍👧‍👦' * 24,
            score: 9,
            rank: 2,
          );
          repository
            ..players = <RankedPlayer>[long, emoji]
            ..ownByAccount['konto-1'] = far;
          await pumpSection(
            tester,
            language: language,
            size: const Size(320, 568),
            textScale: 2,
            theme: theme,
          );
          // Ein Überlauf ist im Test eine Ausnahme und lässt ihn scheitern.
          for (final String text in <String>[
            long.username,
            emoji.username,
            if (language == AppLanguage.de) 'Dein Rang' else 'Your rank',
          ]) {
            await tester.ensureVisible(find.text(text));
            await tester.pumpAndSettle();
            await tester.tap(find.text(text));
            await tester.pumpAndSettle();
            expect(find.byType(PlayerCardSheet), findsOneWidget);
            final Finder close = find.text(
              language == AppLanguage.de ? 'Schließen' : 'Close',
            );
            await tester.ensureVisible(close);
            await tester.pumpAndSettle();
            await tester.tap(close);
            await tester.pumpAndSettle();
            expect(find.byType(PlayerCardSheet), findsNothing);
          }
        });
      }
    }
  });

  testWidgets('auf Englisch steht nichts Deutsches', (tester) async {
    repository.ownByAccount['konto-1'] = far;
    await pumpSection(tester, language: AppLanguage.en);

    for (final String label in <String>['This week', 'All time', 'Global']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('120 points'), findsNWidgets(2));
    expect(find.text('1 point'), findsOneWidget);
    expect(find.text('Your rank'), findsOneWidget);

    await tester.tap(find.text('anna'));
    await tester.pumpAndSettle();
    expect(find.text('Rank 1 · 120 points'), findsOneWidget);
    expect(find.text('Showcase'), findsOneWidget);
  });
}
