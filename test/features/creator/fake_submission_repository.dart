import 'dart:convert';

import 'package:fact_app/features/creator/domain/story_terms.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';

/// Ein Server für Einreichungen, so streng wie `private.save_submission` und
/// `transition_submission`: dieselbe Kennung liefert dieselbe Antwort und legt
/// nichts neu an, und eine neue Kennung auf einem fremden Stand oder einer
/// schon eingereichten Geschichte ist ein Konflikt. Zu einer zurückgegebenen
/// nimmt er nur eine neue Fassung an (P110).
class FakeSubmissionRepository implements SubmissionRepository {
  /// Aufrufe, `save <Kennung>` oder `submit <Kennung>`, dazu `status`,
  /// `withdraw` und `story` mit der Einreichung.
  final List<String> calls = <String>[];

  /// Gesendete Nutzlasten der angelegten oder geänderten Entwürfe.
  final List<String> payloads = <String>[];

  /// Gesendete Stände, je Aufruf.
  final List<int> versionsSent = <int>[];

  /// Gesendete Kennungen der Einreichung, je Aufruf.
  final List<String?> idsSent = <String?>[];

  /// Wie viele Einreichungen angelegt sind.
  int created = 0;

  /// Lässt jedes Speichern scheitern: `unavailable` verliert nur die Antwort,
  /// der Befehl ist angekommen; alles andere ist eine Ablehnung.
  SubmissionFailureKind? failSave;

  /// Dasselbe für das Einreichen.
  SubmissionFailureKind? failSubmit;

  /// Nutzlasten, die der Server beim Speichern ablehnt.
  bool Function(String payload)? rejects;

  /// Ohne Netz: kein Befehl kommt an.
  bool isOffline = false;

  /// Verliert den Befehl unterwegs: die App sieht dasselbe wie bei einer
  /// verlorenen Antwort, der Server hat aber nichts. [deliverLate] bringt ihn
  /// nach.
  bool losesRequests = false;
  final List<void Function()> _late = <void Function()>[];

  /// Alles Verlorene kommt doch noch an.
  void deliverLate() {
    for (final void Function() command in _late) {
      try {
        command();
      } on SubmissionFailure {
        // Die Absage liest niemand mehr.
      }
    }
    _late.clear();
  }

  /// Was gleich nach einem geglückten Speichern geschieht, einmal.
  void Function()? afterSave;

  /// Was gleich nach der Antwort auf [status] geschieht, einmal.
  void Function()? afterStatus;

  /// Wie viele Einreichungen bei der Redaktion liegen.
  int get submitted => _rows.values
      .where((row) => row.state == SubmissionState.submitted)
      .length;

  /// Lässt das Zurückziehen scheitern: `unavailable` verliert nur die Antwort.
  SubmissionFailureKind? failWithdraw;

  /// Wie [id] auf dem Server steht, `null` ohne.
  SubmissionState? stateOf(String id) => _rows[id]?.state;

  /// Legt eine Einreichung an, die schon vor dem Test da war.
  void put(
    String id,
    SubmissionState state, {
    int version = 1,
    String payload = '{}',
  }) => _rows[id] = (state: state, version: version, payload: payload);

  static String? _revises(String payload) =>
      (jsonDecode(payload) as Map<String, Object?>)['revises_submission_id']
          as String?;

  /// Was der Server als eingereichte Fassung von [id] hat.
  String? payloadOf(String id) => _rows[id]?.payload;

  /// Hält jeden Aufruf auf, bis das Future fertig ist.
  Future<void>? hold;

  /// Wie oft „Meine Geschichten“ und die Ballons der Karte geladen wurden.
  int mineLoads = 0;

  /// Hält [mine] an, bis er fertig ist.
  Future<void>? holdMine;

  int waitingLoads = 0;

  /// Was [mine] liefert.
  List<MySubmission> list = const <MySubmission>[];

  /// Was [mine] je Konto liefert, vor [list].
  final Map<String, List<MySubmission>> byAccount =
      <String, List<MySubmission>>{};

  final Map<String, SubmissionReceipt> _receipts =
      <String, SubmissionReceipt>{};
  final Map<String, ({SubmissionState state, int version, String payload})>
  _rows = <String, ({SubmissionState state, int version, String payload})>{};

  SubmissionReceipt _run(
    String operation,
    SubmissionFailureKind? failure, {
    required String id,
    required int expectedVersion,
    required SubmissionState to,
    String? payload,
  }) {
    if (isOffline) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    if (losesRequests) {
      _late.add(
        () => _run(
          operation,
          null,
          id: id,
          expectedVersion: expectedVersion,
          to: to,
          payload: payload,
        ),
      );
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    if (payload != null && (rejects?.call(payload) ?? false)) {
      throw const SubmissionFailure(SubmissionFailureKind.invalid);
    }
    if (failure != null && failure != SubmissionFailureKind.unavailable) {
      throw SubmissionFailure(failure);
    }
    final SubmissionReceipt receipt = _receipts[operation] ??= () {
      final row = _rows[id];
      if ((row?.version ?? 0) != expectedVersion ||
          (row != null &&
              row.state != SubmissionState.draft &&
              !(to == SubmissionState.withdrawn &&
                  row.state == SubmissionState.submitted))) {
        throw const SubmissionFailure(SubmissionFailureKind.conflict);
      }
      final String? old = payload == null ? null : _revises(payload);
      if (old != null &&
          _rows.entries.any(
            (e) =>
                e.key != id &&
                e.value.state != SubmissionState.withdrawn &&
                _revises(e.value.payload) == old,
          )) {
        throw const SubmissionFailure(SubmissionFailureKind.superseded);
      }
      if (row == null) {
        created++;
      }
      if (payload != null) {
        payloads.add(payload);
      }
      _rows[id] = (
        state: to,
        version: expectedVersion + 1,
        payload: payload ?? row!.payload,
      );
      return SubmissionReceipt(
        submissionId: id,
        state: to,
        version: expectedVersion + 1,
      );
    }();
    if (failure != null) {
      throw SubmissionFailure(failure);
    }
    return receipt;
  }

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
    final SubmissionReceipt answer = _run(
      operation,
      failSave,
      id: submissionId ?? 's${created + 1}',
      expectedVersion: expectedVersion,
      to: SubmissionState.draft,
      payload: payload,
    );
    afterSave?.call();
    afterSave = null;
    return answer;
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
    return _run(
      operation,
      failSubmit,
      id: submissionId,
      expectedVersion: expectedVersion,
      to: SubmissionState.submitted,
    );
  }

  @override
  Future<SubmissionReceipt> status(
    String account, {
    required String submissionId,
  }) async {
    calls.add('status $submissionId');
    final row = _rows[submissionId];
    if (isOffline || row == null) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    final SubmissionReceipt answer = SubmissionReceipt(
      submissionId: submissionId,
      state: row.state,
      version: row.version,
    );
    afterStatus?.call();
    afterStatus = null;
    return answer;
  }

  @override
  Future<SubmissionReceipt> withdraw(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) async {
    calls.add('withdraw $submissionId');
    return _run(
      operation,
      failWithdraw,
      id: submissionId,
      expectedVersion: expectedVersion,
      to: SubmissionState.withdrawn,
    );
  }

  @override
  Future<List<MySubmission>> mine(String account) async {
    mineLoads++;
    await holdMine;
    return _of(account);
  }

  Future<List<MySubmission>> _of(String account) async {
    if (isOffline) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    return byAccount[account] ?? list;
  }

  @override
  Future<List<MySubmission>> waiting(String account) async {
    waitingLoads++;
    return <MySubmission>[
      for (final MySubmission story in await _of(account))
        if (story.isWaitingOnMap) story,
    ];
  }

  /// Was `get_story_terms` antwortet, `null` bei einem Server vor P108.
  StoryTerms? termsAnswer;

  /// Wie oft danach gefragt wurde.
  int termsLoads = 0;

  @override
  Future<StoryTerms> terms(String account) async {
    termsLoads++;
    final StoryTerms? answer = isOffline ? null : termsAnswer;
    if (answer == null) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    return answer;
  }

  /// Welche Namen an erschienenen Geschichten stehen, je Fakt.
  final Map<int, bool> namesShown = <int, bool>{};

  /// Stellt den Namen um, wie von einem anderen Gerät aus.
  void nameOutside(int factId, {required bool isShown}) {
    namesShown[factId] = isShown;
    for (final MyStory story in stories.values.toList()) {
      if (story.factId == factId) {
        stories[story.id] = MyStory(
          id: story.id,
          state: story.state,
          title: story.title,
          body: story.body,
          languageCode: story.languageCode,
          categoryId: story.categoryId,
          source: story.source,
          place: story.place,
          factId: factId,
          showsAuthorName: isShown,
        );
      }
    }
  }

  /// Lässt [setAuthorName] scheitern: `unavailable` verliert nur die Antwort.
  SubmissionFailureKind? failName;

  @override
  Future<bool> setAuthorName(
    String account, {
    required int factId,
    required bool isShown,
    required String operation,
  }) async {
    calls.add('name $factId $isShown $operation');
    await hold;
    if (failName != null && failName != SubmissionFailureKind.unavailable) {
      throw SubmissionFailure(failName!);
    }
    bool run() {
      final bool answer = _names[operation] ?? isShown;
      if (answer != isShown) {
        // `operation_id payload conflict`.
        throw const SubmissionFailure(SubmissionFailureKind.invalid);
      }
      if (!_names.containsKey(operation)) {
        // Eine Wiederholung kommt aus dem Beleg und ändert nichts.
        _names[operation] = isShown;
        nameOutside(factId, isShown: isShown);
      }
      return answer;
    }

    if (losesRequests) {
      _late.add(run);
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    final bool answer = run();
    if (failName != null) {
      throw SubmissionFailure(failName!);
    }
    return answer;
  }

  final Map<String, bool> _names = <String, bool>{};

  /// Was [story] zu einer Kennung liefert.
  final Map<String, MyStory> stories = <String, MyStory>{};

  @override
  Future<MyStory> story(String account, String id) async {
    calls.add('story $id');
    await hold;
    final MyStory? found = isOffline ? null : stories[id];
    if (found == null) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    return found;
  }
}
