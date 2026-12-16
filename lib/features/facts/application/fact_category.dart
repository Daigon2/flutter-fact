/// Die Fakt-Kategorien: Kennung, Zeichen, Farben und Name (P48).
///
/// **Die eine Tabelle für Karte, Akte und Reisebuch.** Bis P48 hatte jeder der
/// drei Bildschirme eine eigene, und alle drei suchten über den deutschen
/// Anzeigenamen. Derselbe Fakt hieß dadurch dreimal verschieden (E-81), und
/// ein umbenannter Name in der Datenbank kostete den Ballon seine Farbe
/// (E-112). Gesucht wird jetzt über `public.facts.category_id`.
///
/// Farben stehen als Zahl hier, weil `application` kein Flutter kennt; die
/// Bildschirme machen daraus `Color`. Werte aus
/// `02_Frontend/app/screen-map.jsx:195-208` (`CAT`).
library;

import 'package:fact_app/features/facts/domain/entities/fact.dart';

/// Eine Fakt-Kategorie. Der Name jedes Eintrags ist `app.categories.id`.
///
/// `nat` und `heute` kennt nur die PWA, in der Datenbank gibt es sie heute
/// nicht. Sie bleiben, weil die App ihre Farben und Namen schon hat und die
/// Redaktion sie jederzeit anlegen kann.
enum FactCategory {
  /// Geschichte.
  hist('🏛', 0xFFE8380D, 0xFFA82508),

  /// Mythen und Legenden.
  myth('⚡', 0xFFA855F7, 0xFF7C3AC0),

  /// Fun-Facts.
  fun('😄', 0xFFF5C518, 0xFFC49A0A),

  /// Geografie.
  geo('🗺', 0xFF00C2A8, 0xFF007A6B),

  /// Architektur.
  arch('🗼', 0xFF3B82F6, 0xFF1D4ED8),

  /// Natur.
  nat('🌿', 0xFF22C55E, 0xFF15803D),

  /// Kulinarik.
  kul('🍺', 0xFFF97316, 0xFFC2410C),

  /// Persönlichkeiten.
  pers('👤', 0xFFD946EF, 0xFFA21CAF),

  /// Kunst und Kultur.
  kult('🎭', 0xFFF59E0B, 0xFFB45309),

  /// Dunkel und Kriminell.
  dark('☠️', 0xFF64748B, 0xFF1E293B),

  /// Kirche und Glaube.
  kirche('⛪', 0xFF818CF8, 0xFF4338CA),

  /// Stadt heute.
  heute('📸', 0xFFEC4899, 0xFFBE185D),

  /// Eine Kennung, die diese App-Version nicht kennt, oder gar keine.
  ///
  /// Bewusst grau und nicht `hist` wie in der PWA (`screen-map.jsx:260`): rot
  /// mit Tempel behauptet „Historisch“, und das stimmt dann nicht. Den Namen
  /// liefert der Server, siehe [unlistedCategoryLabel].
  unknown('📍', 0xFF78716C, 0xFF44403C);

  const FactCategory(this.emoji, this.colorArgb, this.darkColorArgb);

  /// Das Zeichen auf Ballon und Pille.
  final String emoji;

  /// Die Kategoriefarbe.
  final int colorArgb;

  /// Die dunkle Schwester, für harte Schatten.
  final int darkColorArgb;

  /// Die Kennung der Datenbank.
  String get id => name;

  /// Der i18n-Schlüssel des Namens.
  String get nameKey => 'cat.$name';

  /// Die Kategorie zu [id], sonst [unknown]. Der Vergleich ist genau.
  static FactCategory ofId(String? id) {
    for (final FactCategory category in values) {
      if (category.name == id) {
        return category;
      }
    }
    return unknown;
  }
}

/// Der Kategoriename vom Server, wenn die App die Kategorie nicht kennt.
///
/// `null` für jede bekannte Kategorie (dann gilt [FactCategory.nameKey]) und
/// wenn der Server keinen Text mitschickt.
///
/// **Auf Englisch ist das heute der deutsche Name**: `public.facts` liefert
/// `kategorie` nur deutsch, und `_i18n` enthält keine (E-129). Steht sie dort
/// einmal, greift sie ohne Änderung hier.
String? unlistedCategoryLabel(
  Fact fact, {
  required String languageCode,
  required String fallbackLanguageCode,
}) {
  if (FactCategory.ofId(fact.categoryId) != FactCategory.unknown) {
    return null;
  }
  final String? label = fact
      .contentFor(languageCode, fallbackLanguageCode: fallbackLanguageCode)
      .category
      ?.trim();
  return label == null || label.isEmpty ? null : label;
}
