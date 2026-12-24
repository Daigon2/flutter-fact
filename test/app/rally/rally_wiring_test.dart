/// Die Rallye in der ganzen App: Schalter, Wege, Jagd, Abmelden, Probebetrieb
/// (T81 bis T84 und T86 in `nv1-rallye-faelle.md`).
library;

import 'package:fact_app/app/rally/rally_play_tab.dart';
import 'package:fact_app/app/rally/rally_trial.dart';
import 'package:fact_app/app/rally/rally_trial_strip.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/challenges/presentation/pages/challenges_page.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_bubble.dart';
import 'package:fact_app/features/challenges/presentation/widgets/challenge_setup_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pause_view.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_pill.dart';
import 'package:fact_app/features/challenges/presentation/widgets/hunt_result_view.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/data/key_value_round_queue_store.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/rally_rounds.dart';
import 'package:fact_app/features/rally/presentation/pages/join_round_page.dart';
import 'package:fact_app/features/rally/presentation/pages/quick_start_page.dart';
import 'package:fact_app/features/rally/presentation/pages/waiting_room_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/own_round_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/in_memory_rally_world.dart';
import '../../features/rally/support/rally_game.dart';
import '../../features/rally/support/rally_world.dart';
import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';
import '../../support/unbroken_words.dart';
import 'rally_app.dart';

HuntRun _hunt() => HuntRun.start(
  HuntPlan(
    stops: <HuntStop>[
      for (final fact in rallyFacts.take(3))
        HuntStop(fact: fact, puzzle: fact.puzzles.single),
    ],
    difficulty: PuzzleDifficulty.leicht,
    duration: HuntDuration.thirty,
  ),
  startedAt: DateTime.utc(2026, 12, 23, 10),
);

final String _play = const ChallengesRoute().location;
final String _map = const MapRoute().location;
final String _round = const RallyRoundRoute().location;

void main() {
  setUpAll(loadAppFonts);

  late InMemoryRallyWorld world;
  late RallyGame game;

  void size(WidgetTester tester, [double width = 390, double height = 1800]) {
    holdPlatformViews(tester);
    tester.view
      ..physicalSize = Size(width, height)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  setUp(() {
    world = InMemoryRallyWorld();
    world.server.addPuzzles(
      trialPuzzlesOf(rallyFacts, languages: const <String>['de', 'en']),
    );
    game = RallyGame(world);
  });

  group('T83, Schalter aus', () {
    testWidgets('kein Knopf, keine Seite, keine Verbindung', (tester) async {
      size(tester);
      final RallyPlayer anna = (await game.running(2)).first;
      bool isAsked = false;
      final RallyApp app = RallyApp(
        tester,
        anna,
        isOn: false,
        rounds: (_) {
          isAsked = true;
          return anna.phone;
        },
      );
      await app.show();
      await app.go(_play);

      expect(find.byType(ChallengeSetupView), findsOneWidget);
      expect(find.byKey(ChallengeSetupView.backKey), findsNothing);
      expect(find.byKey(RallyPlayTab.friendsKey), findsNothing);
      expect(find.byType(OwnRoundCard), findsNothing);
      for (final String location in <String>[
        const RallyNewRoute().location,
        const RallyJoinRoute().location,
        _round,
      ]) {
        await app.go(location);
        expect(app.path, _map, reason: location);
      }
      expect(find.byType(OwnRoundPill), findsNothing);
      expect(isAsked, isFalse);
      await app.close();
    });

    testWidgets('das Abmelden fragt niemanden', (tester) async {
      size(tester);
      final RallyApp app = RallyApp(
        tester,
        await game.account('Anna'),
        isOn: false,
        rounds: (_) => throw StateError('niemand darf fragen'),
      );
      await app.show();
      await app.go(const ProfileRoute().location);
      await app.tapText('profil.signOut');
      expect(app.text('round.signOut'), findsNothing);
      await app.confirmSignOut();

      expect(app.auth.signOutCount, 1);
      await app.close();
    });
  });

  testWidgets('im Probebau ohne Server sagt die App, dass es gerade nicht '
      'geht', (tester) async {
    size(tester);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      rounds: (_) => unavailableRallyRounds,
    );
    await app.show();
    await app.go(_play);
    await app.tap(find.byKey(RallyPlayTab.friendsKey));
    await app.tap(find.byKey(RoundNameField.suggestionKey));
    await app.tap(find.byKey(QuickStartPage.goKey));

    expect(app.path, const RallyNewRoute().location);
    expect(app.text('round.fail.unavailable'), findsOneWidget);
    await app.close();
  });

  group('der Reiter „Spielen“', () {
    testWidgets('fragt zuerst „alleine oder mit Freunden“, und zurück geht es '
        'auch', (tester) async {
      size(tester);
      final RallyApp app = RallyApp(tester, await game.account('Anna'));
      await app.show();
      await app.go(_play);
      expect(find.byType(ChallengesPage), findsNothing);

      await app.tap(find.byKey(RallyPlayTab.soloKey));
      expect(find.byType(ChallengeSetupView), findsOneWidget);
      await app.tap(find.byKey(ChallengeSetupView.backKey));
      expect(find.byKey(RallyPlayTab.soloKey), findsOneWidget);
      await app.close();
    });

    testWidgets('eine laufende Jagd geht vor, der Weg zu den Freunden bleibt', (
      tester,
    ) async {
      size(tester);
      final RallyApp app = RallyApp(
        tester,
        await game.account('Anna'),
        hunt: _hunt(),
      );
      await app.show();
      await app.go(_play);
      expect(find.byType(HuntPauseView), findsOneWidget);

      await app.tap(find.byKey(HuntPauseView.friendsKey));
      expect(app.text('round.choice.huntRuns'), findsOneWidget);
      await app.tap(find.byKey(RallyPlayTab.soloKey));
      expect(find.byType(HuntPauseView), findsOneWidget);
      await app.close();
    });

    testWidgets('die Einladung nennt den Knopf so, wie er heißt', (
      tester,
    ) async {
      size(tester);
      for (final AppLanguage language in AppLanguage.values) {
        final RallyApp app = RallyApp(
          tester,
          await game.account('Anna'),
          language: language,
        );
        final String button = app.strings.text('rally.play.join.title');
        for (final String key in <String>[
          'round.room.howJoin',
          'round.room.howJoinPicture',
          'round.room.shareText',
        ]) {
          expect(
            app.strings.text(key, params: const <String, String>{'code': 'X'}),
            contains(button),
            reason: key,
          );
        }
        await app.show();
        await app.go(_play);
        expect(find.textContaining(button), findsOneWidget);
        await app.close();
      }
    });

    testWidgets('aus der Runde genommen: einmal gesagt, dann weg', (
      tester,
    ) async {
      size(tester);
      final List<RallyPlayer> all = await game.openWith(2);
      final RallyApp app = RallyApp(tester, all.last);
      await app.show();
      expect(app.path, _round);
      await app.go(_play);
      final RoundMember me = (await all.first.look()).present.last;
      await all.first.act(RemoveMember(me.id));
      await tester.pumpAndSettle();

      expect(app.text('rally.play.removed.title'), findsOneWidget);
      await app.tap(find.byKey(RallyPlayTab.removedKey));
      expect(app.text('rally.play.removed.title'), findsNothing);
      expect(find.byKey(RallyPlayTab.soloKey), findsOneWidget);
      await app.close();
    });
  });

  testWidgets('T81: in der Runde ruht die Jagd, danach steht sie unverändert '
      'da', (tester) async {
    size(tester);
    final RallyPlayer anna = await game.account('Anna');
    final RoundSnapshot open = await game.open(anna);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Ben'),
      hunt: _hunt(),
    );
    await app.show();
    expect(find.byType(HuntPill), findsOneWidget);
    final HuntRun before = app.container.read(huntRunProvider)!;
    expect(app.container.read(huntRunningProvider), isTrue);

    await app.go(_play);
    await app.tap(find.byKey(HuntPauseView.friendsKey));
    await app.tap(find.byKey(RallyPlayTab.joinKey));
    await tester.enterText(find.byKey(JoinRoundPage.codeKey), open.code!.value);
    await tester.pumpAndSettle();
    expect(app.text('round.join.huntWaits'), findsOneWidget);
    await app.tap(find.byKey(RoundNameField.suggestionKey));
    await app.tap(find.byKey(JoinRoundPage.joinKey));
    expect(app.path, _round);

    // Karte und Reiter zeigen nur die Runde.
    await app.go(_map);
    expect(find.byType(HuntPill), findsNothing);
    expect(find.byType(OwnRoundPill), findsOneWidget);
    await app.go(_play);
    expect(find.byType(OwnRoundCard), findsOneWidget);
    expect(find.byKey(ChallengeBubble.counterKey), findsNothing);
    expect(app.text('round.join.huntWaits'), findsOneWidget);
    expect(find.byKey(RallyPlayTab.soloKey), findsNothing);
    expect(find.byType(HuntPauseView), findsNothing);

    await anna.start();
    await anna.act(const EndRound());
    await tester.pumpAndSettle();
    await app.go(_map);
    expect(find.byType(OwnRoundPill), findsNothing);
    expect(find.byType(HuntPill), findsOneWidget);
    expect(identical(app.container.read(huntRunProvider), before), isTrue);

    // Das Ergebnis geht vor, dann kommt die Jagd wieder.
    await app.go(_play);
    await app.tap(find.byKey(OwnRoundCard.openKey));
    await app.tap(find.byKey(RoundPageKeys.done));
    await app.go(_play);
    expect(find.byType(HuntPauseView), findsOneWidget);
    await app.close();
  });

  testWidgets('E-522: nach der Jagd führt „Fertig“ zur Auswahl „alleine oder '
      'mit Freunden“', (tester) async {
    size(tester);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      hunt: _hunt(),
    );
    await app.show();
    final HuntRunNotifier hunt = app.container.read(huntRunProvider.notifier);
    final int count = app.container.read(huntRunProvider)!.stops.length;
    for (int i = 0; i < count; i++) {
      await hunt.skipStop(i);
    }
    await app.go(_play);
    await app.tap(find.byKey(HuntResultView.closeKey));

    expect(find.byKey(RallyPlayTab.soloKey), findsOneWidget);
    await app.tap(find.byKey(RallyPlayTab.soloKey));
    expect(find.byKey(ChallengeSetupView.startKey), findsOneWidget);
    await app.close();
  });

  testWidgets('T82: läuft die Runde, führen alle Wege der Jagd zu ihr', (
    tester,
  ) async {
    size(tester);
    final RallyPlayer anna = (await game.running(1)).first;
    final RallyApp app = RallyApp(tester, anna, hunt: _hunt());
    await app.show();
    expect(app.path, _round, reason: 'nach dem Start steht die Runde da');

    await app.go(_play);
    expect(find.byType(ChallengesPage), findsNothing);
    await app.tap(find.byKey(OwnRoundCard.openKey));
    expect(app.path, _round);

    await app.go(_map);
    await app.tap(find.byKey(OwnRoundPill.openKey));
    expect(app.path, _round);

    await app.go(const HuntPuzzleRoute(stopIndex: 0).location);
    expect(app.path, _round);
    await app.close();
  });

  testWidgets('wer nach dem Start schon woanders ist, wird nicht '
      'unterbrochen', (tester) async {
    size(tester);
    final RallyPlayer anna = (await game.running(1)).first;
    anna.fake.isOnline = false;
    final RallyApp app = RallyApp(tester, anna);
    await app.show();
    expect(app.path, _map);

    anna.fake.isOnline = true;
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(app.path, _map);
    expect(find.byType(OwnRoundPill), findsOneWidget);
    // Daran hängt, was sonst noch ruht: Rundgang, Fragen des Creators, Ballon
    // des Tages (`tours_composition.dart`, `active_hunt_providers.dart`).
    expect(app.container.read(huntRunProvider), isNull);
    expect(app.container.read(huntRunningProvider), isTrue);
    await app.close();
  });

  testWidgets('wer für eine andere Runde geht, nimmt keine Antwort mit', (
    tester,
  ) async {
    size(tester);
    final RallyPlayer anna = await game.account('Anna');
    final RallyPlayer ben = await game.account('Ben');
    final RoundSnapshot first = await game.open(anna);
    await ben.join(first);
    await anna.start();
    final RallyPlayer carla = await game.account('Carla');
    final List<TestStation> stations = game.stations;
    final RoundSnapshot second = await game.open(carla);
    game.stations = stations;

    final RallyApp app = RallyApp(tester, ben);
    await app.show();
    // Der erste Versuch geht verloren, der nächste käme erst in Sekunden.
    ben.fake.failNext(const RallyOffline());
    final (:String languageCode, :String answer) = ben.words(1);
    app.container.read(roundActionsProvider.notifier)
      ..arrive(1, ArrivalKind.reported)
      ..answer(1, attempt: 1, languageCode: languageCode, answer: answer);
    await tester.pumpAndSettle();
    await app.go(const RallyJoinRoute().location);
    expect(app.container.read(roundActionsProvider).waiting, hasLength(2));
    await tester.enterText(
      find.byKey(JoinRoundPage.codeKey),
      second.code!.value,
    );
    await tester.pumpAndSettle();
    await app.tap(find.byKey(RoundNameField.suggestionKey));
    await app.tap(find.byKey(JoinRoundPage.switchKey));

    expect(app.round!.id, second.id);
    expect((await anna.look()).stations.first.state, StationState.right);
    await app.close();
  });

  testWidgets('die Rückfrage zum Abmelden nennt, was nur am Handy liegt '
      '(P121, E-634)', (tester) async {
    size(tester);
    final RallyApp app = RallyApp(
      tester,
      await game.account('Anna'),
      hunt: _hunt(),
    );
    await app.show();
    await app.container.read(readDaysProvider.notifier).markRead();
    await app.go(const ProfileRoute().location);
    await app.tapText('profil.signOut');

    expect(app.text('profil.signOutLoses.hunt'), findsOneWidget);
    expect(find.textContaining('Lese-Serie (1 Tag)'), findsOneWidget);
    expect(find.textContaining('Reiseliste'), findsNothing);
    await app.confirmSignOut();
    await app.close();
  });

  group('T86, Abmelden in der Runde', () {
    Future<void> signOut(RallyApp app) async {
      await app.go(const ProfileRoute().location);
      await app.tapText('profil.signOut');
      expect(app.text('round.signOut'), findsOneWidget);
      await app.confirmSignOut();
    }

    testWidgets('erst gehen, dann abmelden', (tester) async {
      size(tester);
      final List<RallyPlayer> all = await game.running(2);
      final RallyApp app = RallyApp(tester, all.last);
      await app.show();
      app.auth.onSignOut = () async =>
          expect((await all.first.look()).present, hasLength(1));
      await signOut(app);

      expect(app.auth.signOutCount, 1);
      expect((await all.first.look()).present, hasLength(1));
      await app.close();
    });

    testWidgets('ohne Netz bleibt der Platz, die Reihe am Gerät ist weg', (
      tester,
    ) async {
      size(tester);
      final List<RallyPlayer> all = await game.running(2);
      final RallyApp app = RallyApp(tester, all.last);
      await app.show();
      all.last.fake.isOnline = false;
      app.container
          .read(roundActionsProvider.notifier)
          .arrive(1, ArrivalKind.reported);
      await tester.pumpAndSettle();
      final String key = KeyValueRoundQueueStore.storageKeyFor('Person 2');
      expect(app.storage.readString(key), isNotNull);
      await signOut(app);

      expect(app.auth.signOutCount, 1);
      expect((await all.first.look()).present, hasLength(2));
      expect(app.storage.readString(key), isNull);
      await app.close();
    });
  });

  testWidgets('Zurück und Verlassen im Warteraum enden unter „Spielen“', (
    tester,
  ) async {
    size(tester);
    final List<RallyPlayer> all = await game.openWith(2);
    final RallyApp app = RallyApp(tester, all.last);
    await app.show();
    expect(find.byType(WaitingRoomPage), findsOneWidget);
    await app.tap(find.byKey(WaitingRoomPage.leaveKey));
    await app.tap(find.byKey(confirmRoundKey));

    expect(app.path, _map);
    expect((await all.first.look()).present, hasLength(1));
    await app.close();
  });

  testWidgets('eine abgesagte Runde erklärt sich im Warteraum', (tester) async {
    size(tester);
    final List<RallyPlayer> all = await game.openWith(2);
    final RallyApp app = RallyApp(tester, all.last);
    await app.show();
    await all.first.act(const CancelRound());
    await tester.pumpAndSettle();

    expect(app.text('round.room.cancelled.title'), findsOneWidget);
    await app.tap(find.byKey(WaitingRoomPage.okKey));
    expect(app.path, _map);
    await app.go(_play);
    expect(find.byType(OwnRoundCard), findsNothing);
    await app.close();
  });

  group('Melden', () {
    testWidgets('geht aus dem Spiel über die Punkte, auch als Gast', (
      tester,
    ) async {
      size(tester);
      final RallyPlayer anna = await game.account('Anna');
      final RoundSnapshot open = await game.open(anna);
      final RallyPlayer ben = await game.guest('Ben');
      await ben.join(open);
      await anna.start();
      final RallyApp app = RallyApp(tester, ben);
      await app.show();
      await app.tap(find.byKey(RoundPageKeys.score));
      await app.tap(
        find.byTooltip(
          app.strings.text(
            'round.room.more',
            params: <String, String>{'name': 'Anna'},
          ),
        ),
      );
      await app.tap(find.byKey(const Key('moderation-reason-offensive')));
      await app.tap(find.byKey(const Key('moderation-send')));

      expect(app.text('round.report.done'), findsOneWidget);
      expect(world.server.reports, hasLength(1));
      await app.close();
    });
  });

  group('Probebetrieb', () {
    testWidgets('ohne gibt es keinen Streifen', (tester) async {
      size(tester);
      final RallyApp app = RallyApp(tester, await game.account('Anna'));
      await app.show();
      await app.go(const RallyNewRoute().location);
      expect(find.byKey(RallyTrialStrip.toggleKey), findsNothing);
      expect(rallyTrialIsBuiltIn, isFalse);
      await app.close();
    });

    testWidgets('eine gespielte Mitspielerin kommt dazu und spielt mit', (
      tester,
    ) async {
      size(tester);
      final RallyTrial trial = RallyTrial(server: world.server);
      addTearDown(trial.dispose);
      final RallyPlayer anna = await game.account('Anna');
      final RallyApp app = RallyApp(tester, anna, trial: trial);
      await app.show();
      await app.go(const RallyNewRoute().location);
      await app.tap(find.byKey(RoundNameField.suggestionKey));
      await app.tap(find.byKey(QuickStartPage.goKey));
      await app.tap(find.byKey(RallyTrialStrip.toggleKey));
      expect(app.text('round.trial.answers'), findsOneWidget);
      await app.tap(find.byKey(RallyTrialStrip.addKey));

      expect(find.text('Mia'), findsOneWidget);
      trial.dispose();
      await app.close();
    });

    testWidgets('eine Einladung bekommen und sie annehmen', (tester) async {
      size(tester);
      final RallyTrial trial = RallyTrial(server: world.server);
      final RallyApp app = RallyApp(
        tester,
        await game.account('Anna'),
        trial: trial,
      );
      await app.show();
      await app.go(const RallyJoinRoute().location);
      await app.tap(find.byKey(RallyTrialStrip.toggleKey));
      await app.tap(find.byKey(RallyTrialStrip.inviteKey));
      final String said = tester
          .widget<Text>(find.textContaining('Dein Code: '))
          .data!;
      await tester.enterText(
        find.byKey(JoinRoundPage.codeKey),
        said.split(' ').last,
      );
      await tester.pumpAndSettle();
      await app.tap(find.byKey(RoundNameField.suggestionKey));
      await app.tap(find.byKey(JoinRoundPage.joinKey));
      expect(app.round!.state, RoundState.open);

      // Mia startet von selbst, sobald jemand da ist.
      await tester.pump(trial.pace);
      await tester.pumpAndSettle();
      expect(app.round!.state, RoundState.running);
      trial.dispose();
      await app.close();
    });
  });

  group('T84: 320 breit, Schrift 3.0', () {
    for (final AppLanguage language in AppLanguage.values) {
      for (final ThemeChoice theme in ThemeChoice.values) {
        testWidgets('${language.code}, ${theme.name}', (tester) async {
          // Hoch genug, dass unter der durchsichtigen Leiste nichts liegt. Was
          // dort durchscheint, mäße die Kontrastprüfung mit.
          size(tester, 320, 1600);
          tester.platformDispatcher.textScaleFactorTestValue = 3;
          addTearDown(tester.platformDispatcher.clearAllTestValues);

          Future<void> check() async {
            await expectMeetsGuidelines(tester);
            expectNoBrokenWords(tester);
            if (language == AppLanguage.en) {
              for (final Element text in find.byType(RichText).evaluate()) {
                expect(
                  (text.widget as RichText).text.toPlainText(),
                  isNot(contains(RegExp('[äöüßÄÖÜ]'))),
                );
              }
            }
          }

          final RallyPlayer anna = await game.account(
            'Anna',
            languageCode: language.code,
          );
          final RallyTrial trial = RallyTrial(server: world.server);
          final RallyApp app = RallyApp(
            tester,
            anna,
            language: language,
            theme: theme,
            hunt: _hunt(),
            trial: trial,
          );
          await app.show();
          await app.go(_play);
          await check();
          await app.tap(find.byKey(HuntPauseView.friendsKey));
          await check();

          final RoundSnapshot opened = await game.open(anna);
          app.container.read(currentRoundProvider.notifier).enter(opened);
          await tester.pumpAndSettle();
          await app.go(_play);
          await check();
          tester.view.physicalSize = const Size(320, 700);
          await app.go(_map);
          expect(find.byType(OwnRoundPill), findsOneWidget);
          expectNoBrokenWords(tester);
          await app.go(_round);
          await app.tap(find.byKey(RallyTrialStrip.toggleKey));
          await check();
          await app.tap(find.byKey(RallyTrialStrip.toggleKey));

          await (await game.account('Ben')).join(opened);
          await tester.pumpAndSettle();
          await app.tap(
            find.byTooltip(
              app.strings.text(
                'round.room.more',
                params: <String, String>{'name': 'Ben'},
              ),
            ),
          );
          await app.tap(find.byKey(WaitingRoomPage.reportKey));
          await check();
          await app.tapText('common.cancel');

          await app.go(const ProfileRoute().location);
          await app.tapText('profil.signOut');
          expect(app.text('round.signOut'), findsOneWidget);
          await expectMeetsGuidelines(tester);
          // Der Kopf des Profils darunter bricht schon länger im Wort (E-479).
          expectNoBrokenWords(tester, within: find.byType(Dialog));
          trial.dispose();
          await app.close();
        });
      }
    }
  });
}
