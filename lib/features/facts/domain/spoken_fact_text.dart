/// Die Vorlesefassung eines Fakts. Schritt 25.
///
/// ## Warum in `domain/` und nicht neben `factSourcesOf`
///
/// `features/facts/presentation/fact_sources.dart` macht etwas sehr Ähnliches
/// und liegt in der Presentation. Hier geht das nicht: den Vorlesetext braucht
/// ab Schritt 26 auch `features/discovery`, und Regel 8 verbietet jedem
/// Feature den Import aus dem `presentation` eines anderen. Reines Dart auf
/// einem Wertobjekt, also gehört es in die Domäne.
library;

import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/fact_prose.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';

/// Welche Sprachfassung eines Fakts vorgelesen wird, und in welcher Sprache
/// (P39).
final class SpokenFactVersion {
  /// Erzeugt eine Fassung.
  const SpokenFactVersion({required this.languageCode, required this.content});

  /// Die Sprache, in der **der Text** vorliegt. Nach ihr richtet sich die
  /// Stimme und der Hinweis „Den Rest hörst du vor Ort.“, nicht nach der
  /// App-Sprache.
  final String languageCode;

  /// Die Textfelder dieser Sprache.
  final FactText content;
}

/// Die Fassung, die für [languageCode] vorgelesen wird.
///
/// ## Die Regel: die Stimme folgt dem Text
///
/// * [languageCode] ist die Grundsprache [fallbackLanguageCode]: die Fassung
///   der Grundsprache, dieselbe, die der Bildschirm zeigt.
/// * Sonst die Übersetzung, **wenn sie Titel und ersten Absatz hat**. Dann
///   nur ihre eigenen Felder; ein Absatz, den es nur in der Grundsprache
///   gibt, fällt aus dem Vortrag (J16).
/// * Sonst die ganze Fassung der Grundsprache.
///
/// ## Was die Quelle tut, und warum es hier anders ist
///
/// `68566b7` (`audio-player.jsx:184`) stellt bei englischer App auf Deutsch
/// um, wenn `_i18n.en.titel` fehlt. Geprüft wird nur der Titel, und die
/// Textfelder holt `factField` je Feld mit deutschem Rückfall
/// (`storage.jsx:326-329`). Ein Fakt mit englischem Titel und deutschem Text
/// wird deshalb mit englischer Stimme deutsch gelesen, also genau das, was
/// der Commit beheben wollte (E-88). Außerdem fragt die Quelle fest nach
/// `'en'`; diese Regel gilt für jede Sprache außer der Grundsprache.
SpokenFactVersion spokenFactVersion(
  Fact fact, {
  required String languageCode,
  required String fallbackLanguageCode,
}) {
  if (languageCode != fallbackLanguageCode) {
    final FactText? own = fact.translations[languageCode];
    if (own != null &&
        factTextWithoutReferences(own.title).isNotEmpty &&
        factTextWithoutReferences(own.body).isNotEmpty) {
      return SpokenFactVersion(languageCode: languageCode, content: own);
    }
  }
  return SpokenFactVersion(
    languageCode: fallbackLanguageCode,
    content: fact.contentFor(fallbackLanguageCode),
  );
}

/// Wie die Textteile im Vortrag getrennt werden, `parts.join('. ')` in
/// `02_Frontend/app/audio-player.jsx:69`.
///
/// Ein Punkt und ein Leerzeichen, und nicht bloß ein Leerzeichen: der Punkt
/// setzt beim Sprecher die Satzpause. Ohne ihn liest die Sprachausgabe die
/// Überschrift in den ersten Satz hinein.
const String spokenFactTextSeparator = '. ';

/// Der Text, den die Sprachausgabe vorliest.
///
/// Die Reihenfolge ist die der Quelle (`buildFullText`,
/// `audio-player.jsx:63-70`): Titel, dann die vier Textfelder in ihrer
/// Nummerierung.
///
/// ## Zwei Abweichungen von der Quelle, beide gemessene Defekte
///
/// **1. Ein fehlender Titel wird nicht mitgesprochen.** Die Quelle legt
/// `fact.titel` **bedingungslos** in die Liste (`const parts = [fact.titel]`,
/// `:64`) und prüft erst die vier Textfelder auf Inhalt. Bei einem Fakt ohne
/// Titel liest die Sprachausgabe deshalb wörtlich „undefined" vor, und weil
/// `join` danach noch einen Punkt setzt, auch noch als eigenen Satz.
/// `FactText.title` ist im Neubau nullfähig, und ein leerer Teil fällt hier
/// heraus wie jeder andere.
///
/// **2. Die Zitat-Hochziffern werden entfernt.** Sie stehen im Text als
/// `[3]` (siehe `cited_text.dart`), und die Quelle schickt den Rohtext an den
/// Sprecher. Was daraus wird, entscheidet die Sprachausgabe des Geräts, und
/// keine der Möglichkeiten ist brauchbar: „Der Turm **drei** wurde" oder „Der
/// Turm **Klammer auf drei Klammer zu** wurde".
///
/// **Das ist kein Schönheitsfehler, sondern trifft den Zweck der Funktion.**
/// Der Audio-Modus ist laut `audio.dialog.body` für blinde und sehbehinderte
/// Nutzer gebaut; für sie ist der Vortrag nicht die Beigabe zum Text, sondern
/// der Text. Eine Quellenangabe, die als Zahl mitten in den Satz fällt, ist
/// dort genau der Unterschied zwischen lesbar und nicht.
///
/// Es braucht dafür keine Wortlaut-Entscheidung: es wird nichts erfunden,
/// sondern etwas weggelassen, das nicht zum Sprechen gedacht war. Aufgenommen
/// als Fund an der Quelle.
///
/// **Das Entfernen selbst liegt seit Schritt 47 in `fact_prose.dart`**, weil
/// der Lesemodus des Reiseführers denselben Text braucht und aus demselben
/// Grund: dort steht die Hochziffer ebenfalls ohne Quellenliste daneben.
String spokenFactText(FactText content) {
  final List<String> parts = <String>[];
  for (final String? part in <String?>[
    content.title,
    content.body,
    content.bodyExtra,
    content.bodyBackground,
    content.bodyToday,
  ]) {
    final String spoken = factTextWithoutReferences(part);
    if (spoken.isNotEmpty) {
      parts.add(spoken);
    }
  }
  return parts.join(spokenFactTextSeparator);
}

/// Die Vorlesefassung des **fernen** Fakts (P38), G15 in
/// `audio-player.jsx:54-68`: Titel, erster Absatz und, wenn es weitere
/// Absätze gäbe, [restNote] („Den Rest hörst du vor Ort.“).
///
/// Der Bildschirm zeigt fern nur den ersten Absatz. Ohne diese Fassung läse
/// der Vorlesen-Knopf trotzdem alles vor, und die Vor-Ort-Mechanik wäre über
/// das Ohr umgangen.
///
/// „Weitere Absätze“ zählen nur, wenn sie Fließtext sind ([isRealProse]),
/// wie `apIsProse` der Quelle (`:61`): ein Emotion-Tag in `text2` ist kein
/// Rest, auf den man vertrösten müsste. [restNote] kommt übersetzt herein,
/// die Domäne kennt keine Texte (Regel 15).
String spokenFactTeaser(FactText content, {required String restNote}) {
  final List<String> parts = <String>[
    for (final String? part in <String?>[content.title, content.body])
      if (factTextWithoutReferences(part) case final String spoken
          when spoken.isNotEmpty)
        spoken,
  ];
  final bool hasRest = <String?>[
    content.bodyExtra,
    content.bodyBackground,
    content.bodyToday,
  ].any(isRealProse);
  if (hasRest) {
    parts.add(restNote);
  }
  return parts.join(spokenFactTextSeparator);
}
