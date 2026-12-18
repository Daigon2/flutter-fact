import 'package:fact_app/features/daily/domain/entities/daily_story.dart';

/// Eine Karte im Vollbild.
final class DailyCard {
  /// Erzeugt eine Karte.
  const DailyCard({
    required this.question,
    required this.isToday,
    required this.isReadCard,
  });

  /// Die Frage.
  final DailyQuestion question;

  /// Die Geschichte von heute, Kopfzeile „Geschichte des Tages“.
  final bool isToday;

  /// Lese-Karte: die Geschichte steht gleich offen da, ohne Frage.
  final bool isReadCard;
}

/// Der Weg durch heute und den Feed, `DailyStorySheet` in
/// `daily-story.jsx:504-560` am Stand `e24d67d`.
///
/// * Ist heute offen, beginnt es dort, sonst bei der nächsten offenen
///   Geschichte. Eine schon gelesene kommt nie ein zweites Mal.
/// * Im Feed ist jede vierte Karte ein Rätsel, die anderen sind zum Lesen
///   (`DAILY_QUIZ_EVERY`, `:502`).
/// * Ohne Plan für heute, oder wenn die geplante schon an einem früheren Tag
///   gelesen wurde, wird die erste offene zur Geschichte von heute
///   (`dailyStoryLineup`, `:49-79`).
///
/// Unveränderlich; jede Änderung liefert einen neuen Weg.
final class DailyWalk {
  const DailyWalk._({
    required this.serverDay,
    required this.today,
    required this._queue,
    required this._records,
    required this.card,
    required this._feedCount,
  });

  /// Beginnt mit [feed]. [localRecords] sind die Einträge am Gerät, die der
  /// Server noch nicht kennt.
  factory DailyWalk.start({
    required DailyFeed feed,
    Iterable<DailyRecord> localRecords = const <DailyRecord>[],
  }) {
    final Map<String, DailyRecord> records = <String, DailyRecord>{};
    void remember(DailyRecord record) =>
        records.putIfAbsent(record.storyId, () => record);
    feed.answered?.forEach(remember);
    final DailyRecord? scheduledRecord = feed.today?.record;
    if (scheduledRecord != null) {
      remember(scheduledRecord);
    }
    localRecords.forEach(remember);

    final DailyEntry? scheduled = feed.today;
    final DailyRecord? scheduledDone = scheduled == null
        ? null
        : records[scheduled.question.storyId];
    DailyEntry? today;
    if (scheduled != null &&
        (scheduledDone == null || scheduledDone.day == feed.serverDay)) {
      today = scheduled;
    } else {
      for (final DailyQuestion question in feed.next) {
        if (!records.containsKey(question.storyId) &&
            question.storyId != scheduled?.question.storyId) {
          today = DailyEntry(question: question);
          break;
        }
      }
    }
    final List<DailyQuestion> queue = <DailyQuestion>[
      for (final DailyQuestion question in feed.next)
        if (question.storyId != today?.question.storyId &&
            question.storyId != scheduled?.question.storyId)
          question,
    ];
    final DailyWalk empty = DailyWalk._(
      serverDay: feed.serverDay,
      today: today,
      queue: queue,
      records: records,
      card: null,
      feedCount: 0,
    );
    if (today != null && !records.containsKey(today.question.storyId)) {
      return empty._with(
        card: DailyCard(
          question: today.question,
          isToday: true,
          isReadCard: false,
        ),
        feedCount: 0,
      );
    }
    return empty._next(1);
  }

  static const int _quizEvery = 4;

  /// Der heutige Daily-Tag des Servers.
  final DateTime serverDay;

  /// Die Geschichte von heute, `null` wenn es keine gibt.
  final DailyEntry? today;

  /// Die Karte, die gerade offen ist, `null` am Ende.
  final DailyCard? card;

  final List<DailyQuestion> _queue;
  final Map<String, DailyRecord> _records;
  final int _feedCount;

  /// Alle bekannten Einträge, je Geschichte der erste.
  Iterable<DailyRecord> get records => _records.values;

  /// Der Eintrag zu [storyId], falls es einen gibt.
  DailyRecord? recordFor(String storyId) => _records[storyId];

  /// Ist die Geschichte von heute erledigt?
  bool get todayDone =>
      today != null && _records.containsKey(today!.question.storyId);

  /// „Nächste Geschichte“ geht erst nach der Auflösung.
  bool get canAdvance {
    final DailyCard? current = card;
    return current != null && _records.containsKey(current.question.storyId);
  }

  /// Merkt [record]. Gab es schon einen Eintrag, bleibt der erste.
  DailyWalk withRecord(DailyRecord record) {
    if (_records.containsKey(record.storyId)) {
      return this;
    }
    return _with(
      records: <String, DailyRecord>{..._records, record.storyId: record},
    );
  }

  /// Die nächste Karte, oder das Ende.
  DailyWalk advance() => _next(_feedCount + 1);

  DailyWalk _next(int feedCount) {
    for (final DailyQuestion question in _queue) {
      if (!_records.containsKey(question.storyId) &&
          question.storyId != card?.question.storyId) {
        return _with(
          card: DailyCard(
            question: question,
            isToday: false,
            isReadCard: feedCount % _quizEvery != _quizEvery - 1,
          ),
          feedCount: feedCount,
        );
      }
    }
    // Sicherheitsnetz der Quelle (`:600`): ist heute noch offen, kommt es
    // spätestens, wenn der Feed leer ist.
    final DailyEntry? open = today;
    if (open != null &&
        !_records.containsKey(open.question.storyId) &&
        card?.question.storyId != open.question.storyId) {
      return _with(
        card: DailyCard(
          question: open.question,
          isToday: true,
          isReadCard: false,
        ),
        feedCount: feedCount,
      );
    }
    return _with(card: null, clearCard: true, feedCount: feedCount);
  }

  DailyWalk _with({
    DailyCard? card,
    bool clearCard = false,
    Map<String, DailyRecord>? records,
    int? feedCount,
  }) => DailyWalk._(
    serverDay: serverDay,
    today: today,
    queue: _queue,
    records: records ?? _records,
    card: clearCard ? null : (card ?? this.card),
    feedCount: feedCount ?? _feedCount,
  );
}
