import 'dart:io';

import 'package:fact_app/app/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Version, die die App im Profil und auf der Lizenzseite zeigt (P83).
///
/// Ohne `package_info_plus` (kein neues Paket) steht sie als Konstante im
/// Code. Dieser Test hält sie an `pubspec.yaml` fest, damit sie beim Heben der
/// Version nicht stehen bleibt.
void main() {
  test('stimmt mit version: in pubspec.yaml überein', () {
    final RegExpMatch? match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());

    expect(match, isNotNull, reason: 'pubspec.yaml ohne version: x.y.z+n');
    expect(appVersionName, match!.group(1));
    expect(appBuildNumber, int.parse(match.group(2)!));
  });

  test('zeigt Name und Build-Nummer, wie Stores sie nennen', () {
    expect(appVersionLabel, '$appVersionName ($appBuildNumber)');
  });
}
