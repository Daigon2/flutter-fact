import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_read_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_daily_repository.dart';

/// „Schon gelesen“ je Stadt (P63), `daily-story.jsx:419-458`.
void main() {
  late FakeDailyRepository server;
  late InMemoryDailyGuestStore guestStore;

  setUp(() {
    server = FakeDailyRepository(DailyFeed(serverDay: FakeDailyRepository.day));
    guestStore = InMemoryDailyGuestStore();
  });

  ProviderContainer container({String? account}) {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        dailyRepositoryProvider.overrideWithValue(server),
        dailyGuestStoreProvider.overrideWithValue(guestStore),
        dailyAccountProvider.overrideWithValue(account),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<List<DailyReadStory>> readList(
    ProviderContainer c,
    DailyReadKey key,
  ) async {
    c.listen(dailyReadListProvider(key), (_, _) {});
    return c.read(dailyReadListProvider(key).future);
  }

  DailyEntry entry(String id, {required String city}) => DailyEntry(
    question: dailyQuestion(id),
    record: DailyRecord(
      storyId: id,
      versionId: 'v-$id',
      action: DailyAction.read,
      day: FakeDailyRepository.day,
      cityId: city,
    ),
    reveal: DailyReveal(
      title: 'Titel $id',
      body: 'Text $id',
      source: 'Quelle',
      cityId: city,
    ),
  );

  DailyRecord guestRecord(String id, {required String city, int minute = 0}) =>
      DailyRecord(
        storyId: id,
        versionId: 'v-$id',
        action: DailyAction.answer,
        choiceId: 'c1',
        day: FakeDailyRepository.day,
        cityId: city,
        operationId: 'op-$id',
        recordedAt: DateTime.utc(2026, 12, 17, 9, minute),
      );

  group('ein Fakt, den man aus der Geschichte des Tages kennt (P131e)', () {
    // `dailyKnownFactBonus`, `daily-story.jsx:182-195`: nur, wer geraten hat.
    DailyEntry known(String id, {required int fact, required bool? correct}) =>
        DailyEntry(
          question: dailyQuestion(id),
          record: DailyRecord(
            storyId: id,
            versionId: 'v-$id',
            action: correct == null ? DailyAction.skip : DailyAction.answer,
            day: FakeDailyRepository.day,
            correct: correct,
          ),
          reveal: DailyReveal(
            title: 'Titel',
            body: 'Text',
            source: 'Quelle',
            factId: fact,
          ),
        );

    test('Konto: aus dem Verlauf, übersprungen zählt nicht', () async {
      server.historyResult['de'] = <DailyEntry>[
        known('a', fact: 7, correct: false),
        known('b', fact: 8, correct: null),
      ];
      final ProviderContainer c = container(account: 'konto-a');

      expect(await dailyKnowsFact(c.read, 7), isTrue);
      expect(await dailyKnowsFact(c.read, 8), isFalse);
      expect(await dailyKnowsFact(c.read, 9), isFalse);
    });

    test('Gast: aus dem Eintrag am Gerät, ohne Anfrage', () async {
      await guestStore.replace(<DailyRecord>[
        DailyRecord(
          storyId: 'a',
          versionId: 'v-a',
          action: DailyAction.answer,
          day: FakeDailyRepository.day,
          correct: true,
          factId: 7,
        ),
      ]);
      final ProviderContainer c = container();

      expect(await dailyKnowsFact(c.read, 7), isTrue);
      expect(await dailyKnowsFact(c.read, 8), isFalse);
      expect(server.calls, isEmpty);
    });

    test('ohne Netz kommt der Hinweis nicht, und nichts bricht', () async {
      final ProviderContainer c = ProviderContainer(
        overrides: [dailyAccountProvider.overrideWithValue('konto-a')],
      );
      addTearDown(c.dispose);

      expect(await dailyKnowsFact(c.read, 7), isFalse);
    });
  });

  group('Konto', () {
    test(
      'nimmt den Verlauf des Servers, nur die Stadt, in seiner Reihenfolge',
      () async {
        server.historyResult['de'] = <DailyEntry>[
          entry('b', city: 'goe'),
          entry('x', city: 'muc'),
          entry('a', city: 'goe'),
        ];
        final ProviderContainer c = container(account: 'konto-a');
        final List<DailyReadStory> list = await readList(c, (
          account: 'konto-a',
          languageCode: 'de',
          cityId: 'goe',
        ));
        expect(<String>[for (final s in list) s.storyId], <String>['b', 'a']);
        expect(list.first.reveal.title, 'Titel b');
        expect(server.calls, isEmpty, reason: 'ein Konto rät nicht nach');
      },
    );

    test('zwei Städte teilen sich einen Abruf', () async {
      server.historyResult['de'] = <DailyEntry>[entry('a', city: 'goe')];
      final ProviderContainer c = container(account: 'konto-a');
      await readList(c, (
        account: 'konto-a',
        languageCode: 'de',
        cityId: 'goe',
      ));
      await readList(c, (
        account: 'konto-a',
        languageCode: 'de',
        cityId: 'muc',
      ));
      expect(server.historyCalls, 1);
    });

    test('Gast-Einträge am Gerät zählen für ein Konto nicht', () async {
      await guestStore.replace(<DailyRecord>[guestRecord('g', city: 'goe')]);
      final ProviderContainer c = container(account: 'konto-a');
      final List<DailyReadStory> list = await readList(c, (
        account: 'konto-a',
        languageCode: 'de',
        cityId: 'goe',
      ));
      expect(list, isEmpty);
    });
  });

  group('Gast', () {
    test(
      'holt die Auflösung für die eigenen Tipps der Stadt, Neuestes zuerst',
      () async {
        await guestStore.replace(<DailyRecord>[
          guestRecord('a', city: 'stadt-a', minute: 1),
          guestRecord('b', city: 'woanders', minute: 2),
        ]);
        final ProviderContainer c = container();
        final List<DailyReadStory> list = await readList(c, (
          account: null,
          languageCode: 'en',
          cityId: 'stadt-a',
        ));
        expect(list.single.reveal.title, 'Title a');
        // Nur die eine Stadt, derselbe Tipp wie am Gerät, nichts gespeichert.
        expect(server.calls.single.kind, 'guess');
        expect(server.calls.single.versionId, 'v-a');
        expect(server.calls.single.choiceId, 'c1');
        expect(server.calls.single.action, DailyAction.answer);
        expect(server.historyCalls, 0);
      },
    );

    test('Reihenfolge nach Zeitpunkt, nicht nach Ablage', () async {
      await guestStore.replace(<DailyRecord>[
        guestRecord('a', city: 'x', minute: 1),
        guestRecord('b', city: 'x', minute: 5),
      ]);
      // Die Fälschung legt die Stadt aus der Kennung ab, hier egal: gefiltert
      // wird nach dem Eintrag am Gerät.
      final List<DailyReadStory> list = await readList(container(), (
        account: null,
        languageCode: 'de',
        cityId: 'x',
      ));
      expect(<String>[for (final s in list) s.storyId], <String>['b', 'a']);
    });

    test('eine zurückgezogene Geschichte fällt still heraus', () async {
      await guestStore.replace(<DailyRecord>[
        guestRecord('a', city: 'x', minute: 1),
        guestRecord('b', city: 'x', minute: 2),
      ]);
      server.goneVersions.add('v-b');
      final List<DailyReadStory> list = await readList(container(), (
        account: null,
        languageCode: 'de',
        cityId: 'x',
      ));
      expect(<String>[for (final s in list) s.storyId], <String>['a']);
    });

    test('ohne Netz scheitert die Liste, statt halb dazustehen', () async {
      await guestStore.replace(<DailyRecord>[guestRecord('a', city: 'x')]);
      server.actionFailure = const DailyUnavailable(code: 'offline');
      final ProviderContainer c = container();
      const DailyReadKey key = (account: null, languageCode: 'de', cityId: 'x');
      c.listen(dailyReadListProvider(key), (_, _) {});
      await expectLater(
        c.read(dailyReadListProvider(key).future),
        throwsA(isA<DailyUnavailable>()),
      );
    });
  });
}
