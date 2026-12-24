import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/domain/daily_time_zone.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Weg zum Server. `bootstrap.dart` setzt die echte Umsetzung ein.
final dailyRepositoryProvider = Provider<DailyRepository>(
  (ref) => unavailableDailyRepository,
);

/// Der Speicher eines Gastes. `bootstrap.dart` setzt den Gerätespeicher ein.
final dailyGuestStoreProvider = Provider<DailyGuestStore>(
  (ref) => InMemoryDailyGuestStore(),
);

/// Wer angemeldet ist, `null` für Gäste.
///
/// Eigener Provider statt eines Imports aus `identity` (Regel 10); die
/// App-Komposition verbindet ihn mit der Sitzung.
final dailyAccountProvider = Provider<String?>((ref) => null);

/// Die Uhr für den Zeitpunkt eines Tipps, in Tests fest.
final dailyClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Neue Operationskennungen, in Tests vorhersagbar.
final dailyOperationIdsProvider = Provider<String Function()>(
  (ref) => newOperationId,
);

/// Was ein Gast am Gerät beantwortet hat.
final dailyGuestRecordsProvider =
    NotifierProvider<DailyGuestRecords, List<DailyRecord>>(
      DailyGuestRecords.new,
    );

/// Besitzer von [dailyGuestRecordsProvider].
class DailyGuestRecords extends Notifier<List<DailyRecord>> {
  @override
  List<DailyRecord> build() => ref.watch(dailyGuestStoreProvider).read();

  /// Merkt [record]. Gibt es zur Geschichte schon einen, bleibt der erste.
  Future<void> add(DailyRecord record) async {
    if (state.any((DailyRecord r) => r.storyId == record.storyId)) {
      return;
    }
    state = <DailyRecord>[...state, record];
    await ref.read(dailyGuestStoreProvider).replace(state);
  }

  /// Entfernt die Einträge zu [storyIds].
  Future<void> remove(Set<String> storyIds) async {
    if (storyIds.isEmpty) {
      return;
    }
    state = <DailyRecord>[
      for (final DailyRecord record in state)
        if (!storyIds.contains(record.storyId)) record,
    ];
    await ref.read(dailyGuestStoreProvider).replace(state);
  }
}

/// Übergibt, was ein Gast geraten hat, beim Anmelden an das Konto (J5).
///
/// Wie bei den Funden (`collection_sync.dart`, J2): jeder Tipp geht mit der
/// Kennung und dem Zeitpunkt nach oben, die er beim Raten bekommen hat. Bricht
/// die Verbindung mitten im Aufruf ab, liefert die Wiederholung dieselbe
/// Antwort; hat das Konto die Geschichte schon auf einem anderen Gerät
/// beantwortet, bleibt dessen Antwort. Doppelt zählt also nichts.
///
/// Aus der Gast-Liste verschwindet nur, was angekommen ist oder nie ankommen
/// kann. Ohne Netz bleibt der Rest liegen und geht hoch, sobald der Server
/// wieder zu erreichen ist.
final dailyHandoverProvider = FutureProvider<void>((ref) async {
  final String? account = ref.watch(dailyAccountProvider);
  if (account == null) {
    return;
  }
  final DailyRepository repository = ref.watch(dailyRepositoryProvider);
  final void Function() finishLater = reloadLater(ref);
  final List<DailyRecord> guest = ref.read(dailyGuestRecordsProvider);
  final Set<String> settled = <String>{};
  for (final DailyRecord record in guest) {
    final String? operationId = record.operationId;
    if (operationId == null) {
      settled.add(record.storyId);
      continue;
    }
    try {
      await repository.submit(
        versionId: record.versionId,
        action: record.action,
        operationId: operationId,
        choiceId: record.choiceId,
        number: record.number,
        recordedAt: record.recordedAt,
      );
      settled.add(record.storyId);
    } on DailyStoryGone {
      settled.add(record.storyId);
    } on DailyInputRejected {
      settled.add(record.storyId);
    } on DailyFailure {
      finishLater();
      break;
    }
  }
  if (!ref.mounted) {
    return;
  }
  await ref.read(dailyGuestRecordsProvider.notifier).remove(settled);
});

/// Für wen und in welcher Sprache.
typedef DailyKey = ({String? account, String languageCode});

/// Heute und der Feed, für die Zeile im Reisebuch.
///
/// Der Schlüssel trägt das Konto: nach einem Kontowechsel steht nichts vom
/// vorigen da (E-100). Ein Fehler blendet die Zeile aus, bis sie nachgeladen
/// ist.
///
/// Beginnt ein neuer Tag, lädt der Feed neu (E-679). Das Vollbild hört nicht
/// darauf: wer gerade liest, behält seine Geschichte.
final dailyFeedProvider = FutureProvider.autoDispose
    .family<DailyFeed, DailyKey>((ref, DailyKey key) async {
      if (key.account != null) {
        await ref.watch(dailyHandoverProvider.future);
      }
      final Set<String> exclude = <String>{
        for (final DailyRecord record in ref.watch(dailyGuestRecordsProvider))
          record.storyId,
      };
      ref.watch(dailyRepositoryProvider);
      // P64: für ein Konto zuerst die Zone des Geräts, damit der Tag stimmt.
      final DailyFeed feed = await loadWithRecovery(
        ref,
        () => loadDailyFeed(ref, key, exclude: exclude),
      );
      await _refreshNextDay(ref, feed);
      return feed;
    }, retry: leaveToLoadRecovery);

/// So viel später als der Tageswechsel wird gefragt, weil die Uhr des Handys
/// etwas vorgehen kann.
const Duration dailyDayMargin = Duration(minutes: 1);

/// Ist es nach der Uhr des Handys schon morgen, für den Server aber noch nicht,
/// geht die Uhr falsch. Dann fragt die App höchstens so oft.
const Duration dailyDayRecheck = Duration(minutes: 15);

Future<void> _refreshNextDay(Ref ref, DailyFeed feed) async {
  final String? zone = feed.timezone;
  final String? deviceZone = zone == null || zone == dailyDefaultZone
      ? null
      : await ref.read(dailyDeviceZoneProvider)();
  final DateTime? end = dailyDayEnd(
    serverDay: feed.serverDay,
    serverZone: zone,
    deviceZone: deviceZone,
  );
  if (end == null || !ref.mounted) {
    return;
  }
  final DateTime due = end.add(dailyDayMargin);
  final DateTime earliest = ref.read(dailyClockProvider)().add(dailyDayRecheck);
  refreshAt(ref, due.isBefore(earliest) ? earliest : due);
}
