import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Speicher und Provider des Tutorials: Merkung, Neuling, „jetzt fällig“.
void main() {
  final DateTime launch = DateTime.utc(2026, 12, 16, 9);

  group('Der flüchtige Speicher', () {
    test('ist ohne Datum ein Bestandsgerät', () {
      // Der sichere Standard für Tests, die mit dem Tutorial nichts zu tun
      // haben: ohne Datum erscheint die Tour nie.
      expect(InMemoryTutorialStore().firstLaunchAt(), isNull);
      expect(InMemoryTutorialStore().hasSeenTutorial(), isFalse);
    });

    test('merkt sich das Zeigen, idempotent', () async {
      final store = InMemoryTutorialStore();
      await store.markTutorialSeen();
      await store.markTutorialSeen();

      expect(store.hasSeenTutorial(), isTrue);
    });

    test('endNewcomer löscht das Datum', () async {
      final store = InMemoryTutorialStore(firstLaunchAt: launch);
      await store.endNewcomer();

      expect(store.firstLaunchAt(), isNull);
    });
  });

  group('Neuling, `app.jsx:96-101`', () {
    test('ohne Datum nie', () {
      expect(isTutorialNewcomerAt(firstLaunchAt: null, now: launch), isFalse);
    });

    test('bis knapp vor drei Tagen ja, ab drei Tagen nein', () {
      expect(
        isTutorialNewcomerAt(
          firstLaunchAt: launch,
          now: launch.add(const Duration(days: 3) - const Duration(seconds: 1)),
        ),
        isTrue,
      );
      expect(
        isTutorialNewcomerAt(
          firstLaunchAt: launch,
          now: launch.add(const Duration(days: 3)),
        ),
        isFalse,
      );
    });
  });

  ProviderContainer container({
    TutorialStore? store,
    List<FactId> collected = const <FactId>[],
    DateTime? now,
  }) {
    final c = ProviderContainer(
      overrides: [
        tutorialStoreProvider.overrideWithValue(
          store ?? InMemoryTutorialStore(firstLaunchAt: launch),
        ),
        tutorialClockProvider.overrideWithValue(() => now ?? launch),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collected),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  group('Fällig', () {
    test('erst wenn die Karte nach dem Sky-Fall steht', () {
      final c = container();
      expect(c.read(tutorialDueProvider), isFalse);

      c.read(mapSettledProvider.notifier).markSettled();

      expect(c.read(tutorialDueProvider), isTrue);
    });

    test('nicht für ein Bestandsgerät', () {
      final c = container(store: InMemoryTutorialStore());
      c.read(mapSettledProvider.notifier).markSettled();

      expect(c.read(tutorialDueProvider), isFalse);
    });

    test('nicht nach drei Tagen', () {
      final c = container(now: launch.add(const Duration(days: 4)));
      c.read(mapSettledProvider.notifier).markSettled();

      expect(c.read(tutorialDueProvider), isFalse);
    });

    test('nicht, wenn sie schon gesehen ist', () {
      final c = container(
        store: InMemoryTutorialStore(
          hasSeenTutorial: true,
          firstLaunchAt: launch,
        ),
      );
      c.read(mapSettledProvider.notifier).markSettled();

      expect(c.read(tutorialDueProvider), isFalse);
    });

    test('nicht für ein Konto mit Fortschritt', () {
      final c = container(collected: const <FactId>[FactId(17)]);
      c.read(mapSettledProvider.notifier).markSettled();

      expect(c.read(tutorialDueProvider), isFalse);
    });
  });

  group('Die Merkung „gesehen“', () {
    test('markSeen setzt den Zustand und schreibt einmal', () async {
      final store = _CountingTutorialStore();
      final c = container(store: store);
      final notifier = c.read(tutorialShownProvider.notifier);

      await notifier.markSeen();
      await notifier.markSeen();

      expect(c.read(tutorialShownProvider), isTrue);
      expect(store.writes, 1);
    });

    test(
      'die Oberfläche folgt sofort, auch wenn das Schreiben scheitert',
      () async {
        final c = container(store: _FailingTutorialStore());

        await expectLater(
          c.read(tutorialShownProvider.notifier).markSeen(),
          throwsStateError,
        );
        expect(c.read(tutorialShownProvider), isTrue);
      },
    );
  });

  group('Neuling beenden', () {
    test('setzt den Zustand und löscht das Datum im Speicher', () async {
      final store = InMemoryTutorialStore(firstLaunchAt: launch);
      final c = container(store: store);
      expect(c.read(tutorialNewcomerProvider), isTrue);

      await c.read(tutorialNewcomerProvider.notifier).end();

      expect(c.read(tutorialNewcomerProvider), isFalse);
      expect(store.firstLaunchAt(), isNull);
    });
  });
}

/// Zählt die Schreibvorgänge. Ein Fake mit Zustand, kein Mock
/// (`docs/engineering/testing.md` §5).
class _CountingTutorialStore extends InMemoryTutorialStore {
  _CountingTutorialStore() : super(firstLaunchAt: DateTime.utc(2026, 12, 16));

  int writes = 0;

  @override
  Future<void> markTutorialSeen() async {
    writes++;
    await super.markTutorialSeen();
  }
}

class _FailingTutorialStore extends InMemoryTutorialStore {
  @override
  Future<void> markTutorialSeen() async => throw StateError('Platte voll');
}
