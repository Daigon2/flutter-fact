import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Was die App außer Dart-Paketen mitbringt, mit seinem Lizenztext (P95).
///
/// Flutter sammelt nur die Lizenzen der Pakete. Die Schriften stehen unter der
/// SIL Open Font License und three.js unter MIT; beide verlangen, dass ihr Text
/// mit ausgeliefert wird.
const Map<String, String> bundledLicenseAssets = <String, String>{
  'DM Sans': 'assets/fonts/OFL-DMSans.txt',
  'JetBrains Mono': 'assets/fonts/OFL-JetBrainsMono.txt',
  'Nunito': 'assets/fonts/OFL-Nunito.txt',
  'three.js': 'assets/avatar/LICENSE-three.js.txt',
};

/// Meldet [bundledLicenseAssets] bei der Lizenzseite an. Gelesen werden die
/// Texte erst, wenn jemand sie öffnet.
void registerBundledLicenses() => LicenseRegistry.addLicense(bundledLicenses);

/// Die Einträge für die Lizenzseite.
Stream<LicenseEntry> bundledLicenses() async* {
  for (final MapEntry<String, String> entry in bundledLicenseAssets.entries) {
    final String text = await rootBundle.loadString(entry.value);
    yield LicenseEntryWithLineBreaks(<String>[entry.key], _licenseOnly(text));
  }
}

/// Die Datei zu three.js trägt um den Lizenztext herum Notizen für
/// Entwickler. Auf die Lizenzseite gehört nur die Lizenz.
String _licenseOnly(String text) {
  final String unix = text.replaceAll('\r\n', '\n');
  final int start = unix.indexOf('The MIT License\n');
  if (start < 0) return unix;
  final int end = unix.indexOf('\n---\n', start);
  return unix.substring(start, end < 0 ? null : end).trim();
}
