/// Wer gerade vorgelesen wird, und in welchem Zustand. Schritt 25.
///
/// ## Warum in `application/` und nicht in `presentation/notifiers/`
///
/// Aus demselben Grund wie `fact_providers.dart` und
/// `collected_facts_providers.dart` daneben: es gibt Verbraucher in zwei
/// Features. Die Fakt-Akte und die Karte hängen daran, und Regel 8
/// verbietet jedem Feature den Import aus dem
/// `presentation` eines anderen.
///
/// ## Warum der Fakt hier steht und nicht im Dienst
///
/// `SpeechService` spricht Text und kennt keinen Fakt, mit ausführlicher
/// Begründung an seinem Vertrag. Gebraucht wird die Zuordnung trotzdem: der
/// Kopfhörer-Knopf in der Akte muss wissen, ob **dieser** Fakt gerade läuft
/// oder ein anderer. Genau diese Naht ist der Ort dafür.
///
/// **Die Quelle legt es in den Dienst und bezahlt dafür.** Ihr `AudioPlayer`
/// hält `currentFact` selbst, und weil drei ihrer Aufrufer keinen Fakt haben,
/// schieben sie `{ titel: '' }` hinein; der Kommentar an einer vierten Stelle
/// nennt die Folge: „passing { titel: '' } made MiniPlayer pop up with an
/// empty title for every beacon" (`02_Frontend/app/audio-player.jsx:347-348`).
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/fact_prose.dart';
import 'package:fact_app/features/facts/domain/spoken_fact_text.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das BCP-47-Kennzeichen für [languageCode].
///
/// Gemessen in der Quelle: `lang === 'en' ? 'en-GB' : 'de-DE'`
/// (`audio-player.jsx:17-18`, `58c6f05`), mit dem
/// Kommentar „EN = britisches Englisch (Europa-Touristen)“. P39.
///
/// **Der Rückfall ist Deutsch**, wie dort, und das
/// ist kein Zufall: `AppLanguage.fallback` ist ebenfalls Deutsch, und eine
/// Sprachausgabe, die für eine unbekannte Sprache schweigt, wäre schlechter
/// als eine, die deutsch vorliest.
///
/// **Eine Funktion auf dem Sprachcode und keine auf `AppLanguage`.** Damit
/// bleibt diese Datei frei von `lib/app/`, und der Aufrufer gibt
/// `language.code` mit. Die Zuordnung gehört nicht in
/// `lib/services/speech/`, weil sie eine Entscheidung dieser App ist und
/// keine der Sprachausgabe.
String speechLanguageTagFor(String languageCode) =>
    languageCode == 'en' ? 'en-GB' : 'de-DE';

/// Welche Geschichte vorgelesen wird, und wie weit.
final class FactSpeechStatus {
  /// Erzeugt einen Zustand.
  const FactSpeechStatus({
    this.factId,
    this.state = SpeechState.idle,
    this.title = '',
    this.inBook = false,
    this.hasNext = false,
  });

  /// Der Fakt, um den es geht, oder `null`, wenn noch keiner gelaufen ist.
  ///
  /// **Bleibt stehen, wenn der Vortrag endet.** Ein `null` beim Ende wäre
  /// bequem, nähme dem Knopf aber die Information, die er braucht: nach dem
  /// Ende soll bei diesem Fakt wieder „Abspielen" stehen, und nicht bei
  /// einem anderen. Geleert wird es nur durch [FactSpeechNotifier.stop].
  final FactId? factId;

  /// Was die Sprachausgabe mit dieser Geschichte tut.
  final SpeechState state;

  /// Der Titel in der Sprache, in der vorgelesen wird (P131b).
  final String title;

  /// Aus dem Reisebuch gestartet, mit den Geschichten der Stadt dahinter
  /// (P131b). Dann gibt es „noch einmal“ und „nächste“, und am Ende bleibt
  /// der Mini-Player dafür stehen.
  final bool inBook;

  /// Ob nach dieser noch eine Geschichte kommt.
  final bool hasNext;

  /// Ob es etwas zu bedienen gibt, also ob der Mini-Player zu sehen ist.
  bool get isOpen => factId != null && state != SpeechState.idle;

  /// Ob [candidate] gerade gesprochen wird.
  bool isSpeaking(FactId candidate) =>
      factId == candidate && state == SpeechState.speaking;

  /// Ob [candidate] angehalten ist.
  bool isPaused(FactId candidate) =>
      factId == candidate && state == SpeechState.paused;

  /// Eine Kopie mit geändertem Zustand.
  FactSpeechStatus withState(SpeechState next) => FactSpeechStatus(
    factId: factId,
    state: next,
    title: title,
    inBook: inBook,
    hasNext: hasNext,
  );

  /// **Wertgleichheit, und die ist hier nötig.** Ohne sie vergleicht Riverpods
  /// `defaultUpdateShouldNotify` zwei Instanzen mit `!=` und weckt jeden
  /// Leser, sobald der Dienst denselben Zustand ein zweites Mal meldet. Genau
  /// das passiert: Android schickt beim Anhalten erst `onStop` und dann seine
  /// Pause-Meldung.
  @override
  bool operator ==(Object other) =>
      other is FactSpeechStatus &&
      other.factId == factId &&
      other.state == state &&
      other.title == title &&
      other.inBook == inBook &&
      other.hasNext == hasNext;

  @override
  int get hashCode => Object.hash(factId, state, title, inBook, hasNext);

  @override
  String toString() => 'FactSpeechStatus($factId, ${state.name})';
}

/// Wer vorgelesen wird.
final factSpeechProvider =
    NotifierProvider<FactSpeechNotifier, FactSpeechStatus>(
      FactSpeechNotifier.new,
    );

/// Besitzer der Zuordnung „welche Geschichte läuft".
///
/// Überlebt den Wechsel der Seite (P131b, J15). Wer die Geschichte beendet,
/// steht in `docs/rebuild/nv1-restliste.md`, Abschnitt 10: eine andere
/// Geschichte ([stopUnless]), das ✕ im Mini-Player, und alles, was die App
/// selbst beendet (`lib/app/shell/story_voice_guard.dart`).
class FactSpeechNotifier extends Notifier<FactSpeechStatus> {
  /// Was gerade vorgelesen wird, für „noch einmal“.
  ({Fact fact, bool whole})? _current;

  /// Die Geschichten der Stadt in der Reihenfolge des Buchs, oder leer.
  List<Fact> _book = const <Fact>[];

  /// Eine Ansage kam dazwischen, während die Geschichte angehalten war. Das
  /// Gerät kennt die Stelle dann nicht mehr, „Weiter“ beginnt von vorn.
  bool _lostPlace = false;

  @override
  FactSpeechStatus build() {
    ref.listen<VoiceStatus>(voiceProvider, _onVoice);
    return const FactSpeechStatus();
  }

  /// Liest [fact] vor, in der Sprache der App.
  ///
  /// [whole] heißt mit allen Absätzen. Sonst kommen Titel und erster Absatz
  /// ([spokenFactTeaser], G15), derselbe Schnitt wie auf dem Bildschirm.
  ///
  /// [book] sind die Geschichten der Stadt, wenn das Reisebuch vorliest.
  ///
  /// **Die Stimme folgt dem Text, nicht der App** (P39, [spokenFactVersion]):
  /// ein Fakt ohne Übersetzung wird in einer englischen App deutsch und mit
  /// deutscher Stimme gelesen, samt deutschem „Den Rest hörst du vor Ort.“.
  Future<void> read(
    Fact fact, {
    required bool whole,
    List<Fact> book = const <Fact>[],
  }) {
    final SpokenFactVersion version = spokenFactVersion(
      fact,
      languageCode: ref.read(appLanguageProvider).code,
      fallbackLanguageCode: AppLanguage.fallback.code,
    );
    _current = (fact: fact, whole: whole);
    _book = book;
    return _say(
      FactSpeechStatus(
        factId: fact.id,
        state: SpeechState.speaking,
        title: factTextWithoutReferences(version.content.title),
        inBook: book.isNotEmpty,
        hasNext: _nextInBook() != null,
      ),
      text: whole
          ? spokenFactText(version.content)
          : spokenFactTeaser(
              version.content,
              restNote: AppStrings.of(
                AppLanguage.fromCode(version.languageCode) ??
                    AppLanguage.fallback,
              ).text('audio.teaserRest'),
            ),
      languageTag: speechLanguageTagFor(version.languageCode),
    );
  }

  /// **Der Fakt wird vor dem Sprechen gesetzt**, nicht danach. Die
  /// Zustandsmeldung `speaking` kommt aus dem Plattformkanal und damit später;
  /// wäre der Fakt erst danach gesetzt, zeigte der Knopf für einen Wimpernschlag
  /// den falschen. Dieselbe Reihenfolge wie in der Quelle, die `currentFact`
  /// als erstes setzt (`audio-player.jsx:222`).
  Future<void> _say(
    FactSpeechStatus next, {
    required String text,
    required String languageTag,
  }) {
    _lostPlace = false;
    state = next;
    // Tempo und Stimme aus dem Profil (P61), das Tempo in der menschlichen
    // Einheit; umgerechnet wird erst im Adapter.
    final SpeechPreferences preferences = ref.read(speechPreferencesProvider);
    return ref
        .read(voiceProvider.notifier)
        .speak(
          owner: VoiceOwner.story,
          text: text,
          languageTag: languageTag,
          rate: preferences.rate,
          voiceId: preferences.voiceId,
        );
  }

  /// Hält die laufende Geschichte an.
  Future<void> pause() async {
    if (state.state == SpeechState.speaking) {
      await ref.read(voiceProvider.notifier).pause();
    }
  }

  /// Setzt die angehaltene Geschichte fort.
  Future<void> resume() async {
    if (state.state != SpeechState.paused) {
      return;
    }
    if (_lostPlace) {
      await again();
    } else {
      await ref.read(voiceProvider.notifier).resume();
    }
  }

  /// Liest dieselbe Geschichte von vorn, in der jetzigen Sprache der App.
  Future<void> again() async {
    if (_current case final current?) {
      await read(current.fact, whole: current.whole, book: _book);
    }
  }

  /// Liest die nächste Geschichte des Buchs. Nach der letzten passiert nichts.
  Future<void> next() async {
    if (_nextInBook() case final Fact fact) {
      await read(fact, whole: true, book: _book);
    }
  }

  Fact? _nextInBook() {
    final FactId? current = _current?.fact.id;
    final int at = _book.indexWhere((Fact fact) => fact.id == current);
    return at < 0 || at + 1 >= _book.length ? null : _book[at + 1];
  }

  /// Beendet die Geschichte und vergisst den Fakt.
  ///
  /// Der einzige Weg, auf dem [FactSpeechStatus.factId] wieder `null` wird,
  /// siehe die Begründung dort.
  Future<void> stop() async {
    _forget();
    if (ref.read(voiceProvider).owner == VoiceOwner.story) {
      await ref.read(voiceProvider.notifier).stop();
    }
  }

  void _forget() {
    _current = null;
    _book = const <Fact>[];
    _lostPlace = false;
    state = const FactSpeechStatus();
  }

  /// Beendet die Geschichte, **wenn eine andere aufgeschlagen wird**.
  ///
  /// `stopIfOther` der Quelle (`audio-player.jsx:290-293`), für Akte und
  /// Buchseite. Dieselbe Geschichte läuft weiter.
  Future<void> stopUnless(FactId shown) async {
    if (ref.mounted && state.isOpen && state.factId != shown) {
      await stop();
    }
  }

  void _onVoice(VoiceStatus? previous, VoiceStatus next) {
    if (next.owner == VoiceOwner.story) {
      state = state.withState(switch (next.state) {
        // Ohne Buch gibt es nach dem Ende nichts mehr zu bedienen.
        SpeechState.finished when !state.inBook => SpeechState.idle,
        final SpeechState same => same,
      });
      return;
    }
    if (previous?.owner != VoiceOwner.story) {
      return;
    }
    if (next.owner == VoiceOwner.announcement &&
        state.state == SpeechState.paused) {
      _lostPlace = true;
    } else if (next.owner == null || state.state == SpeechState.speaking) {
      _forget();
    }
  }
}
