import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/facts/data/datasources/remote/supabase_fact_remote_data_source.dart';
import 'package:fact_app/features/facts/data/repositories/supabase_fact_repository.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/progression/data/bundled_kiosk_catalog.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device.dart';
import 'support/world.dart';

/// Was jemand ohne Konto sieht, und was ihm verschlossen bleibt.
void guestContract(World Function() world) {
  late Device guest;
  setUpAll(() => guest = world().guest);

  test('Städte kommen mit Mittelpunkt und beiden Namen', () async {
    final List<City> cities = await guest.cities.fetchCities();

    expect(cities.map((City c) => c.slug), containsAll(<String>['muenchen']));
    for (final City city in cities) {
      expect(city.center, isNotNull, reason: city.slug);
      expect(city.names['en'], isNotEmpty, reason: city.slug);
    }
    expect(guest.diagnostics.names, isEmpty);
  });

  test('Fakten kommen vollständig und ohne unlesbares Feld', () async {
    final FactBatch batch = await guest.facts.fetchFacts();

    expect(batch.report.defects.map((d) => '$d'), isEmpty);
    expect(batch.facts, isNotEmpty);
    for (final Fact fact in world().facts) {
      expect(fact.coordinates, isNotNull);
      expect(fact.city!.id, world().city.id);
      expect(fact.isApproved, isTrue);
      expect(fact.isMine, isFalse);
      expect(fact.authorName, isNull);
      expect(fact.createdAtUtc?.isUtc, isNot(isFalse));
    }
  });

  test('kleine Seiten liefern dieselben Fakten wie eine große', () async {
    final SupabaseFactRepository small = SupabaseFactRepository(
      dataSource: SupabaseFactRemoteDataSource(guest.client),
      pageSize: 3,
    );
    List<int> idsOf(FactBatch batch) => <int>[
      for (final Fact fact in batch.facts) fact.id.value,
    ];

    final List<int> ids = idsOf(await small.fetchFacts());

    expect(ids.length, greaterThan(3));
    expect(ids, List<int>.of(ids.toSet())..sort());
    expect(ids, idsOf(await guest.facts.fetchFacts()));
  });

  test('der Text eines Fakts steht auf Deutsch und Englisch da', () async {
    final Fact known = world().facts.first;
    final FactBatch batch = await guest.facts.fetchFactById(known.id);

    final FactText german = batch.facts.single.contentFor('de');
    final FactText english = batch.facts.single.contentFor('en');
    expect(german.title, isNotEmpty);
    expect(english.title, isNotEmpty);
    expect(english.title, isNot(german.title));
    expect(english.body, isNot(german.body));
    expect(english.category, isNot(german.category));
  });

  test('Rätsel kommen in beiden Sprachen und verraten keine Lösung', () async {
    for (final Fact fact in world().facts) {
      for (final FactPuzzle puzzle in fact.puzzles) {
        expect(puzzle.expectedAnswer, isNull);
        expect(puzzle.explanation, isNull);
      }
      final List<Puzzle> german = await guest.puzzles.puzzlesOfFact(
        fact.id.value,
        'de',
      );
      final List<Puzzle> english = await guest.puzzles.puzzlesOfFact(
        fact.id.value,
        'en',
      );
      expect(german, isNotEmpty);
      expect(
        english.map((Puzzle p) => p.versionId),
        german.map((Puzzle p) => p.versionId),
      );
      expect(english.map((Puzzle p) => p.languageCode).toSet(), <String>{'en'});
      expect(german.map((Puzzle p) => p.difficulty), everyElement(isNotNull));
    }
  });

  test('Rangliste und Spielerkarte sind öffentlich', () async {
    for (final RankingPeriod period in RankingPeriod.values) {
      final LeaderboardFilter filter = LeaderboardFilter(
        period: period,
        city: world().city.id,
      );
      await guest.leaderboard.top(filter: filter, limit: 10);
    }
    expect(await guest.leaderboard.card(newOperationId()), isNull);
  });

  test('der Kiosk im Gerät ist der Kiosk auf dem Server', () async {
    final KioskCatalog server = await world().editor.kiosk.catalog(
      world().editor.id,
    );
    List<String> shelf(KioskCatalog catalog) => <String>[
      for (final KioskItem item in catalog.items)
        <Object?>[
          item.slot,
          item.key,
          item.price,
          item.minLevel,
          item.requiredCity,
          item.requiredStories,
        ].join(' '),
    ];
    expect(shelf(bundledGuestKioskCatalog), shelf(server));
  });

  test('Sammeln verlangt ein Konto', () async {
    final Fact fact = world().facts.first;
    await expectLater(
      guest.collect(fact),
      throwsA(isA<CollectAccountRequired>()),
    );
    await expectLater(
      guest.collection.recordOffline(
        factId: fact.id.value,
        operationId: newOperationId(),
      ),
      throwsA(isA<CollectAccountRequired>()),
    );
    await expectLater(
      guest.collection.collectedFactIds(world().editor.id),
      throwsA(isA<CollectAccountRequired>()),
    );
  });

  test('Merken, Archiv und Name verlangen ein Konto', () async {
    await expectLater(
      guest.saved.savedFactIds(world().editor.id),
      throwsA(_saveRefused),
    );
    await expectLater(
      guest.saved.setSaved(
        factId: world().facts.first.id.value,
        saved: true,
        operationId: newOperationId(),
      ),
      throwsA(_saveRefused),
    );
    await expectLater(
      guest.facts.fetchMyArchivedFacts(),
      throwsA(isA<FactAccessDenied>()),
    );
    await expectLater(
      guest.auth.setUsername(userId: world().editor.id, username: 'gast_qx'),
      throwsA(isA<AuthRequestRejected>()),
    );
  });

  test('Rätsel lösen und Hinweise verlangen ein Konto', () async {
    final Solution solution = world().solutions.first;
    await expectLater(
      guest.puzzles.submitAnswer(
        versionId: solution.versionId,
        languageCode: solution.language,
        answer: solution.answer,
        operationId: newOperationId(),
      ),
      throwsA(isA<PuzzleSignInRequired>()),
    );
    await expectLater(
      guest.puzzles.hints(
        versionId: solution.versionId,
        languageCode: solution.language,
      ),
      throwsA(isA<PuzzleSignInRequired>()),
    );
    await expectLater(
      guest.puzzles.revealHint(
        versionId: solution.versionId,
        languageCode: solution.language,
        number: 1,
        shownPrice: 0,
        operationId: newOperationId(),
      ),
      throwsA(isA<PuzzleSignInRequired>()),
    );
    await expectLater(
      guest.puzzles.myProgress(),
      throwsA(isA<PuzzleSignInRequired>()),
    );
  });

  test('Verlauf und Zeitzone der Geschichte des Tages auch', () async {
    await expectLater(
      guest.daily.history(languageCode: 'de'),
      throwsA(isA<DailyWrongIdentity>()),
    );
    await expectLater(
      guest.daily.setTimezone(
        zone: 'Europe/Berlin',
        expectedVersion: 0,
        operationId: newOperationId(),
      ),
      throwsA(isA<DailyWrongIdentity>()),
    );
  });

  test('Melden und Blockieren auch', () async {
    final StoryTarget target = StoryTarget(world().facts.first.id.value);
    final Matcher refused = throwsA(
      isA<ModerationFailure>().having(
        (ModerationFailure f) => f.kind,
        'kind',
        ModerationFailureKind.accountRequired,
      ),
    );
    await expectLater(
      guest.moderation.report(target, ReportReason.spam),
      refused,
    );
    await expectLater(guest.moderation.block(target), refused);
    await expectLater(guest.moderation.myBlocks(), refused);
    await expectLater(
      guest.moderation.unblock(newOperationId(), operationId: newOperationId()),
      refused,
    );
  });

  test('der eigene Platz fragt den Server ohne Konto gar nicht erst', () async {
    await expectLater(
      guest.leaderboard.own(
        world().editor.id,
        filter: LeaderboardFilter.initial,
      ),
      throwsA(isA<LeaderboardUnavailable>()),
    );
  });
}

final Matcher _saveRefused = isA<SaveFactUnavailable>().having(
  (SaveFactUnavailable f) => f.code,
  'code',
  '42501',
);
