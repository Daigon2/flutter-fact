import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/application/story_name_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_submission_repository.dart';

/// Name und Münzen an der eigenen Geschichte (P111).
void main() {
  const String anna = 'anna';
  const StoryTerms both = StoryTerms(canShowName: true, approvalCoins: 37);

  late FakeSubmissionRepository server;
  late InMemoryCreatorDraftStore store;
  late List<String> decided;
  late int factLoads;
  late int operations;
  String? who = anna;

  setUp(() {
    server = FakeSubmissionRepository()..termsAnswer = both;
    store = InMemoryCreatorDraftStore();
    decided = <String>[];
    factLoads = 0;
    operations = 0;
    who = anna;
  });

  ProviderContainer container() {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        submissionRepositoryProvider.overrideWithValue(server),
        creatorDraftStoreProvider.overrideWithValue(store),
        creatorOperationIdProvider.overrideWithValue(
          () => 'op-${operations++}',
        ),
        creatorAccountProvider.overrideWith((ref) => who),
        storyDecidedProvider.overrideWithValue(decided.add),
        allFactsProvider.overrideWith((ref) async {
          factLoads++;
          return const <Fact>[];
        }),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('Was der Server verspricht', () {
    test('kommt an, sobald er antwortet, vorher und ohne ihn nichts', () async {
      final ProviderContainer c = container();
      c.listen(storyTermsProvider, (_, _) {});
      expect(c.read(storyTermsProvider), StoryTerms.none);
      await pumpEventQueue();
      expect(c.read(storyTermsProvider), both);

      server.termsAnswer = null;
      final ProviderContainer old = container();
      old.listen(storyTermsProvider, (_, _) {});
      await pumpEventQueue();
      expect(old.read(storyTermsProvider), StoryTerms.none);
    });

    test('ein Gast fragt nicht', () async {
      who = null;
      final ProviderContainer c = container();
      c.listen(storyTermsProvider, (_, _) {});
      await pumpEventQueue();
      expect(c.read(storyTermsProvider), StoryTerms.none);
      expect(server.termsLoads, 0);
    });

    test('nach dem Abmelden gilt nichts mehr', () async {
      final ProviderContainer c = container();
      c.listen(storyTermsProvider, (_, _) {});
      await pumpEventQueue();
      who = null;
      c.invalidate(creatorAccountProvider);
      await pumpEventQueue();
      expect(c.read(storyTermsProvider), StoryTerms.none);
    });

    test(
      'ein zweiter Anlauf fragt nur nach einem Fehler noch einmal',
      () async {
        server.isOffline = true;
        final ProviderContainer c = container();
        c.listen(storyTermsProvider, (_, _) {});
        await pumpEventQueue();
        expect(server.termsLoads, 1);
        server.isOffline = false;
        retryStoryTerms(c.read, c.invalidate);
        await pumpEventQueue();
        expect(c.read(storyTermsProvider), both);
        retryStoryTerms(c.read, c.invalidate);
        await pumpEventQueue();
        expect(server.termsLoads, 2);
      },
    );
  });

  group('Abschicken', () {
    Future<void> fill(ProviderContainer c, {bool isNamed = true}) => c
        .read(creatorDraftProvider.notifier)
        .edit(
          (StoryDraft d) => d.copyWith(
            title: 'Titel',
            body: 'x' * 80,
            place: const StoryPlace(latitude: 48.1, longitude: 11.5),
            showsAuthorName: isNamed,
          ),
        );
    Future<SubmissionFailureKind?> send(ProviderContainer c) =>
        c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');
    Object? sentName([int index = 0]) =>
        (jsonDecode(server.payloads[index])
            as Map<String, Object?>)['show_author_name'];

    test('der Name geht nur mit, wenn jemand ihn eingeschaltet hat', () async {
      final ProviderContainer c = container();
      await fill(c, isNamed: false);
      expect(await send(c), isNull);
      expect(sentName(), isNull);
      // Ohne Wahl muss auch niemand auf die Antwort warten.
      expect(server.termsLoads, 0);

      await fill(c);
      expect(await send(c), isNull);
      expect(sentName(1), isTrue);
    });

    test('die Wahl wartet auf den Server, statt still zu verfallen', () async {
      final ProviderContainer c = container();
      await fill(c);
      // Niemand hat bisher gefragt: gerade geöffnet und sofort abgeschickt.
      final Future<SubmissionFailureKind?> sending = send(c);
      expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.sending);
      expect(await sending, isNull);
      expect(sentName(), isTrue);
    });

    test('kennt der Server den Namen nicht, geht die Geschichte ohne ihn '
        'hinaus', () async {
      server.termsAnswer = null;
      final ProviderContainer c = container();
      await fill(c);
      expect(await send(c), isNull);
      expect(sentName(), isNull);

      server.termsAnswer = const StoryTerms(
        canShowName: false,
        approvalCoins: 50,
      );
      final ProviderContainer other = container();
      await fill(other);
      expect(await send(other), isNull);
      expect(sentName(1), isNull);
    });

    test('kam schon das erste Einreichen an und sind die Bedingungen danach '
        'nicht zu laden, fehlt trotzdem nichts', () async {
      server.failSubmit = SubmissionFailureKind.unavailable;
      await fill(container());
      expect(await send(container()), SubmissionFailureKind.unavailable);
      server
        ..failSubmit = null
        ..termsAnswer = null;
      final ProviderContainer later = container();
      expect(await send(later), isNull);
      expect(server.submitted, 1);
      // Nicht „die frühere Fassung“: geändert hat niemand etwas.
      expect(later.read(creatorSubmitProvider), CreatorSubmitStatus.done);
    });

    test('danach ausgeschaltet: die App sagt, dass die frühere Fassung '
        'ankam', () async {
      server.failSubmit = SubmissionFailureKind.unavailable;
      final ProviderContainer c = container();
      await fill(c);
      expect(await send(c), SubmissionFailureKind.unavailable);
      server.failSubmit = null;
      await c
          .read(creatorDraftProvider.notifier)
          .edit((StoryDraft d) => d.copyWith(showsAuthorName: false));
      expect(await send(c), isNull);
      expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.doneEarlier);
    });
  });

  group('Später ändern', () {
    const ({String account, String id}) key = (account: anna, id: 's9');

    setUp(
      () => server.stories['s9'] = const MyStory(
        id: 's9',
        state: SubmissionState.approved,
        title: 'Klavier',
        body: 'Es stand hier.',
        factId: 7,
      ),
    );

    Future<ProviderContainer> opened() async {
      final ProviderContainer c = container()
        ..listen(storyNameProvider(key), (_, _) {})
        ..listen(allFactsProvider, (_, _) {});
      await pumpEventQueue();
      return c;
    }

    StoryNameChoice now(ProviderContainer c) => c.read(storyNameProvider(key));
    Future<void> choose(ProviderContainer c, {required bool isShown}) => c
        .read(storyNameProvider(key).notifier)
        .choose(factId: 7, isShown: isShown);
    List<String> names() => <String>[
      for (final String call in server.calls)
        if (call.startsWith('name')) call,
    ];

    test('beginnt mit dem, was der Server sagt, und lädt danach die Fakten '
        'neu', () async {
      final ProviderContainer c = await opened();
      expect(now(c).isShown, isFalse);
      expect(factLoads, 1);
      await choose(c, isShown: true);
      await pumpEventQueue();
      expect(now(c), const StoryNameChoice(isShown: true));
      expect(server.namesShown[7], isTrue);
      expect(factLoads, 2);
      await choose(c, isShown: false);
      expect(now(c), const StoryNameChoice(isShown: false));
      expect(names(), <String>['name 7 true op-0', 'name 7 false op-1']);
    });

    test('solange etwas unterwegs ist, geht kein zweiter Befehl hinaus, und '
        'dieselbe Wahl noch einmal auch nicht', () async {
      final ProviderContainer c = await opened();
      final Completer<void> gate = Completer<void>();
      server.hold = gate.future;
      final Future<void> first = choose(c, isShown: true);
      expect(now(c).isSaving, isTrue);
      await choose(c, isShown: false);
      gate.complete();
      await first;
      await choose(c, isShown: true);
      expect(names(), hasLength(1));
      expect(now(c), const StoryNameChoice(isShown: true));
    });

    test('ohne Antwort: der Wunsch bleibt stehen, die App sagt es, und noch '
        'einmal schickt dieselbe Kennung', () async {
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.unavailable;
      await choose(c, isShown: true);
      expect(
        now(c),
        const StoryNameChoice(isShown: true, trouble: StoryNameTrouble.unsure),
      );
      server.failName = null;
      await choose(c, isShown: true);
      expect(now(c), const StoryNameChoice(isShown: true));
      expect(names(), <String>['name 7 true op-0', 'name 7 true op-0']);
    });

    test('anders entschieden nach einer verlorenen Antwort: neue Kennung, und '
        'die alte kommt nie wieder', () async {
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.unavailable;
      await choose(c, isShown: true);
      server.failName = null;
      await choose(c, isShown: false);
      expect(server.namesShown[7], isFalse);
      await choose(c, isShown: true);
      expect(names(), <String>[
        'name 7 true op-0',
        'name 7 false op-1',
        'name 7 true op-2',
      ]);
      expect(server.namesShown[7], isTrue);
    });

    test('eine Ablehnung stellt zurück, was vorher galt', () async {
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.account;
      await choose(c, isShown: true);
      expect(
        now(c),
        const StoryNameChoice(
          isShown: false,
          trouble: StoryNameTrouble.refused,
        ),
      );
      expect(factLoads, 1);
    });
  });

  group('Die Redaktion hat entschieden', () {
    MySubmission waiting(String id) => MySubmission(
      id: id,
      state: SubmissionState.submitted,
      createdAt: DateTime.utc(2026, 12, 23),
      place: const StoryPlace(latitude: 48.1, longitude: 11.5),
      isReadable: true,
    );

    test('verschwindet eine aus der Prüfung, liest die App den Münzstand '
        'neu, sonst nicht', () async {
      server.list = <MySubmission>[waiting('a')];
      final ProviderContainer c = container()
        ..listen(storiesOnMapProvider, (_, _) {});
      await pumpEventQueue();
      expect(decided, isEmpty);

      server.list = <MySubmission>[waiting('a'), waiting('b')];
      refreshMyStories(c.invalidate);
      await pumpEventQueue();
      expect(decided, isEmpty);

      server.isOffline = true;
      refreshMyStories(c.invalidate);
      await pumpEventQueue();
      expect(decided, isEmpty);

      server
        ..isOffline = false
        ..list = <MySubmission>[waiting('b')];
      refreshMyStories(c.invalidate);
      await pumpEventQueue();
      expect(decided, <String>[anna]);
    });
  });
}
