/// Die Sprachen, ohne die der Server nichts freigibt
/// (`private.app_languages()`).
const List<String> storyLanguages = <String>['de', 'en'];

/// Titel und Text in einer Sprache.
final class StoryText {
  /// Erzeugt ihn.
  const StoryText({
    required this.languageCode,
    required this.title,
    required this.body,
  });

  /// Die Sprache.
  final String languageCode;

  /// Der Titel.
  final String title;

  /// Die Geschichte.
  final String body;
}

/// Eine Stadt und wie weit ihre Mitte weg ist.
final class EditorialCity {
  /// Erzeugt sie.
  const EditorialCity({
    required this.id,
    required this.name,
    required this.distanceMeters,
    required this.isWithinReach,
  });

  /// Kennung am Server.
  final String id;

  /// Ihr deutscher Name.
  final String? name;

  /// `null`, wenn die Stadt keine Mitte hat.
  final int? distanceMeters;

  /// Ob der Server eine Geschichte von dort unter dieser Stadt annimmt.
  final bool isWithinReach;
}

/// Eine Geschichte, die schon auf der Karte steht.
final class NearbyStory {
  /// Erzeugt sie.
  const NearbyStory({
    required this.factId,
    required this.title,
    required this.distanceMeters,
  });

  /// Welche.
  final int factId;

  /// Ihr deutscher Titel.
  final String? title;

  /// Wie weit weg.
  final int distanceMeters;
}

/// Die zurückgegebene Fassung davor.
final class EarlierVersion {
  /// Erzeugt sie.
  const EarlierVersion({required this.title, required this.reason});

  /// Wie sie hieß.
  final String? title;

  /// Was die Redaktion damals schrieb.
  final String? reason;
}

/// Eine eingereichte Geschichte, über die noch niemand entschieden hat.
final class OpenStory {
  /// Erzeugt sie.
  const OpenStory({
    required this.id,
    required this.version,
    required this.submittedAt,
    required this.texts,
    required this.source,
    required this.hasSourceRows,
    required this.categoryId,
    required this.submittedCategoryId,
    required this.latitude,
    required this.longitude,
    required this.placeName,
    required this.isMine,
    required this.targetFactId,
    required this.showsAuthorName,
    required this.authorName,
    required this.city,
    required this.nearestCity,
    required this.nearby,
    required this.earlier,
  });

  /// Kennung der Einreichung.
  final String id;

  /// Der Stand, den eine Entscheidung nennen muss.
  final int version;

  /// Seit wann sie wartet.
  final DateTime submittedAt;

  /// Was die Person geschrieben hat. Leer, wenn nichts davon lesbar ist.
  final List<StoryText> texts;

  /// Die Quellen in einer Zeile, so wie der Server sie an die Geschichte setzt.
  final String source;

  /// Ob es überhaupt einen Eintrag zur Quelle gibt.
  final bool hasSourceRows;

  /// Die Kategorie, wie die App sie kennt. `null` heißt: jemand muss wählen.
  final String? categoryId;

  /// Die Kategorie, wie sie eingereicht wurde.
  final String? submittedCategoryId;

  /// Breitengrad.
  final double? latitude;

  /// Längengrad.
  final double? longitude;

  /// Der Name der Stelle aus der App.
  final String? placeName;

  /// Ob ich sie selbst geschrieben habe.
  final bool isMine;

  /// Der erschienene Fakt, den sie ändern will.
  final int? targetFactId;

  /// Ob der Name dabeistehen soll.
  final bool showsAuthorName;

  /// Der Benutzername, nur mit [showsAuthorName].
  final String? authorName;

  /// Die gewählte Stadt.
  final EditorialCity? city;

  /// Die nächste Stadt.
  final EditorialCity? nearestCity;

  /// Bis zu drei Geschichten in der Nähe, die nächste zuerst.
  final List<NearbyStory> nearby;

  /// Die Fassung davor, wenn es eine Überarbeitung ist.
  final EarlierVersion? earlier;

  /// Was die Person zuerst geschrieben hat.
  StoryText? get original => texts.firstOrNull;

  /// Die Sprache, die noch fehlt, `null` wenn beide da sind.
  String? get missingLanguage => storyLanguages
      .where(
        (String code) => texts.every((StoryText t) => t.languageCode != code),
      )
      .firstOrNull;

  /// Die zweite Sprache, ob geschrieben oder nicht.
  String get otherLanguage => storyLanguages.firstWhere(
    (String code) => code != original?.languageCode,
  );

  /// Unter welcher Stadt sie erscheinen kann: die gewählte, sonst die nächste.
  EditorialCity? get cityForMap => (city?.isWithinReach ?? false)
      ? city
      : (nearestCity?.isWithinReach ?? false)
      ? nearestCity
      : null;

  /// Ob Text und Stelle da sind.
  bool get isReadable =>
      original != null && latitude != null && longitude != null;

  /// Ob der Server sie heute freigeben kann. Zurückgeben geht immer.
  bool get canBeApproved =>
      isReadable && targetFactId == null && cityForMap != null;
}
