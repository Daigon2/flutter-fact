import 'package:fact_app/app/account/sign_out_note.dart';
import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/domain/reading_streak.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/domain/entities/plan_draft.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/plans.dart';
import '../../support/fake_notifiers.dart';
import '../../support/munich_density.dart';

/// Was die Rückfrage zum Abmelden nennt (P121, E-634).
void main() {
  final DateTime now = DateTime(2026, 12, 24, 12);

  Future<ProviderContainer> phone({
    AppLanguage language = AppLanguage.de,
    int streak = 0,
    HuntRun? hunt,
    List<String> cities = const <String>[],
    String title = '',
    bool inRound = false,
    bool planning = false,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        readClockProvider.overrideWithValue(() => now),
        readDaysStoreProvider.overrideWithValue(
          InMemoryReadDaysStore(<ReadDay>{
            for (int i = 0; i < streak; i++)
              ReadDay.of(DateTime(now.year, now.month, now.day - i)),
          }),
        ),
        huntRunProvider.overrideWith(() => SeededHuntRunNotifier(hunt)),
        creatorAccountProvider.overrideWithValue('anna'),
        roundIsActiveProvider.overrideWithValue(inRound),
        rallyIsOnProvider.overrideWithValue(true),
      ],
    );
    addTearDown(container.dispose);
    for (final String city in cities) {
      await container.read(tripWishlistProvider.notifier).toggle(city);
    }
    if (planning) {
      container
          .read(planDraftsProvider.notifier)
          .open(
            PlanDraft(
              key: 'k',
              plan: planOf(
                const <PlanStation>[],
              ).copyWith(occasion: PlanOccasion.justSo),
            ),
          );
    }
    if (title.isNotEmpty) {
      await container
          .read(creatorDraftProvider.notifier)
          .edit((StoryDraft draft) => draft.copyWith(title: title));
    }
    return container;
  }

  HuntRun running() => HuntRun.start(
    HuntPlan(
      stops: <HuntStop>[
        HuntStop(
          fact: munichFacts().first,
          puzzle: munichFacts().first.puzzles.first,
        ),
      ],
      difficulty: PuzzleDifficulty.leicht,
      duration: HuntDuration.thirty,
    ),
    startedAt: now.toUtc(),
  );

  test('liegt nichts am Handy, sagt sie nichts dazu', () async {
    expect((await phone()).read(signOutNoteProvider), isNull);
  });

  test('eine Rallye, die noch niemand gespeichert hat (P126, R14)', () async {
    final ProviderContainer container = await phone(planning: true);
    expect(
      container.read(signOutNoteProvider),
      endsWith('\n• die Rallye, die du gerade planst'),
    );
  });

  test('sie nennt alles, was es gibt', () async {
    final ProviderContainer container = await phone(
      streak: 3,
      hunt: running(),
      cities: <String>['rom'],
      title: 'Mein Brunnen',
    );
    expect(
      container.read(signOutNoteProvider),
      'Das ist nur auf diesem Gerät gespeichert und wird beim Abmelden gelöscht:\n'
      '• deine Lese-Serie (3 Tage)\n'
      '• deine offene Schnitzeljagd\n'
      '• deine Reiseliste (1 Stadt)\n'
      '• die Geschichte, die du gerade schreibst',
    );
  });

  test('und nur, was es gibt, auch auf Englisch', () async {
    final ProviderContainer container = await phone(
      language: AppLanguage.en,
      streak: 1,
    );
    expect(
      container.read(signOutNoteProvider),
      'This is stored only on this device and will be deleted when you sign '
      'out:\n'
      '• your reading streak (1 day)',
    );
  });

  test('eine beendete Jagd ist kein Verlust', () async {
    final ProviderContainer container = await phone(
      hunt: running().skipStop(0, at: now.toUtc()),
    );
    expect(container.read(signOutNoteProvider), isNull);
  });

  test('der Abschied aus der Runde steht davor', () async {
    final String note = (await phone(
      inRound: true,
      streak: 2,
    )).read(signOutNoteProvider)!;
    expect(note, startsWith('Du bist gerade in einer Runde.'));
    expect(note, endsWith('deine Lese-Serie (2 Tage)'));
  });
}
