import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/services/speech/speech_providers.dart';
import 'package:fact_app/services/speech/speech_service.dart';
import 'package:fact_app/services/speech/voice.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_speech.dart';

/// Die Naht zwischen „welche Geschichte" und „was tut die Sprachausgabe".
void main() {
  late FakeSpeech speech;
  late ProviderContainer container;

  setUp(() {
    speech = FakeSpeech();
    container = ProviderContainer(
      overrides: [speechServiceProvider.overrideWithValue(speech)],
    );
    addTearDown(container.dispose);
  });
  tearDown(() => speech.close());

  FactSpeechNotifier notifier() => container.read(factSpeechProvider.notifier);
  FactSpeechStatus status() => container.read(factSpeechProvider);

  Future<void> deviceSays(SpeechState state) async {
    speech.emit(state);
    await pumpEventQueue();
  }

  Future<void> announce() => container
      .read(voiceProvider.notifier)
      .speak(
        owner: VoiceOwner.announcement,
        text: 'Ansage',
        languageTag: 'de-DE',
      );

  Fact story(
    int id,
    String title, {
    String? body,
    String? rest,
    FactText? en,
  }) => Fact(
    id: FactId(id),
    content: FactText(title: title, body: body, bodyExtra: rest),
    translations: <String, FactText>{'en': ?en},
  );

  final Fact first = story(7, 'Erster');
  final Fact second = story(3, 'Zweiter');
  final Fact third = story(5, 'Dritter');
  final List<Fact> book = <Fact>[first, second, third];

  group('speechLanguageTagFor', () {
    // `lang === 'en' ? 'en-GB' : 'de-DE'`, `audio-player.jsx:18` seit
    // `58c6f05`, vorher `en-US`.
    test('Englisch wird en-GB', () {
      expect(speechLanguageTagFor('en'), 'en-GB');
    });

    test('Deutsch wird de-DE', () {
      expect(speechLanguageTagFor('de'), 'de-DE');
    });

    test('alles andere fällt auf Deutsch zurück', () {
      // Wie in der Quelle, und wie `AppLanguage.fallback`. Eine
      // Sprachausgabe, die für eine unbekannte Sprache schweigt, wäre
      // schlechter als eine, die deutsch vorliest.
      expect(speechLanguageTagFor('fr'), 'de-DE');
      expect(speechLanguageTagFor(''), 'de-DE');
    });
  });

  test('am Anfang ist nichts zu bedienen', () {
    expect(status().factId, isNull);
    expect(status().state, SpeechState.idle);
    expect(status().isOpen, isFalse);
  });

  group('vorlesen', () {
    test('setzt Fakt und Titel und schickt den Text an den Dienst', () async {
      await notifier().read(
        story(7, 'Die Glyptothek', body: 'Text.[1]', rest: 'Mehr davon.'),
        whole: true,
      );

      expect(speech.spoken, <String>[
        'Die Glyptothek. Text.. Mehr davon.|de-DE',
      ]);
      expect(status().factId, const FactId(7));
      expect(status().title, 'Die Glyptothek');
      expect(status().isOpen, isTrue);
    });

    test('aus der Ferne nur den Anfang, mit dem Hinweis (G15)', () async {
      await notifier().read(
        story(7, 'Titel', body: 'Anfang', rest: 'Der Rest ist länger. ' * 10),
        whole: false,
      );

      expect(speech.spoken, <String>[
        'Titel. Anfang. Den Rest hörst du vor Ort.|de-DE',
      ]);
    });

    test('ohne Übersetzung bleiben Titel und Stimme deutsch (P39)', () async {
      await container.read(appLanguageProvider.notifier).select(AppLanguage.en);

      await notifier().read(story(7, 'Titel', body: 'Text'), whole: true);

      expect(speech.spoken, <String>['Titel. Text|de-DE']);
      expect(status().title, 'Titel');
    });

    test('der Fakt steht schon, bevor der Dienst antwortet', () async {
      // Die Meldung `speaking` kommt aus dem Plattformkanal und damit später.
      // Wäre der Fakt erst danach gesetzt, zeigte der Knopf für einen
      // Wimpernschlag den falschen.
      speech.blockSpeak = true;

      unawaited(notifier().read(first, whole: true));

      expect(status().isSpeaking(first.id), isTrue);
    });

    test('eine zweite Geschichte ersetzt die erste', () async {
      await notifier().read(first, whole: true);
      await notifier().read(second, whole: true);

      expect(status().factId, second.id);
      expect(status().isSpeaking(first.id), isFalse);
    });
  });

  group('der Zustand folgt dem Dienst', () {
    test('angehalten bleibt der Fakt stehen', () async {
      await notifier().read(first, whole: true);

      await deviceSays(SpeechState.paused);

      expect(status().isPaused(first.id), isTrue);
      expect(status().isPaused(second.id), isFalse);
    });

    test(
      'nach dem Ende ist nichts mehr zu bedienen, der Fakt bleibt',
      () async {
        // **Absichtlich.** Nach dem Ende soll bei diesem Fakt wieder
        // „Abspielen" stehen und nicht bei einem anderen.
        await notifier().read(first, whole: true);

        await deviceSays(SpeechState.finished);

        expect(status().factId, first.id);
        expect(status().isOpen, isFalse);
      },
    );

    test('ohne Stimme bleibt die Meldung stehen (P131b)', () async {
      await notifier().read(first, whole: true);

      await deviceSays(SpeechState.failed);

      expect(status().state, SpeechState.failed);
      expect(status().isOpen, isTrue);
    });

    test('dieselbe Meldung zweimal weckt niemanden', () async {
      // Der Grund für die Wertgleichheit an `FactSpeechStatus`. Android
      // schickt beim Anhalten erst `onStop` und dann seine Pause-Meldung.
      await notifier().read(first, whole: true);
      int calls = 0;
      container.listen<FactSpeechStatus>(factSpeechProvider, (_, _) => calls++);

      await deviceSays(SpeechState.speaking);
      await deviceSays(SpeechState.speaking);

      expect(calls, 0);
    });
  });

  group('anhalten, fortsetzen, beenden', () {
    test('gehen an den Dienst', () async {
      await notifier().read(first, whole: true);
      await notifier().pause();
      await deviceSays(SpeechState.paused);
      await notifier().resume();
      await notifier().stop();

      expect(speech.commands, <String>['pause', 'resume', 'stop']);
    });

    test('ohne Geschichte tun sie nichts', () async {
      await notifier().pause();
      await notifier().resume();
      await notifier().again();
      await notifier().next();
      await notifier().stop();

      expect(speech.commands, isEmpty);
      expect(speech.spoken, isEmpty);
    });

    test('beenden vergisst den Fakt', () async {
      await notifier().read(first, whole: true);

      await notifier().stop();

      expect(status(), const FactSpeechStatus());
    });
  });

  group('Reisebuch: noch einmal und nächste (P131b)', () {
    test('nur aus dem Buch gibt es eine nächste', () async {
      await notifier().read(first, whole: true);
      expect(status().inBook, isFalse);
      expect(status().hasNext, isFalse);

      await notifier().read(first, whole: true, book: book);
      expect(status().inBook, isTrue);
      expect(status().hasNext, isTrue);
    });

    test('nächste liest in der Reihenfolge des Buchs', () async {
      await notifier().read(first, whole: true, book: book);
      await notifier().next();
      expect(status().factId, second.id);
      expect(status().hasNext, isTrue);

      await notifier().next();
      expect(status().factId, third.id);
      expect(status().hasNext, isFalse);
    });

    test('nach der letzten Geschichte der Stadt kommt keine', () async {
      await notifier().read(third, whole: true, book: book);

      await notifier().next();

      expect(speech.spoken, hasLength(1));
      expect(status().factId, third.id);
    });

    test('am Ende bleibt der Mini-Player stehen und kann weiter', () async {
      await notifier().read(first, whole: true, book: book);
      await deviceSays(SpeechState.finished);
      expect(status().isOpen, isTrue);

      await notifier().next();

      expect(status().isSpeaking(second.id), isTrue);
    });

    test('noch einmal beginnt dieselbe von vorn und behält das Buch', () async {
      await notifier().read(second, whole: true, book: book);

      await notifier().again();

      expect(speech.spoken, <String>['Zweiter|de-DE', 'Zweiter|de-DE']);
      expect(status().hasNext, isTrue);
    });

    test('eine archivierte Geschichte bricht die Reihe nicht ab', () async {
      // Das Buch lädt neu, sobald ein Fakt archiviert wird. Die Reihe ist
      // eine Kopie und damit noch vollständig.
      final List<Fact> live = <Fact>[first, second, third];
      await notifier().read(first, whole: true, book: List<Fact>.of(live));
      live.remove(first);

      await notifier().next();

      expect(status().factId, second.id);
    });

    test('nach einem Sprachwechsel kommt die nächste in der neuen', () async {
      final Fact translated = story(
        3,
        'Zweiter',
        body: 'Text',
        en: const FactText(title: 'Second', body: 'Text'),
      );
      await notifier().read(
        first,
        whole: true,
        book: <Fact>[first, translated],
      );
      await container.read(appLanguageProvider.notifier).select(AppLanguage.en);
      expect(speech.spoken, hasLength(1), reason: 'die laufende läuft weiter');

      await notifier().next();

      expect(speech.spoken.last, 'Second. Text|en-GB');
    });
  });

  group('stopUnless, wenn eine andere Geschichte aufgeht (P131b)', () {
    test('dieselbe läuft weiter', () async {
      await notifier().read(first, whole: true);

      await notifier().stopUnless(first.id);

      expect(speech.commands, isEmpty);
    });

    test('eine andere endet, auch angehalten', () async {
      await notifier().read(first, whole: true);
      await deviceSays(SpeechState.paused);

      await notifier().stopUnless(second.id);

      expect(speech.commands, <String>['stop']);
      expect(status().isOpen, isFalse);
    });

    test('ohne laufende Geschichte passiert nichts', () async {
      await notifier().stopUnless(first.id);
      await notifier().read(first, whole: true);
      await deviceSays(SpeechState.finished);
      await notifier().stopUnless(second.id);

      expect(speech.commands, isEmpty);
    });
  });

  group('eine Stimme, nicht zwei (P131b)', () {
    test('wer Hilfe verlangt, beendet die laufende Geschichte', () async {
      // Vorher gehörte der Zustand der Ansage dem Fakt: „Pause“ stand an der
      // Geschichte, während die Hilfe sprach.
      await notifier().read(first, whole: true);

      await announce();

      expect(status().isOpen, isFalse);
    });

    test('eine angehaltene bleibt stehen und beginnt danach neu', () async {
      // Das Gerät merkt sich nur eine Stelle, und die gehört jetzt der
      // Ansage. „Weiter“ läse sonst die Ansage ein zweites Mal vor.
      await notifier().read(first, whole: true);
      await deviceSays(SpeechState.paused);
      await announce();
      await deviceSays(SpeechState.speaking);
      await deviceSays(SpeechState.finished);
      expect(status().isPaused(first.id), isTrue);

      await notifier().resume();

      expect(speech.commands, isEmpty);
      expect(speech.spoken.last, 'Erster|de-DE');
      expect(status().isSpeaking(first.id), isTrue);
    });

    test('das ✕ an einer angehaltenen lässt die Ansage ausreden', () async {
      await notifier().read(first, whole: true);
      await deviceSays(SpeechState.paused);
      await announce();

      await notifier().stop();

      expect(speech.commands, isEmpty);
      expect(status().isOpen, isFalse);
    });

    test('Meldungen einer Ansage gehören keinem Fakt', () async {
      await announce();
      await deviceSays(SpeechState.speaking);

      expect(status(), const FactSpeechStatus());
    });

    test('macht die App still, ist auch die Geschichte weg', () async {
      await notifier().read(first, whole: true);

      await container.read(voiceProvider.notifier).stop();

      expect(status(), const FactSpeechStatus());
    });
  });

  test('toString nennt Fakt und Zustand', () {
    expect(
      const FactSpeechStatus(
        factId: FactId(7),
        state: SpeechState.speaking,
      ).toString(),
      'FactSpeechStatus(FactId(7), speaking)',
    );
  });
}
