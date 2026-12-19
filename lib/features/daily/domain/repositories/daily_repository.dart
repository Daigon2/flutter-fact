import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';

/// Der Weg zum Server für die Geschichte des Tages (P22).
///
/// Jeder Aufruf wirft bei einem Fehler eine [DailyFailure].
abstract interface class DailyRepository {
  /// Heute, die nächsten offenen Geschichten und, für ein Konto, der Verlauf.
  ///
  /// [exclude] sind Geschichten, die am Gerät schon beantwortet sind und die
  /// der Server noch nicht kennt.
  Future<DailyFeed> feed({
    required String languageCode,
    Set<String> exclude = const <String>{},
  });

  /// Ein Konto gibt ab. Dieselbe [operationId] liefert dieselbe Antwort, die
  /// erste Abgabe je Geschichte zählt.
  Future<DailyOutcome> submit({
    required String versionId,
    required DailyAction action,
    required String operationId,
    String? choiceId,
    num? number,
    DateTime? recordedAt,
  });

  /// Ein Gast rät. Der Server wertet aus und speichert nichts.
  Future<DailyOutcome> guess({
    required String versionId,
    required DailyAction action,
    String? choiceId,
    num? number,
  });

  /// Was ein Konto schon gelesen hat, das Neueste zuerst, mit Auflösung in
  /// [languageCode] (P63). Nur für ein Konto; ein Gast bekommt
  /// [DailyWrongIdentity].
  Future<List<DailyEntry>> history({required String languageCode});

  /// Setzt die Zone, nach der der Server den Daily-Tag eines Kontos rechnet
  /// (`set_daily_timezone`, P64). [expectedVersion] ist die zuletzt
  /// bestätigte Fassung, 0 ohne Eintrag. Liefert die neue Fassung; ein
  /// anderer Stand wirft [DailyVersionConflict].
  Future<int> setTimezone({
    required String zone,
    required int expectedVersion,
    required String operationId,
  });
}

/// Der Standard, bis `bootstrap.dart` die Supabase-Umsetzung einsetzt.
const DailyRepository unavailableDailyRepository =
    _UnavailableDailyRepository();

class _UnavailableDailyRepository implements DailyRepository {
  const _UnavailableDailyRepository();

  static const DailyUnavailable _failure = DailyUnavailable(
    code: 'daily_repository_not_configured',
  );

  @override
  Future<DailyFeed> feed({
    required String languageCode,
    Set<String> exclude = const <String>{},
  }) async => throw _failure;

  @override
  Future<DailyOutcome> submit({
    required String versionId,
    required DailyAction action,
    required String operationId,
    String? choiceId,
    num? number,
    DateTime? recordedAt,
  }) async => throw _failure;

  @override
  Future<DailyOutcome> guess({
    required String versionId,
    required DailyAction action,
    String? choiceId,
    num? number,
  }) async => throw _failure;

  @override
  Future<List<DailyEntry>> history({required String languageCode}) async =>
      throw _failure;

  @override
  Future<int> setTimezone({
    required String zone,
    required int expectedVersion,
    required String operationId,
  }) async => throw _failure;
}

/// Was ein Gast am Gerät beantwortet hat, bis es beim Anmelden ins Konto geht.
abstract interface class DailyGuestStore {
  /// Alle Einträge in der Reihenfolge des Ratens.
  List<DailyRecord> read();

  /// Ersetzt alle Einträge.
  Future<void> replace(List<DailyRecord> records);
}

/// Ein Speicher im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryDailyGuestStore implements DailyGuestStore {
  /// Erzeugt einen leeren Speicher.
  InMemoryDailyGuestStore([List<DailyRecord> records = const <DailyRecord>[]])
    : _records = List<DailyRecord>.of(records);

  List<DailyRecord> _records;

  @override
  List<DailyRecord> read() => List<DailyRecord>.unmodifiable(_records);

  @override
  Future<void> replace(List<DailyRecord> records) async {
    _records = List<DailyRecord>.of(records);
  }
}
