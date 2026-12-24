/// Alle Zahlen der Runde an einer Stelle (`nv1-rallye-faelle.md` 1.1).
///
/// App, Attrappe und Tests lesen sie hier. Die Datenbank bekommt dieselben
/// Werte, und der Vertragstest vergleicht das Verhalten.
library;

/// Wie lang eine Runde im Schnellstart dauert. Die Dauer ist das Zeitlimit.
enum RoundDuration {
  /// Eine halbe Stunde.
  thirty(30),

  /// Eine Stunde.
  sixty(60),

  /// Anderthalb Stunden.
  ninety(90);

  const RoundDuration(this.minutes);

  /// Minuten, wie sie an den Server gehen.
  final int minutes;

  /// Als Zeitspanne.
  Duration get asDuration => Duration(minutes: minutes);
}

/// Die Zahlen des Schnellstarts.
abstract final class RoundRules {
  /// So viele Personen spielen höchstens gleichzeitig mit.
  static const int maxPeople = 8;

  /// So viele verschiedene Personen sieht eine Runde höchstens, Gegangene
  /// mitgezählt.
  static const int maxDifferentPeople = 24;

  /// Ein Team oder zwei gegeneinander.
  static const int maxTeams = 2;

  /// Weniger Stationen nimmt der Server nicht an.
  static const int minStations = 3;

  /// Mehr auch nicht.
  static const int maxStations = 12;

  /// Ab diesem Abstand gilt ein Team als angekommen.
  static const double arrivalRadiusMeters = 60;

  /// Höchstens so viel Ungenauigkeit rechnen wir der Ortung an.
  static const double arrivalAccuracyMeters = 40;

  /// So viel länger als die Luftlinie ist ein Fußweg.
  static const double detour = 1.3;

  /// So lange nach dem Zeitende zählt noch, was ankommt.
  static const Duration overtime = Duration(seconds: 60);

  /// So lange ohne Lebenszeichen, und andere dürfen für den Gastgeber starten.
  static const Duration leadSilence = Duration(minutes: 3);

  /// So lange lebt ein Warteraum.
  static const Duration waitingRoomLife = Duration(hours: 3);

  /// Im Vordergrund liest die App spätestens so oft neu. Das ist zugleich ihr
  /// Lebenszeichen.
  static const Duration heartbeat = Duration(seconds: 60);

  /// Ohne Verbindung fragt die App so oft nach.
  static const Duration retryOffline = Duration(seconds: 15);

  /// Danach bietet ein gesperrter Knopf „Noch mal versuchen“ an.
  static const Duration slowAfter = Duration(seconds: 10);

  /// So oft baut die App ohne abgelehnte Stationen neu, dann sagt sie ab.
  static const int maxRebuilds = 3;

  /// So lange öffnet sich ein Ergebnis von selbst, danach ist es eine Karte.
  static const Duration resultOpensFor = Duration(hours: 12);

  /// So lange nach dem Ende gibt es die Runde noch.
  static const Duration keptAfterEnd = Duration(days: 30);

  /// So viele falsche Codes je Person in [wrongCodeWindow].
  static const int maxWrongCodes = 10;

  /// Das Fenster dazu.
  static const Duration wrongCodeWindow = Duration(minutes: 10);

  /// So viele neue Runden je Konto in [openWindow].
  static const int maxOpened = 20;

  /// Das Fenster dazu.
  static const Duration openWindow = Duration(hours: 24);

  /// So viele Meldungen je Person in [reportWindow].
  static const int maxReports = 5;

  /// Das Fenster dazu.
  static const Duration reportWindow = Duration(hours: 24);

  /// Zeichen eines Namens, als Codepunkte gezählt wie in der Datenbank.
  static const int maxNameLength = 20;

  /// Punkte für eine richtige Antwort im ersten Versuch, ohne Hinweis.
  static const int fullPoints = 100;

  /// Der feste Bonus für eine gespielte Runde.
  static const int rewardCoins = 20;

  /// So viele Stationen muss das Team für den Bonus beantwortet haben.
  static const int rewardMinStations = 3;
}

/// Wofür man ein Konto braucht. Die Naht zu J140.
final class RoundAccess {
  /// Erzeugt eine Regel.
  const RoundAccess({
    required this.openNeedsAccount,
    required this.joinNeedsAccount,
  });

  /// Die Arbeitsannahme: anlegen nur mit Konto, mitspielen auch ohne.
  static const RoundAccess standard = RoundAccess(
    openNeedsAccount: true,
    joinNeedsAccount: false,
  );

  /// Braucht man zum Anlegen ein Konto?
  final bool openNeedsAccount;

  /// Braucht man zum Mitspielen eines?
  final bool joinNeedsAccount;
}
