import 'dart:async';

import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';

/// Eine Sprachausgabe, die alles mitschreibt und nichts sagt.
///
/// Sie meldet nichts von allein. Was das Gerät täte, schiebt der Test mit
/// [emit] nach und wartet danach auf `pumpEventQueue` oder `pump`.
class FakeSpeech implements SpeechService {
  final StreamController<SpeechState> _states =
      StreamController<SpeechState>.broadcast();

  /// Jeder Vortrag als `Text|Sprache`.
  final List<String> spoken = <String>[];

  /// Jeder Befehl außer dem Sprechen.
  final List<String> commands = <String>[];

  /// Wenn gesetzt, kehrt [speak] nie zurück.
  bool blockSpeak = false;

  /// Meldet einen Zustand.
  void emit(SpeechState state) => _states.add(state);

  /// Schließt den Strom.
  void close() => unawaited(_states.close());

  @override
  Stream<SpeechState> stateUpdates() => _states.stream;

  @override
  Future<void> speak({
    required String text,
    required String languageTag,
    double rate = defaultSpeechRate,
    String? voiceId,
  }) {
    spoken.add('$text|$languageTag');
    return blockSpeak ? Completer<void>().future : Future<void>.value();
  }

  @override
  Future<List<SpeechVoice>> voices() async => const <SpeechVoice>[];

  @override
  Future<void> pause() async => commands.add('pause');

  @override
  Future<void> resume() async => commands.add('resume');

  @override
  Future<void> stop() async => commands.add('stop');
}
