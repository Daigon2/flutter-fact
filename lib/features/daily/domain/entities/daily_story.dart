/// Die Geschichte des Tages und ihr Feed (P22, J5).
///
/// Die App rechnet hier nichts aus, was die Lösung braucht. Ob ein Tipp
/// stimmt, sagt nur der Server (`submit_daily_action` für Konten,
/// `reveal_daily_guess` für Gäste), und die Auflösung kommt erst mit dieser
/// Antwort. Die PWA hatte alle Lösungen im Bündel und rechnete am Gerät
/// (E-144).
library;

/// Die vier Fragearten, `daily_story_versions.format`.
enum DailyFormat {
  /// Eins davon ist erfunden.
  odd('odd'),

  /// Wahr oder nicht?
  trueFalse('truefalse'),

  /// Welche Stadt? Die Stadt bleibt bis zur Antwort verborgen.
  city('city'),

  /// Schätz mal, mit Regler.
  estimate('estimate');

  const DailyFormat(this.code);

  /// Der Wert in der Datenbank.
  final String code;

  /// `null` für eine Art, die diese App-Version nicht kennt.
  static DailyFormat? fromCode(String? code) {
    for (final DailyFormat format in values) {
      if (format.code == code) {
        return format;
      }
    }
    return null;
  }
}

/// Was jemand mit einer Geschichte gemacht hat, `daily_answers.action`.
enum DailyAction {
  /// Als Lese-Karte geöffnet.
  read('read'),

  /// „Direkt lesen“ ohne Tipp.
  skip('skip'),

  /// Getippt.
  answer('answer');

  const DailyAction(this.code);

  /// Der Wert in der Datenbank.
  final String code;

  /// `null` für einen unbekannten Wert.
  static DailyAction? fromCode(String? code) {
    for (final DailyAction action in values) {
      if (action.code == code) {
        return action;
      }
    }
    return null;
  }
}

/// Eine Antwortmöglichkeit.
final class DailyChoice {
  /// Erzeugt eine Möglichkeit.
  const DailyChoice({required this.id, required this.label});

  /// Kennung, in allen Sprachen dieselbe.
  final String id;

  /// Beschriftung in der Sprache der Frage.
  final String label;
}

/// Eine Frage ohne Lösung, so wie sie vor dem Antworten ankommt.
final class DailyQuestion {
  /// Erzeugt eine Frage.
  const DailyQuestion({
    required this.storyId,
    required this.versionId,
    required this.format,
    required this.teaser,
    required this.question,
    this.choices = const <DailyChoice>[],
    this.unit,
    this.minimum,
    this.maximum,
    this.step,
    this.cityId,
  });

  /// Die Geschichte, über alle Fassungen gleich.
  final String storyId;

  /// Die veröffentlichte Fassung, auf die sich eine Antwort bezieht.
  final String versionId;

  /// Die Frageart.
  final DailyFormat format;

  /// Die kurze Zeile für Reisebuch und Kopf.
  final String teaser;

  /// Die Frage selbst.
  final String question;

  /// Die Möglichkeiten in ihrer Reihenfolge, leer beim Schätzen.
  final List<DailyChoice> choices;

  /// Einheit beim Schätzen.
  final String? unit;

  /// Kleinster Wert des Reglers.
  final num? minimum;

  /// Größter Wert des Reglers.
  final num? maximum;

  /// Schrittweite des Reglers.
  final num? step;

  /// Die Stadt, `null` ohne Stadt und bei „Welche Stadt?“ vor der Antwort.
  final String? cityId;
}

/// Die Auflösung, erst nach einer Antwort oder auf einer Lese-Karte.
final class DailyReveal {
  /// Erzeugt eine Auflösung.
  const DailyReveal({
    required this.title,
    required this.body,
    required this.source,
    this.answerLabel,
    this.correctChoiceId,
    this.expectedNumber,
    this.cityId,
    this.factId,
  });

  /// Überschrift der Geschichte.
  final String title;

  /// Die Geschichte.
  final String body;

  /// Woher sie stammt.
  final String source;

  /// Beim Schätzen der Wert in Worten.
  final String? answerLabel;

  /// Die richtige oder, bei „Eins davon ist erfunden“, die erfundene
  /// Möglichkeit.
  final String? correctChoiceId;

  /// Beim Schätzen der richtige Wert.
  final num? expectedNumber;

  /// Die Stadt der Geschichte.
  final String? cityId;

  /// Der Fakt hinter der Geschichte (`fact_id`), `null` ohne Fakt. Für den
  /// Hinweis „Hast du schon vor Ort gesammelt“ (P64).
  final int? factId;
}

/// Ein Eintrag im Verlauf: was mit einer Geschichte passiert ist.
///
/// Für ein Konto kommt er vom Server. Für einen Gast liegt er am Gerät und
/// trägt [operationId] und [recordedAt], damit die Übergabe beim Anmelden
/// genau einmal zählt.
final class DailyRecord {
  /// Erzeugt einen Eintrag.
  const DailyRecord({
    required this.storyId,
    required this.versionId,
    required this.action,
    required this.day,
    this.choiceId,
    this.number,
    this.correct,
    this.near = false,
    this.cityId,
    this.factId,
    this.operationId,
    this.recordedAt,
  });

  /// Die Geschichte.
  final String storyId;

  /// Die Fassung, auf die sich die Antwort bezieht.
  final String versionId;

  /// Gelesen, übersprungen oder getippt.
  final DailyAction action;

  /// Gewählte Möglichkeit.
  final String? choiceId;

  /// Geschätzter Wert.
  final num? number;

  /// Richtig, falsch oder `null` ohne Tipp.
  final bool? correct;

  /// Beim Schätzen knapp daneben.
  final bool near;

  /// Der Daily-Tag des Servers (Wechsel um 4 Uhr), UTC-Mitternacht.
  final DateTime day;

  /// Die Stadt der Geschichte, für „Städte kennengelernt“.
  final String? cityId;

  /// Der Fakt zur Geschichte, nur am Gerät eines Gastes (P131e). Ein Konto
  /// liest ihn aus dem Verlauf des Servers.
  final int? factId;

  /// Die Kennung für die Übergabe, nur am Gerät eines Gastes.
  final String? operationId;

  /// Wann der Gast getippt hat, nur am Gerät eines Gastes.
  final DateTime? recordedAt;
}

/// Die Geschichte von heute, mit Eintrag und Auflösung, falls schon beantwortet.
final class DailyEntry {
  /// Erzeugt einen Eintrag.
  const DailyEntry({required this.question, this.record, this.reveal});

  /// Die Frage.
  final DailyQuestion question;

  /// Was das Konto damit gemacht hat.
  final DailyRecord? record;

  /// Die Auflösung, nur mit [record].
  final DailyReveal? reveal;
}

/// Was `get_daily_feed` liefert.
final class DailyFeed {
  /// Erzeugt den Feed.
  const DailyFeed({
    required this.serverDay,
    this.today,
    this.next = const <DailyQuestion>[],
    this.answered,
    this.timezone,
  });

  /// Der heutige Daily-Tag des Servers, UTC-Mitternacht.
  final DateTime serverDay;

  /// Die für heute geplante Geschichte, `null` ohne Plan.
  final DailyEntry? today;

  /// Offene Geschichten in der Reihenfolge des Servers.
  final List<DailyQuestion> next;

  /// Der Verlauf des Kontos, `null` für Gäste.
  final List<DailyRecord>? answered;

  /// Die IANA-Zone, nach der der Server [serverDay] rechnet (`timezone`).
  /// Für ein Konto die gesetzte Zone, sonst `Europe/Berlin` (P64).
  final String? timezone;
}

/// Was der Server zu einer Abgabe sagt.
final class DailyOutcome {
  /// Erzeugt das Ergebnis.
  const DailyOutcome({required this.record, required this.reveals});

  /// Der Eintrag, bei einer Wiederholung der erste.
  final DailyRecord record;

  /// Die Auflösung je Sprachkürzel.
  final Map<String, DailyReveal> reveals;
}
