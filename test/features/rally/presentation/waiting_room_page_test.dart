import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_invite.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/pages/waiting_room_page.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_code_card.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_people.dart';
import 'package:fact_app/services/share/link_sharer.dart';
import 'package:fact_app/services/share/share_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../services/share/fake_link_sharer.dart';
import '../../../support/app_fonts.dart';
import '../../../support/symbols.dart';
import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/rally_page.dart';
import '../support/setup_phone.dart';

/// Der Warteraum (T61 bis T64, T84).
void main() {
  setUpAll(loadAppFonts);

  late RallyGame game;
  late FakeLinkSharer sharer;
  late List<String> events;

  setUp(() {
    game = RallyGame(InMemoryRallyWorld());
    sharer = FakeLinkSharer();
    events = <String>[];
  });

  Future<ProviderContainer> show(
    WidgetTester tester,
    RallyPlayer player, {
    PhoneLook look = const PhoneLook(),
    bool hasPicture = false,
    Duration Function()? elapsed,
  }) => showRallyPage(
    tester,
    SetupPhone.of(player),
    WaitingRoomPage(
      placeNear: (RoundPoint _) => 'Hofgarten',
      onClose: () => events.add('close'),
      onReport: (RoundMember member) => events.add('report ${member.name}'),
      onShowStart: (RoundPoint _) => events.add('map'),
      linkOf: hasPicture
          ? (RoundCode code) => Uri.parse('https://example.org/r/$code')
          : null,
      pictureOf: hasPicture
          ? (RoundInvite invite) =>
                Text('Bild ${invite.link}', key: const Key('picture'))
          : null,
    ),
    look: look,
    elapsed: elapsed,
    overrides: [linkSharerProvider.overrideWithValue(sharer)],
  );

  void clipboard(WidgetTester tester, {List<String>? copied}) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          if (copied == null) {
            throw PlatformException(code: 'nein');
          }
          copied.add(
            (call.arguments as Map<Object?, Object?>)['text']! as String,
          );
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  testWidgets('T61: wer beitritt, erscheint ohne Zutun und wird angesagt', (
    WidgetTester tester,
  ) async {
    final RallyPlayer host = (await game.openWith(1)).single;
    final RoundSnapshot opened = await host.look();
    await show(tester, host);
    expect(find.text('Dabei (1)'), findsOneWidget);
    expect(
      find.text(
        'Noch bist du allein. Wer beitritt, taucht hier von selbst auf.',
      ),
      findsOneWidget,
    );

    await (await game.account('Ben')).join(opened);
    await tester.pumpAndSettle();
    expect(find.text('Dabei (2)'), findsOneWidget);
    expect(find.text('Ben'), findsOneWidget);
    expect(find.text('Ben ist dabei.'), findsOneWidget);
    // Der Stern steht nur beim Gastgeber.
    expect(findSymbolText('Du · Gastgeber'), findsOneWidget);
    expect(findSymbol(BookSymbols.star), findsOneWidget);
  });

  group('Einladen', () {
    late RallyPlayer host;
    late String code;

    setUp(() async {
      host = (await game.openWith(1)).single;
      code = (await host.look()).code!.value;
    });

    testWidgets('T62: ohne Bild und Link verspricht kein Text eins davon', (
      WidgetTester tester,
    ) async {
      final List<String> copied = <String>[];
      clipboard(tester, copied: copied);
      await show(tester, host);
      for (final String letter in code.split('')) {
        expect(find.text(letter), findsWidgets);
      }
      expect(
        shownText(tester),
        isNot(matches(RegExp('QR|Link|scan|Kamera', caseSensitive: false))),
      );

      await tapRound(tester, find.byKey(RoundCodeCard.codeKey));
      expect(copied, <String>[code]);
      expect(find.text('Code kopiert'), findsOneWidget);
      await tapRound(tester, find.byKey(RoundCodeCard.copyKey));
      expect(copied, <String>[code, code]);

      await tapRound(tester, find.byKey(RoundCodeCard.shareKey));
      expect(sharer.shared.single.body, contains(code));
      expect(sharer.shared.single.link, isNull);
      expect(sharer.shared.single.origin, isNotNull);
    });

    testWidgets('T63: mit Bild und Link beides, das Bild auf hellem Grund', (
      WidgetTester tester,
    ) async {
      await show(
        tester,
        host,
        hasPicture: true,
        look: const PhoneLook(isDark: true),
      );
      expect(find.byKey(const Key('picture')), findsOneWidget);
      expect(find.textContaining('Mit der Kamera scannen'), findsOneWidget);
      final Container ground = tester.widget(
        find
            .ancestor(
              of: find.byKey(const Key('picture')),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(
        (ground.decoration! as BoxDecoration).color,
        const Color(0xFFFFFFFF),
      );
      await tapRound(tester, find.byKey(RoundCodeCard.shareKey));
      expect(
        sharer.shared.single.body,
        endsWith('https://example.org/r/$code'),
      );
    });

    testWidgets('T64: Kopieren scheitert', (WidgetTester tester) async {
      clipboard(tester);
      await show(tester, host);
      await tapRound(tester, find.byKey(RoundCodeCard.copyKey));
      final Finder said = find.text(
        'Kopieren ging nicht. Lies den Code einfach vor.',
      );
      expect(said, findsOneWidget);
      sharer.outcome = ShareOutcome.opened;
      await tapRound(tester, find.byKey(RoundCodeCard.shareKey));
      expect(said, findsNothing);
      sharer.outcome = ShareOutcome.failed;
      await tapRound(tester, find.byKey(RoundCodeCard.shareKey));
      expect(said, findsOneWidget);
    });

    testWidgets('der Vorleser buchstabiert den Code', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await show(tester, host);
      expect(
        find.bySemanticsLabel('Code ${code.split('').join(' ')} kopieren'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('ein neuer Code ersetzt den alten, erst nach Rückfrage', (
      WidgetTester tester,
    ) async {
      final ProviderContainer container = await show(tester, host);
      String now() =>
          container.read(currentRoundProvider).snapshot!.code!.value;
      await tapRound(tester, find.byKey(WaitingRoomPage.renewKey));
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(now(), code);
      await tapRound(tester, find.byKey(WaitingRoomPage.renewKey));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(now(), isNot(code));
    });
  });

  group('Starten', () {
    testWidgets('allein in einem Team geht sofort', (
      WidgetTester tester,
    ) async {
      final RallyPlayer host = (await game.openWith(1)).single;
      final ProviderContainer container = await show(tester, host);
      expect(
        find.text(
          'Du kannst allein starten. '
          'Bis zur Hälfte der Zeit kann noch jemand dazukommen.',
        ),
        findsOneWidget,
      );
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect(
        container.read(currentRoundProvider).snapshot!.state,
        RoundState.running,
      );
    });

    testWidgets('zwei Teams, eine Person: es fehlt jemand, oder ein Team', (
      WidgetTester tester,
    ) async {
      final RallyPlayer host = (await game.openWith(1, teams: 2)).single;
      await show(tester, host);
      expect(
        find.text('Für zwei Teams fehlt noch eine Person.'),
        findsOneWidget,
      );
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect((await host.look()).state, RoundState.open);
      await tapRound(tester, find.byKey(WaitingRoomPage.oneTeamKey));
      expect(find.text('Ihr spielt zusammen als ein Team.'), findsOneWidget);
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect((await host.look()).state, RoundState.running);
    });

    testWidgets('zu dritt in zwei Teams: der Vorschlag', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> three = await game.openWith(3, teams: 2);
      await show(tester, three.first);
      expect(find.text('Zu dritt wird 1 gegen 2 unfair.'), findsOneWidget);
      await tapRound(tester, find.byKey(WaitingRoomPage.oneTeamKey));
      expect(find.text('Zu dritt wird 1 gegen 2 unfair.'), findsNothing);
    });

    testWidgets('wer nicht Gastgeber ist, wartet auf ihn', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.last);
      expect(find.text('Hallo, Person 2!'), findsOneWidget);
      expect(find.text('Warte, bis Person 1 startet'), findsOneWidget);
      expect(find.byKey(WaitingRoomPage.startKey), findsNothing);
      expect(find.byKey(WaitingRoomPage.cancelKey), findsNothing);
      expect(find.byKey(WaitingRoomPage.renewKey), findsNothing);
      // Einladen dürfen alle.
      expect(find.byKey(RoundCodeCard.shareKey), findsOneWidget);
    });

    testWidgets('schweigt der Gastgeber drei Minuten, darf jeder', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.last);
      await game.pass(RoundRules.leadSilence);
      await tester.pump(RoundRules.leadSilence);
      await tester.pumpAndSettle();
      expect(
        find.text('Person 1 meldet sich gerade nicht. Du kannst auch starten.'),
        findsOneWidget,
      );
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect((await two.last.look()).state, RoundState.running);
    });

    testWidgets('hat er sich gemeldet, bleibt es beim Warten', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.last);
      await game.pass(const Duration(minutes: 2));
      await two.first.look();
      await game.pass(const Duration(minutes: 1));
      await tester.pump(RoundRules.leadSilence);
      await tester.pumpAndSettle();
      expect(find.byKey(WaitingRoomPage.startKey), findsNothing);
    });

    testWidgets('ohne Netz schweigt nur das eigene Handy', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.last);
      two.last.fake.isOnline = false;
      await tester.pump(RoundRules.leadSilence);
      await tester.pump();
      expect(find.byKey(WaitingRoomPage.startKey), findsNothing);
      expect(find.text('Keine Verbindung'), findsOneWidget);
      expect(find.text('Dabei (2)'), findsOneWidget);
    });

    testWidgets('E-497: ausgeschaltet steht es einmal da, der Knopf fragt '
        'neu', (WidgetTester tester) async {
      final InMemoryRallyWorld world = InMemoryRallyWorld();
      final RallyPlayer host = (await RallyGame(world).openWith(1)).single;
      await show(tester, host);
      world.server.isSwitchedOff = true;
      await tester.pumpAndSettle();
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      final Finder sentence = find.textContaining('gehen gerade nicht');
      expect(sentence, findsOneWidget);

      world.server.isSwitchedOff = false;
      await tapRound(tester, find.byKey(WaitingRoomPage.retryKey));
      expect(sentence, findsNothing);
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect((await host.look()).state, RoundState.running);
    });

    testWidgets('verlorene Antwort: der zweite Druck schadet nicht', (
      WidgetTester tester,
    ) async {
      final RallyPlayer host = (await game.openWith(1)).single;
      await show(tester, host);
      host.fake.failNext(const RallyOffline());
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect(
        find.text('Eine Runde braucht Netz. Es bleibt alles stehen.'),
        findsOneWidget,
      );
      await tapRound(tester, find.byKey(WaitingRoomPage.startKey));
      expect((await host.look()).state, RoundState.running);
    });
  });

  group('Gehen', () {
    testWidgets('verlassen fragt nach, die Runde bleibt offen', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.last);
      await tapRound(tester, find.byKey(WaitingRoomPage.leaveKey));
      expect(events, isEmpty);
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(events, <String>['close']);
      expect((await two.first.look()).present, hasLength(1));
    });

    testWidgets('absagen beendet sie für alle, der andere erfährt es', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.last);
      await two.first.act(const CancelRound());
      await tester.pumpAndSettle();
      expect(find.text('Die Runde ist abgesagt'), findsOneWidget);
      await tapRound(tester, find.byKey(WaitingRoomPage.okKey));
      expect(events, <String>['close']);
      // Beim nächsten Öffnen steht sie nicht noch einmal da.
      expect(await two.last.phone.current(), isNull);
    });

    testWidgets('der Gastgeber sagt ab', (WidgetTester tester) async {
      final List<RallyPlayer> two = await game.openWith(2);
      await show(tester, two.first);
      await tapRound(tester, find.byKey(WaitingRoomPage.cancelKey));
      await tapRound(tester, find.byKey(confirmRoundKey));
      expect(events, <String>['close']);
      expect((await two.last.look()).state, RoundState.cancelled);
    });

    testWidgets('allein gibt es nur Absagen', (WidgetTester tester) async {
      await show(tester, (await game.openWith(1)).single);
      expect(find.byKey(WaitingRoomPage.leaveKey), findsNothing);
      expect(find.byKey(WaitingRoomPage.cancelKey), findsOneWidget);
    });

    testWidgets('abgelaufen nach drei Stunden', (WidgetTester tester) async {
      final RallyPlayer host = (await game.openWith(1)).single;
      final ProviderContainer container = await show(tester, host);
      await game.pass(RoundRules.waitingRoomLife);
      await container.read(currentRoundProvider.notifier).refresh();
      await tester.pumpAndSettle();
      expect(find.text('Die Runde ist abgelaufen'), findsOneWidget);
    });

    testWidgets('herausnehmen: der Gastgeber drückt zweimal', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      final RoundMember other = (await two.first.look()).present.last;
      await show(tester, two.first);
      await tapRound(tester, find.byKey(RoundPeople.moreKey(other)));
      expect(find.text('Dabei (2)'), findsOneWidget);
      await tapRound(tester, find.byKey(WaitingRoomPage.removeKey));
      expect(find.text('Dabei (1)'), findsOneWidget);
    });

    testWidgets('wer herausgenommen wird, während er zusieht', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      final RoundMember other = (await two.first.look()).present.last;
      await show(tester, two.last);
      await two.first.act(RemoveMember(other.id));
      await tester.pumpAndSettle();
      expect(find.text('Du bist nicht mehr dabei'), findsOneWidget);
      await tapRound(tester, find.byKey(WaitingRoomPage.okKey));
      expect(events, <String>['close']);
    });

    testWidgets('melden dürfen alle, sich selbst niemand', (
      WidgetTester tester,
    ) async {
      final List<RallyPlayer> two = await game.openWith(2);
      final List<RoundMember> present = (await two.last.look()).present;
      await show(tester, two.last);
      expect(find.byKey(RoundPeople.moreKey(present.last)), findsNothing);
      await tapRound(tester, find.byKey(RoundPeople.moreKey(present.first)));
      expect(find.byKey(WaitingRoomPage.removeKey), findsNothing);
      await tapRound(tester, find.byKey(WaitingRoomPage.reportKey));
      expect(events, <String>['report Person 1']);
    });
  });

  testWidgets('ein gelöschtes Konto heißt Mitspieler', (
    WidgetTester tester,
  ) async {
    final List<RallyPlayer> two = await game.openWith(2);
    await show(tester, two.last);
    await game.world.closeAccount(two.first.person);
    await tester.pumpAndSettle();
    expect(find.text('Dabei (1)'), findsOneWidget);
    expect(shownText(tester), isNot(contains('null')));
  });

  group('T84 lesbar und bedienbar', () {
    for (final (String name, PhoneLook look) in <(String, PhoneLook)>[
      ('hell', const PhoneLook()),
      ('dunkel', const PhoneLook(isDark: true)),
      ('klein, größte Schrift, dunkel, Englisch', PhoneLook.worst),
      (
        'klein, größte Schrift',
        const PhoneLook(size: Size(320, 640), textScale: 3),
      ),
    ]) {
      testWidgets('Gastgeber zu dritt, $name', (WidgetTester tester) async {
        await show(
          tester,
          (await game.openWith(3, teams: 2)).first,
          look: look,
        );
        await expectReadable(tester);
        await tapRound(tester, find.byKey(WaitingRoomPage.cancelKey));
        expect(tester.takeException(), isNull);
      });

      testWidgets('Mitspieler, $name', (WidgetTester tester) async {
        await show(tester, (await game.openWith(2)).last, look: look);
        await expectReadable(tester);
      });

      testWidgets('allein mit zwei Teams, $name', (WidgetTester tester) async {
        await show(
          tester,
          (await game.openWith(1, teams: 2)).single,
          look: look,
        );
        await expectReadable(tester);
      });

      testWidgets('abgesagt, $name', (WidgetTester tester) async {
        final List<RallyPlayer> two = await game.openWith(2);
        await two.first.act(const CancelRound());
        await show(tester, two.last, look: look);
        await expectReadable(tester);
      });
    }

    testWidgets('auf Englisch steht nichts Deutsches da', (
      WidgetTester tester,
    ) async {
      await show(
        tester,
        (await game.openWith(3, teams: 2)).first,
        look: PhoneLook.worst,
      );
      expect(shownText(tester), isNot(matches(RegExp('[äöüßÄÖÜ]'))));
    });
  });
}
