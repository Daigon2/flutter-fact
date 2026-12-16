import 'dart:async';

import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_saved_facts_repository.dart';

const SaveFactUnavailable _offline = SaveFactUnavailable(code: 'offline');
const FactId _one = FactId(1);

List<FactId> ids(List<int> values) => values.map(FactId.new).toList();

/// Merken (P09c): sofort sichtbar, aber nur behauptet, was der Server hat.
void main() {
  late FakeSavedFactsRepository server;
  late Map<String?, CollectedFactsStore> stores;
  late String? account;
  late ProviderContainer container;

  setUp(() {
    server = FakeSavedFactsRepository();
    stores = <String?, CollectedFactsStore>{};
    account = 'anna';
    container = ProviderContainer(
      overrides: [
        savedFactsRepositoryProvider.overrideWithValue(server),
        collectedFactsAccountProvider.overrideWith((ref) => account),
        savedFactsStoreForAccountProvider.overrideWith(
          (ref, String? of) =>
              stores.putIfAbsent(of, InMemoryCollectedFactsStore.new),
        ),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
  });

  // Erst hier anhängen: ein Test legt vorher fest, was am Gerät liegt.
  void open() => container.listen(savedFactsProvider, (_, _) {});

  SavedFactsNotifier notifier() =>
      container.read(savedFactsForAccountProvider(account).notifier);
  List<FactId> shown() => container.read(savedFactsProvider);
  List<FactId> stored([String? of = 'anna']) =>
      stores[of]?.readCollectedFacts() ?? const <FactId>[];
  Future<void> switchTo(String? next) async {
    account = next;
    container.invalidate(collectedFactsAccountProvider);
    await pumpEventQueue();
  }

  group('Merken', () {
    setUp(open);

    test('steht sofort da, am Gerät erst nach der Bestätigung', () async {
      final Completer<void> answer = Completer<void>();
      server.onSet = (_) => answer.future;

      final Future<void> saving = notifier().setSaved(_one, saved: true);
      expect(shown(), ids(<int>[1]));
      await pumpEventQueue();
      expect(stored(), isEmpty);

      answer.complete();
      await saving;
      expect(stored(), ids(<int>[1]));
    });

    test('ein Fehlschlag nimmt es zurück und sagt es', () async {
      server.onSet = (_) async => throw _offline;
      await expectLater(
        notifier().setSaved(_one, saved: true),
        throwsA(isA<SaveFactUnavailable>()),
      );
      expect(shown(), isEmpty);
      expect(stored(), isEmpty);
    });

    test('auch das Zurücknehmen: danach ist es wieder gemerkt', () async {
      await notifier().setSaved(_one, saved: true);
      server.onSet = (_) async => throw _offline;
      await expectLater(
        notifier().setSaved(_one, saved: false),
        throwsA(isA<SaveFactUnavailable>()),
      );
      expect(shown(), ids(<int>[1]));
      expect(stored(), ids(<int>[1]));
    });

    test('was schon so ist, geht nicht noch einmal hinaus', () async {
      await notifier().setSaved(_one, saved: true);
      await notifier().setSaved(_one, saved: true);
      expect(server.sent, hasLength(1));
      expect(shown(), ids(<int>[1]));
    });

    test('schnelles Hin und Her: einer nach dem anderen, der letzte Wunsch '
        'gilt', () async {
      final List<Completer<void>> answers = <Completer<void>>[];
      server.onSet = (_) {
        answers.add(Completer<void>());
        return answers.last.future;
      };
      final Future<void> first = notifier().setSaved(_one, saved: true);
      final Future<void> second = notifier().setSaved(_one, saved: false);
      await pumpEventQueue();
      expect(answers, hasLength(1), reason: 'nie zwei zugleich');

      answers[0].complete();
      await pumpEventQueue();
      answers[1].complete();
      await Future.wait(<Future<void>>[first, second]);

      expect(server.sent.map((SentSave s) => s.saved), <bool>[true, false]);
      expect(
        server.sent.map((SentSave s) => s.operationId).toSet(),
        hasLength(2),
        reason: 'zwei Absichten, zwei Kennungen',
      );
      expect(shown(), isEmpty);
    });

    test('scheitert der erste, geht der zweite Wunsch trotzdem '
        'hinaus', () async {
      // Der gescheiterte kann gebucht haben. Ohne den zweiten stünde der Fakt
      // dann auf dem Server und hier nicht.
      final Completer<void> first = Completer<void>();
      server.onSet = (SentSave sent) =>
          sent.saved ? first.future : Future<void>.value();
      final Future<void> saving = notifier().setSaved(_one, saved: true);
      final Future<void> undoing = notifier().setSaved(_one, saved: false);
      first.completeError(_offline);
      await Future.wait(<Future<void>>[saving, undoing]);

      expect(server.sent.last.saved, isFalse);
      expect(shown(), isEmpty);
    });

    test('als Gast bleibt es am Gerät', () async {
      await switchTo(null);
      await notifier().setSaved(_one, saved: true);
      expect(server.sent, isEmpty);
      expect(stored(null), ids(<int>[1]));
    });
  });

  group('Konten (E-100)', () {
    setUp(open);

    test('die Liste des einen zeigt sich nie beim anderen', () async {
      await notifier().setSaved(_one, saved: true);
      await switchTo('ben');
      expect(shown(), isEmpty);
    });

    test('eine späte Bestätigung landet nicht beim Neuen', () async {
      final Completer<void> answer = Completer<void>();
      server.onSet = (_) => answer.future;
      final Future<void> saving = notifier().setSaved(_one, saved: true);
      await switchTo('ben');
      answer.complete();
      await saving;

      expect(shown(), isEmpty);
      expect(stored('ben'), isEmpty);
    });

    test('nach dem Abmelden schreibt sie nichts mehr ans Gerät', () async {
      // `wipeAccountData` hat die Liste gerade gelöscht.
      final Completer<void> answer = Completer<void>();
      server.onSet = (_) => answer.future;
      final Future<void> saving = notifier().setSaved(_one, saved: true);
      await switchTo(null);
      answer.complete();
      await saving;
      expect(stored(), isEmpty);
    });
  });

  group('Abgleich', () {
    Future<void> sync() async {
      open();
      container.listen(savedFactsSyncProvider, (_, _) {});
      await container.read(savedFactsSyncProvider.future);
    }

    test('die Liste des Servers gilt, in seiner Reihenfolge', () async {
      stores['anna'] = InMemoryCollectedFactsStore(ids(<int>[8]));
      server.saved['anna'] = <int>[4, 2];
      await sync();
      expect(shown(), ids(<int>[4, 2]));
      expect(stored(), ids(<int>[4, 2]));
    });

    test('ohne Netz bleibt stehen, was am Gerät liegt', () async {
      stores['anna'] = InMemoryCollectedFactsStore(ids(<int>[8]));
      server.readError = _offline;
      await expectLater(sync(), throwsA(isA<SaveFactUnavailable>()));
      expect(shown(), ids(<int>[8]));
    });

    test('als Gast Gemerktes geht ins Konto über, genau einmal', () async {
      stores[null] = InMemoryCollectedFactsStore(ids(<int>[2, 5]));
      server.saved['anna'] = <int>[2];
      await sync();
      expect(server.sent.map((SentSave s) => s.factId), <int>[5]);
      expect(shown(), ids(<int>[2, 5]));
      expect(stored(null), isEmpty);
    });

    test('bricht das Netz ab, bleibt der Rest beim Gast liegen', () async {
      stores[null] = InMemoryCollectedFactsStore(ids(<int>[5, 6, 7]));
      server.onSet = (SentSave sent) async {
        if (sent.factId == 6) {
          throw _offline;
        }
      };
      await expectLater(sync(), throwsA(isA<SaveFactUnavailable>()));
      expect(stored(null), ids(<int>[6, 7]));
      expect(shown(), ids(<int>[5]));
    });

    test('ein Fakt, den es nicht mehr gibt, hält nichts auf', () async {
      stores[null] = InMemoryCollectedFactsStore(ids(<int>[5, 6]));
      server.onSet = (SentSave sent) async {
        if (sent.factId == 5) {
          throw const SaveFactGone(code: '22023');
        }
      };
      await sync();
      expect(shown(), ids(<int>[6]));
      expect(stored(null), isEmpty);
    });

    test('was währenddessen getippt wird, gewinnt', () async {
      stores['anna'] = InMemoryCollectedFactsStore(ids(<int>[1]));
      final Completer<List<int>> slow = Completer<List<int>>();
      server.onRead = () => slow.future;
      open();
      container.listen(savedFactsSyncProvider, (_, _) {});
      await pumpEventQueue();

      await notifier().setSaved(const FactId(9), saved: true);
      await notifier().setSaved(_one, saved: false);
      slow.complete(<int>[1, 3]);
      await container.read(savedFactsSyncProvider.future);

      expect(shown(), ids(<int>[3, 9]));
      expect(stored(), ids(<int>[3, 9]));
    });
  });
}
