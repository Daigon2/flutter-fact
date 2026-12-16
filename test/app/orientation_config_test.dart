import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// E-124: FACT läuft auf dem Telefon nur im Hochformat.
///
/// Die PWA legt das in `manifest.json:9` fest (`"orientation": "portrait"`).
/// In der App stand es nirgends, und am Emulator lag das Reisebuch quer
/// unlesbar hinter der Tab-Leiste (P46).
void main() {
  test('E-124: Android sperrt die Activity auf Hochformat', () {
    final String manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    expect(manifest, contains('android:screenOrientation="portrait"'));
  });

  test('E-124: das iPhone kennt nur Hochformat', () {
    final String plist = File('ios/Runner/Info.plist').readAsStringSync();
    final String iphone = RegExp(
      r'<key>UISupportedInterfaceOrientations</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(plist)!.group(1)!;

    expect(
      RegExp(
        '<string>(.*?)</string>',
      ).allMatches(iphone).map((RegExpMatch m) => m.group(1)),
      <String>['UIInterfaceOrientationPortrait'],
    );
  });
}
