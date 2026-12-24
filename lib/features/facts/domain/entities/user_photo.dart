/// Das freigegebene Foto, das jemand zu seiner Geschichte mitgeschickt hat
/// (P127, F14).
final class UserPhoto {
  /// Erzeugt es.
  const UserPhoto({
    required this.id,
    required this.path,
    this.altTexts = const <String, String>{},
    this.authorName,
  });

  /// Die Kennung, unter der es gemeldet wird.
  final String id;

  /// Wo die Datei im Speicher liegt. Keine Adresse, und sie öffnet nichts: der
  /// Server fragt bei jedem Abruf, ob das Foto noch zu sehen sein darf.
  final String path;

  /// Was zu sehen ist, je Sprachkürzel.
  final Map<String, String> altTexts;

  /// Wer es gemacht hat, `null` ohne Zustimmung.
  final String? authorName;

  /// Die Beschreibung in [languageCode], sonst in [fallback].
  String? altTextIn(String languageCode, {required String fallback}) =>
      altTexts[languageCode] ?? altTexts[fallback];
}
