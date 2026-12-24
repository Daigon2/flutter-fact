/// Gelesene Tage und Lese-Serie, P60.
///
/// Gelesen heißt wie in der PWA: eine Geschichte gesammelt (`app.jsx:1219`,
/// `:1261`) oder im Reisebuch aufgeschlagen (`screen-wallet.jsx:1198`). Seit
/// P121 zählt auch die Geschichte des Tages (E-506).
library;

import 'package:fact_app/features/facts/domain/reading_streak.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ablage der Tage. `bootstrap()` setzt `KeyValueReadDaysStore` ein.
final readDaysStoreProvider = Provider<ReadDaysStore>(
  (ref) => InMemoryReadDaysStore(),
);

/// Die Uhr, im Test fest.
final readClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Die gemerkten Tage.
final readDaysProvider = NotifierProvider<ReadDaysNotifier, Set<ReadDay>>(
  ReadDaysNotifier.new,
);

/// Tage in Folge bis heute, siehe [readingStreak].
///
/// Gerechnet bei jedem Lesen des Providers mit der Uhr von diesem Moment;
/// das Profil baut sich beim Öffnen ohnehin neu.
final readingStreakProvider = Provider.autoDispose<int>(
  (ref) => readingStreak(
    ref.watch(readDaysProvider),
    now: ref.watch(readClockProvider)(),
  ),
);

/// Besitzer der gelesenen Tage.
class ReadDaysNotifier extends Notifier<Set<ReadDay>> {
  @override
  Set<ReadDay> build() => ref.watch(readDaysStoreProvider).read();

  /// Merkt heute als gelesen. Ein zweites Mal am selben Tag ändert nichts.
  Future<void> markRead() async {
    final ReadDay today = ReadDay.of(ref.read(readClockProvider)());
    if (state.contains(today)) {
      return;
    }
    state = Set<ReadDay>.unmodifiable(<ReadDay>{...state, today});
    await ref.read(readDaysStoreProvider).write(state);
  }
}
