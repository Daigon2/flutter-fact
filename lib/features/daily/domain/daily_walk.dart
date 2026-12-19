import 'package:fact_app/features/daily/domain/daily_resume.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';

/// Eine Stadt in „Mehr aus einer Stadt“ mit der Zahl offener Geschichten.
typedef DailyCityChoice = ({String cityId, int count});

/// Eine Karte im Vollbild.
final class DailyCard {
  /// Erzeugt eine Karte.
  const DailyCard({
    required this.question,
    required this.isToday,
    required this.isReadCard,
    this.inCity = false,
  });

  /// Die Frage.
  final DailyQuestion question;

  /// Die Geschichte von heute, Kopfzeile „Geschichte des Tages“.
  final bool isToday;

  /// Lese-Karte: die Geschichte steht gleich offen da, ohne Frage.
  final bool isReadCard;

  /// Kommt aus der gewählten Stadt, Kopfzeile „Mehr aus dieser Stadt“.
  final bool inCity;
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
    required this.feedCount,
    this.cityFilter,
  });

  /// Beginnt mit [feed]. [localRecords] sind die Einträge am Gerät, die der
  /// Server noch nicht kennt.
  ///
  /// Mit [resume] geht es weiter, wo jemand war ([resumeKind], P64): dieselbe
  /// Karte, oder am selben Tag eine neue mit Stadt und Rätsel-Takt.
  factory DailyWalk.start({
    required DailyFeed feed,
    Iterable<DailyRecord> localRecords = const <DailyRecord>[],
    DailyResume? resume,
    DailyResumeKind resumeKind = DailyResumeKind.none,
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
    final DailyRecord? resumedRecord = resume?.record;
    if (resumeKind == DailyResumeKind.sameCard && resumedRecord != null) {
      remember(resumedRecord);
    }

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
    if (resume != null && resumeKind == DailyResumeKind.sameCard) {
      return empty._with(
        card: resume.card,
        feedCount: resume.feedCount,
        cityFilter: resume.cityFilter,
      );
    }
    if (resume != null && resumeKind == DailyResumeKind.sameDay) {
      return empty
          ._with(cityFilter: resume.cityFilter)
          ._next(resume.feedCount + 1);
    }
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

  /// Der Rätsel-Takt: jede vierte Feed-Karte ist ein Rätsel.
  final int feedCount;

  /// Die gewählte Stadt aus „Mehr aus einer Stadt“, `null` für alle.
  final String? cityFilter;

  final List<DailyQuestion> _queue;
  final Map<String, DailyRecord> _records;

  /// Die Städte mit offenen Geschichten, die meisten zuerst (`cityChoices`,
  /// `:611-612`). Ohne die offene Karte und ohne „Welche Stadt?“, deren
  /// Antwort sonst feststünde.
  List<DailyCityChoice> get cityChoices {
    final Map<String, int> counts = <String, int>{};
    for (final DailyQuestion question in _open) {
      final String? city = question.cityId;
      if (city != null && question.format != DailyFormat.city) {
        counts[city] = (counts[city] ?? 0) + 1;
      }
    }
    final List<DailyCityChoice> choices = <DailyCityChoice>[
      for (final MapEntry<String, int> entry in counts.entries)
        (cityId: entry.key, count: entry.value),
    ];
    // `sort` ist nicht stabil; bei gleicher Zahl bleibt die Feed-Reihenfolge.
    final List<String> order = counts.keys.toList();
    choices.sort((DailyCityChoice a, DailyCityChoice b) {
      final int byCount = b.count.compareTo(a.count);
      return byCount != 0
          ? byCount
          : order.indexOf(a.cityId).compareTo(order.indexOf(b.cityId));
    });
    return choices;
  }

  Iterable<DailyQuestion> get _open => _queue.where(
    (DailyQuestion q) =>
        !_records.containsKey(q.storyId) && q.storyId != card?.question.storyId,
  );

  DailyQuestion? _firstIn(String cityId) => _open
      .where(
        (DailyQuestion q) => q.cityId == cityId && q.format != DailyFormat.city,
      )
      .firstOrNull;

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
  DailyWalk advance() => _next(feedCount + 1);

  /// Wählt [cityId] (`pickCity`, `:607`): gibt es dort eine offene
  /// Geschichte, kommt sie als nächste Karte. Die Wahl gilt so oder so.
  DailyWalk pickCity(String cityId) {
    final DailyWalk chosen = _with(cityFilter: cityId);
    final DailyQuestion? first = _firstIn(cityId);
    if (first == null) {
      return chosen;
    }
    return chosen._show(first, feedCount + 1, inCity: true);
  }

  /// „Alle Städte“: die Wahl ist aufgehoben, die Karte bleibt.
  DailyWalk clearCity() => _with(clearCityFilter: true);

  DailyWalk _show(DailyQuestion question, int count, {required bool inCity}) =>
      _with(
        card: DailyCard(
          question: question,
          isToday: false,
          isReadCard: count % _quizEvery != _quizEvery - 1,
          inCity: inCity,
        ),
        feedCount: count,
      );

  DailyWalk _next(int feedCount) {
    final String? city = cityFilter;
    if (city != null) {
      final DailyQuestion? inCity = _firstIn(city);
      if (inCity != null) {
        return _show(inCity, feedCount, inCity: true);
      }
      // Die Stadt ist leer: weiter quer durch alle (`:603`).
      return _with(clearCityFilter: true)._next(feedCount);
    }
    for (final DailyQuestion question in _queue) {
      if (!_records.containsKey(question.storyId) &&
          question.storyId != card?.question.storyId) {
        return _show(question, feedCount, inCity: false);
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
    String? cityFilter,
    bool clearCityFilter = false,
  }) => DailyWalk._(
    serverDay: serverDay,
    today: today,
    queue: _queue,
    records: records ?? _records,
    card: clearCard ? null : (card ?? this.card),
    feedCount: feedCount ?? this.feedCount,
    cityFilter: clearCityFilter ? null : (cityFilter ?? this.cityFilter),
  );
}
