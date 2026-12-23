/// Die eine Stimme der App (P131b).
///
/// Vorgelesen wird an drei Stellen: die Geschichte, die Ansage in der Nähe
/// eines Fakts und die Hilfe. Das Gerät hat nur einen Sprecher, wer zuletzt
/// spricht, verdrängt den anderen. Ohne einen gemeinsamen Besitzer erfährt der
/// Verdrängte davon nichts: „Pause“ stünde weiter an der Geschichte, während
/// die Ansage läuft, und „Weiter“ läse danach die Ansage noch einmal vor.
///
/// Wer sprechen will, geht deshalb hier durch und nicht an den
/// [SpeechService]. Welche Geschichte gerade läuft, weiß `factSpeechProvider`
/// in `features/facts`; hier steht nur, wem die Stimme gehört.
library;

import 'dart:async';

import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wer spricht.
enum VoiceOwner {
  /// Eine Geschichte. Nur sie steht im Mini-Player.
  story,

  /// Ein kurzer Satz der App: Ansage in der Nähe oder Hilfe.
  announcement,
}

/// Wem die Stimme gehört, und was sie tut.
final class VoiceStatus {
  /// Erzeugt einen Zustand.
  const VoiceStatus({this.owner, this.state = SpeechState.idle});

  /// Wer zuletzt gesprochen hat, oder `null` nach [VoiceNotifier.stop].
  final VoiceOwner? owner;

  /// Was die Sprachausgabe tut.
  final SpeechState state;

  @override
  bool operator ==(Object other) =>
      other is VoiceStatus && other.owner == owner && other.state == state;

  @override
  int get hashCode => Object.hash(owner, state);

  @override
  String toString() => 'VoiceStatus(${owner?.name}, ${state.name})';
}

/// Die Stimme.
final voiceProvider = NotifierProvider<VoiceNotifier, VoiceStatus>(
  VoiceNotifier.new,
);

/// Besitzer der Stimme.
class VoiceNotifier extends Notifier<VoiceStatus> {
  @override
  VoiceStatus build() {
    final StreamSubscription<SpeechState> subscription = ref
        .watch(speechServiceProvider)
        .stateUpdates()
        .listen(_apply);
    ref.onDispose(subscription.cancel);
    return const VoiceStatus();
  }

  /// Spricht [text] für [owner] und verdrängt, was gerade läuft.
  Future<void> speak({
    required VoiceOwner owner,
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) {
    // Vor dem Aufruf, nicht nach der Meldung der Plattform: sonst gehörte
    // die Stimme für einen Augenblick noch dem Vorgänger.
    state = VoiceStatus(owner: owner, state: SpeechState.speaking);
    return ref
        .read(speechServiceProvider)
        .speak(
          text: text,
          languageTag: languageTag,
          rate: rate,
          voiceId: voiceId,
        );
  }

  /// Hält an, was gerade läuft.
  Future<void> pause() => ref.read(speechServiceProvider).pause();

  /// Setzt fort.
  Future<void> resume() => ref.read(speechServiceProvider).resume();

  /// Macht die App still, egal wer spricht.
  Future<void> stop() {
    state = const VoiceStatus();
    return ref.read(speechServiceProvider).stop();
  }

  /// Die Prüfung auf `ref.mounted`: der Strom kommt von außen, und nach dem
  /// Entsorgen würfe `state =`.
  void _apply(SpeechState next) {
    if (ref.mounted && state.owner != null) {
      state = VoiceStatus(owner: state.owner, state: next);
    }
  }
}
