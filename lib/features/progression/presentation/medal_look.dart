import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:flutter/painting.dart';

/// Farben, Symbole und Texte der Medaillen, `medals.jsx` und
/// `screen-profil.jsx:847-878`.
abstract final class MedalLook {
  /// Die sieben Medaillen, die diese App kennt. Alles andere zeigt den Titel
  /// aus der Datenbank und ein neutrales Symbol.
  static const Map<String, String> glyphs = <String, String>{
    'collector': '📖',
    'globetrotter': '🧳',
    'riddler': '🧩',
    'walker': '👟',
    'teamplayer': '🤝',
    'earlybird': '🌅',
    'nightowl': '🦉',
  };

  /// Symbol einer Medaille, die diese App nicht kennt.
  static const String unknownGlyph = '🏅';

  /// Grau ohne Stufe, `profMedalTierColor`.
  static const Color none = Color(0xFF9A9A9A);

  /// Stufenfarbe, `FACT_MEDAL_TIERS[].color`.
  static Color color(MedalTier? tier) => switch (tier) {
    null => none,
    MedalTier.bronze => const Color(0xFFB5733C),
    MedalTier.silver => const Color(0xFF8E9AA6),
    MedalTier.gold => const Color(0xFFD4A017),
    MedalTier.platinum => const Color(0xFF5FB7C9),
  };

  /// Helle Stufenfarbe für den Verlauf, `FACT_MEDAL_TIERS[].light`.
  static Color light(MedalTier? tier) => switch (tier) {
    null => const Color(0xFFD9D9D9),
    MedalTier.bronze => const Color(0xFFE7B98C),
    MedalTier.silver => const Color(0xFFD6DEE5),
    MedalTier.gold => const Color(0xFFF6DD84),
    MedalTier.platinum => const Color(0xFFC8F0F6),
  };

  /// Ob die App die Medaille kennt.
  static bool isKnown(MedalProgress medal) => glyphs.containsKey(medal.key);

  /// Symbol der Medaille.
  static String glyph(MedalProgress medal) => glyphOf(medal.key);

  /// Symbol zum Schlüssel [key], auch für die Vitrine anderer (P62).
  static String glyphOf(String key) => glyphs[key] ?? unknownGlyph;

  /// Name in der App-Sprache, sonst der Titel aus der Datenbank.
  static String name(AppStrings strings, MedalProgress medal) =>
      nameOf(strings, medal.key, medal.title);

  /// Name zum Schlüssel [key], sonst [title] aus der Datenbank. Die PWA
  /// zeigt in der Rangliste den Titel der Datenbank, also immer Deutsch; hier
  /// gilt die App-Sprache.
  static String nameOf(AppStrings strings, String key, String title) =>
      glyphs.containsKey(key) ? strings.text('medal.name.$key') : title;

  /// Name eines Stadtkenners, `medal.cityExpert`.
  static String cityExpert(AppStrings strings, String city) =>
      strings.text('medal.cityExpert', params: <String, String>{'city': city});

  /// Symbol des Stadtkenners, wie im Hinweis der Quelle (`app.jsx:291`).
  static const String cityGlyph = '🏙️';

  /// Einheit zur Zahl [n], leer für eine unbekannte Medaille. Eins steht in
  /// der Einzahl (E-635).
  static String unit(AppStrings strings, MedalProgress medal, int n) =>
      isKnown(medal) ? strings.plural('medal.unit.${medal.key}', n) : '';

  /// Name einer Stufe, `profMedalTierName`.
  static String tierName(AppStrings strings, MedalTier? tier) =>
      tier == null ? strings.text('medal.none') : tierNameOf(strings, tier);

  /// Name einer Stufe, die es gibt.
  static String tierNameOf(AppStrings strings, MedalTier tier) =>
      strings.text('medal.tier.${tier.name}');

  /// Fortschritt als Text, `progressText` in `ProfMedalBoard`.
  static String progress(AppStrings strings, MedalProgress medal) {
    final int? target = medal.nextTarget;
    if (target == null) {
      return strings.text('medal.platinum');
    }
    return '${medal.value} / $target ${unit(strings, medal, target)}'
        .trimRight();
  }
}
