/// Eine Stoppliste der Redaktion mit Namen, etwa „Bier und Brauer“.
final class ThemedTourRoute {
  /// Erzeugt eine Route. [names] und [descriptions] haben dieselben Sprachen,
  /// mindestens Deutsch oder Englisch, und schon den Apostroph ’ (E-738).
  const ThemedTourRoute({
    required this.id,
    required this.startId,
    required this.factIds,
    required this.names,
    required this.descriptions,
  });

  /// Feste Kennung, etwa `muc-bier`.
  final String id;

  /// Die Kennung des Startpunkts, an dem sie beginnt und endet.
  final String startId;

  /// Die Stopps in Gehreihenfolge, drei bis zwanzig. Zurückgezogene Fakten
  /// fehlen schon.
  final List<int> factIds;

  /// Name je Sprachkürzel.
  final Map<String, String> names;

  /// Ein, zwei Sätze je Sprachkürzel.
  final Map<String, String> descriptions;

  /// Der Name in [languageCode], sonst der englische.
  String nameIn(String languageCode) => _in(names, languageCode);

  /// Die Beschreibung in [languageCode], sonst die englische.
  String descriptionIn(String languageCode) => _in(descriptions, languageCode);

  static String _in(Map<String, String> texts, String languageCode) =>
      texts[languageCode] ?? texts['en'] ?? texts['de']!;
}
