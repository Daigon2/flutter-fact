import 'package:fact_app/features/creator/domain/submission_repository.dart';

/// Ein Server für Einreichungen, der Belege wie `private.command_begin`
/// führt: dieselbe Kennung liefert dieselbe Antwort und legt nichts neu an.
class FakeSubmissionRepository implements SubmissionRepository {
  /// Aufrufe, `save <Kennung>` oder `submit <Kennung>`.
  final List<String> calls = <String>[];

  /// Gesendete Nutzlasten der angelegten oder geänderten Entwürfe.
  final List<String> payloads = <String>[];

  /// Gesendete Stände, je Aufruf.
  final List<int> versionsSent = <int>[];

  /// Gesendete Kennungen der Einreichung, je Aufruf.
  final List<String?> idsSent = <String?>[];

  /// Wie viele Einreichungen angelegt sind.
  int created = 0;

  /// Lässt das nächste Speichern scheitern, nachdem es angekommen ist.
  SubmissionFailureKind? failSave;

  /// Lässt das nächste Einreichen scheitern, nachdem es angekommen ist.
  SubmissionFailureKind? failSubmit;

  /// Hält jeden Aufruf auf, bis das Future fertig ist.
  Future<void>? hold;

  /// Was [mine] liefert.
  List<MySubmission> list = const <MySubmission>[];

  /// Was [mine] je Konto liefert, vor [list].
  final Map<String, List<MySubmission>> byAccount =
      <String, List<MySubmission>>{};

  final Map<String, SubmissionReceipt> _receipts =
      <String, SubmissionReceipt>{};
  int _version = 0;

  @override
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  }) async {
    calls.add('save $operation');
    idsSent.add(submissionId);
    versionsSent.add(expectedVersion);
    await hold;
    final SubmissionReceipt receipt = _receipts.putIfAbsent(operation, () {
      payloads.add(payload);
      if (submissionId == null) {
        created++;
      }
      return SubmissionReceipt(
        submissionId: submissionId ?? 's$created',
        state: SubmissionState.draft,
        version: ++_version,
      );
    });
    if (failSave case final SubmissionFailureKind kind) {
      throw SubmissionFailure(kind);
    }
    return receipt;
  }

  @override
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) async {
    calls.add('submit $operation');
    idsSent.add(submissionId);
    versionsSent.add(expectedVersion);
    await hold;
    if (failSubmit case final SubmissionFailureKind kind) {
      throw SubmissionFailure(kind);
    }
    return _receipts.putIfAbsent(
      operation,
      () => SubmissionReceipt(
        submissionId: submissionId,
        state: SubmissionState.submitted,
        version: ++_version,
      ),
    );
  }

  @override
  Future<List<MySubmission>> mine(String account) async =>
      byAccount[account] ?? list;
}
