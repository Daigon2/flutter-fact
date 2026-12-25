import 'dart:io';

import 'package:fact_app/features/identity/data/password_reset_link.dart';
import 'package:flutter_test/flutter_test.dart';

/// P81 (J71): eine einzige App-Kennung, `com.factguide.app`, auf Android und
/// iOS, und dasselbe Schema für den Rücksprung aus der Passwort-Mail (P74, D5).
///
/// Die Kennung lässt sich nach dem ersten Upload in einen Store nicht mehr
/// ändern. Vorher gab es drei: Android `de.factapp.fact_app`, iOS
/// `de.factapp.factApp`, Deep Link `de.factapp.fact`. Diese Tests lesen die
/// nativen Dateien, weil kein Dart-Code sie sieht.
void main() {
  const String appId = 'com.factguide.app';

  String read(String path) => File(path).readAsStringSync();

  group('Android', () {
    final String gradle = read('android/app/build.gradle.kts');

    test('applicationId und namespace sind die Kennung', () {
      expect(gradle, contains('applicationId = "$appId"'));
      expect(gradle, contains('namespace = "$appId"'));
    });

    test('der Release-Bau verkleinert den Code (P148)', () {
      final String release = gradle.split('buildTypes {').last;
      expect(release, contains('isMinifyEnabled = true'));
      expect(release, contains('isShrinkResources = true'));
    });

    test('MainActivity liegt im Paket der Kennung', () {
      final File activity = File(
        'android/app/src/main/kotlin/com/factguide/app/MainActivity.kt',
      );
      expect(activity.existsSync(), isTrue);
      expect(activity.readAsLinesSync().first, 'package $appId');
      expect(
        Directory('android/app/src/main/kotlin/de').existsSync(),
        isFalse,
        reason: 'die alte MainActivity darf nicht liegen bleiben',
      );
    });

    test('der Link aus der Mail öffnet die App', () {
      final String manifest = read('android/app/src/main/AndroidManifest.xml');
      final RegExp filter = RegExp(
        r'<intent-filter>((?:(?!</intent-filter>).)*?'
        r'android:scheme="com\.factguide\.app".*?)</intent-filter>',
        dotAll: true,
      );
      final String? body = filter.firstMatch(manifest)?.group(1);

      expect(body, isNotNull);
      expect(body, contains('android.intent.action.VIEW'));
      expect(body, contains('android.intent.category.DEFAULT'));
      expect(body, contains('android.intent.category.BROWSABLE'));
      expect(body, contains('android:host="passwort-neu"'));
    });

    test('nur supabase_flutter liest den Link, nicht der Router', () {
      final String manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(
        manifest,
        matches(
          RegExp(
            r'android:name="flutter_deeplinking_enabled"\s*'
            r'android:value="false"',
          ),
        ),
      );
    });
  });

  group('iOS', () {
    test('Runner und RunnerTests tragen die Kennung', () {
      final List<String> ids = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);')
          .allMatches(read('ios/Runner.xcodeproj/project.pbxproj'))
          .map((RegExpMatch m) => m.group(1)!)
          .toList();

      expect(ids, isNotEmpty);
      expect(ids.toSet(), <String>{appId, '$appId.RunnerTests'});
    });

    test('das Schema ist angemeldet und der Router liest nicht mit', () {
      final String plist = read('ios/Runner/Info.plist');
      final String? types = RegExp(
        r'<key>CFBundleURLTypes</key>\s*<array>(.*?)</array>\s*<key>',
        dotAll: true,
      ).firstMatch(plist)?.group(1);

      expect(types, isNotNull);
      expect(types, contains('<string>$appId</string>'));
      expect(
        plist,
        matches(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>')),
      );
    });
  });

  test('der Rücksprung der App passt zur Kennung', () {
    final Uri redirect = Uri.parse(passwordResetRedirectUrl);
    expect(redirect.scheme, appId);
    expect(redirect.host, 'passwort-neu');
    expect(passwordResetRedirectUrl, '$appId://passwort-neu');
  });

  test('keine alte Kennung mehr in den nativen Projekten', () {
    final List<String> leftovers = <String>[
      for (final String root in <String>['android', 'ios'])
        for (final FileSystemEntity entity in Directory(
          root,
        ).listSync(recursive: true))
          if (entity is File &&
              !entity.path.contains('${Platform.pathSeparator}build') &&
              !entity.path.contains('.gradle') &&
              !entity.path.contains('Pods') &&
              _isText(entity.path) &&
              entity.readAsStringSync().contains('de.factapp'))
            entity.path,
    ];
    expect(leftovers, isEmpty);
  });

  test('lokales Supabase erlaubt den Rücksprung', () {
    final String config = read('supabase/config.toml');
    final String? urls = RegExp(
      r'^additional_redirect_urls = \[(.*?)\]',
      multiLine: true,
    ).firstMatch(config)?.group(1);

    expect(urls, contains('"$passwordResetRedirectUrl"'));
  });
}

bool _isText(String path) => const <String>[
  '.kts',
  '.kt',
  '.xml',
  '.plist',
  '.pbxproj',
  '.swift',
  '.properties',
  '.xcscheme',
  '.java',
  '.h',
  '.m',
].any(path.endsWith);
