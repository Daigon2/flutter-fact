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

    /// Wie die Vorschau: der Name geht mit, wenn der Schalter zu sehen und an
    /// war.
    Future<SubmissionFailureKind?> send(
      ProviderContainer c, {
      bool isSwitchSeen = true,
    }) => c
        .read(creatorSubmitProvider.notifier)
        .submit(
          languageCode: 'de',
          showsName:
              isSwitchSeen && c.read(creatorDraftProvider).showsAuthorName,
        );
    Future<void> change(
      ProviderContainer c,
      StoryDraft Function(StoryDraft d) to,
    ) => c.read(creatorDraftProvider.notifier).edit(to);
    Future<void> flip(ProviderContainer c, {required bool isOn}) =>
        change(c, (StoryDraft d) => d.copyWith(showsAuthorName: isOn));
    Object? nameIn(String payload) =>
        (jsonDecode(payload) as Map<String, Object?>)['show_author_name'];

    /// Was bei der Redaktion liegt. Mehr als eine wäre doppelt.
    String waiting() {
      final List<String> ids = <String>[
        for (final String id in <String>['s1', 's2', 's3', 's4'])
          if (server.stateOf(id) == SubmissionState.submitted) id,
      ];
      expect(ids, hasLength(1));
      return server.payloadOf(ids.single)!;
    }

    test('der Name geht nur mit, wenn jemand ihn eingeschaltet hat', () async {
      final ProviderContainer c = container();
      await fill(c, isNamed: false);
      expect(await send(c), isNull);
      expect(nameIn(server.payloads.last), isNull);
      await fill(c);
      expect(await send(c), isNull);
      expect(nameIn(server.payloads.last), isTrue);
    });

    test('war der Schalter nicht zu sehen, geht der Name nicht mit, auch wenn '
        'der Server ihn kennt', () async {
      final ProviderContainer c = container();
      await fill(c);
      expect(await send(c, isSwitchSeen: false), isNull);
      expect(nameIn(server.payloads.last), isNull);
    });

    test('war er zu sehen und an, geht er mit, auch wenn die Auskunft gerade '
        'fehlt', () async {
      server.termsAnswer = null;
      final ProviderContainer c = container();
      await fill(c);
      expect(await send(c), isNull);
      expect(nameIn(server.payloads.last), isTrue);
    });

    /// Einmal abgeschickt, ohne Antwort. [landed] sagt, ob es ankam.
    Future<ProviderContainer> lost({
      required bool landed,
      bool isNamed = true,
    }) async {
      final ProviderContainer c = container();
      await fill(c, isNamed: isNamed);
      server.failSubmit = SubmissionFailureKind.unavailable;
      if (!landed) {
        server
          ..failSubmit = null
          ..afterSave = () => server.losesRequests = true;
      }
      expect(await send(c), SubmissionFailureKind.unavailable);
      server
        ..failSubmit = null
        ..losesRequests = false;
      expect(
        server.stateOf('s1'),
        landed ? SubmissionState.submitted : SubmissionState.draft,
      );
      return c;
    }

    for (final bool landed in <bool>[false, true]) {
      final String where = landed
          ? 'nur die Antwort ging verloren'
          : 'der Befehl kam nie an';

      for (final bool wasNamed in <bool>[true, false]) {
        test('$where, danach ${wasNamed ? 'aus' : 'an'}: bei der Redaktion '
            'liegt genau eine, mit der letzten Wahl', () async {
          final ProviderContainer c = await lost(
            landed: landed,
            isNamed: wasNamed,
          );
          await flip(c, isOn: !wasNamed);
          expect(await send(c), isNull);
          server.deliverLate();
          expect(nameIn(waiting()), wasNamed ? isNull : isTrue);
          expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.done);
          expect(c.read(creatorDraftProvider), const StoryDraft());
        });
      }

      test('$where, danach ein neuer Text: der neue liegt dort', () async {
        final ProviderContainer c = await lost(landed: landed);
        await change(c, (StoryDraft d) => d.copyWith(title: 'Neu'));
        expect(await send(c), isNull);
        server.deliverLate();
        expect(waiting(), contains('Neu'));
        expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.done);
      });

      test('$where, dazwischen ein Neustart: dasselbe', () async {
        await flip(await lost(landed: landed), isOn: false);
        final ProviderContainer later = container();
        expect(later.read(creatorDraftProvider).showsAuthorName, isFalse);
        expect(await send(later), isNull);
        server.deliverLate();
        expect(nameIn(waiting()), isNull);
      });

      test('$where, nichts geändert: dieselbe geht noch einmal', () async {
        final ProviderContainer c = await lost(landed: landed);
        expect(await send(c), isNull);
        server.deliverLate();
        expect(nameIn(waiting()), isTrue);
        expect(server.created, 1);
        expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.done);
      });

      test('$where, und danach geht bei jedem Schritt noch eine Antwort '
          'verloren: es bleibt eine, ohne Namen', () async {
        final ProviderContainer c = await lost(landed: landed);
        await flip(c, isOn: false);
        for (final void Function(SubmissionFailureKind? kind) step
            in <void Function(SubmissionFailureKind? kind)>[
              if (landed) (kind) => server.failWithdraw = kind,
              (kind) => server.failSave = kind,
              (kind) => server.failSubmit = kind,
            ]) {
          step(SubmissionFailureKind.unavailable);
          expect(await send(c), SubmissionFailureKind.unavailable);
          step(null);
        }
        expect(await send(c), isNull);
        server.deliverLate();
        expect(nameIn(waiting()), isNull);
        expect(server.created, landed ? 2 : 1);
      });
    }

    test('zurückgezogen, Antwort weg, und dann doch wieder an: die App hält '
        'die zurückgezogene nicht für eingereicht', () async {
      final ProviderContainer c = await lost(landed: true);
      await flip(c, isOn: false);
      server.failWithdraw = SubmissionFailureKind.unavailable;
      expect(await send(c), SubmissionFailureKind.unavailable);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      server.failWithdraw = null;
      await flip(c, isOn: true);
      expect(await send(c), isNull);
      expect(nameIn(waiting()), isTrue);
    });

    test('der verlorene Befehl kommt genau dazwischen an: trotzdem eine, ohne '
        'Namen', () async {
      final ProviderContainer c = await lost(landed: false);
      await flip(c, isOn: false);
      server.afterStatus = server.deliverLate;
      expect(await send(c), isNull);
      expect(nameIn(waiting()), isNull);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
    });

    test(
      'ohne Netz bleibt der Entwurf, und nichts gilt als gesendet',
      () async {
        final ProviderContainer c = await lost(landed: true);
        await flip(c, isOn: false);
        server.isOffline = true;
        expect(await send(c), SubmissionFailureKind.unavailable);
        expect(c.read(creatorDraftProvider).title, 'Titel');
        server.isOffline = false;
        expect(await send(c), isNull);
        expect(nameIn(waiting()), isNull);
      },
    );

    /// Die Redaktion hat `s1` zurückgegeben.
    void giveBack() => server
      ..put('s1', SubmissionState.rejected, version: 3)
      ..stories['s1'] = MyStory(
        id: 's1',
        state: SubmissionState.rejected,
        title: 'Titel',
        body: 'x' * 80,
        reviewNote: 'Wann war das?',
      );

    test('kam sie inzwischen zurück, hält die App an und zeigt den Grund; erst '
        'der nächste Tipp schickt die Überarbeitung', () async {
      final ProviderContainer c = await lost(landed: true);
      await flip(c, isOn: false);
      await change(c, (StoryDraft d) => d.copyWith(title: 'Neu'));
      giveBack();
      expect(await send(c), SubmissionFailureKind.returned);
      expect(server.submitted, 0);
      final StoryDraft draft = c.read(creatorDraftProvider);
      expect(draft.title, 'Neu');
      expect(draft.showsAuthorName, isFalse);
      expect(draft.revision, (id: 's1', note: 'Wann war das?'));
      expect(draft.step, StoryStep.write);
      expect(draft.attempt, isNull);

      expect(await send(container()), isNull);
      expect(nameIn(waiting()), isNull);
      expect(waiting(), contains('"revises_submission_id":"s1"'));
      expect(waiting(), contains('Neu'));
    });

    test('lässt sich der Grund nicht laden, geht nichts hinaus, und der '
        'nächste Tipp holt ihn', () async {
      final ProviderContainer c = await lost(landed: true);
      await flip(c, isOn: false);
      giveBack();
      final MyStory story = server.stories.remove('s1')!;
      expect(await send(c), SubmissionFailureKind.unavailable);
      expect(server.submitted, 0);
      server.stories['s1'] = story;
      expect(await send(c), SubmissionFailureKind.returned);
      expect(c.read(creatorDraftProvider).revision?.note, 'Wann war das?');
    });

    test('lehnt der Server die geänderte ab, kennt die App ihre alte '
        'weiter', () async {
      final ProviderContainer c = await lost(landed: false);
      await flip(c, isOn: false);
      await change(c, (StoryDraft d) => d.copyWith(title: 'Zu wild'));
      server.rejects = (String payload) => payload.contains('Zu wild');
      expect(await send(c), SubmissionFailureKind.invalid);
      // Jetzt erst kommt der verlorene Befehl an, mit Namen.
      server.deliverLate();
      await change(c, (StoryDraft d) => d.copyWith(title: 'Zahm'));
      expect(await send(container()), isNull);
      expect(waiting(), contains('Zahm'));
      expect(nameIn(waiting()), isNull);
    });

    test('wechselt mittendrin das Konto, bleibt der Entwurf des neuen '
        'unberührt', () async {
      final ProviderContainer c = await lost(landed: true);
      await flip(c, isOn: false);
      giveBack();
      server.afterStatus = () {
        who = 'bert';
        c.invalidate(creatorAccountProvider);
      };
      await send(c);
      expect(c.read(creatorDraftProvider), const StoryDraft());
      expect(store.read('bert'), isNull);
    });

    test('zurückgezogen, aber das Speichern danach scheitert: die Listen '
        'laden neu', () async {
      final ProviderContainer c = await lost(landed: true);
      c
        ..listen(mySubmissionsProvider, (_, _) {})
        ..listen(storiesOnMapProvider, (_, _) {});
      await pumpEventQueue();
      final int lists = server.mineLoads;
      final int balloons = server.waitingLoads;
      await flip(c, isOn: false);
      server.failSave = SubmissionFailureKind.unavailable;
      expect(await send(c), SubmissionFailureKind.unavailable);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      await pumpEventQueue();
      expect(server.mineLoads, lists + 1);
      expect(server.waitingLoads, balloons + 1);
    });

    group('ist sie inzwischen erschienen', () {
      Future<ProviderContainer> approved({required bool isNamed}) async {
        final ProviderContainer c = await lost(landed: true, isNamed: isNamed);
        server
          ..put('s1', SubmissionState.approved, version: 3)
          ..namesShown[7] = isNamed
          ..stories['s1'] = MyStory(
            id: 's1',
            state: SubmissionState.approved,
            title: 'Titel',
            body: 'x' * 80,
            factId: 7,
            showsAuthorName: isNamed,
          );
        return c;
      }

      test('und der Name jetzt aus, nimmt die App ihn dort weg', () async {
        final ProviderContainer c = await approved(isNamed: true);
        await flip(c, isOn: false);
        server.failName = SubmissionFailureKind.unavailable;
        expect(await send(c), SubmissionFailureKind.unavailable);
        server.failName = null;
        expect(await send(c), isNull);
        expect(server.namesShown[7], isFalse);
        expect(server.created, 1);
        expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.doneEarlier);
      });

      test('bleibt der geänderte Text, auch nach einem Neustart, und wird nie '
          'eine zweite Geschichte (E-315)', () async {
        final ProviderContainer c = await approved(isNamed: false);
        await change(c, (StoryDraft d) => d.copyWith(title: 'Neu'));
        expect(await send(c), isNull);
        expect(c.read(creatorDraftProvider).title, 'Neu');

        final ProviderContainer later = container();
        await change(later, (StoryDraft d) => d.copyWith(body: 'y' * 90));
        expect(await send(later), isNull);
        expect(
          later.read(creatorSubmitProvider),
          CreatorSubmitStatus.doneEarlier,
        );
        expect(server.created, 1);
        expect(later.read(creatorDraftProvider).body, 'y' * 90);

        // Unverändert noch einmal: dieselbe Antwort.
        expect(await send(later), isNull);
        expect(
          later.read(creatorSubmitProvider),
          CreatorSubmitStatus.doneEarlier,
        );
        expect(server.created, 1);

        await later.read(creatorSubmitProvider.notifier).leaveEarlier();
        expect(later.read(creatorDraftProvider), const StoryDraft());
        expect(store.read(anna), isNull);
      });

      test('und wechselt auf der letzten Seite das Konto, bleibt der Entwurf '
          'des neuen', () async {
        final ProviderContainer c = await approved(isNamed: false);
        await change(c, (StoryDraft d) => d.copyWith(title: 'Neu'));
        await send(c);
        who = 'bert';
        c.invalidate(creatorAccountProvider);
        await change(c, (StoryDraft d) => d.copyWith(title: 'Von Bert'));
        await c.read(creatorSubmitProvider.notifier).leaveEarlier();
        expect(c.read(creatorDraftProvider).title, 'Von Bert');
      });

      test('und der Name an, sagt sie es', () async {
        final ProviderContainer c = await approved(isNamed: true);
        await change(c, (StoryDraft d) => d.copyWith(title: 'Neu'));
        expect(await send(c), isNull);
        expect(server.namesShown[7], isTrue);
        expect(
          c.read(creatorSubmitProvider),
          CreatorSubmitStatus.doneEarlierNamed,
        );
      });

      test('und der Name erst jetzt an, veröffentlicht sie ihn nicht '
          'nebenbei', () async {
        final ProviderContainer c = await approved(isNamed: false);
        await flip(c, isOn: true);
        expect(await send(c), isNull);
        expect(server.namesShown[7], isFalse);
        expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.doneEarlier);
      });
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

    test('anders entschieden nach einer verlorenen Antwort: erst ist die alte '
        'Kennung verbraucht, dann gilt die neue Wahl', () async {
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.unavailable;
      await choose(c, isShown: true);
      server.failName = null;
      await choose(c, isShown: false);
      expect(server.namesShown[7], isFalse);
      await choose(c, isShown: true);
      expect(names(), <String>[
        'name 7 true op-0',
        // Der Server hat op-0 schon und lehnt sie mit anderem Inhalt ab.
        'name 7 false op-0',
        'name 7 false op-1',
        'name 7 true op-2',
      ]);
      expect(server.namesShown[7], isTrue);
    });

    test('ein verlorenes „an“ kann nach einem bestätigten „aus“ nicht mehr '
        'ankommen', () async {
      final ProviderContainer c = await opened();
      server.losesRequests = true;
      await choose(c, isShown: true);
      expect(now(c).trouble, StoryNameTrouble.unsure);
      server.losesRequests = false;
      await choose(c, isShown: false);
      expect(now(c), const StoryNameChoice(isShown: false));
      server.deliverLate();
      expect(server.namesShown[7], isFalse);
    });

    test('auch nicht, wenn das erste „aus“ abgelehnt wurde', () async {
      final ProviderContainer c = await opened();
      server.losesRequests = true;
      await choose(c, isShown: true);
      server
        ..losesRequests = false
        ..failName = SubmissionFailureKind.account;
      await choose(c, isShown: false);
      await pumpEventQueue();
      // Das „an“ ist noch offen, also kann die App nichts versprechen.
      expect(
        now(c),
        const StoryNameChoice(isShown: false, trouble: StoryNameTrouble.unsure),
      );
      server.failName = null;
      await choose(c, isShown: false);
      server.deliverLate();
      expect(server.namesShown[7], isFalse);
    });

    test('lehnt der Server auch die frische Kennung ab, ist nichts mehr '
        'offen', () async {
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.unavailable;
      await choose(c, isShown: true);
      server.failName = SubmissionFailureKind.invalid;
      await choose(c, isShown: false);
      expect(now(c).trouble, StoryNameTrouble.refused);
    });

    test('auch nicht, wenn die Seite dazwischen zu war', () async {
      final ProviderContainer c = container();
      final ProviderSubscription<StoryNameChoice> page = c.listen(
        storyNameProvider(key),
        (_, _) {},
      );
      await pumpEventQueue();
      server.losesRequests = true;
      await choose(c, isShown: true);
      server.losesRequests = false;
      page.close();
      await pumpEventQueue();

      // Inzwischen kennt der Server den Namen als an, von anderswo.
      server.nameOutside(7, isShown: true);
      c.listen(storyNameProvider(key), (_, _) {});
      await pumpEventQueue();
      expect(now(c).isShown, isTrue);
      await choose(c, isShown: false);
      server.deliverLate();
      expect(server.namesShown[7], isFalse);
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

    test('danach fragt die App den Server, was wirklich gilt', () async {
      final ProviderContainer c = await opened();
      // Auf einem anderen Gerät eingeschaltet, seit die Seite offen ist.
      server.nameOutside(7, isShown: true);
      server.failName = SubmissionFailureKind.account;
      await choose(c, isShown: true);
      await pumpEventQueue();
      expect(now(c), const StoryNameChoice(isShown: true));
    });

    test('auch wenn die Wahl hier schon einmal geändert wurde', () async {
      final ProviderContainer c = await opened();
      await choose(c, isShown: true);
      // Anderswo wieder ausgeschaltet: so stand es schon beim Öffnen.
      server.nameOutside(7, isShown: false);
      server.failName = SubmissionFailureKind.account;
      await choose(c, isShown: false);
      await pumpEventQueue();
      expect(now(c).isShown, isFalse);
    });

    test('bestätigt der Server nur aus dem Beleg, gilt, was heute dort '
        'steht', () async {
      server.nameOutside(7, isShown: true);
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.unavailable;
      await choose(c, isShown: false);
      server.failName = null;
      // Das kam an. Danach hat ein anderes Gerät ihn wieder eingeschaltet.
      server.nameOutside(7, isShown: true);
      await choose(c, isShown: false);
      await pumpEventQueue();
      expect(now(c), const StoryNameChoice(isShown: true));
    });

    test('ist auch das nicht zu laden, bleibt der letzte bekannte '
        'Stand', () async {
      final ProviderContainer c = await opened();
      server.failName = SubmissionFailureKind.account;
      server.stories.clear();
      await choose(c, isShown: true);
      await pumpEventQueue();
      expect(
        now(c),
        const StoryNameChoice(
          isShown: false,
          trouble: StoryNameTrouble.refused,
        ),
      );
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
