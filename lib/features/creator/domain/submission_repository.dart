/// Einreichungen des eigenen Kontos auf dem Server (P66).
library;

/// Der Zustand einer Einreichung, `app.fact_submissions.state`.
enum SubmissionState {
  /// Gespeichert, aber nicht eingereicht.
  draft,

  /// Eingereicht, wartet auf die Redaktion.
  submitted,

  /// Freigegeben.
  approved,

  /// Abgelehnt.
  rejected,

  /// Zurückgezogen.
  withdrawn;

  /// Der Zustand zu [name], `null` bei einem unbekannten.
  static SubmissionState? ofName(Object? name) {
    for (final SubmissionState state in values) {
      if (state.name == name) {
        return state;
      }
    }
    return null;
  }
}

/// Was der Server nach einem Schreibbefehl bestätigt.
final class SubmissionReceipt {
  /// Erzeugt die Bestätigung.
  const SubmissionReceipt({
    required this.submissionId,
    required this.state,
    required this.version,
  });

  /// Kennung der Einreichung.
  final String submissionId;

  /// Ihr Zustand danach.
  final SubmissionState state;

  /// Ihr Stand danach, für den nächsten Befehl.
  final int version;
}

/// Eine eigene Einreichung für „Meine Geschichten“.
final class MySubmission {
  /// Erzeugt den Eintrag.
  const MySubmission({
    required this.id,
    required this.state,
    required this.createdAt,
    this.title,
    this.reviewNote,
  });

  /// Kennung.
  final String id;

  /// Zustand.
  final SubmissionState state;

  /// Wann angelegt.
  final DateTime createdAt;

  /// Titel aus dem Entwurf, `null` ohne.
  final String? title;

  /// Begründung der Ablehnung; der Server gibt sie nur bei `rejected` heraus.
  final String? reviewNote;
}

/// Warum ein Aufruf nicht ging.
enum SubmissionFailureKind {
  /// Ohne Konto, oder die Sitzung gehört inzwischen einem anderen.
  account,

  /// Der Server lehnt den Inhalt ab (`22023`).
  invalid,

  /// Der Stand hat sich geändert (`40001`).
  conflict,

  /// Netz weg oder Antwort unlesbar.
  unavailable,
}

/// Ein Aufruf ging nicht.
final class SubmissionFailure implements Exception {
  /// Erzeugt den Fehler.
  const SubmissionFailure(this.kind, [this.detail = '']);

  /// Art.
  final SubmissionFailureKind kind;

  /// Für das Protokoll.
  final String detail;

  @override
  String toString() => 'SubmissionFailure(${kind.name} $detail)';
}

/// Die drei Funktionen, die der Creator braucht.
abstract interface class SubmissionRepository {
  /// `save_submission`: legt an ([submissionId] `null`, [expectedVersion] 0)
  /// oder ändert einen Entwurf.
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  });

  /// `transition_submission` mit `submit`.
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  });

  /// Die eigenen Einreichungen, neueste zuerst.
  Future<List<MySubmission>> mine(String account);
}

/// Platzhalter, bis die Komposition den echten Adapter einsetzt.
const SubmissionRepository unavailableSubmissionRepository =
    _UnavailableSubmissionRepository();

class _UnavailableSubmissionRepository implements SubmissionRepository {
  const _UnavailableSubmissionRepository();

  static const SubmissionFailure _failure = SubmissionFailure(
    SubmissionFailureKind.unavailable,
    'submission_repository_not_configured',
  );

  @override
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  }) async => throw _failure;

  @override
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) async => throw _failure;

  @override
  Future<List<MySubmission>> mine(String account) async => throw _failure;
}

/// Wo der Entwurf am Gerät liegt, je Konto.
abstract interface class CreatorDraftStore {
  /// Der Entwurf von [account], `null` ohne.
  Map<String, Object?>? read(String account);

  /// Ersetzt ihn; `null` entfernt ihn.
  Future<void> write(String account, Map<String, Object?>? draft);
}

/// Im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryCreatorDraftStore implements CreatorDraftStore {
  final Map<String, Map<String, Object?>> _drafts =
      <String, Map<String, Object?>>{};

  @override
  Map<String, Object?>? read(String account) => _drafts[account];

  @override
  Future<void> write(String account, Map<String, Object?>? draft) async {
    if (draft == null) {
      _drafts.remove(account);
    } else {
      _drafts[account] = draft;
    }
  }
}
