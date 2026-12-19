import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_session.dart';
import 'package:fact_app/features/daily/domain/daily_time_zone.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/daily/domain/trip_wishlist.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_daily_repository.dart';

/// Fortsetzen, „Mehr aus einer Stadt“, Reiseliste und Zeitzone im Ablauf
/// (P64).
void main() {
  late FakeDailyRepository server;
  late DateTime now;
  late int ids;
  late String? deviceZone;
  late InMemoryDailyZoneVersionStore versions;
  late InMemoryTripWishlistStore wishes;

  DailyQuestion q(String id, String city) => DailyQuestion(
    storyId: id,
    versionId: 'v-$id',
    format: DailyFormat.trueFalse,
    teaser: 'Anreißer $id',
    question: 'Frage $id',
    cityId: city,
    choices: const <DailyChoice>[
      DailyChoice(id: 'c1', label: 'Nein'),
      DailyChoice(id: 'c2', label: 'Ja'),
    ],
  );

  DailyFeed feed({DateTime? day, String? zone = 'Europe/Berlin'}) => DailyFeed(
    serverDay: day ?? FakeDailyRepository.day,
    today: DailyEntry(question: q('h', 'rom')),
    next: <DailyQuestion>[
      q('a', 'rom'),
      q('b', 'paris'),
      q('c', 'paris'),
      q('d', 'rom'),
    ],
    timezone: zone,
  );

  setUp(() {
    server = FakeDailyRepository(feed());
    now = DateTime.utc(2026, 12, 17, 9);
    ids = 0;
    deviceZone = null;
    versions = InMemoryDailyZoneVersionStore();
    wishes = InMemoryTripWishlistStore();
  });

  ProviderContainer container({String? account}) {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        dailyRepositoryProvider.overrideWithValue(server),
        dailyGuestStoreProvider.overrideWithValue(InMemoryDailyGuestStore()),
        dailyAccountProvider.overrideWithValue(account),
        dailyClockProvider.overrideWithValue(() => now),
        dailyOperationIdsProvider.overrideWithValue(() => 'op-${++ids}'),
        dailyDeviceZoneProvider.overrideWithValue(() async => deviceZone),
        dailyZoneVersionStoreProvider.overrideWithValue(versions),
        tripWishlistStoreProvider.overrideWithValue(wishes),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() async {
    for (int i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<ProviderSubscription<DailySessionState>> open(
    ProviderContainer c,
    DailyKey key,
  ) async {
    final ProviderSubscription<DailySessionState> sub = c.listen(
      dailySessionProvider(key),
      (_, _) {},
    );
    await settle();
    return sub;
  }

  Future<void> close(ProviderSubscription<DailySessionState> sub) async {
    sub.close();
    await settle();
  }

  const DailyKey guest = (account: null, languageCode: 'de');
  const DailyKey account = (account: 'konto-a', languageCode: 'de');

  String? cardOf(ProviderContainer c, DailyKey key) =>
      c.read(dailySessionProvider(key)).walk?.card?.question.storyId;

  group('Mehr aus einer Stadt', () {
    test(
      'nach der Auflösung führt die Wahl in die Stadt, davor nicht',
      () async {
        final ProviderContainer c = container();
        await open(c, guest);
        final DailySession session = c.read(
          dailySessionProvider(guest).notifier,
        );
        await session.pickCity('paris');
        expect(cardOf(c, guest), 'h', reason: 'heute ist noch nicht aufgelöst');

        await session.choose('c2');
        await session.pickCity('paris');
        expect(cardOf(c, guest), 'b');
        expect(c.read(dailySessionProvider(guest)).walk!.card!.inCity, isTrue);
        expect(
          c.read(dailySessionProvider(guest)).reveals['b'],
          isNotNull,
          reason: 'Lese-Karte, gleich gelesen',
        );

        session.clearCity();
        expect(c.read(dailySessionProvider(guest)).walk!.cityFilter, isNull);
      },
    );
  });

  group('Fortsetzen', () {
    test('wieder geöffnet nach fünf Minuten: dieselbe Geschichte mit ihrer '
        'Auflösung, ohne zweite Abgabe', () async {
      final ProviderContainer c = container();
      ProviderSubscription<DailySessionState> sub = await open(c, guest);
      await c.read(dailySessionProvider(guest).notifier).choose('c2');
      await c.read(dailySessionProvider(guest).notifier).next();
      expect(cardOf(c, guest), 'a');
      await close(sub);
      final int calls = server.calls.length;

      now = now.add(const Duration(minutes: 5));
      sub = await open(c, guest);
      expect(cardOf(c, guest), 'a');
      expect(c.read(dailySessionProvider(guest)).reveals['a'], isNotNull);
      expect(server.calls.length, calls, reason: 'kein zweites Lesen');
      await close(sub);
    });

    test(
      'nach zehn Minuten eine neue Geschichte, die Stadt läuft weiter',
      () async {
        final ProviderContainer c = container();
        ProviderSubscription<DailySessionState> sub = await open(c, guest);
        final DailySession session = c.read(
          dailySessionProvider(guest).notifier,
        );
        await session.choose('c2');
        await session.pickCity('rom');
        expect(cardOf(c, guest), 'a');
        await close(sub);

        now = now.add(const Duration(minutes: 10));
        sub = await open(c, guest);
        expect(cardOf(c, guest), 'd');
        expect(c.read(dailySessionProvider(guest)).walk!.cityFilter, 'rom');
        await close(sub);
      },
    );

    test('ist heute noch offen, beginnt es bei heute', () async {
      final ProviderContainer c = container();
      ProviderSubscription<DailySessionState> sub = await open(c, guest);
      expect(cardOf(c, guest), 'h');
      await close(sub);
      now = now.add(const Duration(minutes: 1));
      sub = await open(c, guest);
      expect(cardOf(c, guest), 'h');
      await close(sub);
    });

    test('ein neuer Server-Tag beginnt neu, auch nach einer Minute', () async {
      final ProviderContainer c = container();
      ProviderSubscription<DailySessionState> sub = await open(c, guest);
      await c.read(dailySessionProvider(guest).notifier).choose('c2');
      await c.read(dailySessionProvider(guest).notifier).next();
      await close(sub);

      server.feedResult = feed(day: DateTime.utc(2026, 12, 18));
      now = now.add(const Duration(minutes: 1));
      sub = await open(c, guest);
      // Heute ist am neuen Tag wieder dieselbe geplante, aber ein Gast hat
      // sie am Vortag gelesen: es geht mit dem Feed weiter, nicht mit `a`.
      expect(cardOf(c, guest), isNot('a'));
      await close(sub);
    });

    test(
      'ein anderes Konto setzt nicht fort, was der Gast offen hatte',
      () async {
        final ProviderContainer c = container();
        final ProviderSubscription<DailySessionState> sub = await open(
          c,
          guest,
        );
        await c.read(dailySessionProvider(guest).notifier).choose('c2');
        await close(sub);
        expect(c.read(dailyResumeProvider)?.account, isNull);
        expect(c.read(dailyResumeProvider), isNotNull);
        final ProviderContainer other = container(account: 'konto-a');
        expect(other.read(dailyResumeProvider), isNull);
      },
    );
  });

  group('Zeitzone', () {
    test('steht das Gerät in einer anderen Zone, setzt das Konto sie und '
        'lädt den Feed neu', () async {
      deviceZone = 'America/New_York';
      final ProviderContainer c = container(account: 'konto-a');
      final ProviderSubscription<DailySessionState> sub = await open(
        c,
        account,
      );
      expect(server.zoneCalls, <(String, int)>[('America/New_York', 0)]);
      expect(versions.read('konto-a'), 1);
      expect(
        server.excludes.length,
        2,
        reason: 'zweiter Abruf nach dem Setzen',
      );
      await close(sub);
    });

    test('beim nächsten Wechsel geht die gemerkte Fassung mit', () async {
      deviceZone = 'Asia/Tokyo';
      server.zoneVersion = 4;
      await versions.write('konto-a', 4);
      final ProviderContainer c = container(account: 'konto-a');
      await close(await open(c, account));
      expect(server.zoneCalls.single, ('Asia/Tokyo', 4));
      expect(versions.read('konto-a'), 5);
    });

    test(
      'dieselbe Zone, ein Gast oder eine unbrauchbare Zone: kein Aufruf',
      () async {
        deviceZone = 'Europe/Berlin';
        await close(await open(container(account: 'konto-a'), account));
        deviceZone = 'America/New_York';
        await close(await open(container(), guest));
        deviceZone = 'CET';
        await close(await open(container(account: 'konto-a'), account));
        expect(server.zoneCalls, isEmpty);
      },
    );

    test('ein Konflikt hält das Vollbild nicht auf und wird in diesem Lauf '
        'nicht wiederholt', () async {
      deviceZone = 'America/New_York';
      server.zoneVersion = 2; // ein anderes Gerät war schneller
      final ProviderContainer c = container(account: 'konto-a');
      final ProviderSubscription<DailySessionState> sub = await open(
        c,
        account,
      );
      expect(c.read(dailySessionProvider(account)).phase, DailyPhase.ready);
      await close(sub);
      await close(await open(c, account));
      expect(server.zoneCalls.length, 1);
      expect(versions.read('konto-a'), isNull);
    });
  });

  group('Reiseliste', () {
    test('merken und wieder herausnehmen, je Konto getrennt', () async {
      final ProviderContainer c = container(account: 'konto-a');
      final TripWishlist list = c.read(tripWishlistProvider.notifier);
      expect(await list.toggle('rom'), isTrue);
      expect(wishes.read('konto-a'), <String>['rom']);
      expect(wishes.read(null), isEmpty);
      expect(await list.toggle('rom'), isFalse);
      expect(wishes.read('konto-a'), isEmpty);
    });

    test('beim Anmelden wandert die Liste des Gastes ins Konto', () async {
      await wishes.write(null, <String>['wien']);
      await wishes.write('konto-a', <String>['rom']);
      final ProviderContainer c = container(account: 'konto-a');
      expect(c.read(tripWishlistProvider), <String>['rom', 'wien']);
      await settle();
      expect(wishes.read('konto-a'), <String>['rom', 'wien']);
      expect(wishes.read(null), isEmpty);
    });
  });
}
