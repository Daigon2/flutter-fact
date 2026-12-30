/// Die Schalter für alles, was nach v1 kommt (P124).
///
/// **Beim Bauen, und ab Werk alles aus:**
/// `--dart-define=NEW_FEATURES=then-and-now,comments`, oder `all`. So bleibt
/// jeder Stand auslieferbar, auch wenn eine Funktion halb fertig ist.
///
/// **Ein Feature kennt seinen Schalter nicht** (Regel 27: niemand unter `lib/`
/// sieht `lib/app/`). Die Komposition fragt ihn und gibt dem Feature entweder
/// den Knopf oder den Rückruf, oder eben `null`:
///
/// * Knopf, Karte, Zeile: in `app_routes.dart` oder im Adapter daneben,
///   `ref.watch(newFeaturesProvider).contains(NewFeature.comments)`;
/// * Route: `redirect` mit `mapUnlessOn` aus `new_feature_route.dart`, sonst
///   öffnet eine Adresse von außen die Seite trotzdem;
/// * Server: das echte Repository in `bootstrap.dart` nur bei
///   eingeschaltetem Schalter, sonst bleibt der untätige Standard stehen.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Eine Funktion, die der Prototyp hat und v1 nicht.
enum NewFeature {
  /// Der geführte Spaziergang.
  walkingTour('walking-tour'),

  /// Rally mit Freunden.
  rally('rally'),

  /// Ein Foto zur eigenen Geschichte.
  creatorPhoto('creator-photo'),

  /// Rätsel, die ein Bild zeigen.
  picturePuzzles('picture-puzzles'),

  /// „Damals & Heute“ in der Akte.
  thenAndNow('then-and-now'),

  /// Kommentare unter einer Geschichte.
  comments('comments'),

  /// Der KI-Guide.
  aiGuide('ai-guide'),

  /// Jede Geschichte überall ganz lesen und hören. Eingesammelt wird weiter
  /// nur vor Ort, das prüft der Server.
  readAnywhere('read-anywhere'),

  /// Der Bereich „Spielen“: Reiter, Schnitzeljagd, Rätsel und Rallye (P157,
  /// Version 2). Er klammert [rally] und [picturePuzzles].
  play('play'),

  /// „Entdecken“ als Blatt auf der Karte (E20, E22). Sein Inhalt ist zum Teil
  /// noch Beispielinhalt.
  discover('discover');

  const NewFeature(this.switchName);

  /// Der Name in `NEW_FEATURES`.
  final String switchName;
}

/// Der Wert aus `--dart-define=NEW_FEATURES=…`.
const String newFeatureNames = String.fromEnvironment('NEW_FEATURES');

/// Welche Funktionen eingeschaltet sind.
///
/// Tests schalten mit `newFeaturesProvider.overrideWithValue(…)`.
final Provider<Set<NewFeature>> newFeaturesProvider = Provider<Set<NewFeature>>(
  (ref) => newFeaturesOf(newFeatureNames),
);

/// Ob „Spielen“ an ist.
final Provider<bool> playIsOnProvider = Provider<bool>(
  (ref) => ref.watch(newFeaturesProvider).contains(NewFeature.play),
);

/// Die Frage nach einem Schalter, der unter [NewFeature.play] liegen kann.
extension NewFeatureSet on Set<NewFeature> {
  /// Rallye und Bildrätsel zählen nur zusammen mit [NewFeature.play].
  bool isOn(NewFeature feature) =>
      contains(feature) &&
      (contains(NewFeature.play) ||
          (feature != NewFeature.rally &&
              feature != NewFeature.picturePuzzles));
}

/// Liest [names], getrennt durch Kommas; `all` schaltet alles ein.
///
/// Ein Tippfehler bricht im Debug-Build und in Tests ab ([rejectUnknown]). In
/// der fertigen App zählt er nur nicht: die Funktion bleibt aus, die App
/// startet.
Set<NewFeature> newFeaturesOf(String names, {bool rejectUnknown = kDebugMode}) {
  final Map<String, NewFeature> known = <String, NewFeature>{
    for (final NewFeature feature in NewFeature.values)
      feature.switchName: feature,
  };
  final Set<NewFeature> on = <NewFeature>{};
  for (final String part in names.split(',')) {
    final String name = part.trim();
    if (name == 'all') {
      on.addAll(NewFeature.values);
    } else if (known[name] case final NewFeature feature) {
      on.add(feature);
    } else if (name.isNotEmpty && rejectUnknown) {
      throw ArgumentError(
        'NEW_FEATURES kennt „$name“ nicht. Möglich sind: '
        'all, ${known.keys.join(', ')}.',
      );
    }
  }
  return Set<NewFeature>.unmodifiable(on);
}
