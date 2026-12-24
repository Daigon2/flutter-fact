/// Die Zahlen der geplanten Rallye (`nv1-rallye-faelle.md` 2.1).
///
/// Sie ergänzen `RoundRules`. App, Attrappe und Tests lesen sie hier, die
/// Datenbank bekommt dieselben Werte.
library;

/// Für wen die Rallye ist. Danach richten sich Tempo und Aufenthalt.
enum RallyAudience {
  /// Erwachsene.
  adults(
    kmPerHour: 4,
    minutesPerQuestion: 4,
    suggestedStations: <int>[6, 8, 10, 12, 14],
  ),

  /// Junggesellenabschied.
  bachelorParty(
    kmPerHour: 3.5,
    minutesPerQuestion: 4,
    suggestedStations: <int>[5, 7, 9, 11, 13],
  ),

  /// Schulklasse.
  school(
    kmPerHour: 3.5,
    minutesPerQuestion: 4,
    suggestedStations: <int>[5, 7, 9, 11, 13],
  ),

  /// Kindergeburtstag.
  kids(
    kmPerHour: 3,
    minutesPerQuestion: 5,
    suggestedStations: <int>[4, 6, 8, 9, 11],
  );

  const RallyAudience({
    required this.kmPerHour,
    required this.minutesPerQuestion,
    required this._suggestedStations,
  });

  /// Was die App anbietet. Die Naht zu J141: Ohne Teamhandy fehlen hier
  /// [school] und [kids].
  static const List<RallyAudience> offered = values;

  /// So schnell geht die Gruppe.
  final double kmPerHour;

  /// So lange bleibt sie an einer Station mit Frage.
  final int minutesPerQuestion;

  final List<int> _suggestedStations;

  /// So viele Stationen schlägt die App für [duration] vor.
  int suggestedStations(PlanDuration duration) =>
      _suggestedStations[duration.index];
}

/// Wie lang die Rallye werden soll. Nur für den Vorschlag, kein Zeitlimit.
enum PlanDuration {
  /// Eine Stunde.
  sixty(60),

  /// Anderthalb Stunden.
  ninety(90),

  /// Zwei Stunden.
  twoHours(120),

  /// Zweieinhalb Stunden.
  twoAndAHalfHours(150),

  /// Drei Stunden.
  threeHours(180);

  const PlanDuration(this.minutes);

  /// Minuten, wie sie an den Server gehen.
  final int minutes;
}

/// Wie viel Tempo zählt.
enum SpeedBonus {
  /// Gar nicht.
  off,

  /// Ein wenig.
  low,

  /// Viel.
  high,
}

/// Die Zahlen der geplanten Rallye.
abstract final class PlanRules {
  /// Weniger Teams gibt es nur im Schnellstart.
  static const int minTeams = 2;

  /// Mehr Teams nimmt der Server nicht an.
  static const int maxTeams = 8;

  /// So viele stellt ein neuer Plan ein.
  static const int defaultTeams = 4;

  /// Mehr Stationen nimmt der Server nicht an.
  static const int maxStations = 30;

  /// Darunter sagt der Editor, dass es sehr kurz wird.
  static const int fewStations = 3;

  /// So viele Pläne hat ein Konto höchstens.
  static const int maxPlans = 50;

  /// So viele Leute oder Handys passen in eine geplante Runde, samt Leitung.
  static const int maxPeople = 60;

  /// So viele verschiedene sieht sie im Laufe der Zeit höchstens.
  static const int maxDifferentPeople = 120;

  /// So viele Namen hat eine Gästeliste. Jeder so lang wie ein Name in der
  /// Runde.
  static const int maxGuests = 60;

  /// So viele offene Verabredungen leitet ein Konto höchstens.
  static const int maxAppointments = 10;

  /// Wer die Verabredung in dieser Zeit geöffnet hat, gilt als da.
  static const Duration thereFor = Duration(hours: 12);

  /// So viele Tage nach dem Termin ist eine nie gestartete Runde abgesagt.
  static const int daysAfterAppointment = 30;

  /// Dasselbe ohne Termin, ab dem Anlegen.
  static const int daysWithoutAppointment = 90;

  /// Ohne Zeitlimit ist nach dieser Zeit Schluss.
  static const Duration longestRun = Duration(hours: 12);

  /// Aufenthalt an einer Station ohne Frage, in Minuten.
  static const int minutesWithoutQuestion = 2;

  /// Das kürzeste Zeitlimit und zugleich die Schrittweite.
  static const Duration limitStep = Duration(minutes: 15);

  /// Das längste Zeitlimit.
  static const Duration maxLimit = Duration(minutes: 360);

  /// Länger, und ohne Zeitlimit kommt ein Hinweis.
  static const Duration longTour = Duration(minutes: 150);

  /// Näher beieinander, und zwei Stationen öffnen sich fast zugleich.
  static const double tooCloseMeters = 30;

  /// Bis hier sind die Wege fair: längster durch kürzester.
  static const double fairRatio = 1.25;

  /// So viele Leitungen hat eine Runde höchstens, samt der ersten.
  static const int maxLeads = 3;

  /// Um so viel verlängert ein Tipp.
  static const Duration extension = Duration(minutes: 15);

  /// Und so oft geht es (J243).
  static const int maxExtensions = 2;

  /// So lange darf ein Team still sein, bevor die Leitung es gesagt bekommt.
  static const Duration teamSilence = Duration(minutes: 20);

  /// Meldet sich in der Auflösung so lange keine Leitung, darf jede Person
  /// weiterblättern.
  static const Duration revealSilence = Duration(minutes: 30);

  /// Zeichen einer eigenen Nachricht an alle.
  static const int maxMessage = 160;

  /// So viele Nachrichten nimmt eine Runde an.
  static const int maxMessages = 50;

  /// So viele Punkte hat eine Korrektur höchstens.
  static const int maxAdjustment = 500;

  /// Zeichen ihres Grunds.
  static const int maxReason = 80;

  /// So viele Korrekturen nimmt eine Runde an.
  static const int maxAdjustments = 100;

  /// Zeichen eines Titels, als Codepunkte gezählt wie in der Datenbank.
  static const int maxTitle = 60;

  /// Zeichen eines Ortsnamens.
  static const int maxPlaceName = 60;

  /// Zeichen einer eigenen Frage.
  static const int maxQuestion = 300;

  /// Zeichen eines Hinweises.
  static const int maxHint = 200;

  /// Zeichen einer Auflösung.
  static const int maxExplanation = 500;

  /// Zeichen des Textes an einer Station.
  static const int maxText = 500;

  /// Zeichen der Nachricht nach der Antwort.
  static const int maxPlayerNote = 300;

  /// Weniger Antworten sind keine Auswahl.
  static const int minChoices = 2;

  /// Mehr Antworten passen nicht.
  static const int maxChoices = 6;

  /// Zeichen einer Antwort, zum Auswählen wie zum Eintippen.
  static const int maxAnswer = 80;

  /// So viele Schreibweisen gelten höchstens bei einer getippten Antwort.
  static const int maxAcceptedTexts = 10;

  /// Größer darf der Betrag einer Zahl nicht sein, in Tausendsteln.
  static const int maxThousandths = 1000000000 * 1000;

  /// Ist [limit] ein erlaubtes Zeitlimit? `null` heißt ohne.
  static bool allowsLimit(Duration? limit) =>
      limit == null ||
      (limit >= limitStep &&
          limit <= maxLimit &&
          limit.inMicroseconds % limitStep.inMicroseconds == 0);
}
