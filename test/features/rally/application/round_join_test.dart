import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/application/round_join.dart';
import 'package:fact_app/features/rally/application/round_sending.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_code.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_name.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_rally_world.dart';
import '../support/rally_game.dart';
import '../support/setup_phone.dart';

/// Beitreten mit Code: nachsehen, Name, dabei (T65, T66, Netz).
void main() {
  late RallyGame game;
  late RallyPlayer host;
  late RallyPlayer ben;
  late RoundSnapshot opened;
  late ProviderContainer container;

  setUp(() async {
    game = RallyGame(InMemoryRallyWorld());
    host = await game.account('Lea');
    ben = await game.account('Ben');
    opened = await game.open(host, teams: 2);
    container = ProviderContainer(overrides: SetupPhone.of(ben).overrides);
    addTearDown(container.dispose);
    container.listen(roundJoinProvider, (_, _) {});
    await pumpEventQueue();
  });

  RoundJoin state() => container.read(roundJoinProvider);
  RoundJoinNotifier form() => container.read(roundJoinProvider.notifier);

  Future<void> type(String text) async {
    form().type(text);
    await pumpEventQueue();
  }

  test('das fünfte Zeichen sucht von selbst', () async {
    final String code = opened.code!.value;
    await type(code.substring(0, 4));
    expect(state().preview, isNull);
    expect(state().codeProblem, isNull);

    await type(' ${code.substring(0, 2).toLowerCase()} ${code.substring(2)}');
    expect(state().preview!.memberCount, 1);
    expect(state().preview!.teamCount, 2);
    // Nachgesehen ist nicht beigetreten.
    expect((await host.look()).present, hasLength(1));
  });

  test('falsches Zeichen und zu viele stehen sofort am Feld', () async {
    await type('K70');
    expect(
      state().codeProblem,
      isA<RoundCodeWrongCharacter>().having(
        (RoundCodeWrongCharacter it) => it.character,
        'Zeichen',
        '0',
      ),
    );
    await type('ABCDEF');
    expect(state().codeProblem, isA<RoundCodeTooLong>());
    await type('ABC');
    expect(state().codeProblem, isNull);
  });

  test('unbekannter Code: Fehler, Code bleibt, Tippen räumt ihn weg', () async {
    final String wrong = opened.code!.value == 'ZZZZZ' ? 'YYYYY' : 'ZZZZZ';
    await type(wrong);
    expect(state().failure, isA<RoundNotFound>());
    expect(state().code, wrong);
    await type(wrong.substring(1));
    expect(state().failure, isNull);
  });

  test('ohne Netz bleibt der Code, der nächste Versuch findet sie', () async {
    ben.fake.isOnline = false;
    await type(opened.code!.value);
    expect(state().failure, isA<RallyOffline>());
    expect(state().code, opened.code!.value);
    ben.fake.isOnline = true;
    await form().lookUp();
    expect(state().preview, isNotNull);
  });

  test('beitreten: Name, Platz, gemeinsamer Stand', () async {
    await type(opened.code!.value);
    expect(await form().join(), isFalse);
    expect(state().nameProblem, RoundNameProblem.empty);

    form().rename('  Ben  ');
    expect(await form().join(), isTrue);
    expect(container.read(currentRoundProvider).snapshot!.me.name, 'Ben');
    // Beim nächsten Öffnen steht nichts Altes da.
    expect(state().code, isEmpty);
  });

  test(
    'verlorene Antwort: der zweite Druck nimmt keinen zweiten Platz',
    () async {
      await type(opened.code!.value);
      form().rename('Ben');
      ben.fake.loseNextReply();
      expect(await form().join(), isFalse);
      expect(state().failure, isA<RallyOffline>());
      expect(await form().join(), isTrue);
      expect((await host.look()).present, hasLength(2));
    },
  );

  test('ein vergebener Platz: die neunte Person bekommt „voll“', () async {
    await type(opened.code!.value);
    form().rename('Ben');
    for (int i = 2; i <= RoundRules.maxPeople; i++) {
      await (await game.guest('P $i')).join(opened);
    }
    expect(await form().join(), isFalse);
    expect(state().failure, isA<RoundFull>());
  });

  test('Name abgelehnt: gehört ans Feld, neuer Name räumt ihn weg', () async {
    await type(opened.code!.value);
    form().rename('Ben');
    ben.fake.failNext(const NameNotAllowed());
    expect(await form().join(), isFalse);
    expect(state().failure, isA<NameNotAllowed>());
    form().rename('Benno');
    expect(state().failure, isNull);
  });

  test('T65: die Runde läuft schon', () async {
    await (await game.account('Mia')).join(opened);
    await host.start();
    await type(opened.code!.value);
    expect(state().preview!.isRunning, isTrue);
    form().rename('Ben');
    expect(await form().join(), isTrue);
    expect(
      container.read(currentRoundProvider).snapshot!.state,
      RoundState.running,
    );
  });

  group('T66 schon in einer anderen Runde', () {
    late RoundSnapshot old;

    setUp(() async {
      old = await game.open(ben);
      await container.read(currentRoundProvider.notifier).refresh();
    });

    test('ohne Wechsel bleibt alles, wie es ist', () async {
      await type(opened.code!.value);
      form().rename('Ben');
      expect(await form().join(), isFalse);
      expect(state().failure, isA<AlreadyInRound>());
      expect((await ben.look()).id, old.id);
    });

    test('der Wechsel verlässt die alte', () async {
      await type(opened.code!.value);
      form().rename('Ben');
      expect(await form().join(leaveOther: true), isTrue);
      expect((await ben.look()).id, opened.id);
    });

    test('ein falscher Name kostet nicht die alte Runde', () async {
      await type(opened.code!.value);
      expect(await form().join(leaveOther: true), isFalse);
      expect((await ben.look()).id, old.id);
    });

    test('E-472: ist die neue voll, bleibt die alte', () async {
      await type(opened.code!.value);
      form().rename('Ben');
      for (int i = 2; i <= RoundRules.maxPeople; i++) {
        await (await game.guest('P $i')).join(opened);
      }
      expect(await form().join(leaveOther: true), isFalse);
      expect(state().failure, isA<RoundFull>());
      expect((await ben.look()).id, old.id);
      expect(container.read(currentRoundProvider).snapshot!.id, old.id);
    });

    test('verlorene Antwort: der zweite Druck landet in der neuen', () async {
      await type(opened.code!.value);
      form().rename('Ben');
      ben.fake.loseNextReply();
      expect(await form().join(leaveOther: true), isFalse);
      await form().join(leaveOther: true);
      await pumpEventQueue();
      expect(container.read(currentRoundProvider).snapshot!.id, opened.id);
      expect((await host.look()).present, hasLength(2));
    });

    test('ohne Netz bleibt man in der alten', () async {
      await type(opened.code!.value);
      form().rename('Ben');
      ben.fake.isOnline = false;
      expect(await form().join(leaveOther: true), isFalse);
      expect(state().failure, isA<RallyOffline>());
      ben.fake.isOnline = true;
      expect((await ben.look()).id, old.id);
    });
  });

  test('der eigene Code führt zurück, ohne Namen', () async {
    final ProviderContainer hosts = ProviderContainer(
      overrides: SetupPhone.of(host).overrides,
    );
    addTearDown(hosts.dispose);
    hosts.listen(roundJoinProvider, (_, _) {});
    await pumpEventQueue();
    hosts.read(roundJoinProvider.notifier).type(opened.code!.value);
    await pumpEventQueue();
    expect(hosts.read(roundJoinProvider).isOwnRound, isTrue);
  });

  test('entfernt heißt entfernt', () async {
    await ben.join(opened);
    final RoundSnapshot now = await host.look();
    await host.act(
      RemoveMember(now.present.firstWhere((RoundMember m) => !m.isMe).id),
    );
    await type(opened.code!.value);
    expect(state().failure, isA<RemovedFromRound>());
  });

  test('ein vorgegebener Code sucht, tritt aber nicht bei', () async {
    form().reopen(code: opened.code!.value);
    await pumpEventQueue();
    expect(state().code, opened.code!.value);
    expect(state().preview, isNotNull);
    expect((await host.look()).present, hasLength(1));
  });

  test('ein überholter Code zeigt nie die falsche Runde', () async {
    final String code = opened.code!.value;
    form()
      ..type(code)
      ..type(code.substring(0, 3));
    await pumpEventQueue();
    expect(state().preview, isNull);
    expect(state().looking, SendingPhase.idle);
  });
}
