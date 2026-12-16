import 'package:fact_app/features/facts/application/fact_category.dart';

/// Die sieben Themen, nach denen der Assistent filtern kann, `CHAL_GENRES` in
/// `02_Frontend/app/screen-challenge.jsx:1518-1536`.
///
/// **Gesucht wird über `category_id`, nicht über das deutsche Wort (P51,
/// E-131).** Die Quelle verglich mit `facts.genre`; im neuen Schema steht dort
/// nichts, die Auswahl hatte also keine Wirkung. „Wissenschaft“ fehlt, weil
/// keine Kategorie dazu passt (D15).
///
/// Die Zuordnung folgt den Unterzeilen der Quelle (`tour.genre.*.sub`):
/// „Vergangenheit, dunkle Stunden“ nimmt `dark` mit, „Skurriles, Fun-Facts,
/// Essen“ nimmt `kul` mit. `kirche` hat dort keinen Platz und steht bei
/// Architektur, sonst wären diese Fakten über kein Thema erreichbar. `nat`
/// gibt es in der Datenbank noch nicht, deshalb trägt `geo` heute allein.
///
/// Die Beschriftung kommt aus `tour.genre.*`, weil der Tour-Planer dieselben
/// Themen mit Schlüssel führt (`screen-map.jsx:770-777`).
enum ChallengeGenre {
  /// Geschichte.
  history(
    emoji: '📜',
    labelKey: 'tour.genre.history.label',
    categories: <FactCategory>{FactCategory.hist, FactCategory.dark},
  ),

  /// Persönlichkeit.
  people(
    emoji: '👤',
    labelKey: 'tour.genre.people.label',
    categories: <FactCategory>{FactCategory.pers},
  ),

  /// Architektur.
  architecture(
    emoji: '🏛',
    labelKey: 'tour.genre.arch.label',
    categories: <FactCategory>{FactCategory.arch, FactCategory.kirche},
  ),

  /// Mythos.
  myth(
    emoji: '🐉',
    labelKey: 'tour.genre.myth.label',
    categories: <FactCategory>{FactCategory.myth},
  ),

  /// Kurioses.
  curious(
    emoji: '🎯',
    labelKey: 'tour.genre.curious.label',
    categories: <FactCategory>{FactCategory.fun, FactCategory.kul},
  ),

  /// Natur.
  nature(
    emoji: '🌳',
    labelKey: 'tour.genre.nature.label',
    categories: <FactCategory>{FactCategory.nat, FactCategory.geo},
  ),

  /// Kunst und Kultur.
  arts(
    emoji: '🎨',
    labelKey: 'tour.genre.arts.label',
    categories: <FactCategory>{FactCategory.kult},
  );

  const ChallengeGenre({
    required this.emoji,
    required this.labelKey,
    required this.categories,
  });

  /// Das Sinnbild auf der Kachel.
  final String emoji;

  /// Der i18n-Schlüssel der Beschriftung.
  final String labelKey;

  /// Die Kategorien, die unter dieses Thema fallen.
  final Set<FactCategory> categories;
}
