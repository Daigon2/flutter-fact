import 'dart:async';

import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';

/// Ein Aufruf, wie die Fälschung ihn gesehen hat.
typedef DailyCall = ({
  String kind,
  String versionId,
  DailyAction action,
  String? operationId,
  String? choiceId,
  num? number,
  DateTime? recordedAt,
});

/// Ein Server zum Anfassen: c2 und jede Schätzung sind richtig, er merkt die erste Antwort
/// je Geschichte und Konto und kennt dieselbe Kennung wieder.
final class FakeDailyRepository implements DailyRepository {
  /// Erzeugt die Fälschung mit [feedResult].
  FakeDailyRepository(this.feedResult);

  /// Was `feed` liefert.
  DailyFeed feedResult;

  /// Wirft beim nächsten Aufruf von `feed`.
  DailyFailure? feedFailure;

  /// Wirft bei jeder Abgabe, solange gesetzt.
  DailyFailure? actionFailure;

  /// Hält die Antwort auf eine Abgabe auf, solange gesetzt.
  Completer<void>? hold;

  /// Geschichten, die es nicht mehr gibt.
  final Set<String> goneVersions = <String>{};

  /// Alle Abgaben und Tipps.
  final List<DailyCall> calls = <DailyCall>[];

  /// Was `feed` als `exclude` bekam.
  final List<Set<String>> excludes = <Set<String>>[];

  final Map<String, DailyOutcome> _byOperation = <String, DailyOutcome>{};
  final Map<String, DailyOutcome> _byStory = <String, DailyOutcome>{};

  static final DateTime day = DateTime.utc(2026, 12, 17);

  /// Der Fakt in jeder Auflösung (P64), `null` ohne.
  int? revealFactId;

  @override
  Future<DailyFeed> feed({
    required String languageCode,
    Set<String> exclude = const <String>{},
  }) async {
    excludes.add(exclude);
    final DailyFailure? failure = feedFailure;
    if (failure != null) {
      feedFailure = null;
      throw failure;
    }
    return feedResult;
  }

  @override
  Future<DailyOutcome> submit({
    required String versionId,
    required DailyAction action,
    required String operationId,
    String? choiceId,
    num? number,
    DateTime? recordedAt,
  }) async {
    calls.add((
      kind: 'submit',
      versionId: versionId,
      action: action,
      operationId: operationId,
      choiceId: choiceId,
      number: number,
      recordedAt: recordedAt,
    ));
    await hold?.future;
    _check(versionId);
    final DailyOutcome? known = _byOperation[operationId];
    if (known != null) {
      return known;
    }
    final String story = versionId.substring(2);
    final DailyOutcome outcome =
        _byStory[story] ??
        _outcome(versionId, action, choiceId, number, revealFactId);
    _byStory[story] = outcome;
    _byOperation[operationId] = outcome;
    return outcome;
  }

  @override
  Future<DailyOutcome> guess({
    required String versionId,
    required DailyAction action,
    String? choiceId,
    num? number,
  }) async {
    calls.add((
      kind: 'guess',
      versionId: versionId,
      action: action,
      operationId: null,
      choiceId: choiceId,
      number: number,
      recordedAt: null,
    ));
    await hold?.future;
    _check(versionId);
    return _outcome(versionId, action, choiceId, number, revealFactId);
  }

  /// Was `history` liefert, je Sprache (P63).
  final Map<String, List<DailyEntry>> historyResult =
      <String, List<DailyEntry>>{};

  /// Wie oft `history` gefragt wurde.
  int historyCalls = 0;

  @override
  Future<List<DailyEntry>> history({required String languageCode}) async {
    historyCalls++;
    return historyResult[languageCode] ?? const <DailyEntry>[];
  }

  /// Die Zone des Kontos beim Server und ihre Fassung (P64).
  String? zone;

  /// Die Fassung der Zone, 0 ohne Eintrag.
  int zoneVersion = 0;

  /// Alle Aufrufe von `setTimezone` als (Zone, erwartete Fassung).
  final List<(String, int)> zoneCalls = <(String, int)>[];

  @override
  Future<int> setTimezone({
    required String zone,
    required int expectedVersion,
    required String operationId,
  }) async {
    zoneCalls.add((zone, expectedVersion));
    if (expectedVersion != zoneVersion) {
      throw const DailyVersionConflict(code: '40001');
    }
    this.zone = zone;
    return ++zoneVersion;
  }

  void _check(String versionId) {
    final DailyFailure? failure = actionFailure;
    if (failure != null) {
      throw failure;
    }
    if (goneVersions.contains(versionId)) {
      throw const DailyStoryGone(code: '22023');
    }
  }

  static DailyOutcome _outcome(
    String versionId,
    DailyAction action,
    String? choiceId,
    num? number,
    int? factId,
  ) {
    final String story = versionId.substring(2);
    return DailyOutcome(
      record: DailyRecord(
        storyId: story,
        versionId: versionId,
        action: action,
        day: day,
        choiceId: choiceId,
        number: number,
        correct: action == DailyAction.answer
            ? choiceId == 'c2' || number != null
            : null,
        cityId: 'stadt-$story',
      ),
      reveals: <String, DailyReveal>{
        'de': DailyReveal(
          title: 'Titel $story',
          body: 'Text $story',
          source: 'Quelle',
          answerLabel: number == null ? null : '306 Stufen',
          correctChoiceId: 'c2',
          cityId: 'stadt-$story',
          factId: factId,
        ),
        'en': DailyReveal(
          title: 'Title $story',
          body: 'Body $story',
          source: 'Source',
          correctChoiceId: 'c2',
          cityId: 'stadt-$story',
          factId: factId,
        ),
      },
    );
  }
}

/// Eine Frage mit zwei Möglichkeiten, Fassung `v-<id>`.
DailyQuestion dailyQuestion(String id, {String? teaser}) => DailyQuestion(
  storyId: id,
  versionId: 'v-$id',
  format: DailyFormat.trueFalse,
  teaser: teaser ?? 'Anreißer $id',
  question: 'Frage $id',
  choices: const <DailyChoice>[
    DailyChoice(id: 'c1', label: 'Nein'),
    DailyChoice(id: 'c2', label: 'Ja'),
  ],
);
