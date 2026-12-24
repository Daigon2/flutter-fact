/// Die Fakt-Kategorien: Kennung, Zeichen, Farben und Name (P48).
///
/// **Die eine Tabelle für Karte, Akte und Reisebuch.** Eine eigene Tabelle je
/// Bildschirm, gesucht über den deutschen Anzeigenamen, ließ denselben Fakt
/// dreimal verschieden heißen (E-81), und ein umbenannter Name in der
/// Datenbank kostete den Ballon seine Farbe (E-112). Gesucht wird deshalb
/// über `public.facts.category_id`.
///
/// Farben stehen als Zahl hier, weil `application` kein Flutter kennt; die
/// Bildschirme machen daraus `Color`. Werte aus
/// `02_Frontend/app/screen-map.jsx:195-208` (`CAT`).
library;

import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';

/// Eine Fakt-Kategorie. Der Name jedes Eintrags ist `app.categories.id`.
///
/// `nat` und `heute` kennt nur die PWA, in der Datenbank gibt es sie heute
/// nicht. Sie bleiben, weil die App ihre Farben und Namen schon hat und die
/// Redaktion sie jederzeit anlegen kann.
enum FactCategory {
  /// Geschichte.
  hist(
    AppSymbols.column,
    colorArgb: 0xFFE8380D,
    darkColorArgb: 0xFFA82508,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFF6B3A3),
  ),

  /// Mythen und Legenden.
  myth(
    AppSymbols.dragon,
    colorArgb: 0xFFA855F7,
    darkColorArgb: 0xFF7C3AC0,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFDEBEFC),
  ),

  /// Fun-Facts.
  fun(
    AppSymbols.laugh,
    colorArgb: 0xFFF5C518,
    darkColorArgb: 0xFFC49A0A,
    symbolArgb: (main: 0xFF6B4600, light: 0xFFFCEFBE),
  ),

  /// Geografie.
  geo(
    AppSymbols.foldedMap,
    colorArgb: 0xFF00C2A8,
    darkColorArgb: 0xFF007A6B,
    symbolArgb: (main: 0xFF00483F, light: 0xFFB8EEE7),
  ),

  /// Architektur.
  arch(
    AppSymbols.gate,
    colorArgb: 0xFF3B82F6,
    darkColorArgb: 0xFF1D4ED8,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFB5D0FC),
  ),

  /// Natur.
  nat(
    AppSymbols.sprout,
    colorArgb: 0xFF22C55E,
    darkColorArgb: 0xFF15803D,
    symbolArgb: (main: 0xFF084A22, light: 0xFFC1EFD2),
  ),

  /// Kulinarik.
  kul(
    AppSymbols.bowl,
    colorArgb: 0xFFF97316,
    darkColorArgb: 0xFFC2410C,
    symbolArgb: (main: 0xFF5E1D00, light: 0xFFFDD8BE),
  ),

  /// Persönlichkeiten.
  pers(
    AppSymbols.bust,
    colorArgb: 0xFFD946EF,
    darkColorArgb: 0xFFA21CAF,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFF1B9F9),
  ),

  /// Kunst und Kultur.
  kult(
    AppSymbols.mask,
    colorArgb: 0xFFF59E0B,
    darkColorArgb: 0xFFB45309,
    symbolArgb: (main: 0xFF5F2B00, light: 0xFFFCE4BB),
  ),

  /// Dunkel und Kriminell.
  dark(
    AppSymbols.fingerprint,
    colorArgb: 0xFF64748B,
    darkColorArgb: 0xFF1E293B,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFC4CAD3),
  ),

  /// Kirche und Glaube. Eine Spur dunkler als `#818CF8` in der PWA, damit das
  /// weiße Zeichen 3 zu 1 erreicht.
  kirche(
    AppSymbols.candle,
    colorArgb: 0xFF7B86F7,
    darkColorArgb: 0xFF4338CA,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFCDD1FC),
  ),

  /// Stadt heute.
  heute(
    AppSymbols.houses,
    colorArgb: 0xFFEC4899,
    darkColorArgb: 0xFFBE185D,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFF8B9D8),
  ),

  /// Eine Kennung, die diese App-Version nicht kennt, oder gar keine.
  ///
  /// Bewusst grau und nicht `hist` wie in der PWA (`screen-map.jsx:260`): rot
  /// mit Säule behauptet „Historisch“, und das stimmt dann nicht. Den Namen
  /// liefert der Server, siehe [unlistedCategoryLabel].
  unknown(
    AppSymbols.signpost,
    colorArgb: 0xFF78716C,
    darkColorArgb: 0xFF44403C,
    symbolArgb: (main: 0xFFFFFFFF, light: 0xFFCCC9C7),
  );

  const FactCategory(
    this.symbol, {
    required this.colorArgb,
    required this.darkColorArgb,
    required this.symbolArgb,
  });

  /// Das Zeichen, überall dasselbe (P140).
  final AppSymbol symbol;

  /// Die Kategoriefarbe.
  final int colorArgb;

  /// Die dunkle Schwester, für harte Schatten.
  final int darkColorArgb;

  /// Die zwei Töne des Zeichens auf [colorArgb]. Der Hauptton ist weiß, auf
  /// hellen Farben dunkel.
  final ({int main, int light}) symbolArgb;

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
