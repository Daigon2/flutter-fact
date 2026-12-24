import 'package:fact_app/services/speech/speech_voice.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Wahl der Gerätestimme (P39), `selectVoice` in
/// `02_Frontend/app/audio-player.jsx:85-112`, umgebaut auf die Felder, die
/// `flutter_tts` meldet. Rangfolge und Abweichungen in
/// `docs/rebuild/p39-audio.md`, Abschnitt 3.
void main() {
  /// Eine Stimme in der Form, in der Android sie meldet
  /// (`FlutterTtsPlugin.kt:618-627`).
  SpeechVoice android(
    String name,
    String locale, {
    String quality = 'normal',
    bool network = false,
    String features = '',
  }) => SpeechVoice.fromPlatform(<Object?, Object?>{
    'name': name,
    'locale': locale,
    'quality': quality,
    'latency': 'normal',
    'network_required': network ? '1' : '0',
    'features': features,
  })!;

  /// Eine Stimme in der Form, in der iOS sie meldet
  /// (`SwiftFlutterTtsPlugin.swift:337-350`).
  SpeechVoice ios(
    String name,
    String locale, {
    String quality = 'default',
    String? identifier,
  }) => SpeechVoice.fromPlatform(<Object?, Object?>{
    'name': name,
    'locale': locale,
    'quality': quality,
    'gender': 'female',
    'identifier': identifier ?? 'com.apple.voice.$quality.$locale.$name',
  })!;

  group('SpeechVoice.fromPlatform', () {
    test('liest die Android-Felder', () {
      final SpeechVoice voice = android(
        'de-de-x-deb-network',
        'de-DE',
        quality: 'very high',
        network: true,
        features: 'networkTimeoutMs\tnetworkRetriesCount',
      );

      expect(voice.name, 'de-de-x-deb-network');
      expect(voice.locale, 'de-DE');
      expect(voice.quality, 'very high');
      expect(voice.requiresNetwork, isTrue);
      expect(voice.isInstalled, isTrue);
      expect(voice.identifier, isNull);
    });

    test('eine Stimme ohne geladene Daten gilt als nicht installiert', () {
      // `TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED` ist `notInstalled`.
      expect(
        android(
          'de-de-x-nfh-local',
          'de-DE',
          features: 'notInstalled',
        ).isInstalled,
        isFalse,
      );
    });

    test('liest die iOS-Felder samt Kennung', () {
      final SpeechVoice voice = ios(
        'Anna',
        'de-DE',
        quality: 'premium',
        identifier: 'com.apple.voice.premium.de-DE.Anna',
      );

      expect(voice.identifier, 'com.apple.voice.premium.de-DE.Anna');
      expect(voice.quality, 'premium');
      expect(voice.requiresNetwork, isFalse);
    });

    test('ohne Name oder Sprache ist es keine Stimme', () {
      expect(
        SpeechVoice.fromPlatform(<Object?, Object?>{'locale': 'de-DE'}),
        isNull,
      );
      expect(
        SpeechVoice.fromPlatform(<Object?, Object?>{'name': 'Anna'}),
        isNull,
      );
      expect(
        SpeechVoice.fromPlatform(<Object?, Object?>{
          'name': ' ',
          'locale': 'de-DE',
        }),
        isNull,
      );
      expect(SpeechVoice.fromPlatform('Anna'), isNull);
      expect(SpeechVoice.fromPlatform(null), isNull);
    });

    test('voicesFromPlatform überspringt Unbrauchbares', () {
      expect(
        speechVoicesFromPlatform(<Object?>[
          <Object?, Object?>{'name': 'Anna', 'locale': 'de-DE'},
          'Müll',
          <Object?, Object?>{'name': 'Ohne Sprache'},
        ]).map((SpeechVoice voice) => voice.name),
        <String>['Anna'],
      );
      expect(speechVoicesFromPlatform(null), isEmpty);
      expect(speechVoicesFromPlatform('keine Liste'), isEmpty);
    });

    test('zurück an das Paket gehen Name, Sprache und, wenn da, Kennung', () {
      // Android sucht über Name und Sprache (`FlutterTtsPlugin.kt:514-525`),
      // iOS zuerst über die Kennung (`SwiftFlutterTtsPlugin.swift:359-370`).
      expect(
        android('de-de-x-deb-local', 'de-DE').toPlatform(),
        <String, String>{'name': 'de-de-x-deb-local', 'locale': 'de-DE'},
      );
      expect(
        ios(
          'Anna',
          'de-DE',
          identifier: 'com.apple.voice.compact.de-DE.Anna',
        ).toPlatform(),
        <String, String>{
          'name': 'Anna',
          'locale': 'de-DE',
          'identifier': 'com.apple.voice.compact.de-DE.Anna',
        },
      );
    });
  });

  group('bestSpeechVoice, die Sprache', () {
    test('nur Stimmen der Sprache des Textes kommen in Frage', () {
      final SpeechVoice german = android('de-de-x-deb-local', 'de-DE');
      final SpeechVoice english = android(
        'en-gb-x-gba-local',
        'en-GB',
        quality: 'very high',
      );

      expect(bestSpeechVoice(<SpeechVoice>[english, german], 'de-DE'), german);
      expect(bestSpeechVoice(<SpeechVoice>[german, english], 'en-GB'), english);
    });

    test('ohne passende Stimme ist es keine, und das Gerät wählt', () {
      // `if (!cands.length) return null;`, `ap:98`. Dann entscheidet
      // `setLanguage` und das Gerät nimmt seine Standardstimme.
      expect(
        bestSpeechVoice(<SpeechVoice>[
          android('en-gb-x-gba-local', 'en-GB'),
        ], 'de-DE'),
        isNull,
      );
      expect(bestSpeechVoice(const <SpeechVoice>[], 'de-DE'), isNull);
    });

    test('verglichen wird das erste Teilkennzeichen, ohne Groß und Klein', () {
      final SpeechVoice swiss = android('de_CH', 'de_ch');

      expect(bestSpeechVoice(<SpeechVoice>[swiss], 'de-DE'), swiss);
    });

    test('„de“ ist nicht „del“ oder „dee“', () {
      // `startsWith('de')` der Quelle hätte beides genommen.
      expect(
        bestSpeechVoice(<SpeechVoice>[ios('X', 'dee-XX')], 'de-DE'),
        isNull,
      );
    });
  });

  group('bestSpeechVoice, ausgeschlossen', () {
    test('eine nicht installierte Stimme, auch wenn sie die beste wäre', () {
      final SpeechVoice installed = android('de-de-x-deb-local', 'de-DE');
      final SpeechVoice missing = android(
        'de-de-x-nfh-local',
        'de-DE',
        quality: 'very high',
        features: 'embeddedTts\tnotInstalled',
      );

      expect(
        bestSpeechVoice(<SpeechVoice>[missing, installed], 'de-DE'),
        installed,
      );
      expect(bestSpeechVoice(<SpeechVoice>[missing], 'de-DE'), isNull);
    });

    test('die Spaßstimmen der Quelle', () {
      // `ap:108`, dort mit −80 abgewertet. Hier ganz draußen: ohne Treffer
      // nimmt das Gerät seine Standardstimme, und die ist nie „Bubbles“.
      for (final String name in <String>[
        'Bad News',
        'Bells',
        'Boing',
        'Bubbles',
        'Cellos',
        'Zarvox',
        'Trinoids',
        'Albert',
        'Jester',
        'Organ',
        'Superstar',
        'Whisper',
        'Novelty',
      ]) {
        expect(
          bestSpeechVoice(<SpeechVoice>[
            ios(name, 'en-GB', identifier: 'com.apple.speech.synthesis.$name'),
          ], 'en-GB'),
          isNull,
          reason: name,
        );
      }
    });
  });

  group('bestSpeechVoice, die Rangfolge', () {
    test('Premium vor Enhanced vor Standard (iOS)', () {
      final SpeechVoice standard = ios('Anna', 'de-DE');
      final SpeechVoice enhanced = ios('Petra', 'de-DE', quality: 'enhanced');
      final SpeechVoice premium = ios('Helena', 'de-DE', quality: 'premium');

      expect(
        bestSpeechVoice(<SpeechVoice>[standard, enhanced, premium], 'de-DE'),
        premium,
      );
      expect(
        bestSpeechVoice(<SpeechVoice>[standard, enhanced], 'de-DE'),
        enhanced,
      );
    });

    test('very high vor high vor normal vor low vor very low (Android)', () {
      final List<SpeechVoice> ranked = <SpeechVoice>[
        android('a', 'de-DE', quality: 'very high'),
        android('b', 'de-DE', quality: 'high'),
        android('c', 'de-DE'),
        android('d', 'de-DE', quality: 'low'),
        android('e', 'de-DE', quality: 'very low'),
      ];
      for (int i = 0; i < ranked.length; i++) {
        expect(
          bestSpeechVoice(ranked.sublist(i).reversed, 'de-DE'),
          ranked[i],
          reason: 'Stufe ${ranked[i].quality}',
        );
      }
    });

    test('eine unbekannte Qualität zählt wie normal, nicht wie schlecht', () {
      final SpeechVoice unknown = android('u', 'de-DE', quality: 'unknown');
      final SpeechVoice low = android('l', 'de-DE', quality: 'low');
      final SpeechVoice normal = android('n', 'de-DE');

      expect(bestSpeechVoice(<SpeechVoice>[low, unknown], 'de-DE'), unknown);
      // Gleichstand mit normal: die erste der Liste.
      expect(bestSpeechVoice(<SpeechVoice>[normal, unknown], 'de-DE'), normal);
      expect(bestSpeechVoice(<SpeechVoice>[unknown, normal], 'de-DE'), unknown);
    });

    test('roboterhaft verliert auch gegen schlechtere Qualität', () {
      // `compact|espeak` mit −80 in `ap:108`, mehr als jeder Bonus.
      final SpeechVoice espeak = android(
        'espeak-de',
        'de-DE',
        quality: 'very high',
      );
      final SpeechVoice eloquence = ios(
        'Grandpa',
        'de-DE',
        quality: 'enhanced',
        identifier: 'com.apple.eloquence.de-DE.Grandpa',
      );
      final SpeechVoice plain = android('de-de-x-deb-local', 'de-DE');

      expect(
        bestSpeechVoice(<SpeechVoice>[espeak, eloquence, plain], 'de-DE'),
        plain,
      );
      // Nur Roboter da: dann der beste Roboter, und nicht gar keine.
      expect(
        bestSpeechVoice(<SpeechVoice>[espeak, eloquence], 'de-DE'),
        espeak,
      );
    });

    test('die iOS-Kompaktstimme zählt als roboterhaft', () {
      final SpeechVoice compact = ios(
        'Anna',
        'de-DE',
        identifier: 'com.apple.voice.compact.de-DE.Anna',
      );
      final SpeechVoice other = ios(
        'Markus',
        'de-DE',
        identifier: 'com.apple.ttsbundle.Markus-compact',
      );
      final SpeechVoice plain = ios(
        'Yannick',
        'de-DE',
        identifier: 'com.apple.ttsbundle.Yannick',
      );

      expect(
        bestSpeechVoice(<SpeechVoice>[compact, other, plain], 'de-DE'),
        plain,
      );
    });

    test('bei gleicher Qualität entscheidet der Namenshinweis der Quelle', () {
      // `natural|neural|premium|enhanced|erweitert|siri`, `google`, `online`
      // (`ap:103-105`).
      final SpeechVoice plain = ios('Anna', 'de-DE');
      for (final String hinted in <String>[
        'Microsoft Katja Online (Natural)',
        'Neural Hedda',
        'Siri Stimme 2',
        'Google Deutsch',
        'Anna (Erweitert)',
      ]) {
        final SpeechVoice voice = ios(hinted, 'de-DE');
        expect(
          bestSpeechVoice(<SpeechVoice>[plain, voice], 'de-DE'),
          voice,
          reason: hinted,
        );
      }
    });

    test('die Qualität des Geräts schlägt den Namenshinweis', () {
      // Ohne Hinweiswort im Namen oder in der Kennung der besseren Stimme,
      // sonst stünden beide auf der Hinweisstufe gleich, und der Test
      // prüfte die Reihenfolge der Stufen nicht (Mutationsprobe P39).
      final SpeechVoice named = ios('Siri Stimme 1', 'de-DE');
      final SpeechVoice premium = ios(
        'Helena',
        'de-DE',
        quality: 'premium',
        identifier: 'com.apple.voice.de-DE.Helena',
      );
      final SpeechVoice googleOnline = android(
        'Google Deutsch Online',
        'de-DE',
      );
      final SpeechVoice veryHigh = android(
        'de-de-x-deb-local',
        'de-DE',
        quality: 'very high',
      );

      expect(bestSpeechVoice(<SpeechVoice>[named, premium], 'de-DE'), premium);
      expect(
        bestSpeechVoice(<SpeechVoice>[googleOnline, veryHigh], 'de-DE'),
        veryHigh,
      );
    });

    test('bei gleicher Qualität gewinnt die genaue Region', () {
      // `+10` für `de-DE` bzw. `en-GB`, `ap:107`.
      final SpeechVoice austrian = android('de-at-x-a', 'de-AT');
      final SpeechVoice german = android('de-de-x-b', 'de-DE');
      final SpeechVoice american = android('en-us-x-c', 'en-US');
      final SpeechVoice british = android('en-gb-x-d', 'en_GB');

      expect(bestSpeechVoice(<SpeechVoice>[austrian, german], 'de-DE'), german);
      expect(
        bestSpeechVoice(<SpeechVoice>[american, british], 'en-GB'),
        british,
      );
    });

    test('die Qualität schlägt die Region', () {
      final SpeechVoice american = android(
        'en-us-x-c',
        'en-US',
        quality: 'very high',
      );
      final SpeechVoice british = android('en-gb-x-d', 'en-GB');

      expect(
        bestSpeechVoice(<SpeechVoice>[british, american], 'en-GB'),
        american,
      );
    });

    test('bei sonst gleicher Stimme das Gerät vor dem Netz', () {
      // Abweichung: die Quelle gibt `+5` für Netzstimmen (`ap:106`). Die App
      // läuft auf der Straße, und eine Netzstimme schweigt im Funkloch.
      final SpeechVoice network = android(
        'de-de-x-deb-network',
        'de-DE',
        network: true,
      );
      final SpeechVoice local = android('de-de-x-deb-local', 'de-DE');

      expect(bestSpeechVoice(<SpeechVoice>[network, local], 'de-DE'), local);
    });

    test('die Region schlägt den Ort der Stimme', () {
      final SpeechVoice networkExact = android(
        'de-de-x-deb-network',
        'de-DE',
        network: true,
      );
      final SpeechVoice localAustrian = android('de-at-x-a-local', 'de-AT');

      expect(
        bestSpeechVoice(<SpeechVoice>[localAustrian, networkExact], 'de-DE'),
        networkExact,
      );
    });

    test('Gleichstand: die erste der gemeldeten Liste', () {
      // `sort` ist stabil, die Quelle nimmt also die erste (`ap:111`).
      final SpeechVoice first = android('de-de-x-aaa-local', 'de-DE');
      final SpeechVoice second = android('de-de-x-bbb-local', 'de-DE');
      final SpeechVoice third = android('de-de-x-ccc-local', 'de-DE');

      expect(
        bestSpeechVoice(<SpeechVoice>[first, second, third], 'de-DE'),
        first,
      );
      expect(
        bestSpeechVoice(<SpeechVoice>[third, second, first], 'de-DE'),
        third,
      );
    });

    test('Gleichstand gilt erst, wenn alle Stufen gleich sind', () {
      final SpeechVoice first = android(
        'de-de-x-aaa-network',
        'de-DE',
        network: true,
      );
      final SpeechVoice better = android('de-de-x-bbb-local', 'de-DE');

      expect(bestSpeechVoice(<SpeechVoice>[first, better], 'de-DE'), better);
    });
  });

  group('wie eine Stimme in der Auswahl heißt (P121, E-558)', () {
    SpeechVoice voice(String name, String locale, {bool network = false}) =>
        SpeechVoice(name: name, locale: locale, requiresNetwork: network);

    test('technische Namen von Android werden Nummern, dieselbe Stimme behält '
        'ihre, und das Netz steht dabei', () {
      final List<NamedSpeechVoice> named = namedSpeechVoices(<SpeechVoice>[
        voice('en-gb-x-gbb-network', 'en-GB', network: true),
        voice('en-us-x-iob-local', 'en-US'),
        voice('en-gb-x-gba-network', 'en-GB', network: true),
        voice('en-gb-x-gbb-local', 'en-GB'),
      ]);
      expect(
        named.map((NamedSpeechVoice v) => (v.voice.name, v.name, v.number)),
        <(String, String?, int?)>[
          ('en-gb-x-gba-network', null, 1),
          ('en-gb-x-gbb-local', null, 2),
          ('en-gb-x-gbb-network', null, 2),
          ('en-us-x-iob-local', null, 3),
        ],
      );
      expect(named.first.region, 'GB');
      expect(named.last.region, 'US');
    });

    test('die Reihenfolge des Geräts ändert keine Nummer', () {
      final List<SpeechVoice> voices = <SpeechVoice>[
        voice('de-de-x-nfh-local', 'de-DE'),
        voice('de-de-x-deb-local', 'de-DE'),
        voice('de-DE-language', 'de-DE'),
      ];
      List<(String, int?)> of(List<SpeechVoice> list) => <(String, int?)>[
        for (final NamedSpeechVoice v in namedSpeechVoices(list))
          (v.voice.name, v.number),
      ];
      expect(of(voices), of(voices.reversed.toList()));
    });

    test('ein richtiger Name bleibt, wie er ist', () {
      final List<NamedSpeechVoice> named = namedSpeechVoices(<SpeechVoice>[
        voice('Daniel', 'en-GB'),
        voice('Anna (Erweitert)', 'de-DE'),
      ]);
      expect(named.map((NamedSpeechVoice v) => v.name), <String>[
        'Daniel',
        'Anna (Erweitert)',
      ]);
    });
  });
}
