/// Die Version der App, wie Profil und Lizenzseite sie zeigen (P83).
///
/// **Eine Konstante und kein Plattformaufruf.** Die Version zur Laufzeit zu
/// lesen bräuchte `package_info_plus`, also ein neues Paket (Eskalation).
/// Flutter reicht `--build-name` nicht als `dart-define` in den Dart-Code
/// weiter, nur in Gradle und Xcode. Deshalb steht sie hier, und
/// `test/app/app_version_test.dart` hält sie an `version:` in `pubspec.yaml`.
///
/// Wer beim Release-Build `--build-name` oder `--build-number` setzt (P82),
/// statt `pubspec.yaml` zu heben, bekommt hier eine falsche Anzeige. Die
/// Version gehört deshalb immer in `pubspec.yaml`.
///
/// Liegt unter `lib/app/` und nicht im Profil: die Version gehört der App,
/// die Route reicht sie herein.
library;

/// Der sichtbare Teil der Version, `1.0.0` aus `version: 1.0.0+1`.
const String appVersionName = '1.0.0';

/// Die Build-Nummer, `1` aus `version: 1.0.0+1`.
const int appBuildNumber = 1;

/// So steht die Version im Profil und auf der Lizenzseite: `1.0.0 (1)`.
const String appVersionLabel = '$appVersionName ($appBuildNumber)';
