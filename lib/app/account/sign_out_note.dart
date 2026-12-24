import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/application/hunt_run.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was die Rückfrage zum Abmelden dazusagt, `null` ohne Besonderes.
///
/// Die Lese-Serie, die offene Jagd, die Reiseliste und eine angefangene
/// Geschichte liegen nur am Gerät, und `account_data_wipe.dart` löscht sie,
/// damit der Nächste am selben Handy sie nicht sieht (P59). Der Dialog sagte
/// das nicht (P121, E-634). Genannt wird nur, was es gerade gibt.
final signOutNoteProvider = Provider.autoDispose<String?>((ref) {
  final AppStrings strings = ref.watch(appStringsProvider);
  final int streak = ref.watch(readingStreakProvider);
  final int cities = ref.watch(tripWishlistProvider).length;
  final bool hasHunt = ref.watch(
    huntRunProvider.select((HuntRun? run) => run != null && !run.isFinished),
  );
  final bool hasDraft = ref.watch(
    creatorDraftProvider.select(
      (StoryDraft draft) =>
          draft.hasStory && draft.attempt?.submissionId == null,
    ),
  );
  // P126, R14: ein Plan, den noch kein Server hat.
  final bool hasRally =
      ref.watch(rallyIsOnProvider) &&
      ref.watch(
        planDraftsProvider.select(
          (List<DraftEntry> plans) =>
              plans.any((DraftEntry plan) => plan.isLocal),
        ),
      );
  final List<String> losses = <String>[
    if (streak > 0) strings.plural('profil.signOutLoses.streak', streak),
    if (hasHunt) strings.text('profil.signOutLoses.hunt'),
    if (cities > 0) strings.plural('profil.signOutLoses.trip', cities),
    if (hasDraft) strings.text('profil.signOutLoses.draft'),
    if (hasRally) strings.text('profil.signOutLoses.rally'),
  ];
  final List<String> notes = <String>[
    if (ref.watch(roundIsActiveProvider)) strings.text('round.signOut'),
    if (losses.isNotEmpty)
      <String>[
        strings.text('profil.signOutLoses'),
        for (final String loss in losses) '• $loss',
      ].join('\n'),
  ];
  return notes.isEmpty ? null : notes.join('\n\n');
});
