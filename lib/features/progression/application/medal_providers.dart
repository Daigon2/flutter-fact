import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Adapter auf `get_my_medals`. Die Komposition setzt den echten ein.
final medalRepositoryProvider = Provider<MedalRepository>(
  (ref) => unavailableMedalRepository,
);

/// Die Medaillen eines Kontos (P23), je Konto geführt (E-100): wechselt die
/// Sitzung, gilt ein anderer Schlüssel, und der Stand des vorigen Kontos ist
/// nirgends mehr zu sehen.
///
/// Vergeben wird beim Sammeln und beim Lösen auf dem Server. Beides ändert den
/// Münz-, XP- oder Punktestand, und genau dann liest dieser Provider neu.
final myMedalsProvider = FutureProvider.autoDispose.family<MedalBoard, String>((
  ref,
  account,
) {
  ref.listen<ProgressSnapshot?>(
    progressProvider(account).select((progress) => progress.value),
    (ProgressSnapshot? before, ProgressSnapshot? after) {
      if (before != null && after != null && before != after) {
        ref.invalidateSelf();
      }
    },
  );
  return ref.watch(medalRepositoryProvider).mine(account);
});

/// Wie viele Medaillen das angemeldete Konto hat, für den Zähler im
/// Reisebuch. Ohne Konto, beim Laden und nach einem Fehler `0`: Medaillen
/// gibt es nur vom Server, und eine geratene Zahl wäre falsch.
final earnedMedalCountProvider = Provider.autoDispose<int>((ref) {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return 0;
  }
  return ref.watch(myMedalsProvider(account)).valueIfCurrent?.earnedCount ?? 0;
});
