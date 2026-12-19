import 'package:fact_app/features/daily/domain/daily_walk.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';

/// Wo jemand im Vollbild zuletzt war, `fact_daily_resume` der PWA
/// (`daily-story.jsx:494-499`, `:509-524`), P64.
///
/// Die PWA hält das im `sessionStorage`, also solange der Tab lebt. Hier lebt
/// es im Speicher, solange die App läuft, und gehört genau einem Konto (oder
/// dem Gast) in einer Sprache. Auf das Gerät geschrieben wird nichts.
final class DailyResume {
  /// Erzeugt den Stand.
  const DailyResume({
    required this.account,
    required this.languageCode,
    required this.card,
    required this.serverDay,
    required this.feedCount,
    required this.at,
    this.cityFilter,
    this.record,
    this.reveal,
  });

  /// Kurz weg (Handy gesperrt, die Bahn kam): dieselbe Geschichte wieder.
  /// Länger weg: eine neue (`DAILY_RESUME_MS`, `:496`).
  static const Duration window = Duration(minutes: 10);

  /// Das Konto, `null` für den Gast.
  final String? account;

  /// Die Sprache der Auflösung in [reveal].
  final String languageCode;

  /// Die Karte, die offen war.
  final DailyCard card;

  /// Der Daily-Tag des Servers, an dem sie offen war.
  final DateTime serverDay;

  /// Der Takt der Rätsel im Feed.
  final int feedCount;

  /// Die gewählte Stadt aus „Mehr aus einer Stadt“.
  final String? cityFilter;

  /// Wann zuletzt im Vollbild, in UTC. Zählt für [window].
  final DateTime at;

  /// Der Eintrag zur Karte, falls sie schon beantwortet oder gelesen war.
  final DailyRecord? record;

  /// Die Auflösung dazu, in [languageCode].
  final DailyReveal? reveal;

  /// Derselbe Stand, zuletzt gesehen um [now].
  DailyResume seenAt(DateTime now) => DailyResume(
    account: account,
    languageCode: languageCode,
    card: card,
    serverDay: serverDay,
    feedCount: feedCount,
    at: now.toUtc(),
    cityFilter: cityFilter,
    record: record,
    reveal: reveal,
  );
}

/// Was beim Öffnen aus einem [DailyResume] wird.
enum DailyResumeKind {
  /// Nichts, es beginnt wie neu.
  none,

  /// Dieselbe Karte noch einmal.
  sameCard,

  /// Eine neue Karte, aber Stadt und Rätsel-Takt laufen weiter.
  sameDay,
}

/// Die Regel der Quelle (`:514-524`), mit dem Tag des Servers statt der Uhr
/// des Geräts.
///
/// * Anderes Konto, andere Sprache oder ein anderer Server-Tag: [none].
/// * Ist die Geschichte von heute noch offen, geht es nur dann weiter, wenn
///   sie selbst die Karte war (sonst bliebe sie liegen, `:516-518`).
/// * Unter zehn Minuten her: [DailyResumeKind.sameCard]. Gemessen in echter
///   Zeit ([now] und [DailyResume.at] in UTC), eine Zeitumstellung dazwischen
///   ändert nichts.
/// * Sonst, mit erledigter Geschichte von heute: [DailyResumeKind.sameDay].
DailyResumeKind dailyResumeKind({
  required DailyResume? resume,
  required String? account,
  required String languageCode,
  required DateTime serverDay,
  required DateTime now,
  required String? openTodayStoryId,
}) {
  if (resume == null ||
      resume.account != account ||
      resume.languageCode != languageCode ||
      resume.serverDay != serverDay) {
    return DailyResumeKind.none;
  }
  final bool todayOpen = openTodayStoryId != null;
  final Duration away = now.toUtc().difference(resume.at);
  if (!away.isNegative &&
      away < DailyResume.window &&
      (!todayOpen || resume.card.question.storyId == openTodayStoryId)) {
    return DailyResumeKind.sameCard;
  }
  return todayOpen ? DailyResumeKind.none : DailyResumeKind.sameDay;
}
