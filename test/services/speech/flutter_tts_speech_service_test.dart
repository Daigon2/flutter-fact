// `fake_async` kommt mit `flutter_test`; ein eigener Eintrag in der pubspec
// wäre ein neues Paket nur für einen Test.
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';

import 'package:fact_app/services/speech/flutter_tts_speech_service.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Der Adapter auf `flutter_tts`.
///
/// **Ohne Plattformkanal, und das ist der Grund, warum
/// [FlutterTtsSpeechService] sein `FlutterTts` von außen nimmt.** Ein
/// Widget-Test hat keinen Kanal; ein Adapter, der seine Abhängigkeit selbst
/// baut, wäre nur am Gerät prüfbar, und dann bliebe die Umrechnung der
/// Sprechgeschwindigkeit ungeprüft. Genau die ist die Stelle, an der ein
/// naiver Port die schnellste Stufe eingestellt hätte.
void main() {
  // `FlutterTts()` setzt im Konstruktor einen Methodenkanal-Handler, und das
  // braucht eine initialisierte Bindung. Ohne diese Zeile scheitert schon der
  // Bau des Doppelgängers.
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeTts tts;
  late FlutterTtsSpeechService service;

  setUp(() {
    tts = _FakeTts();
    service = FlutterTtsSpeechService(tts: tts);
  });

  tearDown(() => service.dispose());

  group('sprechen', () {
    test('setzt Sprache und Geschwindigkeit, dann den Text', () async {
      await service.speak(text: 'Hallo', languageTag: 'de-DE');

      expect(tts.calls, <String>[
        'stop',
        'setLanguage:de-DE',
        'setSpeechRate:0.5',
        'speak:Hallo',
      ]);
    });

    test('hält vorher an, damit ein Vortrag ersetzt und nicht fortgesetzt '
        'wird', () async {
      // `this.stop()` als erste Zeile von `AudioPlayer.play`
      // (`audio-player.jsx:221`), und hier zusätzlich nötig: ein `speak` im
      // angehaltenen Zustand ist auf beiden Plattformen ein **Fortsetzen**.
      // Ohne das `stop` sprach ein Tipp auf einen anderen Fakt den alten
      // weiter.
      await service.speak(text: 'Erster', languageTag: 'de-DE');
      tts.calls.clear();

      await service.speak(text: 'Zweiter', languageTag: 'de-DE');

      expect(tts.calls.first, 'stop');
    });

    test('ein leerer Text spricht nicht', () async {
      // Die Quelle prüft das nicht und schickt bei einem Fakt ohne Texte
      // `undefined` an den Sprecher.
      await service.speak(text: '', languageTag: 'de-DE');

      expect(
        tts.calls.where((String call) => call.startsWith('speak')),
        isEmpty,
      );
    });

    test('ein leerer Text meldet Stille', () async {
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      await service.speak(text: '', languageTag: 'de-DE');
      await pumpEventQueue();

      expect(seen, <SpeechState>[SpeechState.idle]);
    });

    test('das Ersetzen eines Vortrags meldet kein Zwischen-Idle', () async {
      // Sonst blinkte der Knopf zwischen zwei Fakten auf „Abspielen", und ein
      // Verbraucher, der auf `idle` aufräumt, würde den gerade gesetzten
      // neuen Fakt mit wegräumen.
      await service.speak(text: 'Erster', languageTag: 'de-DE');
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      await service.speak(text: 'Zweiter', languageTag: 'de-DE');
      await pumpEventQueue();

      expect(seen, isEmpty);
    });
  });

  group('die Geschwindigkeit, und die ist die Falle', () {
    // Die Doku des Pakets: „Allowed values are in the range from 0.0
    // (slowest) to 1.0 (fastest)", und der Android-Teil rechnet
    // `rate * 2.0f`, mit dem eigenen Kommentar „Android 1.0 is mapped to
    // flutter 0.5". Auf iOS ist `AVSpeechUtteranceDefaultSpeechRate` ebenfalls
    // 0.5. Die Quelle rechnet umgekehrt, dort ist 1.0 normal.
    test('der Normalwert des Vertrags wird 0,5', () async {
      await service.speak(
        text: 'Hallo',
        languageTag: 'de-DE',
        rate: defaultSpeechRate,
      );

      expect(tts.calls, contains('setSpeechRate:0.5'));
    });

    test('die Zahl der Quelle wäre die schnellste Stufe gewesen', () async {
      // Genau der Fehler, den ein unbesehener Port gemacht hätte: die Quelle
      // hat 1.0 als Rückfall, und 1.0 heißt im Paket „fastest".
      expect(defaultSpeechRate, 1.0);
      await service.speak(text: 'Hallo', languageTag: 'de-DE', rate: 2);

      expect(tts.calls, contains('setSpeechRate:1.0'));
    });

    test(
      'die Stufen des Profils werden halbiert und nie verdoppelt (P61)',
      () async {
        // E-71: wer den Wert des Profils direkt an das Paket gäbe, machte aus
        // „Schnell“ 1,25 und damit mehr als das Schnellste, was es kann.
        for (final (double rate, String expected) in <(double, String)>[
          (0.85, 'setSpeechRate:0.425'),
          (1, 'setSpeechRate:0.5'),
          (1.25, 'setSpeechRate:0.625'),
        ]) {
          tts.calls.clear();
          await service.speak(text: 'Hallo', languageTag: 'de-DE', rate: rate);
          expect(tts.calls, contains(expected));
        }
      },
    );

    test('halb so schnell wird 0,25', () async {
      await service.speak(text: 'Hallo', languageTag: 'de-DE', rate: 0.5);

      expect(tts.calls, contains('setSpeechRate:0.25'));
    });

    test('geklemmt nach oben', () async {
      await service.speak(text: 'Hallo', languageTag: 'de-DE', rate: 10);

      expect(tts.calls, contains('setSpeechRate:1.0'));
    });

    test('geklemmt nach unten', () async {
      await service.speak(text: 'Hallo', languageTag: 'de-DE', rate: -3);

      expect(tts.calls, contains('setSpeechRate:0.0'));
    });
  });

  group('anhalten und fortsetzen', () {
    test('anhalten gibt den Befehl weiter', () async {
      await service.pause();

      expect(tts.calls, <String>['pause']);
    });

    test('fortsetzen spricht denselben Text noch einmal', () async {
      // Es gibt in `flutter_tts` kein `resume`. iOS ruft bei einem `speak` im
      // angehaltenen Zustand `continueSpeaking()` und ignoriert den Text;
      // Android setzt an der gemerkten Stelle fort, **aber nur wenn derselbe
      // Text kommt** („Ensure the text hasn't changed"). Wer den Text nicht
      // merkt, baut auf Android einen Neustart des Vortrags.
      await service.speak(text: 'Ein langer Satz', languageTag: 'de-DE');
      await service.pause();
      tts.calls.clear();

      await service.resume();

      expect(tts.calls, <String>['speak:Ein langer Satz']);
    });

    test('ohne vorherigen Vortrag setzt fortsetzen nichts fort', () async {
      await service.resume();

      expect(tts.calls, isEmpty);
    });
  });

  group('beenden', () {
    test('gibt den Befehl weiter und meldet Stille', () async {
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      await service.stop();
      await pumpEventQueue();

      expect(tts.calls, <String>['stop']);
      expect(seen, <SpeechState>[SpeechState.idle]);
    });

    test('meldet Stille auch, wenn der Kanal scheitert', () async {
      // Sonst hängt der Knopf auf „Pause", während nichts mehr spricht.
      tts.failEverything = true;
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      await service.stop();
      await pumpEventQueue();

      expect(seen, <SpeechState>[SpeechState.idle]);
    });
  });

  group('der Zustandsstrom', () {
    test('folgt den Meldern des Pakets', () async {
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      tts.fireStart();
      tts.firePause();
      tts.fireContinue();
      tts.fireCompletion();
      tts.fireCancel();
      await pumpEventQueue();

      expect(seen, <SpeechState>[
        SpeechState.speaking,
        SpeechState.paused,
        SpeechState.speaking,
        SpeechState.finished,
        SpeechState.idle,
      ]);
    });

    test('ein Fehler ist nicht dasselbe wie ein Ende (P131b)', () async {
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      tts.fireError('kein Sprecher installiert');
      await pumpEventQueue();

      expect(seen, <SpeechState>[SpeechState.failed]);
    });

    test('Abbruch und Ende des ersetzten Vortrags zählen nicht', () async {
      // Android meldet den Abbruch des alten Vortrags, wenn der neue schon
      // angefordert ist. Als Stille des neuen gelesen, verschwände der
      // Mini-Player, während die Stimme spricht.
      await service.speak(text: 'Erster', languageTag: 'de-DE');
      tts.fireStart();
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      await service.speak(text: 'Zweiter', languageTag: 'de-DE');
      tts.fireCancel();
      tts.fireCompletion();
      tts.fireStart();
      await pumpEventQueue();

      expect(seen, <SpeechState>[SpeechState.speaking]);
    });

    test('nach dem Beginn zählt der Abbruch wieder', () async {
      await service.speak(text: 'Hallo', languageTag: 'de-DE');
      tts.fireStart();
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      tts.fireCancel();
      await pumpEventQueue();

      expect(seen, <SpeechState>[SpeechState.idle]);
    });

    test('mehr als ein Zuhörer ist erlaubt', () async {
      // `broadcast`: ab Schritt 26 hängt die Karte am selben Zustand wie die
      // Fakt-Akte. Ein Einzel-Abonnement-Strom würde beim zweiten werfen.
      final List<SpeechState> ersterZuhoerer = <SpeechState>[];
      final List<SpeechState> zweiterZuhoerer = <SpeechState>[];
      service.stateUpdates().listen(ersterZuhoerer.add);
      service.stateUpdates().listen(zweiterZuhoerer.add);

      tts.fireStart();
      await pumpEventQueue();

      expect(ersterZuhoerer, <SpeechState>[SpeechState.speaking]);
      expect(zweiterZuhoerer, <SpeechState>[SpeechState.speaking]);
    });
  });

  group('wenn keine Stimme kommt (P131b)', () {
    test('ohne die Sprache und ohne Stimme wird nicht gesprochen', () async {
      // Android ohne Sprachausgabe: `setLanguage` antwortet 0, und `speak`
      // käme nie zurück (`FlutterTtsPlugin.kt`, `ismServiceConnectionUsable`).
      tts.languageResult = 0;
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(seen.add);

      await service.speak(text: 'Hallo', languageTag: 'de-DE');
      await pumpEventQueue();

      expect(tts.calls.where((String c) => c.startsWith('speak')), isEmpty);
      expect(seen, <SpeechState>[SpeechState.failed]);
    });

    test('mit einer Stimme zählt die Antwort auf die Sprache nicht', () async {
      tts
        ..languageResult = 0
        ..voices = <Object?>[
          <Object?, Object?>{'name': 'Anna', 'locale': 'de-DE'},
        ];

      await service.speak(text: 'Hallo', languageTag: 'de-DE');

      expect(tts.calls.last, 'speak:Hallo');
    });

    test('beginnt nichts, heißt es nach der Frist gescheitert', () {
      fakeAsync((FakeAsync async) {
        final List<SpeechState> seen = <SpeechState>[];
        service.stateUpdates().listen(seen.add);
        tts.hangOnSpeak = true;
        unawaited(service.speak(text: 'Hallo', languageTag: 'de-DE'));

        async.elapse(
          FlutterTtsSpeechService.startTimeout -
              const Duration(milliseconds: 1),
        );
        expect(seen, isEmpty);

        async.elapse(const Duration(milliseconds: 1));
        expect(seen, <SpeechState>[SpeechState.failed]);
      });
    });

    test('ein langer Vortrag scheitert nicht an der Frist', () {
      fakeAsync((FakeAsync async) {
        unawaited(service.speak(text: 'Hallo', languageTag: 'de-DE'));
        async.flushMicrotasks();
        tts.fireStart();
        final List<SpeechState> seen = <SpeechState>[];
        service.stateUpdates().listen(seen.add);

        async.elapse(const Duration(minutes: 5));

        expect(seen, isEmpty);
      });
    });

    test('beenden wartet nicht auf einen Kanal, der hängt', () {
      fakeAsync((FakeAsync async) {
        tts.hangOnStop = true;
        final List<SpeechState> seen = <SpeechState>[];
        service.stateUpdates().listen(seen.add);

        unawaited(service.stop());
        async.flushMicrotasks();

        expect(seen, <SpeechState>[SpeechState.idle]);
        tts.hangOnStop = false;
      });
    });
  });

  group('schnell hintereinander (P131b)', () {
    test('beenden, bevor es losgeht: der Vortrag kommt nicht mehr', () async {
      final Future<void> speaking = service.speak(
        text: 'Hallo',
        languageTag: 'de-DE',
      );
      await service.stop();
      await speaking;

      expect(tts.calls.where((String c) => c.startsWith('speak')), isEmpty);
    });

    test('zweimal „nächste“: nur der letzte Vortrag kommt', () async {
      await Future.wait(<Future<void>>[
        service.speak(text: 'Erster', languageTag: 'de-DE'),
        service.speak(text: 'Zweiter', languageTag: 'de-DE'),
      ]);

      expect(tts.calls.where((String c) => c.startsWith('speak')), <String>[
        'speak:Zweiter',
      ]);
    });

    test('anhalten, bevor es losgeht, wirkt mit dem ersten Wort', () async {
      // Sofort angehalten merkt sich Android keine Stelle und meldet danach
      // einen Abbruch: die Geschichte wäre weg statt angehalten.
      await service.speak(text: 'Hallo', languageTag: 'de-DE');
      await service.pause();
      expect(tts.calls, isNot(contains('pause')));

      tts.fireStart();
      await pumpEventQueue();

      expect(tts.calls, contains('pause'));
    });
  });

  group('ein Plattformkanal, der scheitert', () {
    test('nimmt den Aufrufer nicht mit', () async {
      // Der Vertrag verspricht, dass nichts wirft. Ohne die Klammer im
      // Adapter bricht jede fehlende Sprachausgabe den Bildschirm ab.
      tts.failEverything = true;

      await expectLater(
        service.speak(text: 'Hallo', languageTag: 'de-DE'),
        completes,
      );
      await expectLater(service.pause(), completes);
      await expectLater(service.stop(), completes);
    });

    test('auch ein Error und nicht nur eine Exception', () async {
      // `MissingPluginException` ist eine `Exception`, ein fehlender Sprecher
      // auf Android kommt als beliebiger `Error` zurück. Deshalb fängt der
      // Adapter `Object` und nicht `Exception`.
      //
      // **Dieser Test war zuerst blind, und eine Mutation hat es gezeigt.**
      // Er setzte `failWith` und **nicht** `failEverything`, und der
      // Doppelgänger wirft nur, wenn das zweite Feld gesetzt ist. Damit warf
      // gar nichts, und `_guard` mit `on Exception` statt `on Object`
      // überlebte die Mutation ungestraft. Muster 5 aus dem
      // Blindheitskatalog: ein Aufbau, der die Bedingung nicht herstellt,
      // prüft die Zusicherung nie.
      tts.failEverything = true;
      tts.failWith = StateError('kaputt');

      await expectLater(
        service.speak(text: 'Hallo', languageTag: 'de-DE'),
        completes,
      );
    });
  });

  group('die Stimme (P39)', () {
    const Map<String, String> anna = <String, String>{
      'name': 'Anna',
      'locale': 'de-DE',
      'quality': 'default',
      'identifier': 'com.apple.voice.default.de-DE.Anna',
    };
    const Map<String, String> helena = <String, String>{
      'name': 'Helena',
      'locale': 'de-DE',
      'quality': 'premium',
      'identifier': 'com.apple.voice.premium.de-DE.Helena',
    };
    const Map<String, String> daniel = <String, String>{
      'name': 'Daniel',
      'locale': 'en-GB',
      'quality': 'enhanced',
      'identifier': 'com.apple.voice.enhanced.en-GB.Daniel',
    };

    test('erst die Sprache, dann die beste Stimme, dann der Text', () async {
      // `setLanguage` setzt auf iOS die Stimme zurück
      // (`SwiftFlutterTtsPlugin.swift:248-255`). Andersherum wäre die
      // gewählte Stimme sofort wieder weg.
      tts.voices = <Object?>[anna, helena, daniel];

      await service.speak(text: 'Hallo', languageTag: 'de-DE');

      expect(tts.calls, <String>[
        'stop',
        'setLanguage:de-DE',
        'setVoice:Helena|de-DE|com.apple.voice.premium.de-DE.Helena',
        'setSpeechRate:0.5',
        'speak:Hallo',
      ]);
    });

    test('die Stimme folgt der Sprache des Textes', () async {
      tts.voices = <Object?>[anna, helena, daniel];

      await service.speak(text: 'Hello', languageTag: 'en-GB');

      expect(
        tts.calls,
        contains('setVoice:Daniel|en-GB|com.apple.voice.enhanced.en-GB.Daniel'),
      );
    });

    test(
      'die gewählte Stimme geht vor, auch wenn eine bessere da ist (P61)',
      () async {
        tts.voices = <Object?>[anna, helena, daniel];

        await service.speak(
          text: 'Hallo',
          languageTag: 'de-DE',
          voiceId: 'com.apple.voice.default.de-DE.Anna',
        );

        expect(
          tts.calls,
          contains('setVoice:Anna|de-DE|com.apple.voice.default.de-DE.Anna'),
        );
      },
    );

    test(
      'eine gewählte Stimme einer anderen Sprache liest nicht (P61)',
      () async {
        tts.voices = <Object?>[anna, helena, daniel];

        await service.speak(
          text: 'Hallo',
          languageTag: 'de-DE',
          voiceId: 'com.apple.voice.enhanced.en-GB.Daniel',
        );

        expect(
          tts.calls,
          contains(
            'setVoice:Helena|de-DE|com.apple.voice.premium.de-DE.Helena',
          ),
        );
      },
    );

    test(
      'eine gewählte Stimme, die es nicht mehr gibt, fällt zurück',
      () async {
        tts.voices = <Object?>[anna, helena];

        await service.speak(
          text: 'Hallo',
          languageTag: 'de-DE',
          voiceId: 'weg',
        );

        expect(
          tts.calls,
          contains(
            'setVoice:Helena|de-DE|com.apple.voice.premium.de-DE.Helena',
          ),
        );
      },
    );

    test('meldet die Stimmen des Geräts für das Profil (P61)', () async {
      tts.voices = <Object?>[anna, daniel];

      final List<SpeechVoice> voices = await service.voices();

      expect(voices.map((SpeechVoice v) => v.name), <String>['Anna', 'Daniel']);
    });

    test('ohne Stimmen meldet es keine', () async {
      expect(await service.voices(), isEmpty);
    });

    test('ohne passende Stimme bleibt es bei der Sprache', () async {
      tts.voices = <Object?>[daniel];

      await service.speak(text: 'Hallo', languageTag: 'de-DE');

      expect(tts.calls.where((String c) => c.startsWith('setVoice')), isEmpty);
      expect(tts.calls, contains('speak:Hallo'));
    });

    test('die Liste wird einmal gelesen, nicht bei jedem Vortrag', () async {
      tts.voices = <Object?>[anna, helena];

      await service.speak(text: 'Eins', languageTag: 'de-DE');
      await service.speak(text: 'Zwei', languageTag: 'de-DE');

      expect(tts.voiceQueries, 1);
    });

    test('eine leere Liste wird nicht gemerkt', () async {
      // Android meldet vor dem Start der Sprachausgabe mitunter nichts.
      tts.voices = <Object?>[];
      await service.speak(text: 'Eins', languageTag: 'de-DE');
      tts.voices = <Object?>[helena];
      tts.calls.clear();

      await service.speak(text: 'Zwei', languageTag: 'de-DE');

      expect(tts.voiceQueries, 2);
      expect(
        tts.calls,
        contains('setVoice:Helena|de-DE|com.apple.voice.premium.de-DE.Helena'),
      );
    });

    test('scheitert die Abfrage, wird trotzdem gesprochen', () async {
      // Ohne eigene Klammer nähme ein Fehlschlag von `getVoices` den ganzen
      // Vortrag mit.
      tts.failVoices = true;

      await service.speak(text: 'Hallo', languageTag: 'de-DE');

      expect(tts.calls, contains('speak:Hallo'));
    });

    test('fortsetzen wählt nicht neu', () async {
      tts.voices = <Object?>[helena];
      await service.speak(text: 'Hallo', languageTag: 'de-DE');
      tts.calls.clear();

      await service.resume();

      expect(tts.calls, <String>['speak:Hallo']);
    });
  });

  group('aufräumen', () {
    test('beendet den Vortrag und schließt den Strom', () async {
      final List<SpeechState> seen = <SpeechState>[];
      service.stateUpdates().listen(
        seen.add,
        onDone: () => seen.add(SpeechState.idle),
      );

      await service.dispose();
      await pumpEventQueue();

      expect(tts.calls, contains('stop'));
      // Nach dem Schließen melden weitere Ereignisse nichts mehr, und zwar
      // ohne zu werfen: `_emit` prüft `isClosed`. Ohne die Prüfung wäre eine
      // verspätete Meldung des Plattformkanals ein „Cannot add new events
      // after calling close".
      expect(tts.fireStart, returnsNormally);
    });
  });
}

/// Ein `FlutterTts`, das nichts sagt und alles mitschreibt.
///
/// Erbt von der echten Klasse, weil [FlutterTtsSpeechService] auf ihr
/// typisiert ist: sie ist weder `final` noch `sealed`, und die fünf benutzten
/// Methoden sind überschreibbar. Der Konstruktor der Basisklasse setzt einen
/// Kanal-Handler; das ist der Grund für das `ensureInitialized` oben.
class _FakeTts extends FlutterTts {
  final List<String> calls = <String>[];

  /// Wenn gesetzt, wirft jeder Aufruf.
  bool failEverything = false;

  /// Womit geworfen wird, wenn [failEverything] gilt.
  Object failWith = Exception('kein Kanal');

  VoidCallback? _start;
  VoidCallback? _completion;
  VoidCallback? _cancel;
  VoidCallback? _pause;
  VoidCallback? _continue;
  ErrorHandler? _error;

  void fireStart() => _start?.call();
  void fireCompletion() => _completion?.call();
  void fireCancel() => _cancel?.call();
  void firePause() => _pause?.call();
  void fireContinue() => _continue?.call();
  void fireError(String message) => _error?.call(message);

  Future<dynamic> _record(String call) async {
    if (failEverything) {
      throw failWith;
    }
    calls.add(call);
    return 1;
  }

  /// Was `setLanguage` antwortet, 0 heißt „gibt es hier nicht“.
  int languageResult = 1;

  /// Wenn gesetzt, kehren diese Aufrufe nie zurück.
  bool hangOnSpeak = false;
  bool hangOnStop = false;

  @override
  Future<dynamic> speak(String text, {bool focus = false}) =>
      hangOnSpeak ? Completer<dynamic>().future : _record('speak:$text');

  @override
  Future<dynamic> pause() => _record('pause');

  @override
  Future<dynamic> stop() =>
      hangOnStop ? Completer<dynamic>().future : _record('stop');

  @override
  Future<dynamic> setLanguage(String language) async {
    await _record('setLanguage:$language');
    return languageResult;
  }

  @override
  Future<dynamic> setSpeechRate(double rate) => _record('setSpeechRate:$rate');

  /// Was `getVoices` meldet. Leer, damit die älteren Tests keine Stimme sehen.
  List<Object?> voices = <Object?>[];

  /// Wenn gesetzt, wirft nur `getVoices`.
  bool failVoices = false;

  /// Wie oft `getVoices` gefragt wurde.
  int voiceQueries = 0;

  @override
  Future<dynamic> get getVoices async {
    voiceQueries++;
    if (failVoices || failEverything) {
      throw failWith;
    }
    return voices;
  }

  @override
  Future<dynamic> setVoice(Map<String, String> voice) => _record(
    'setVoice:${voice['name']}|${voice['locale']}|${voice['identifier']}',
  );

  @override
  void setStartHandler(VoidCallback callback) => _start = callback;

  @override
  void setCompletionHandler(VoidCallback callback) => _completion = callback;

  @override
  void setCancelHandler(VoidCallback callback) => _cancel = callback;

  @override
  void setPauseHandler(VoidCallback callback) => _pause = callback;

  @override
  void setContinueHandler(VoidCallback callback) => _continue = callback;

  @override
  void setErrorHandler(ErrorHandler handler) => _error = handler;
}
