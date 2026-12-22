/// Ein Text in den beiden Grundsprachen (E8).
final class CityIntroText {
  /// Beide Sprachen sind Pflicht.
  const CityIntroText({required this.de, required this.en});

  /// Deutsch.
  final String de;

  /// Englisch.
  final String en;

  /// Der Text in [languageCode]; jede Sprache außer Deutsch liest Englisch.
  String inLanguage(String languageCode) => languageCode == 'de' ? de : en;
}

/// Eine Karte des Stadt-Intros.
final class CityIntroCard {
  /// Erzeugt die Karte.
  const CityIntroCard({
    required this.title,
    required this.body,
    required this.gradientStart,
    required this.gradientEnd,
    this.chapter,
    this.number,
    this.pictureId,
  });

  /// Überschrift. Auf der ersten Karte ist das der Name der Stadt.
  final CityIntroText title;

  /// Fließtext.
  final CityIntroText body;

  /// Kapitel über der Überschrift, auf der ersten Karte `null`.
  final CityIntroText? chapter;

  /// Zählung neben dem Kapitel, etwa „1 / 4“.
  final String? number;

  /// Anfang des Farbverlaufs, ARGB.
  final int gradientStart;

  /// Ende des Farbverlaufs, ARGB.
  final int gradientEnd;

  /// Kennung des eigenen Bildes in `cityPicturesById` (P95), oder `null`.
  final String? pictureId;
}

/// Das Intro einer Stadt: eine Willkommenskarte und die Geschichten danach.
final class CityIntro {
  /// [cards] hat mindestens eine Karte, dafür sorgt der Generator.
  const CityIntro({required this.slug, required this.cards});

  /// Schlüssel der Stadt, derselbe wie in `public.cities`.
  final String slug;

  /// Die Karten in ihrer Reihenfolge, die erste ist die Willkommenskarte.
  final List<CityIntroCard> cards;

  /// Die Willkommenskarte.
  CityIntroCard get welcome => cards.first;
}
