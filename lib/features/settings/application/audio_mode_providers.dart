import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/settings/application/audio_settings_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/features/settings/domain/audio_settings.dart';
import 'package:fact_app/services/speech/voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod-Komposition der Audio-Guide-Präferenz (ADR-005: Riverpod ist der
/// einzige DI-Mechanismus). Handgeschriebene Provider, weil `riverpod_generator`
/// mit diesem Abhängigkeitsstand nicht neben `go_router_builder` auflösbar ist
/// (ADR-003).
///
/// ## Warum das hier in `application/` liegt
///
/// Zwei Regeln zusammen lassen keinen anderen Ort zu.
///
/// `tool/check_architecture.dart` verbietet `presentation` jeden Import aus
/// `data`, auch aus dem eigenen Feature. Der Dialog muss die Präferenz aber
/// selbst setzen, also braucht er einen Zugang, der nicht durch `data` führt.
///
/// **Der Audio-Modus hat einen Verbraucher in einem anderen Feature.** Die
/// Fakt-Akte liest ihn, um zu
/// entscheiden, ob sie beim Öffnen von selbst vorliest, und Regel 8 verbietet
/// jedem Feature den Import aus dem `presentation` eines fremden. Der Vertrag
/// in `features/settings/domain/` kann den Provider nicht tragen, weil eine
/// Domäne Riverpod nicht kennen darf (Regel 2). Bleibt `application/`, und
/// Regel 10 nennt genau das als erlaubten Weg über die Feature-Grenze.
///
/// Derselbe Zwang und dieselbe Auflösung wie bei
/// `features/facts/application/fact_providers.dart`, dort ausführlich. Der
/// Vertrag steht in der Domäne, hier steht nur die Verdrahtung.
///
/// Die persistente Umsetzung liegt in `features/settings/data/` und wird
/// per `overrideWithValue` aus
/// `bootstrap()` gebunden.

/// Speicher der Audio-Guide-Präferenz.
///
/// Der Standard ist flüchtig, siehe [InMemoryAudioModeStore].
final audioModeStoreProvider = Provider<AudioModeStore>(
  (ref) => InMemoryAudioModeStore(),
);

/// Ob der Audio-Guide eingeschaltet ist.
///
/// Die Fakt-Akte fragt ihn beim Öffnen und liest den Fakt von selbst vor, wenn
/// er gesetzt ist. Der Zustand liegt hier und nicht im Dialog: eine
/// Präferenz, die im Widget lebt, verschwindet mit dem Widget.
final audioModeProvider = NotifierProvider<AudioModeNotifier, bool>(
  AudioModeNotifier.new,
);

/// Besitzer der Audio-Guide-Präferenz.
///
/// Der Zustand ist ein einzelner unveränderlicher Wert, kein `ChangeNotifier`
/// (ADR-003).
class AudioModeNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(audioModeStoreProvider).isEnabled();

  /// Schaltet den Audio-Guide ein und speichert das danach.
  ///
  /// Die Oberfläche folgt sofort, der Schreibvorgang läuft hinterher. Ein
  /// fehlgeschlagenes Speichern soll die gerade getroffene Entscheidung nicht
  /// zurücknehmen.
  ///
  /// **Kein `if (state) return` wie in `FirstLaunchNotifier.markLaunched`.**
  /// Dort verhindert die Abkürzung ein überflüssiges `router.refresh()`, hier
  /// hängt keine Weiche am Wert. Und sie hätte einen Preis: liefe das
  /// Speichern einmal ins Leere, wäre der Zustand `true`, der Speicher `false`,
  /// und ein zweiter Versuch käme nie beim Speicher an. Ein Rebuild droht
  /// dadurch nicht: Riverpods `defaultUpdateShouldNotify` vergleicht mit `!=`
  /// (`riverpod-3.4.2/lib/src/core/element.dart:372-374`), `true` auf `true`
  /// benachrichtigt also niemanden. Per Test zugesichert.
  ///
  /// Der Ausschalter sitzt laut `audio.dialog.body` im Profil, siehe [set]
  /// (P61).
  Future<void> enable() => set(on: true);

  /// Schaltet den Audio-Guide, der Schalter im Profil (P61).
  ///
  /// Beim ersten Einschalten auf diesem Gerät liest die App die Hilfe vor,
  /// wie die Quelle an beiden Stellen, an denen man ihn einschaltet
  /// (`screen-auth.jsx:413-416`, `screen-profil.jsx:2058-2061`). Ob sie lief,
  /// merkt `fact_audio_help_shown`; danach gibt es sie über den Knopf.
  Future<void> set({required bool on}) async {
    state = on;
    await ref.read(audioModeStoreProvider).setEnabled(on);
    if (!on || !ref.mounted) {
      return;
    }
    final AudioSettingsStore settings = ref.read(audioSettingsStoreProvider);
    if (settings.readHelpAnnounced()) {
      return;
    }
    await settings.markHelpAnnounced();
    if (ref.mounted) {
      await announceHelp();
    }
  }

  /// Liest die Hilfe vor, `AudioPlayer.announceHelp` (`audio-player.jsx`),
  /// der Knopf `audio.settings.help` im Profil.
  ///
  /// In der Sprache der App, mit Tempo und Stimme aus dem Profil. Auch bei
  /// ausgeschaltetem Audio-Guide, wie in der Quelle: wer die Hilfe hören will,
  /// soll sie hören, bevor er sich entscheidet. Dann sagt sie das auch, statt
  /// wie die Quelle „aktiviert“ zu melden.
  ///
  /// **Nur, was die App kann (P131a, E-421).** `audio.help.greeting` der
  /// Quelle erklärt doppeltes Tippen, Wischen und Schütteln.
  Future<void> announceHelp() {
    final AppStrings strings = ref.read(appStringsProvider);
    final String opening = strings.text(
      state ? 'audio.help.on' : 'audio.help.off',
    );
    final SpeechPreferences preferences = ref.read(speechPreferencesProvider);
    return ref
        .read(voiceProvider.notifier)
        .speak(
          owner: VoiceOwner.announcement,
          text: '$opening ${strings.text('audio.help.how')}',
          languageTag: helpLanguageTagFor(ref.read(appLanguageProvider).code),
          rate: preferences.rate,
          voiceId: preferences.voiceId,
        );
  }
}

/// Das BCP-47-Kennzeichen der Hilfe für [languageCode].
///
/// Dieselbe Zuordnung wie `speechLanguageTagFor` in
/// `features/facts/application/` (`audio-player.jsx:17-18`). Sie steht hier
/// ein zweites Mal, weil `facts` schon `settings` liest und ein Import in
/// die Gegenrichtung beide Features aneinanderketten würde. Ein Test hält
/// beide gleich (`audio_settings_providers_test.dart`).
String helpLanguageTagFor(String languageCode) =>
    languageCode == 'en' ? 'en-GB' : 'de-DE';
