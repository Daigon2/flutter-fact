import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_read_providers.dart';
import 'package:fact_app/features/daily/application/daily_session.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_daily_repository.dart';

void main() {
  late FakeDailyRepository server;
  late InMemoryDailyGuestStore guestStore;
  late int ids;

  DailyFeed feed({List<String> next = const <String>['a', 'b', 'c']}) =>
      DailyFeed(
        serverDay: FakeDailyRepository.day,
        today: DailyEntry(question: dailyQuestion('h')),
        next: <DailyQuestion>[for (final String id in next) dailyQuestion(id)],
      );

  setUp(() {
    server = FakeDailyRepository(feed());
    guestStore = InMemoryDailyGuestStore();
    ids = 0;
  });

  ProviderContainer container({String? account}) {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        dailyRepositoryProvider.overrideWithValue(server),
        dailyGuestStoreProvider.overrideWithValue(guestStore),
        dailyAccountProvider.overrideWithValue(account),
        dailyClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 17, 9, 30),
        ),
        dailyOperationIdsProvider.overrideWithValue(() => 'op-${++ids}'),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<DailySessionState> open(ProviderContainer c, DailyKey key) async {
    c.listen(dailySessionProvider(key), (_, _) {});
    for (int i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    return c.read(dailySessionProvider(key));
  }

  Future<void> settle() async {
    for (int i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  const DailyKey guestKey = (account: null, languageCode: 'de');
  const DailyKey accountKey = (account: 'konto-a', languageCode: 'de');

  group('Lese-Serie (P121, Fund 6)', () {
    for (final DailyKey key in <DailyKey>[guestKey, accountKey]) {
      test('die Geschichte des Tages zählt als gelesen, '
          '${key.account == null ? 'ohne' : 'mit'} Konto', () async {
        final ProviderContainer c = container(account: key.account);
        await open(c, key);
        expect(
          c.read(readDaysProvider),
          isEmpty,
          reason: 'die Frage allein ist noch keine Geschichte',
        );

        await c.read(dailySessionProvider(key).notifier).choose('c2');
        await settle();
        expect(c.read(readDaysProvider), hasLength(1));
      });
    }

    test('auch ohne Tipp, mit „Direkt lesen“', () async {
      final ProviderContainer c = container();
      await open(c, guestKey);
      await c.read(dailySessionProvider(guestKey).notifier).skip();
      await settle();
      expect(c.read(readDaysProvider), hasLength(1));
    });
  });

  group('wer das Blatt vor der Antwort schließt (E-631)', () {
    Future<ProviderContainer> answerAndLeave(DailyKey key) async {
      final ProviderContainer c = container(account: key.account)
        ..listen(dailyFeedProvider(key), (_, _) {});
      final ProviderSubscription<DailySessionState> page = c.listen(
        dailySessionProvider(key),
        (_, _) {},
      );
      await settle();
      final Completer<void> answer = server.hold = Completer<void>();
      unawaited(c.read(dailySessionProvider(key).notifier).choose('c2'));
      await settle();
      page.close();
      await settle();
      server.excludes.clear();
      answer.complete();
      await settle();
      return c;
    }

    test('hat als Gast trotzdem geantwortet und gelesen', () async {
      final ProviderContainer c = await answerAndLeave(guestKey);
      expect(guestStore.read().single.storyId, 'h');
      expect(c.read(readDaysProvider), hasLength(1));
      expect(server.excludes, isNotEmpty, reason: 'der Ballon lädt neu');
      expect(c.exists(dailySessionProvider(guestKey)), isFalse);
    });

    test('hat mit Konto den Tag für die Serie', () async {
      final ProviderContainer c = await answerAndLeave(accountKey);
      expect(c.read(readDaysProvider), hasLength(1));
      expect(server.excludes, isNotEmpty, reason: 'der Ballon lädt neu');
    });

    test('schenkt den Tag nicht dem nächsten Konto', () async {
      String? account = accountKey.account;
      final ProviderContainer c = ProviderContainer(
        overrides: [
          dailyRepositoryProvider.overrideWithValue(server),
          dailyGuestStoreProvider.overrideWithValue(guestStore),
          dailyAccountProvider.overrideWith((ref) => account),
        ],
      );
      addTearDown(c.dispose);
      c.listen(dailySessionProvider(accountKey), (_, _) {});
      await settle();
      final Completer<void> answer = server.hold = Completer<void>();
      unawaited(c.read(dailySessionProvider(accountKey).notifier).choose('c2'));
      await settle();
      account = 'konto-b';
      c.invalidate(dailyAccountProvider);
      answer.complete();
      await settle();
      expect(c.read(readDaysProvider), isEmpty);
    });
  });

  group('Gast', () {
    test(
      'rät über den Gast-Weg, behält den Eintrag am Gerät und sieht die Auflösung',
      () async {
        server.revealFactId = 41;
        final ProviderContainer c = container();
        final DailySessionState start = await open(c, guestKey);
        expect(start.phase, DailyPhase.ready);
        expect(start.walk!.card!.question.storyId, 'h');
        expect(start.reveals, isEmpty, reason: 'vor dem Tipp keine Lösung');

        await c.read(dailySessionProvider(guestKey).notifier).choose('c2');
        final DailySessionState after = c.read(dailySessionProvider(guestKey));
        expect(server.calls.single.kind, 'guess');
        expect(after.reveals['h']!.title, 'Titel h');
        expect(after.walk!.recordFor('h')!.correct, isTrue);
        expect(after.stampFor, 'h');

        final DailyRecord stored = guestStore.read().single;
        expect(stored.operationId, 'op-1');
        expect(stored.recordedAt, DateTime.utc(2026, 12, 17, 9, 30));
        expect(stored.cityId, 'stadt-h');
        // P131e: daran erkennt die Karte beim Sammeln, dass man die
        // Geschichte schon aus dem Tagesrätsel kennt.
        expect(stored.factId, 41);
      },
    );

    test(
      'die nächste Karte ist zum Lesen und holt ihre Geschichte selbst',
      () async {
        final ProviderContainer c = container();
        await open(c, guestKey);
        final DailySession session = c.read(
          dailySessionProvider(guestKey).notifier,
        );
        await session.choose('c1');
        await session.next();
        final DailySessionState state = c.read(dailySessionProvider(guestKey));
        expect(state.walk!.card!.question.storyId, 'a');
        expect(state.walk!.card!.isReadCard, isTrue);
        expect(server.calls.last.action, DailyAction.read);
        expect(state.reveals['a']!.body, 'Text a');
        expect(state.stampFor, isNull, reason: 'kein Stempel beim Lesen');
      },
    );

    test(
      'was am Gerät schon beantwortet ist, schickt der Feed als ausgelassen mit',
      () async {
        await guestStore.replace(<DailyRecord>[
          DailyRecord(
            storyId: 'h',
            versionId: 'v-h',
            action: DailyAction.skip,
            day: FakeDailyRepository.day,
            operationId: 'op-alt',
          ),
        ]);
        final ProviderContainer c = container();
        final DailySessionState state = await open(c, guestKey);
        expect(server.excludes.single, <String>{'h'});
        expect(state.walk!.card!.question.storyId, 'a');
      },
    );
  });

  group('Konto', () {
    test('gibt über submit ab und legt am Gerät nichts ab', () async {
      final ProviderContainer c = container(account: 'konto-a');
      await open(c, accountKey);
      await c.read(dailySessionProvider(accountKey).notifier).choose('c2');
      expect(server.calls.single.kind, 'submit');
      expect(server.calls.single.operationId, 'op-1');
      expect(guestStore.read(), isEmpty);
    });

    test('eine Abgabe lädt „Schon gelesen“ neu (P63)', () async {
      final ProviderContainer c = container(account: 'konto-a');
      c.listen(dailyReadHistoryProvider(accountKey), (_, _) {});
      await open(c, accountKey);
      expect(server.historyCalls, 1);
      await c.read(dailySessionProvider(accountKey).notifier).choose('c2');
      await settle();
      expect(server.historyCalls, 2);
    });

    test(
      'ohne Netz bleibt der Tipp stehen, die Wiederholung trägt dieselbe Kennung',
      () async {
        final ProviderContainer c = container(account: 'konto-a');
        await open(c, accountKey);
        final DailySession session = c.read(
          dailySessionProvider(accountKey).notifier,
        );
        server.actionFailure = const DailyUnavailable(code: 'offline');
        await session.choose('c1');
        DailySessionState state = c.read(dailySessionProvider(accountKey));
        expect(state.busy, isFalse, reason: 'kein endloser Ladekreis');
        expect(state.actionFailure, isA<DailyUnavailable>());
        expect(state.pending!.choiceId, 'c1', reason: 'die Eingabe bleibt');
        expect(state.walk!.recordFor('h'), isNull);

        server.actionFailure = null;
        await session.retry();
        state = c.read(dailySessionProvider(accountKey));
        expect(
          server.calls.map((DailyCall call) => call.operationId),
          <String?>['op-1', 'op-1'],
        );
        expect(state.actionFailure, isNull);
        expect(state.walk!.recordFor('h')!.choiceId, 'c1');
      },
    );

    test(
      'eine verschwundene Geschichte wird übersprungen, mit Hinweis',
      () async {
        server.goneVersions.add('v-h');
        final ProviderContainer c = container(account: 'konto-a');
        await open(c, accountKey);
        await c.read(dailySessionProvider(accountKey).notifier).choose('c2');
        final DailySessionState state = c.read(
          dailySessionProvider(accountKey),
        );
        expect(state.storyGone, isTrue);
        expect(state.walk!.card!.question.storyId, 'a');
      },
    );

    test(
      'kommt der Feed nicht, gibt es einen Fehler und einen zweiten Versuch',
      () async {
        server.feedFailure = const DailyUnavailable(code: 'offline');
        final ProviderContainer c = container(account: 'konto-a');
        final DailySessionState failed = await open(c, accountKey);
        expect(failed.phase, DailyPhase.failed);
        await c.read(dailySessionProvider(accountKey).notifier).reload();
        expect(
          c.read(dailySessionProvider(accountKey)).phase,
          DailyPhase.ready,
        );
      },
    );

    test(
      'nach einem Funkloch lädt das Vollbild von selbst (P121, E-553)',
      () async {
        server.feedFailure = const DailyUnavailable(code: 'offline');
        final ProviderContainer c = container(account: 'konto-a');
        await open(c, accountKey);
        c.read(loadRecoveryProvider).retryNow();
        await settle();
        expect(
          c.read(dailySessionProvider(accountKey)).phase,
          DailyPhase.ready,
        );
      },
    );

    test('jedes Konto hat seinen eigenen Stand (E-100)', () async {
      final ProviderContainer c = container(account: 'konto-a');
      await open(c, accountKey);
      await c.read(dailySessionProvider(accountKey).notifier).choose('c2');
      const DailyKey other = (account: 'konto-b', languageCode: 'de');
      final DailySessionState b = await open(c, other);
      expect(b.walk!.recordFor('h'), isNull);
      expect(b.reveals, isEmpty);
    });
  });

  group('Übergabe beim Anmelden', () {
    DailyRecord guestRecord(String story, String op) => DailyRecord(
      storyId: story,
      versionId: 'v-$story',
      action: DailyAction.answer,
      choiceId: 'c2',
      day: FakeDailyRepository.day,
      operationId: op,
      recordedAt: DateTime.utc(2026, 12, 16, 8),
    );

    test(
      'jeder Tipp geht mit seiner Kennung und Zeit hoch, danach ist die Gast-Liste leer',
      () async {
        await guestStore.replace(<DailyRecord>[
          guestRecord('h', 'op-g1'),
          guestRecord('a', 'op-g2'),
        ]);
        final ProviderContainer c = container(account: 'konto-a');
        await c.read(dailyHandoverProvider.future);
        await settle();
        expect(
          server.calls.map((DailyCall call) => call.operationId),
          <String?>['op-g1', 'op-g2'],
        );
        expect(server.calls.first.recordedAt, DateTime.utc(2026, 12, 16, 8));
        expect(
          server.calls.every((DailyCall call) => call.kind == 'submit'),
          isTrue,
        );
        expect(guestStore.read(), isEmpty);
      },
    );

    test('ohne Netz bleibt alles liegen, was nicht angekommen ist', () async {
      await guestStore.replace(<DailyRecord>[guestRecord('h', 'op-g1')]);
      server.actionFailure = const DailyUnavailable(code: 'offline');
      final ProviderContainer c = container(account: 'konto-a');
      await c.read(dailyHandoverProvider.future);
      await settle();
      expect(guestStore.read().single.operationId, 'op-g1');
    });

    test('was es nicht mehr gibt, fällt weg', () async {
      await guestStore.replace(<DailyRecord>[guestRecord('h', 'op-g1')]);
      server.goneVersions.add('v-h');
      final ProviderContainer c = container(account: 'konto-a');
      await c.read(dailyHandoverProvider.future);
      await settle();
      expect(guestStore.read(), isEmpty);
    });

    test('als Gast passiert nichts', () async {
      await guestStore.replace(<DailyRecord>[guestRecord('h', 'op-g1')]);
      final ProviderContainer c = container();
      await c.read(dailyHandoverProvider.future);
      expect(server.calls, isEmpty);
      expect(guestStore.read(), hasLength(1));
    });
  });
}
