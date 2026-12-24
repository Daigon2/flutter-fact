import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/theme/big_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// P82: die statische Konfiguration der Release-Builds.
///
/// iOS lässt sich unter Windows nicht bauen, und die Android-Signatur hängt an
/// einer Datei, die nie ins Repository darf. Diese Tests lesen deshalb die
/// nativen Dateien direkt. Ablauf und Herleitung: `docs/store/release-builds.md`.
void main() {
  String read(String path) => File(path).readAsStringSync();

  group('Android-Signatur', () {
    test('Schlüssel und key.properties stehen in .gitignore', () {
      final Set<String> lines = read(
        '.gitignore',
      ).split('\n').map((String l) => l.trim()).toSet();

      expect(
        lines,
        containsAll(<String>['key.properties', '*.jks', '*.keystore']),
      );
    });

    test('die Vorlage enthält nur Platzhalter', () {
      final File example = File('android/key.properties.example');
      expect(example.existsSync(), isTrue);

      final Map<String, String> values = <String, String>{
        for (final String line in example.readAsLinesSync())
          if (line.trim().isNotEmpty && !line.trimLeft().startsWith('#'))
            line.substring(0, line.indexOf('=')).trim(): line
                .substring(line.indexOf('=') + 1)
                .trim(),
      };

      expect(values.keys.toSet(), <String>{
        'storeFile',
        'storePassword',
        'keyAlias',
        'keyPassword',
      });
      expect(values['storePassword'], 'CHANGE_ME');
      expect(values['keyPassword'], 'CHANGE_ME');
      expect(values['storeFile'], contains('CHANGE_ME'));
    });

    test('Release liest key.properties, das AAB bricht ohne sie ab', () {
      final String gradle = read('android/app/build.gradle.kts');

      expect(gradle, contains('rootProject.file("key.properties")'));
      expect(gradle, contains('create("release")'));
      expect(gradle, contains('signingConfigs.getByName("release")'));
      expect(gradle, contains('Release bundle refused'));
      expect(
        gradle,
        isNot(contains('TODO: Add your own signing config')),
        reason: 'die Vorlage signierte Release stillschweigend mit Debug',
      );
    });
  });

  group('Android, Sicherung des Handys (P121, E-692)', () {
    test('Q8: für Fotos braucht die App auf Android kein Recht (P127)', () {
      final String manifest = read('android/app/src/main/AndroidManifest.xml');
      final Set<String> rights = <String>{
        for (final RegExpMatch match in RegExp(
          'uses-permission android:name="android.permission.([A-Z_]+)"',
        ).allMatches(manifest))
          match.group(1)!,
      };
      // Stünde `CAMERA` hier, verlangte `image_picker` eine Erlaubnis. Ohne den
      // Eintrag öffnet es einfach die Kamera-App.
      expect(rights, <String>{
        'INTERNET',
        'ACCESS_FINE_LOCATION',
        'ACCESS_COARSE_LOCATION',
      });
    });

    test('die App lässt sich nicht sichern', () {
      final String manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android:allowBackup="false"'));
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
    });

    test('auch die Übertragung auf ein neues Handy nimmt nichts mit', () {
      final String rules = read(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      );
      for (final String way in <String>['cloud-backup', 'device-transfer']) {
        final String part = rules.substring(
          rules.indexOf('<$way>'),
          rules.indexOf('</$way>'),
        );
        expect(part, isNot(contains('<include')));
        for (final String domain in <String>[
          'root',
          'file',
          'database',
          'sharedpref',
          'external',
        ]) {
          expect(part, contains('<exclude domain="$domain" path="." />'));
        }
      }
    });
  });

  // P143: Handys hochkant, Tablets dürfen sich drehen. Die Ausnahme aus P121
  // (E-682) hielt Android 16 davon ab und darf nicht zurückkommen.
  test('Android: nur Handys sind auf Hochkant gesperrt', () {
    final String manifest = read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android:screenOrientation="portrait"'));
    expect(manifest, isNot(contains('RESTRICTED_RESIZABILITY')));
    // Sonst baute Android die App beim Drehen neu auf, und alles wäre weg.
    for (final String change in <String>[
      'orientation',
      'screenSize',
      'smallestScreenSize',
      'screenLayout',
    ]) {
      expect(
        manifest,
        matches(RegExp('android:configChanges="[^"]*\\b$change\\b')),
      );
    }

    final String activity = read(
      'android/app/src/main/kotlin/com/factguide/app/MainActivity.kt',
    );
    expect(
      activity,
      contains('smallestScreenWidthDp >= ${bigScreenFrom.toInt()}'),
    );
    expect(activity, contains('SCREEN_ORIENTATION_PORTRAIT'));
  });

  group('Android-Manifest, Absturzberichte (P88)', () {
    final String manifest = read('android/app/src/main/AndroidManifest.xml');

    test('schaltet ab, was das Dart-SDK nicht abschalten kann', () {
      for (final String key in <String>[
        // Native Abstürze gingen ungefiltert und mit Installationskennung raus.
        'io.sentry.ndk.enable',
        'io.sentry.breadcrumbs.network-events',
        'io.sentry.additional-context',
      ]) {
        expect(
          manifest,
          matches(
            RegExp(
              'android:name="${RegExp.escape(key)}"\\s+android:value="false"',
            ),
          ),
          reason: key,
        );
      }
    });

    test('ohne DSN läuft auch kein Teil von Sentry beim App-Start', () {
      expect(
        manifest,
        matches(
          RegExp(
            r'android:name="io\.sentry\.android\.core\.SentryPerformanceProvider"'
            r'[^>]*tools:node="remove"',
          ),
        ),
      );
    });

    test('nennt keine DSN, das Repository ist öffentlich', () {
      expect(manifest, isNot(contains('io.sentry.dsn')));
      expect(manifest, isNot(contains('ingest.')));
    });
  });

  group('iOS Info.plist', () {
    final String plist = read('ios/Runner/Info.plist');

    test('keine meldepflichtige Verschlüsselung', () {
      expect(
        plist,
        matches(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')),
      );
    });

    test('nur Standort während der Nutzung, kein Tracking', () {
      expect(plist, contains('NSLocationWhenInUseUsageDescription'));
      expect(plist, isNot(contains('NSLocationAlways')));
      expect(plist, isNot(contains('NSUserTrackingUsageDescription')));
    });

    test('ein Bild lässt sich sichern (P131f)', () {
      // „Bild sichern“ im Teilen-Menü beendet die App, wenn der Satz fehlt.
      const String key = 'NSPhotoLibraryAddUsageDescription';
      expect(plist, contains('<key>$key</key>'));
      for (final String lang in <String>['de', 'en']) {
        expect(
          read('ios/Runner/$lang.lproj/InfoPlist.strings'),
          contains('"$key" = "'),
          reason: lang,
        );
      }
    });

    test('eigene Fotos: Kamera und Auswahl, sonst nichts (P127)', () {
      for (final String key in <String>[
        'NSCameraUsageDescription',
        // Die App fragt das nie. Apple verlangt den Satz, weil `image_picker`
        // die Schnittstelle enthält.
        'NSPhotoLibraryUsageDescription',
      ]) {
        String? german;
        for (final String lang in <String>['de', 'en']) {
          final String? text = RegExp(
            '"$key" = "([^"]+)";',
          ).firstMatch(read('ios/Runner/$lang.lproj/InfoPlist.strings'))?[1];
          expect(text, isNotNull, reason: '$lang $key');
          if (lang == 'de') {
            german = text;
          } else {
            expect(text, isNot(german));
            expect(plist, contains('<key>$key</key>'));
            expect(plist, contains('<string>$text</string>'));
          }
        }
      }
      // Fotos haben keinen Ton.
      expect(plist, isNot(contains('NSMicrophoneUsageDescription')));
    });

    test('der Fotoordner kommt nicht in die iCloud-Sicherung (P127)', () {
      final String swift = read('ios/Runner/AppDelegate.swift');
      expect(swift, contains('fact/photo_backup'));
      expect(swift, contains('isExcludedFromBackup = true'));
      expect(
        read('lib/services/photos/device_photo_files.dart'),
        contains("'fact/photo_backup'"),
      );
    });

    test('Deutsch und Englisch sind als Sprachen angemeldet', () {
      final String locs = RegExp(
        r'<key>CFBundleLocalizations</key>\s*<array>(.*?)</array>',
        dotAll: true,
      ).firstMatch(plist)!.group(1)!;
      expect(locs, contains('<string>de</string>'));
      expect(locs, contains('<string>en</string>'));
    });
  });

  group('Standort-Text', () {
    String stringsValue(String lang) {
      final String strings = read('ios/Runner/$lang.lproj/InfoPlist.strings');
      final RegExpMatch? m = RegExp(
        r'"NSLocationWhenInUseUsageDescription"\s*=\s*"((?:[^"\\]|\\.)*)";',
      ).firstMatch(strings);
      expect(m, isNotNull, reason: '$lang.lproj nennt den Standort-Text');
      return m!.group(1)!;
    }

    test('Deutsch ist derselbe Satz wie in der App (P83, J173)', () {
      expect(
        stringsValue('de'),
        supplementTextsFor(AppLanguage.de)['map.locPrime.short'],
      );
    });

    test('Englisch ist derselbe Satz wie in der App', () {
      final String? inApp = supplementTextsFor(
        AppLanguage.en,
      )['map.locPrime.short'];
      expect(stringsValue('en'), inApp);
      expect(
        read('ios/Runner/Info.plist'),
        contains('<string>$inApp</string>'),
        reason: 'der Grundwert in Info.plist ist der englische Satz',
      );
    });

    test('kein Text verspricht „nicht gespeichert“ (E-238)', () {
      expect(stringsValue('de'), isNot(contains('nicht gespeichert')));
      expect(stringsValue('en'), isNot(contains('not stored')));
      expect(stringsValue('en'), isNot(contains('not saved')));
    });
  });

  group('Datenschutz-Manifest', () {
    final Object? manifest = _parsePlist(
      read('ios/Runner/PrivacyInfo.xcprivacy'),
    );

    test('lässt sich lesen und erklärt kein Tracking', () {
      expect(manifest, isA<Map<String, Object?>>());
      final Map<String, Object?> root = manifest! as Map<String, Object?>;

      expect(root['NSPrivacyTracking'], isFalse);
      expect(root['NSPrivacyTrackingDomains'], isEmpty);
    });

    test('gesammelte Daten: nur App-Funktion, nichts davon für Tracking', () {
      final List<Object?> collected =
          (manifest! as Map<String, Object?>)['NSPrivacyCollectedDataTypes']!
              as List<Object?>;
      final Map<String, Map<String, Object?>> byType =
          <String, Map<String, Object?>>{
            for (final Object? e in collected)
              (e! as Map<String, Object?>)['NSPrivacyCollectedDataType']!
                      as String:
                  e as Map<String, Object?>,
          };

      expect(byType.keys.toSet(), <String>{
        'NSPrivacyCollectedDataTypePreciseLocation',
        'NSPrivacyCollectedDataTypeEmailAddress',
        'NSPrivacyCollectedDataTypeUserID',
        'NSPrivacyCollectedDataTypeOtherUserContent',
        'NSPrivacyCollectedDataTypeGameplayContent',
        // P85 (E-257): gelesen, übersprungen oder beantwortet bei der
        // Geschichte des Tages, Handlungsprotokoll.
        'NSPrivacyCollectedDataTypeProductInteraction',
        // P85 (E-257): freiwilliger Heimatort, Zeitzone des Geräts.
        'NSPrivacyCollectedDataTypeOtherDataTypes',
        // P88: Absturzberichte, ohne Konto und ohne Gerätekennung.
        'NSPrivacyCollectedDataTypeCrashData',
      });
      for (final MapEntry<String, Map<String, Object?>> entry
          in byType.entries) {
        final Map<String, Object?> e = entry.value;
        expect(e['NSPrivacyCollectedDataTypeTracking'], isFalse);
        expect(
          e['NSPrivacyCollectedDataTypeLinked'],
          entry.key != 'NSPrivacyCollectedDataTypeCrashData',
          reason: entry.key,
        );
        expect(e['NSPrivacyCollectedDataTypePurposes'], <String>[
          'NSPrivacyCollectedDataTypePurposeAppFunctionality',
        ]);
      }
    });

    test('Required-Reason-APIs mit den Gründen aus release-builds.md', () {
      final List<Object?> apis =
          (manifest! as Map<String, Object?>)['NSPrivacyAccessedAPITypes']!
              as List<Object?>;
      final Map<String, Object?> reasons = <String, Object?>{
        for (final Object? e in apis)
          (e! as Map<String, Object?>)['NSPrivacyAccessedAPIType']! as String:
              (e as Map<String, Object?>)['NSPrivacyAccessedAPITypeReasons'],
      };

      expect(reasons, <String, Object?>{
        'NSPrivacyAccessedAPICategoryUserDefaults': <String>['CA92.1'],
        'NSPrivacyAccessedAPICategoryFileTimestamp': <String>['C617.1'],
      });
    });
  });

  group('Xcode-Projekt', () {
    final String project = read('ios/Runner.xcodeproj/project.pbxproj');

    test('nur iPhone', () {
      final List<String> families = RegExp(r'TARGETED_DEVICE_FAMILY = ([^;]+);')
          .allMatches(project)
          .map((RegExpMatch m) => m.group(1)!.replaceAll('"', ''))
          .toList();

      expect(families, isNotEmpty);
      expect(families.toSet(), <String>{'1'});
    });

    test('mindestens iOS 15, das verlangt sentry_flutter (P88)', () {
      expect(
        RegExp(
          r'IPHONEOS_DEPLOYMENT_TARGET = ([^;]+);',
        ).allMatches(project).map((RegExpMatch m) => m.group(1)).toSet(),
        <String>{'15.0'},
      );
    });

    test('knownRegions enthält de', () {
      final String regions = RegExp(
        r'knownRegions = \((.*?)\);',
        dotAll: true,
      ).firstMatch(project)!.group(1)!;
      expect(regions, contains('de,'));
      expect(regions, contains('en,'));
    });

    test('Manifest und InfoPlist.strings sind Ressourcen des Runner', () {
      final String runnerResources = RegExp(
        r'97C146EC1CF9000F007C117D /\* Resources \*/ = \{.*?files = \((.*?)\);',
        dotAll: true,
      ).firstMatch(project)!.group(1)!;

      expect(runnerResources, contains('PrivacyInfo.xcprivacy in Resources'));
      expect(runnerResources, contains('InfoPlist.strings in Resources'));
      expect(project, contains('path = de.lproj/InfoPlist.strings;'));
      expect(project, contains('path = en.lproj/InfoPlist.strings;'));
      expect(project, contains('path = PrivacyInfo.xcprivacy;'));
    });
  });
}

/// Ein kleiner Leser für XML-Property-Lists: `dict`, `array`, `string`,
/// `true`, `false`, `integer`. Mehr braucht das Manifest nicht, und `xml` ist
/// keine direkte Abhängigkeit.
Object? _parsePlist(String source) {
  final String body = source
      .replaceAll(RegExp(r'<\?xml.*?\?>'), '')
      .replaceAll(RegExp('<!DOCTYPE.*?>', dotAll: true), '')
      .replaceAll(RegExp('<!--.*?-->', dotAll: true), '');
  final List<String> tokens = RegExp(
    r'<[^>]+>|[^<]+',
  ).allMatches(body).map((RegExpMatch m) => m.group(0)!).toList();
  int i = 0;

  void skipBlank() {
    while (i < tokens.length && tokens[i].trim().isEmpty) {
      i++;
    }
  }

  String textUntil(String close) {
    final StringBuffer out = StringBuffer();
    while (tokens[i] != close) {
      out.write(tokens[i++]);
    }
    i++;
    return out.toString();
  }

  Object? value() {
    skipBlank();
    final String tag = tokens[i++];
    switch (tag) {
      case '<true/>':
        return true;
      case '<false/>':
        return false;
      case '<array/>':
        return <Object?>[];
      case '<dict/>':
        return <String, Object?>{};
      case '<string>':
        return textUntil('</string>');
      case '<integer>':
        return int.parse(textUntil('</integer>').trim());
      case '<array>':
        final List<Object?> list = <Object?>[];
        skipBlank();
        while (tokens[i] != '</array>') {
          list.add(value());
          skipBlank();
        }
        i++;
        return list;
      case '<dict>':
        final Map<String, Object?> map = <String, Object?>{};
        skipBlank();
        while (tokens[i] != '</dict>') {
          if (tokens[i++] != '<key>') {
            throw FormatException('expected <key>', tokens[i - 1]);
          }
          final String key = textUntil('</key>');
          map[key] = value();
          skipBlank();
        }
        i++;
        return map;
      default:
        throw FormatException('unexpected token', tag);
    }
  }

  skipBlank();
  if (tokens[i++] != '<plist version="1.0">') {
    throw const FormatException('no <plist> root');
  }
  final Object? root = value();
  skipBlank();
  if (tokens[i] != '</plist>') {
    throw const FormatException('trailing content after root');
  }
  return root;
}
