/// Wie Kiosk-Teile aussehen und heißen (P44b), `kiosk.jsx:28-96`.
///
/// Darstellung gehört ins Bundle, nicht in die Datenbank
/// (`docs/rebuild/p44-kiosk.md`, „Für P44b“): Farbe, Verlauf, Symbol und
/// Preisstufe. Die Namen stehen als `kiosk.item.<key>` in
/// `app_strings_supplement.dart`, weil die PWA sie nur im Code führt. Der
/// Server kennt nur Schlüssel, Platz, Preis und Bedingungen.
/// `kiosk_look_test` prüft, dass jedes Teil, das die Migration anlegt, hier
/// einen Eintrag und in beiden Sprachen einen Namen hat.
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was die Karte zu einem Teil zeichnet, `null`, wenn sie das nicht tut: Spur
/// und Funkeln gehören `discovery`, und der Kiosk darf sie nicht sehen (Regel
/// 8). `bootstrap.dart` setzt den Wert. Ohne ihn steht im Kaufblatt das Symbol
/// des Teils.
final kioskEffectPreviewProvider = Provider<Widget? Function(String itemKey)>(
  (ref) =>
      (_) => null,
);

/// Preisstufe, `tier` in `kiosk.jsx`.
enum KioskTier {
  /// „Für den Anfang“.
  entry,

  /// „Beliebt“.
  mid,

  /// „Großes Ziel“.
  goal,
}

/// Aussehen und Name eines Teils.
final class KioskLook {
  /// Erzeugt den Eintrag.
  const KioskLook(
    this.tier, {
    this.color,
    this.from,
    this.to,
    this.glyph,
    this.symbol,
    this.model,
    this.color2,
    this.city,
  });

  /// Preisstufe.
  final KioskTier tier;

  /// Farbe des Teils (`swatch`).
  final Color? color;

  /// Anfang des Verlaufs (Einband, Rahmen).
  final Color? from;

  /// Ende des Verlaufs.
  final Color? to;

  /// Ein Sticker, als Emoji (J189).
  final String? glyph;

  /// Eigenes Zeichen (Spur, Funkeln).
  final AppSymbol? symbol;

  /// Modell der 3D-Figur (`setOutfit` in `tourist-character.js`), P44c.
  /// `null` beim Hemd, das nur eine Farbe ist, und bei allem, was die Figur
  /// nicht trägt.
  final String? model;

  /// Zweite Farbe des Modells (Schal), `kiosk.jsx:56-57`.
  final Color? color2;

  /// Stadt eines Stickers als Bandschlüssel (`libraryCityKeyOfName`, also
  /// `muenchen` für `münchen` aus `kiosk.jsx:67-74`), P44d. Der Server kennt
  /// sie nicht: sie sagt nur, auf welchem Band der Sticker klebt.
  final String? city;
}

/// Der Name eines Teils, `kiosk.item.<key>` in `AppStrings`. Kennt die App
/// ein Teil nicht (neu am Server), gilt der deutsche Name des Servers. Ohne
/// den stünde dort der Schlüssel selbst (E-63).
String kioskItemName(AppStrings strings, String key, {String label = ''}) {
  final String textKey = 'kiosk.item.$key';
  if (strings.hasText(textKey)) {
    return strings.text(textKey);
  }
  return label.isEmpty ? key : label;
}

/// Eine Abteilung des Kiosks, `PROF_KIOSK_CATS`, `screen-profil.jsx:229-235`.
///
/// „Nützliches“ fehlt mit Absicht: das einzige Teil dort sind Fragen an den
/// KI-Guide, und den gibt es erst nach v1 (E3).
final class KioskCategory {
  /// Erzeugt die Abteilung.
  const KioskCategory(this.key, this.titleKey, this.subKey, this.slots);

  /// Kennung.
  final String key;

  /// i18n-Schlüssel des Reiters.
  final String titleKey;

  /// i18n-Schlüssel der Erklärung.
  final String subKey;

  /// Die Plätze in Anzeigereihenfolge.
  final List<String> slots;

  /// Ob die Abteilung die Figur zeigt.
  bool get showsFigure => key == 'avatar';
}

/// Die Abteilungen in Reiterfolge.
const List<KioskCategory> kioskCategories = <KioskCategory>[
  KioskCategory('avatar', 'kiosk.catAvatar', 'kiosk.catAvatarSub', <String>[
    'shirt',
    'head',
    'eyes',
    'back',
    'neck',
    'coat',
  ]),
  KioskCategory('map', 'kiosk.catMap', 'kiosk.catMapSub', <String>[
    'trail',
    'sparkle',
  ]),
  KioskCategory('book', 'kiosk.catBook', 'kiosk.catBookSub', <String>[
    'cover',
    'sticker',
  ]),
  KioskCategory('profile', 'kiosk.catProfile', 'kiosk.catProfileSub', <String>[
    'frame',
    'title',
  ]),
];

/// Plätze ohne Zeile „Standard“, `PROF_KIOSK_NO_STD`: Sticker sammelt man,
/// man zieht keinen an.
/// Der Verlauf des Profilrahmens [key] (P44c), `null` ohne Rahmen oder für
/// ein Teil ohne Verlauf im Bundle.
(Color, Color)? kioskFrameOf(String? key) {
  final KioskLook? look = key == null ? null : kioskLooks[key];
  final Color? from = look?.from;
  final Color? to = look?.to;
  return from == null || to == null || !key!.startsWith('frame_')
      ? null
      : (from, to);
}

/// Der Name des Titels [key] in der App-Sprache (P44c), `null` ohne Titel
/// oder für einen Schlüssel, der kein Titel ist.
String? kioskTitleOf(AppStrings strings, String? key) =>
    key == null || !key.startsWith('title_')
    ? null
    : kioskItemName(strings, key);

/// Die Plätze, die die 3D-Figur trägt (P44c), die der Abteilung „Avatar“.
final Set<String> kioskFigureSlots = kioskCategories
    .firstWhere((KioskCategory c) => c.showsFigure)
    .slots
    .toSet();

const Set<String> kioskSlotsWithoutStandard = <String>{'sticker'};

/// Zeichen eines Platzes, `screen-profil.jsx:575`.
AppSymbol kioskSlotSymbol(String slot) => switch (slot) {
  'shirt' => BookSymbols.shirt,
  'head' => BookSymbols.cap,
  'eyes' => BookSymbols.sunglasses,
  'back' => AppSymbols.backpack,
  'neck' => BookSymbols.scarf,
  'coat' => BookSymbols.coat,
  'trail' => BookSymbols.footprints,
  'sparkle' => BookSymbols.sparkle,
  'cover' => BookSymbols.closedBook,
  'frame' => BookSymbols.portraitFrame,
  'title' => BookSymbols.ribbon,
  _ => AppSymbols.shop,
};

/// Der Eintrag zu [key], `null` für ein Teil, das die App nicht kennt.
KioskLook? kioskLookOf(String key) => kioskLooks[key];

/// Alle Teile aus `kiosk.jsx:30-82` ohne „+5 Fragen zum Ort“ (E3).
const Map<String, KioskLook> kioskLooks = <String, KioskLook>{
  'shirt_navy': KioskLook(KioskTier.entry, color: Color(0xFF23395D)),
  'shirt_forest': KioskLook(KioskTier.entry, color: Color(0xFF2F6B3A)),
  'shirt_sun': KioskLook(KioskTier.entry, color: Color(0xFFF2B705)),
  'shirt_berry': KioskLook(KioskTier.entry, color: Color(0xFF9B2C5A)),
  'shirt_night': KioskLook(KioskTier.mid, color: Color(0xFF1B1B1F)),
  'shirt_gold': KioskLook(KioskTier.goal, color: Color(0xFFC9A227)),
  'head_cap_blue': KioskLook(
    KioskTier.entry,
    color: Color(0xFF2B5FA8),
    model: 'cap',
  ),
  'head_cap_green': KioskLook(
    KioskTier.entry,
    color: Color(0xFF2F8A4C),
    model: 'cap',
  ),
  'head_beanie': KioskLook(
    KioskTier.mid,
    color: Color(0xFF8A3B2E),
    model: 'beanie',
  ),
  'head_sunhat': KioskLook(
    KioskTier.mid,
    color: Color(0xFFE8D7A8),
    model: 'sunhat',
  ),
  'head_tracht': KioskLook(
    KioskTier.mid,
    color: Color(0xFF3D4A2F),
    model: 'tracht',
  ),
  'head_laurel': KioskLook(
    KioskTier.mid,
    color: Color(0xFF7A9A3A),
    model: 'laurel',
  ),
  'head_skipper': KioskLook(
    KioskTier.mid,
    color: Color(0xFF1F2F4A),
    model: 'skipper',
  ),
  'head_tricorn': KioskLook(
    KioskTier.mid,
    color: Color(0xFF2A2320),
    model: 'tricorn',
  ),
  'head_straw': KioskLook(
    KioskTier.mid,
    color: Color(0xFFD9B45A),
    model: 'sunhat',
  ),
  'eyes_sun': KioskLook(
    KioskTier.mid,
    color: Color(0xFF111111),
    model: 'sunglasses',
  ),
  'back_pack': KioskLook(
    KioskTier.mid,
    color: Color(0xFF7A5230),
    model: 'backpack',
  ),
  'neck_scarf_muc': KioskLook(
    KioskTier.mid,
    color: Color(0xFF2E6FC0),
    model: 'scarf',
    color2: Color(0xFFFFFFFF),
  ),
  'neck_scarf_rom': KioskLook(
    KioskTier.mid,
    color: Color(0xFF8E1B1B),
    model: 'scarf',
    color2: Color(0xFFE0A82E),
  ),
  'coat_explorer': KioskLook(
    KioskTier.goal,
    color: Color(0xFF6B4A2B),
    model: 'coat',
  ),
  'sparkle_collect': KioskLook(KioskTier.mid, symbol: BookSymbols.sparkle),
  'trail_dots': KioskLook(
    KioskTier.mid,
    symbol: BookSymbols.footprints,
    color: Color(0xFFE8380D),
  ),
  'trail_gold': KioskLook(
    KioskTier.goal,
    symbol: BookSymbols.trail,
    color: Color(0xFFD4A017),
  ),
  'cover_linen': KioskLook(
    KioskTier.mid,
    from: Color(0xFFD8CBB0),
    to: Color(0xFFA8987A),
  ),
  'cover_ink': KioskLook(
    KioskTier.mid,
    from: Color(0xFF1F2A44),
    to: Color(0xFF0E1424),
  ),
  'cover_leather': KioskLook(
    KioskTier.goal,
    from: Color(0xFF6B3F22),
    to: Color(0xFF3D2312),
  ),
  'cover_gilded': KioskLook(
    KioskTier.goal,
    from: Color(0xFFB8862B),
    to: Color(0xFF6E4D12),
  ),
  'sticker_muc': KioskLook(KioskTier.entry, glyph: '⛪', city: 'muenchen'),
  'sticker_rom': KioskLook(KioskTier.entry, glyph: '🏟️', city: 'rom'),
  'sticker_reg': KioskLook(KioskTier.entry, glyph: '🌉', city: 'regensburg'),
  'sticker_pas': KioskLook(KioskTier.entry, glyph: '⛵', city: 'passau'),
  'sticker_wei': KioskLook(KioskTier.entry, glyph: '🪶', city: 'weimar'),
  'sticker_pir': KioskLook(KioskTier.entry, glyph: '🧂', city: 'piran'),
  'sticker_goe': KioskLook(KioskTier.entry, glyph: '🎓', city: 'goettingen'),
  'sticker_bol': KioskLook(KioskTier.entry, glyph: '🗼', city: 'bologna'),
  'frame_simple': KioskLook(
    KioskTier.mid,
    from: Color(0xFFE8380D),
    to: Color(0xFFF5C518),
  ),
  'frame_ocean': KioskLook(
    KioskTier.mid,
    from: Color(0xFF1F6FB2),
    to: Color(0xFF3CC2C9),
  ),
  'title_flaneur': KioskLook(KioskTier.entry),
  'title_spurnase': KioskLook(KioskTier.mid),
  'title_chronist': KioskLook(KioskTier.mid),
  'title_legende': KioskLook(KioskTier.goal),
};
