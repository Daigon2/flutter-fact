import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/features/editorial/application/editorial_decisions.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/story_work_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../editorial_fixtures.dart';

final NotifierProvider<_Account, String?> _account =
    NotifierProvider<_Account, String?>(_Account.new);

class _Account extends Notifier<String?> {
  @override
  String? build() => 'anna';

  void become(String? account) => state = account;
}

void main() {
  late FakeEditorialServer server;
  late InMemoryStoryWorkStore store;
  late ProviderContainer container;
  int operations = 0;

  setUp(() {
    server = FakeEditorialServer();
    store = InMemoryStoryWorkStore();
    operations = 0;
    container = ProviderContainer(
      overrides: [
        editorialRepositoryProvider.overrideWithValue(server),
        editorialAccountProvider.overrideWith((ref) => ref.watch(_account)),
        storyWorkStoreProvider.overrideWithValue(store),
        editorialOperationIdProvider.overrideWithValue(
          () => 'op${++operations}',
        ),
      ],
    );
    addTearDown(container.dispose);
    // Wie die App-Wurzel und die Seite.
    container
      ..listen(loadRecoveryProvider, (_, _) {})
      ..listen(editorialDecisionsProvider, (_, _) {});
  });

  EditorialDecisions decisions() =>
      container.read(editorialDecisionsProvider.notifier);
  List<EditorialDecision> entries() =>
      container.read(editorialDecisionsProvider);
  StoryWorks works() => container.read(storyWorksProvider.notifier);

  Future<OpenStories> load() {
    container.listen(openStoriesProvider('anna'), (_, _) {});
    return container.read(openStoriesProvider('anna').future);
  }

  group('Laden', () {
    testWidgets('die Geschichten', (tester) async {
      expect((await load()).stories.single.id, 's1');
    });

    testWidgets('ohne Rolle steht das da, und niemand fragt noch einmal', (
      tester,
    ) async {
      server.hasRole = false;
      expect(
        await container.read(editorialWaitingProvider('anna').future),
        null,
      );
      final OpenStories open = await load();
      expect(open.refusal, EditorialFailureKind.notAllowed);
      expect(open.stories, isEmpty);
      await tester.pump(const Duration(minutes: 5));
      expect(server.loads, 1);
    });

    testWidgets('ohne Netz kommt sie von selbst nach', (tester) async {
      server.failWith = EditorialFailureKind.offline;
      container.listen(openStoriesProvider('anna'), (_, _) {});
      await tester.pump(const Duration(milliseconds: 1));
      expect(container.read(openStoriesProvider('anna')).hasError, isTrue);
      server.failWith = null;
      await tester.pump(const Duration(seconds: 5));
      expect(
        container.read(openStoriesProvider('anna')).value?.stories,
        hasLength(1),
      );
    });

    testWidgets('eine entzogene Rolle nimmt auch den Eintrag im Profil weg', (
      tester,
    ) async {
      container.listen(editorialWaitingProvider('anna'), (_, _) {});
      expect(
        (await container.read(editorialWaitingProvider('anna').future))?.count,
        1,
      );
      server.hasRole = false;
      await load();
      await tester.pump(const Duration(milliseconds: 1));
      expect(
        await container.read(editorialWaitingProvider('anna').future),
        isNull,
      );
      await tester.pump(const Duration(milliseconds: 1));
    });
  });

  group('Arbeit', () {
    testWidgets('bleibt am Gerät und hängt am Konto', (tester) async {
      works().update(openStory(), (w) => w.copyWith(translatedTitle: 'Clock'));
      expect(store.read('anna')['s1']?.translatedTitle, 'Clock');
      container.read(_account.notifier).become('bert');
      expect(container.read(storyWorksProvider), isEmpty);
      container.read(_account.notifier).become('anna');
      expect(
        container.read(storyWorksProvider)['s1']?.translatedTitle,
        'Clock',
      );
      await tester.pump(const Duration(milliseconds: 1));
    });

    testWidgets('verfällt, wenn die Geschichte nicht mehr offen ist', (
      tester,
    ) async {
      works()
        ..update(openStory(), (w) => w.copyWith(note: 'a'))
        ..update(openStory(id: 'weg'), (w) => w.copyWith(note: 'b'));
      await load();
      await tester.pump(const Duration(milliseconds: 1));
      expect(container.read(storyWorksProvider).keys, <String>['s1']);
      expect(store.read('anna').keys, <String>['s1']);
    });

    testWidgets('gilt nur für den Stand, zu dem sie gehört', (tester) async {
      works().update(openStory(), (w) => w.copyWith(note: 'alt'));
      expect(works().of(openStory(version: 4)).note, isEmpty);
    });
  });

  group('Zehn Sekunden', () {
    testWidgets('erst danach geht es hinaus', (tester) async {
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(milliseconds: 9900));
      expect(server.returned, isEmpty);
      expect(entries().single.state, DecisionState.held);
      await tester.pump(const Duration(milliseconds: 200));
      expect(server.returned.single.note, 'Woher?');
      expect(server.returned.single.operation, 'op1');
      expect(entries().single.state, DecisionState.done);
    });

    testWidgets('Rückgängig: nichts war je unterwegs', (tester) async {
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 5));
      expect(decisions().undo('op1'), isTrue);
      await tester.pump(const Duration(minutes: 1));
      expect(server.returned, isEmpty);
      expect(entries(), isEmpty);
    });

    testWidgets('danach ist es zu spät', (tester) async {
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 11));
      expect(decisions().undo('op1'), isFalse);
      expect(entries(), hasLength(1));
    });

    testWidgets('zwei nacheinander haben jede ihre eigene Zeit', (
      tester,
    ) async {
      server.stories.add(openStory(id: 's2'));
      decisions().giveBack(openStory(), 'a');
      await tester.pump(const Duration(seconds: 6));
      decisions().giveBack(openStory(id: 's2'), 'b');
      await tester.pump(const Duration(seconds: 5));
      expect(server.returned.map((r) => r.id), <String>['s1']);
      await tester.pump(const Duration(seconds: 6));
      expect(server.returned.map((r) => r.id), <String>['s1', 's2']);
    });

    testWidgets('dieselbe Geschichte nicht zweimal', (tester) async {
      decisions()
        ..giveBack(openStory(), 'a')
        ..giveBack(openStory(), 'b');
      await tester.pump(const Duration(seconds: 11));
      expect(server.returned, hasLength(1));
    });

    testWidgets('im Hintergrund hält die Zeit an und beginnt danach neu', (
      tester,
    ) async {
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 8));
      container
          .read(appForegroundProvider.notifier)
          .apply(AppLifecycleState.paused);
      await tester.pump(const Duration(minutes: 3));
      expect(server.returned, isEmpty);
      container
          .read(appForegroundProvider.notifier)
          .apply(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 9));
      expect(server.returned, isEmpty);
      await tester.pump(const Duration(seconds: 2));
      expect(server.returned, hasLength(1));
    });

    testWidgets('ein Kontowechsel lässt nichts mehr hinaus', (tester) async {
      decisions().giveBack(openStory(), 'Woher?');
      container.read(_account.notifier).become('bert');
      await tester.pump(const Duration(minutes: 1));
      expect(server.returned, isEmpty);
      expect(entries(), isEmpty);
    });

    testWidgets('mit Vorlesehilfe dauert es länger', (tester) async {
      decisions().giveBack(
        openStory(),
        'Woher?',
        pause: EditorialDecisions.longPause,
      );
      await tester.pump(const Duration(seconds: 29));
      expect(server.returned, isEmpty);
      await tester.pump(const Duration(seconds: 2));
      expect(server.returned, hasLength(1));
    });
  });

  group('Nach dem Abschicken', () {
    testWidgets('angekommen: die Arbeit am Gerät ist weg', (tester) async {
      works().update(openStory(), (w) => w.copyWith(translatedTitle: 'Clock'));
      decisions().approve(
        openStory(),
        const StoryWork(storyId: 's1', version: 2, translatedTitle: 'Clock'),
      );
      await tester.pump(const Duration(seconds: 11));
      expect(server.approved.single.approval.translation?.title, 'Clock');
      expect(store.read('anna'), isEmpty);
    });

    testWidgets('kein Netz: es bleibt stehen, noch einmal nimmt dieselbe '
        'Kennung', (tester) async {
      works().update(openStory(), (w) => w.copyWith(translatedTitle: 'Clock'));
      server.failWith = EditorialFailureKind.offline;
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 11));
      expect(entries().single.state, DecisionState.failed);
      expect(entries().single.failure, EditorialFailureKind.offline);
      expect(store.read('anna'), isNotEmpty);
      server.failWith = null;
      // Von selbst geht nichts hinaus.
      await tester.pump(const Duration(minutes: 10));
      expect(server.returned, hasLength(1));
      decisions().retry('op1');
      await tester.pump(const Duration(milliseconds: 1));
      expect(server.returned.map((r) => r.operation), <String>['op1', 'op1']);
      expect(entries().single.state, DecisionState.done);
    });

    testWidgets('gescheitert lässt es sich auch verwerfen', (tester) async {
      server.failWith = EditorialFailureKind.incomplete;
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 11));
      expect(decisions().undo('op1'), isTrue);
      expect(entries(), isEmpty);
    });

    testWidgets('jemand war schneller: die Liste lädt neu', (tester) async {
      await load();
      server.stories.clear();
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 11));
      expect(entries().single.failure, EditorialFailureKind.gone);
      await tester.pump(const Duration(milliseconds: 1));
      expect(server.loads, 2);
      expect(
        container.read(openStoriesProvider('anna')).value?.stories,
        isEmpty,
      );
      expect(decisions().undo('op1'), isFalse, reason: 'nichts zu holen');
    });

    testWidgets('Rolle entzogen: danach steht es auch auf der Seite', (
      tester,
    ) async {
      await load();
      server.hasRole = false;
      decisions().giveBack(openStory(), 'Woher?');
      await tester.pump(const Duration(seconds: 11));
      expect(entries().single.failure, EditorialFailureKind.notAllowed);
      await tester.pump(const Duration(milliseconds: 1));
      expect(
        container.read(openStoriesProvider('anna')).value?.refusal,
        EditorialFailureKind.notAllowed,
      );
    });
  });
}
