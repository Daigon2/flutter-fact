import 'dart:async';

import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_moderation_repository.dart';

/// Der Notifier hinter Melden und Blockieren (P84).
void main() {
  late FakeModerationRepository repository;
  setUp(() => repository = FakeModerationRepository());

  ProviderContainer container({bool signedIn = true}) {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        moderationRepositoryProvider.overrideWithValue(repository),
        moderationSignedInProvider.overrideWithValue(signedIn),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('ohne Konto geht keine Anfrage ins Netz', () async {
    final ProviderContainer c = container(signedIn: false);

    final ModerationResult? result = await c
        .read(moderationProvider.notifier)
        .report(const StoryTarget(1), ReportReason.spam);

    expect(
      result,
      isA<ModerationFailed>().having(
        (r) => r.kind,
        'kind',
        ModerationFailureKind.accountRequired,
      ),
    );
    expect(repository.reports, isEmpty);
    expect(
      await c.read(moderationProvider.notifier).block(const PlayerTarget('h')),
      isA<ModerationFailed>(),
    );
    expect(repository.blocks, isEmpty);
  });

  test('meldet mit Grund und Begründung', () async {
    repository.outcome = ReportOutcome.alreadyReported;
    final ProviderContainer c = container();

    final ModerationResult? result = await c
        .read(moderationProvider.notifier)
        .report(const PlayerTarget('h'), ReportReason.offensive, details: 'x');

    expect(
      result,
      isA<ReportDone>().having(
        (r) => r.outcome,
        'outcome',
        ReportOutcome.alreadyReported,
      ),
    );
    expect(repository.reports.single, (
      const PlayerTarget('h'),
      ReportReason.offensive,
      'x',
    ));
  });

  test('ein zweiter Tipp während der Anfrage schickt nichts', () async {
    repository.gate = Completer<void>();
    final ProviderContainer c = container();
    final ModerationNotifier notifier = c.read(moderationProvider.notifier);

    final Future<ModerationResult?> first = notifier.block(
      const StoryTarget(3),
    );
    expect(c.read(moderationProvider), isTrue);
    expect(await notifier.block(const StoryTarget(3)), isNull);
    repository.gate!.complete();

    expect(await first, isA<BlockDone>());
    expect(repository.blocks, hasLength(1));
    expect(c.read(moderationProvider), isFalse);
  });

  test(
    'ein Fehler des Servers wird ein Ergebnis und gibt den Knopf frei',
    () async {
      repository.failure = const ModerationFailure(
        ModerationFailureKind.notAvailableYet,
        'PGRST202',
      );
      final ProviderContainer c = container();

      final ModerationResult? result = await c
          .read(moderationProvider.notifier)
          .block(const PlayerTarget('h'));

      expect(
        result,
        isA<ModerationFailed>().having(
          (r) => r.kind,
          'kind',
          ModerationFailureKind.notAvailableYet,
        ),
      );
      expect(c.read(moderationProvider), isFalse);
    },
  );

  test('Gründe je Ziel: eine Geschichte gibt sich nicht als jemand aus', () {
    expect(
      ReportReason.forTarget(const StoryTarget(1)),
      isNot(contains(ReportReason.impersonation)),
    );
    expect(
      ReportReason.forTarget(const PlayerTarget('h')),
      contains(ReportReason.impersonation),
    );
    expect(
      ReportReason.forTarget(const PlayerTarget('h')),
      isNot(contains(ReportReason.personalData)),
    );
  });
}
