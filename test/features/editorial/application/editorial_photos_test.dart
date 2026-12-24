import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/editorial/application/editorial_decisions.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/application/editorial_providers.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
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

/// Fotos in der Redaktion: laden, halten, abschicken (P127, F11).
void main() {
  late FakeEditorialServer stories;
  late FakePhotoServer photos;
  late InMemoryPhotoWorkStore store;
  late ProviderContainer container;
  late bool isOn;

  setUp(() {
    stories = FakeEditorialServer();
    photos = FakePhotoServer(stories);
    store = InMemoryPhotoWorkStore();
    isOn = true;
    int operations = 0;
    container = ProviderContainer(
      overrides: [
        editorialRepositoryProvider.overrideWithValue(stories),
        editorialPhotoRepositoryProvider.overrideWithValue(photos),
        editorialPhotosAreOnProvider.overrideWith((ref) => isOn),
        editorialAccountProvider.overrideWith((ref) => ref.watch(_account)),
        photoWorkStoreProvider.overrideWithValue(store),
        editorialOperationIdProvider.overrideWithValue(
          () => 'op${++operations}',
        ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(loadRecoveryProvider, (_, _) {})
      ..listen(editorialDecisionsProvider, (_, _) {});
  });

  EditorialDecisions decisions() =>
      container.read(editorialDecisionsProvider.notifier);
  List<EditorialDecision> entries() =>
      container.read(editorialDecisionsProvider);

  Future<ReviewPhotos> load() {
    container.listen(reviewPhotosProvider('anna'), (_, _) {});
    return container.read(reviewPhotosProvider('anna').future);
  }

  const StoryWork work = StoryWork(storyId: 's1', version: 2);
  PhotoReview yes([ReviewPhoto? photo]) => PhotoReview(
    photo: photo ?? reviewPhoto(),
    action: PhotoAction.approve,
    altTexts: const <String, String>{'de': 'Uhr', 'en': 'Clock'},
  );
  PhotoReview no() => PhotoReview(
    photo: reviewPhoto(),
    action: PhotoAction.reject,
    reason: PhotoReason.plate,
  );

  group('Laden', () {
    testWidgets('Schalter aus: keine einzige Anfrage', (tester) async {
      isOn = false;
      final ReviewPhotos open = await load();
      expect(open.photos, isEmpty);
      expect(open.isMissing, isFalse);
      expect(photos.loads, 0);
    });

    testWidgets('der Server kennt sie nicht: leer, und niemand fragt weiter', (
      tester,
    ) async {
      photos.failWith = EditorialFailureKind.notAvailableYet;
      expect((await load()).isMissing, isTrue);
      await tester.pump(const Duration(minutes: 5));
      expect(photos.loads, 1);
    });

    testWidgets('ohne Netz kommen sie von selbst nach', (tester) async {
      photos.failWith = EditorialFailureKind.offline;
      container.listen(reviewPhotosProvider('anna'), (_, _) {});
      await tester.pump(const Duration(milliseconds: 1));
      expect(container.read(reviewPhotosProvider('anna')).hasError, isTrue);
      photos.failWith = null;
      await tester.pump(const Duration(seconds: 5));
      expect(
        container.read(reviewPhotosProvider('anna')).value?.photos,
        hasLength(1),
      );
    });

    testWidgets('halbe Arbeit an einem Foto, das weg ist, verfällt', (
      tester,
    ) async {
      container.read(photoWorksProvider.notifier)
        ..update('p1', (w) => w.withText('de', 'Uhr'))
        ..update('weg', (w) => w.withText('de', 'Kiosk'));
      await load();
      expect(store.read('anna').keys, <String>['p1']);
    });
  });

  group('Mit der Geschichte', () {
    testWidgets('E3: erst die Geschichte, dann das Foto, und beides erst nach '
        'der Zeit', (tester) async {
      decisions().approve(openStory(), work, photo: yes());
      await tester.pump(const Duration(milliseconds: 9900));
      expect(stories.log, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      expect(stories.log, <String>['approve s1', 'photo approve p1']);
      expect(entries().map((d) => d.state), <DecisionState>[
        DecisionState.done,
        DecisionState.done,
      ]);
      expect(photos.reviewed.single.review.altTexts['en'], 'Clock');
      expect(photos.reviewed.single.operation, isNot('op1'));
    });

    testWidgets('Rückgängig nimmt beides zurück', (tester) async {
      decisions().approve(openStory(), work, photo: yes());
      await tester.pump(const Duration(seconds: 5));
      expect(decisions().undo('op1'), isTrue);
      await tester.pump(const Duration(minutes: 1));
      expect(stories.log, isEmpty);
      expect(entries(), isEmpty);
    });

    testWidgets('die Geschichte ist schon weg: über das Foto geht nichts '
        'hinaus, und die Beschreibung bleibt', (tester) async {
      container
          .read(photoWorksProvider.notifier)
          .update('p1', (w) => w.withText('de', 'Uhr'));
      stories.stories.clear();
      decisions().approve(openStory(), work, photo: yes());
      await tester.pump(const Duration(seconds: 11));
      expect(stories.log, <String>['approve s1']);
      expect(entries().single.failure, EditorialFailureKind.gone);
      expect(store.read('anna')['p1']?.altTexts['de'], 'Uhr');
    });

    testWidgets('das Netz reißt dazwischen ab: noch einmal schickt nur das '
        'Foto, mit derselben Kennung', (tester) async {
      photos.failWith = EditorialFailureKind.offline;
      decisions().approve(openStory(), work, photo: yes());
      await tester.pump(const Duration(seconds: 11));
      final PhotoDecision photo = entries().whereType<PhotoDecision>().single;
      expect(photo.state, DecisionState.failed);
      expect(photo.story?.id, 's1');
      await tester.pump(const Duration(minutes: 10));
      expect(photos.reviewed, hasLength(1), reason: 'von selbst geht nichts');
      photos.failWith = null;
      decisions().retry(photo.operation);
      await tester.pump(const Duration(milliseconds: 1));
      expect(
        stories.log.where((String c) => c.startsWith('approve')),
        hasLength(1),
      );
      expect(photos.reviewed.map((r) => r.operation).toSet(), hasLength(1));
      expect(entries().first.state, DecisionState.done);
    });

    testWidgets('zurückgeben nimmt das Nein zum Foto mit', (tester) async {
      decisions().giveBack(openStory(), 'Woher?', photo: no());
      await tester.pump(const Duration(seconds: 11));
      expect(stories.log, <String>['return s1', 'photo reject p1']);
    });

    testWidgets('ein Kontowechsel zwischen beiden hält das Foto an', (
      tester,
    ) async {
      stories.beforeAnswer = () =>
          container.read(_account.notifier).become('bert');
      decisions().approve(openStory(), work, photo: yes());
      await tester.pump(const Duration(seconds: 11));
      expect(stories.log, <String>['approve s1']);
      expect(entries(), isEmpty);
    });
  });

  group('Ein Foto allein', () {
    testWidgets('hat dieselben zehn Sekunden', (tester) async {
      decisions().reviewPhoto(yes());
      await tester.pump(const Duration(seconds: 9));
      expect(photos.reviewed, isEmpty);
      await tester.pump(const Duration(seconds: 2));
      expect(photos.reviewed, hasLength(1));
    });

    testWidgets('dasselbe nicht zweimal', (tester) async {
      decisions()
        ..reviewPhoto(yes())
        ..reviewPhoto(no());
      await tester.pump(const Duration(seconds: 11));
      expect(photos.reviewed, hasLength(1));
    });

    testWidgets('E6: jemand war schneller. Der zweite sieht, wie es jetzt '
        'steht, und die Liste lädt neu', (tester) async {
      await load();
      photos.photos.clear();
      photos.now = ReviewPhotoState.rejected;
      decisions().reviewPhoto(yes());
      await tester.pump(const Duration(seconds: 11));
      final PhotoDecision mine = entries().single as PhotoDecision;
      expect(mine.failure, EditorialFailureKind.gone);
      expect(mine.now, ReviewPhotoState.rejected);
      expect(mine.isOpenAgain, isFalse);
      expect(photos.loads, 2);
    });

    testWidgets('angekommen: die Beschreibung am Gerät ist weg', (
      tester,
    ) async {
      container
          .read(photoWorksProvider.notifier)
          .update('p1', (w) => w.withText('de', 'Uhr'));
      decisions().reviewPhoto(yes());
      await tester.pump(const Duration(seconds: 11));
      expect(store.read('anna'), isEmpty);
    });
  });

  group('Welche Fotos für sich warten', () {
    List<String> loose(List<ReviewPhoto> all) => <String>[
      for (final ReviewPhoto p in loosePhotosOf(all, entries())) p.id,
    ];

    testWidgets('Geschichte entschieden oder gemeldet, sonst nicht', (
      tester,
    ) async {
      expect(
        loose(<ReviewPhoto>[
          reviewPhoto(),
          reviewPhoto(id: 'p2', isStoryOpen: false),
          reviewPhoto(id: 'p3', state: ReviewPhotoState.hidden),
          reviewPhoto(id: 'p4', state: ReviewPhotoState.published),
        ]),
        <String>['p2', 'p3', 'p4'],
      );
    });

    testWidgets('entschieden fehlt es. Kommt danach eine neue Meldung, ist es '
        'wieder da', (tester) async {
      final ReviewPhoto photo = reviewPhoto(isStoryOpen: false);
      decisions().reviewPhoto(yes(photo));
      expect(loose(<ReviewPhoto>[photo]), isEmpty);
      expect(
        loose(<ReviewPhoto>[
          reviewPhoto(
            state: ReviewPhotoState.hidden,
            changedAt: DateTime.utc(2026, 12, 25),
          ),
        ]),
        <String>['p1'],
      );
      await tester.pump(const Duration(seconds: 11));
    });
  });
}
