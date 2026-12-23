/// Der Vertrag der Sprachausgabe. Schritt 25.
///
/// ## Warum das in `services/` liegt und nicht in einem Feature
///
/// Dieselbe Erwägung wie bei `LocationService` und `OrientationService`, dort
/// ausführlich: `docs/architecture/domain-map.md` führt Vendor-Anbindungen
/// ohne eigene Oberfläche ausdrücklich **nicht** unter den Fachdomänen, und
/// `lib/features/README.md` nennt genau diesen Fall („Was bewusst kein Feature
/// ist"). Die Sprachausgabe hat kein Widget und keinen Zustand, den man
/// ansehen könnte; was man ansieht, ist der Knopf in der Fakt-Akte, und der
/// gehört `features/facts`.
///
/// ## Dieser Vertrag kennt keinen Fakt, und das ist Absicht
///
/// Er spricht **Text**. Die Quelle mischt beides: `AudioPlayer.play(fact,
/// lang)` nimmt einen Fakt, baut daraus die Vorlesefassung, hält ihn als
/// `currentFact` und gibt ihn im Zustand wieder heraus
/// (`02_Frontend/app/audio-player.jsx:219-272`). Für drei ihrer eigenen
/// Aufrufer passt das nicht, und sie behilft sich mit
/// `{ titel: '', text }`-Attrappen (`:394`, `:399`, `:410`); an einer vierten
/// Stelle steht der Grund als Kommentar im Code: „passing { titel: '' } made
/// MiniPlayer pop up with an empty title for every beacon" (`:347-348`).
///
/// Wer den Fakt braucht, hält ihn selbst. Die Vorlesefassung baut
/// `spokenFactText` in `features/facts`, und wer gerade läuft, weiß der
/// Aufrufer, der es angestoßen hat.
///
/// ## Anbieterneutral, und der Schlüssel liegt nie im Client
///
/// Beides steht so in E-15 als Vorgabe des Eigentümers: erst die Stimme des
/// Geräts, eine Cloud-Stimme soll später mit einem Klick zu aktivieren sein,
/// und ihr Schlüssel darf nirgends im Client liegen.
///
/// **Der „eine Klick" ist der Provider.** `speechServiceProvider` ist auf
/// diesem Vertrag typisiert; eine Cloud-Fassung tauschen heißt, in
/// `bootstrap()` eine Zeile zu ändern. Es gibt hier bewusst **kein**
/// `prepare()` oder `cache()` auf Vorrat: das Gerät hat nichts vorzuladen, und
/// ADR-002 verbietet Vorrat ohne Aufrufer. Was die Cloud-Fassung zusätzlich
/// braucht, bringt sie mit, und E-15 sagt, was das sein wird: vorladen, dann
/// abspielen, über Edge Function und Proxy.
///
/// **Warum der zweite Halbsatz nicht verhandelbar ist:** die Quelle hat den
/// Schlüssel im Klartext in einer Datei, die jeder Browser ausgeliefert
/// bekommt, und in zwei gebauten Bündeln dazu (E-70). Deshalb weiß dieser
/// Vertrag von keinem Schlüssel.
///
/// `abstract interface class`: ein versehentliches `extends` geht damit nicht
/// durch, und jeder Doppelgänger im Test schreibt sichtbar
/// `implements SpeechService`.
library;

import 'package:fact_app/services/speech/speech_voice.dart';

/// Was die Sprachausgabe gerade tut.
///
/// Zustände und nicht zwei Wahrheitswerte. Die Quelle führt
/// `isPlaying` und `isPaused` getrennt (`audio-player.jsx:55-57`) und muss sie
/// an jeder Abfrage zusammenrechnen; ihr eigener Knopf tut das in drei
/// Zweigen (`screen-fact.jsx:376-378`). Mit einem Wert gibt es die vierte,
/// unmögliche Kombination nicht.
enum SpeechState {
  /// Es wird nicht gesprochen.
  idle,

  /// Es wird gerade gesprochen.
  speaking,

  /// Angehalten, und fortsetzbar.
  paused,

  /// Zu Ende gesprochen (P131b). Etwas anderes als [idle]: nur danach fragt
  /// der Mini-Player, ob es weitergehen soll.
  finished,

  /// Es kam keine Stimme zustande (P131b). Ohne diesen Wert zeigt der Knopf
  /// „Pause“, während nichts zu hören ist.
  failed,
}

/// Woher die App die Sprachausgabe bekommt.
abstract interface class SpeechService {
  /// Jede Änderung des Zustands.
  ///
  /// **Ein Strom und kein Abfragewert**, weil das Ende einer Ausgabe von
  /// außen kommt: der Sprecher ist irgendwann fertig, und der Knopf muss von
  /// „Pause" auf „Abspielen" zurückfallen, ohne dass jemand nachfragt. Die
  /// Quelle löst dasselbe mit `onStateChange` und einer Liste von Rückrufen
  /// (`audio-player.jsx:319-325`).
  ///
  /// Der Strom endet nicht von sich aus, und ein Fehlschlag der Ausgabe
  /// beendet ihn auch nicht: er meldet dann [SpeechState.failed]. Eine
  /// Sprachausgabe, die einmal nicht kann, ist kein Grund, den Knopf für den
  /// Rest der Sitzung stumm zu schalten.
  Stream<SpeechState> stateUpdates();

  /// Spricht [text] in der Sprache [languageTag].
  ///
  /// [languageTag] ist ein BCP-47-Kennzeichen. Die beiden Werte, die die App
  /// benutzt, sind in der Quelle gemessen: `de-DE` und `en-GB`
  /// (`audio-player.jsx:17-18`, seit `58c6f05`). Die Zuordnung von
  /// `AppLanguage` auf das Kennzeichen macht der Aufrufer, und zwar nach der
  /// Sprache des Textes (P39); dieser Vertrag kennt die Sprachwahl der
  /// App nicht, sonst müsste `lib/services/` `lib/app/` importieren.
  ///
  /// [rate] ist die Sprechgeschwindigkeit, 1,0 ist normal.
  ///
  /// [voiceId] ist die Stimme, die der Nutzer gewählt hat ([SpeechVoice.id]),
  /// `null` für „Standard“. Passt sie nicht zur Sprache des Textes oder gibt
  /// es sie auf dem Gerät nicht mehr, wählt der Dienst selbst (P61).
  ///
  /// **Ein laufender Vortrag wird abgebrochen.** Die Quelle ruft als erste
  /// Zeile ihres `play` ein `this.stop()` (`audio-player.jsx:221`), und das
  /// ist auch die einzige sinnvolle Wahl: zwei gleichzeitige Stimmen sind
  /// keine Funktion.
  ///
  /// **Wirft nicht.** Scheitert die Ausgabe, bleibt es still und der Zustand
  /// fällt auf [SpeechState.failed]. Die Quelle macht es genauso und begründet
  /// es an drei Stellen mit demselben `console.warn`: ein Vorlesen, das nicht
  /// klappt, darf den Bildschirm nicht mitnehmen.
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate,
    String? voiceId,
  });

  /// Die Stimmen des Geräts, für die Wahl im Profil (P61).
  ///
  /// Leer, wenn das Gerät keine meldet oder die Abfrage scheitert. Wirft nicht.
  Future<List<SpeechVoice>> voices();

  /// Hält den laufenden Vortrag an.
  ///
  /// Ohne laufenden Vortrag passiert nichts. Wirft nicht.
  Future<void> pause();

  /// Setzt einen angehaltenen Vortrag fort.
  ///
  /// Ohne angehaltenen Vortrag passiert nichts. Wirft nicht.
  Future<void> resume();

  /// Beendet den Vortrag.
  ///
  /// Idempotent, und der Zustand ist danach [SpeechState.idle]. Wirft nicht.
  Future<void> stop();
}

/// Die Standard-Sprechgeschwindigkeit, `1.0` in der Quelle.
///
/// `Storage.getAudioRate()` hat `1.0` als Rückfall (`storage.jsx:296`). Die
/// Wahl im Profil gibt es seit P61 (`SpeechTempo` in `features/settings`);
/// diese Zahl gilt nur noch für Aufrufer, die keine Einstellung mitgeben.
const double defaultSpeechRate = 1;

/// Der untätige Standard: eine Sprachausgabe, die nichts sagt.
///
/// Dasselbe Muster wie `unavailableLocationService`, und aus demselben Grund:
/// der Standard eines Providers muss ohne Plattformkanal auskommen, sonst
/// fällt jeder Widget-Test über eine `MissingPluginException`. Die echte
/// Fassung setzt `lib/app/bootstrap.dart` per Override ein.
const SpeechService unavailableSpeechService = _UnavailableSpeechService();

final class _UnavailableSpeechService implements SpeechService {
  const _UnavailableSpeechService();

  /// Ein leerer Strom, der sofort endet.
  ///
  /// **Nicht ein Strom, der ewig offen bleibt**, dieselbe Begründung wie bei
  /// `_UnavailableLocationService`: ein Abonnent sähe keinen Unterschied,
  /// aber ein offener Strom hielte in jedem Test eine Zeitüberschreitung
  /// offen, die niemand sucht.
  @override
  Stream<SpeechState> stateUpdates() => const Stream<SpeechState>.empty();

  @override
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) async {}

  @override
  Future<List<SpeechVoice>> voices() async => const <SpeechVoice>[];

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}
}
