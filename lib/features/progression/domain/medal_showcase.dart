import 'package:fact_app/features/progression/domain/entities/medal_board.dart';

/// Die Vitrine des eigenen Kontos (P62), `ProfShowcase` in
/// `screen-profil.jsx:1073-1160`.
///
/// Die PWA hält sie am Gerät (`Storage.getShowcase`). Der Server hat dafür
/// eine eigene Tabelle (`app.user_medal_showcase`, genau drei Plätze) und
/// zeigt sie in Rangliste und Spielerkarte; hier gilt deshalb er.
final class MedalShowcase {
  /// Erzeugt die Vitrine.
  const MedalShowcase({required this.keys, required this.version});

  /// Eine leere Vitrine vor dem ersten Speichern.
  static const MedalShowcase empty = MedalShowcase(
    keys: <String>[],
    version: 0,
  );

  /// So viele Plätze, `check(position between 1 and 3)` im Schema.
  static const int slots = 3;

  /// Schlüssel der gewählten Medaillen in Platzfolge.
  final List<String> keys;

  /// Stand der Ausrüstung auf dem Server (`player_customizations.version`).
  /// Jede Änderung schickt ihn mit, damit zwei Geräte sich nicht
  /// überschreiben.
  final int version;

  /// Ob alle Plätze belegt sind.
  bool get isFull => keys.length >= slots;

  /// Ob [key] in der Vitrine steht.
  bool contains(String key) => keys.contains(key);

  /// Ob [key] noch dazukommen kann.
  bool canAdd(String key) => !contains(key) && !isFull;

  /// Ob in [other] dieselben Medaillen auf denselben Plätzen stehen. Die
  /// Fassung zählt nicht mit, die geht auch hoch, wenn jemand etwas anzieht.
  bool holdsSameAs(MedalShowcase other) =>
      keys.length == other.keys.length &&
      keys.indexed.every(((int, String) e) => other.keys[e.$1] == e.$2);

  /// Die gewählten Medaillen aus [board], nur verdiente und in Platzfolge.
  /// Wie `chosen` in `ProfShowcase`: was der Server nicht mehr als verdient
  /// führt, fällt heraus.
  List<MedalProgress> shownFrom(MedalBoard board) => <MedalProgress>[
    for (final String key in keys)
      for (final MedalProgress medal in board.medals)
        if (medal.key == key && medal.isEarned) medal,
  ];
}
