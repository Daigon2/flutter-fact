import 'package:fact_app/features/facts/domain/entities/fact_media.dart';
import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/facts/domain/structural_equality.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';

/// Ein Fakt: der kanonische Inhalt, sein Ort und alles, was am Datensatz hängt.
///
/// Besitz laut `docs/architecture/domain-map.md`: Identität und kanonischer
/// Inhalt, Ort und geografische Eignung, Kategorien, Veröffentlichungszustand,
/// Medienverweise und Provenienz-Metadaten. **Nicht** dabei: ob ein Nutzer
/// gesammelt hat (`collection`), Belohnungen (`progression`), Rätselmechanik
/// (`puzzles`), Stadt-Identität (`city`).
///
/// ## Quelle
///
/// Tabelle `public.facts` nach allen Migrationen. Die Zuordnung Spalte zu Feld
/// steht an den Feldern. Zwei Spalten stehen **nicht** in
/// `03_Backend/supabase-schema.sql`, existieren aber nachweislich, weil die
/// Pipeline sie über PostgREST schreibt und die PWA sie liest: `hint_media` und
/// `next_hints` (`04_Datenpipeline/scripts/import_facts.py:274` und `:275`).
/// `text3` und `text4` gehören ebenfalls zum gelesenen Vertrag
/// (`02_Frontend/app/api.jsx:25`, `screen-fact.jsx:411`), tauchen im
/// eingecheckten Schema aber nicht auf.
///
/// ## Keine Serialisierung
///
/// Absichtlich kein `fromJson` und kein `toJson`. `data-flow.md` §4: „Domain
/// entities do not implement Supabase serialization by default." Das Einlesen
/// macht `FactMapper` in der Datenschicht, und nur dort kann ein defektes Feld
/// gemeldet werden, statt zu werfen.
class Fact {
  /// Alle Pflichtangaben sind das, was ein Fakt ohne Rest braucht: eine
  /// Kennung und einen Inhalt. Der Rest hat einen sinnvollen Ausfallwert.
  const Fact({
    required this.id,
    required this.content,
    this.number,
    this.translations = const <String, FactText>{},
    this.coordinates,
    this.city,
    this.zone,
    this.categoryId,
    this.genre,
    this.qualityScore,
    this.heroColors = defaultHeroColors,
    this.rating = 0,
    this.ratingCount = 0,
    this.isUserCreated = false,
    this.isApproved = false,
    this.isArchived = false,
    this.isMine = false,
    this.mineFor,
    this.authorName,
    this.createdBy,
    this.createdAtUtc,
    this.media,
    this.stationHints = const <String>[],
    this.stationHintByLanguage = const <String, String>{},
    this.nextStationHint,
    this.puzzles = const <FactPuzzle>[],
  });

  /// Der Vorgabewert der Spalte `hero`:
  /// `text[] default array['#2C3E50','#4A6741']`.
  ///
  /// Steht hier, damit ein unbrauchbarer Wert auf genau denselben Verlauf
  /// zurückfällt, den die Datenbank ohnehin geliefert hätte.
  static const List<String> defaultHeroColors = <String>['#2C3E50', '#4A6741'];

  /// `id`
  final FactId id;

  /// Die Textfelder der Standardsprache, also die flachen Spalten.
  ///
  /// Deutsch ist laut `2026-06-06_i18n_facts.sql` die „default-language source
  /// of truth". [translations] überschreibt hier hinein, siehe [contentFor].
  final FactText content;

  /// `nr`, die redaktionelle Nummer mit Stadt-Präfix, etwa `MUC_004`.
  ///
  /// Kein Ersatz für [id]: das Präfix ist gleichzeitig der Notnagel, mit dem
  /// der Trigger `handle_fact_collected` die Stadt errät, wenn [city] leer ist.
  final String? number;

  /// `_i18n`, Sprachkürzel auf Textbündel.
  ///
  /// Nur Überschreibungen, üblicherweise unvollständig. Der einzige erlaubte
  /// Zugriffsweg ist [contentFor]; die Migration sagt dazu ausdrücklich
  /// „DO NOT reach into `_i18n` directly anywhere else".
  final Map<String, FactText> translations;

  /// `lat` und `lng`, `null` wenn der Fakt keine brauchbare Koordinate hat.
  final FactCoordinates? coordinates;

  /// `city`, der Anzeigename. `null` ist erlaubt und kommt vor.
  final FactCity? city;

  /// `zone`: 1 Altstadt-Ring, 2 innerer Ring, 3 Außenring
  /// (`2026-05-14_add_zone_and_next_station_hint.sql`).
  final int? zone;

  /// `category_id`, die feste Kennung der Kategorie (`app.categories.id`).
  ///
  /// An ihr hängen Farbe, Zeichen, Name und Kapitel (`FactCategory`), nicht am
  /// Anzeigenamen in `content.category`: den darf die Redaktion ändern (P48).
  /// Als `String` aus demselben Grund wie [genre]: eine Kennung, die diese
  /// Version nicht kennt, soll ankommen und gemeldet werden.
  final String? categoryId;

  /// `genre`, eine von acht redaktionellen Klassen.
  ///
  /// Als `String` und nicht als Enum: die erlaubten Werte stehen als
  /// `CHECK`-Bedingung in der Datenbank (`facts_genre_check`), und die gehört
  /// einem anderen Repository. Ein Enum hier würde einen neunten Wert stumm
  /// verwerfen.
  final String? genre;

  /// `quality_score`: 1 bis 3, `null` heißt nicht klassifiziert.
  final int? qualityScore;

  /// `hero`, zwei Hex-Farben für den Verlauf.
  ///
  /// Bleibt `String`, weil die Domäne kein `Color` kennen darf (Regel 1). Der
  /// Mapper lässt nur Werte in Hex-Form durch.
  final List<String> heroColors;

  /// `rating`, `numeric(3,1)`.
  final double rating;

  /// `bewertungen`, Anzahl der Bewertungen.
  ///
  /// Heißt hier nicht `bewertungen`, weil ein deutscher Spaltenname in der
  /// Domäne nichts erklärt.
  final int ratingCount;

  /// `is_user_created`
  final bool isUserCreated;

  /// `is_approved`, der Veröffentlichungszustand.
  ///
  /// Der Standard ist `false`, wie in der Datenbank. Ein Standard von `true`
  /// wäre gefährlich: die RLS-Policy „read facts" gibt unveröffentlichte
  /// Fakten nur dem Ersteller, und ein Modell, das sie stillschweigend als
  /// veröffentlicht führt, würde diesen Unterschied verwischen.
  final bool isApproved;

  /// Archiviert, und nur deshalb noch da, weil dieses Konto ihn gesammelt hat
  /// (P96, J74, J79).
  ///
  /// Kommt aus `get_my_archived_facts()` und nie aus `public.facts`: dort ist
  /// ein archivierter Fakt für niemanden mehr sichtbar. Die Zeile selbst sagt
  /// es nicht, sie hat die Form einer Zeile aus `public.facts`. Gesetzt wird es
  /// deshalb von dem, der die Zeile dort geholt hat (`FactMapper.mapRecords`
  /// mit `archived: true`).
  ///
  /// Ein archivierter Fakt steht im Reisebuch und in der Akte, nie auf der
  /// Karte, in der Jagd oder im Daily.
  final bool isArchived;

  /// `is_mine`: die Geschichte stammt vom Konto, das gefragt hat (P104, P108).
  ///
  /// `false`, solange der Server die Spalte nicht liefert. Wer wissen will, ob
  /// es die eigene ist, fragt [isOwnStoryOf]: dieser Wert allein gilt nur für
  /// das Konto der Abfrage.
  final bool isMine;

  /// Das Konto, für das [isMine] gilt. Keine Spalte: gesetzt beim Laden
  /// (`fact_providers.dart`), sonst `null`.
  ///
  /// Nach einem Kontowechsel stehen die alten Fakten noch da, bis die neuen
  /// geladen sind, ohne Netz auch länger. An dieser Kennung sieht man, dass
  /// ihr [isMine] einem anderen Konto gehört.
  final String? mineFor;

  /// Ob [account] diese Geschichte geschrieben hat. Für Gäste nie.
  bool isOwnStoryOf(String? account) =>
      isMine && account != null && mineFor == account;

  /// `author_name`: der Benutzername der Person, die die Geschichte geschrieben
  /// hat, wenn sie das wollte (P108, P111). `null` heißt, dass kein Name dabei
  /// steht, gleich warum.
  ///
  /// Hängt wie [isMine] am Konto der Abfrage: wer die Person blockiert hat,
  /// bekommt ihn nicht.
  final String? authorName;

  /// `created_by`, die Kennung des Erstellers bei Nutzer-Fakten.
  final String? createdBy;

  /// `created_at`, immer in UTC.
  ///
  /// `data-flow.md` §4: Zeit wird in UTC transportiert und erst in der
  /// Präsentation umgerechnet.
  final DateTime? createdAtUtc;

  /// `hint_media`, das Bild zum Fakt.
  final FactMedia? media;

  /// `next_hints`, gestufte Hinweise auf den Ort dieses Fakts.
  ///
  /// In den Daten drei Stück, von vage zu deutlich
  /// (`import_facts.py:225` verlangt genau drei nicht leere Einträge, sonst
  /// schreibt die Pipeline `null`).
  ///
  /// Achtung beim Lesen alter Pläne: der REBUILD_PLAN nennt diese Spalte als
  /// Ersatz für `next_station_hint`. Das ist falsch, es sind zwei Spalten mit
  /// zwei Bedeutungen, und beide existieren.
  final List<String> stationHints;

  /// `_i18n.<Sprache>.next_hints`, der erste Hinweis je Sprache (P52).
  final Map<String, String> stationHintByLanguage;

  /// Der erste Hinweis auf den Ort in [languageCode], sonst `null`.
  ///
  /// Ohne Rückfall auf eine andere Sprache. [stationHints] ist wie jede flache
  /// Spalte deutsch und zählt deshalb nur für Deutsch.
  String? stationHintIn(String languageCode) {
    final String? own = stationHintByLanguage[languageCode];
    return own ?? (languageCode == 'de' ? stationHints.firstOrNull : null);
  }

  /// `next_station_hint`, ein Satz Vorfreude auf die **nächste** Station.
  final String? nextStationHint;

  /// `puzzle_fit`, die Rätsel an diesem Fakt.
  ///
  /// Leer heißt: keine Rätsel. Der Name ist bewusst nicht `puzzleFit`, siehe
  /// [PuzzleDifficulty].
  final List<FactPuzzle> puzzles;

  /// Titel in der Standardsprache.
  ///
  /// Der Mapper verwirft Fakten ohne Titel, dieser Wert ist also in der Praxis
  /// nie leer. Der Ausfallwert steht trotzdem hier, weil ein leerer Titel eine
  /// leere Zeile ist und kein Absturz sein soll.
  String get canonicalTitle => content.title ?? '';

  /// Liegt der Fakt auf der Karte?
  bool get hasLocation => coordinates != null;

  /// Hat der Fakt spielbare Rätsel?
  bool get hasPuzzles => puzzles.isNotEmpty;

  /// Die leichteste vorhandene Rätselstufe, `null` wenn keine Stufe bekannt ist.
  ///
  /// Ersetzt den alten, doppelt belegten `puzzleFit`-String. Rein abgeleitet:
  /// hier wird nichts gespeichert, was nicht in [puzzles] steht.
  PuzzleDifficulty? get easiestPuzzleDifficulty {
    PuzzleDifficulty? easiest;
    for (final puzzle in puzzles) {
      final difficulty = puzzle.difficulty;
      if (difficulty == null) {
        continue;
      }
      if (easiest == null || difficulty.index < easiest.index) {
        easiest = difficulty;
      }
    }
    return easiest;
  }

  /// Sprachkürzel, für die eine Übersetzung vorliegt, alphabetisch.
  ///
  /// Pendant zu `public.fact_i18n_langs` aus der i18n-Migration.
  List<String> get translatedLanguageCodes {
    final codes = translations.keys.toList()..sort();
    return List<String>.unmodifiable(codes);
  }

  /// Der Text in [languageCode], mit Rückfall.
  ///
  /// Reihenfolge, exakt wie `window.pickFact` in `02_Frontend/app/api.jsx:23`:
  ///
  /// 1. `_i18n[languageCode]`
  /// 2. `_i18n[fallbackLanguageCode]`
  /// 3. die flachen Spalten, also [content]
  ///
  /// Feldweise, nicht bündelweise: fehlt in der englischen Übersetzung nur
  /// `text4`, kommt genau dieses eine Feld aus der Ebene darunter. Ein leerer
  /// String zählt als „nicht übersetzt", siehe `FactText.overriddenBy`.
  ///
  /// ## Warum die Sprachauswahl hier greift und nicht im Mapper
  ///
  /// Der Mapper könnte die Sprache anwenden und einen einsprachigen Fakt
  /// liefern. Dagegen sprechen vier Dinge:
  ///
  /// * Ein Sprachwechsel würde ein Neuladen aus dem Netz erzwingen, obwohl
  ///   beide Sprachen längst im Speicher liegen. Bei rund 600 Fakten pro Stadt
  ///   ist das ein sichtbarer Aussetzer für nichts.
  /// * Das Repository bräuchte einen Sprachparameter. Damit wanderte eine
  ///   Oberflächen-Einstellung in einen Datenvertrag, und
  ///   `cross-cutting-concerns.md` trennt Inhaltssprache und
  ///   Oberflächensprache ausdrücklich.
  /// * Der Rückfall pro Feld ist eine Regel über den Inhalt, also
  ///   Domänenwissen. Er gehört nicht in die Datenschicht, wo er beim nächsten
  ///   Wechsel des Backends mitwandern würde.
  /// * `_i18n` ist auf weitere Sprachen ausgelegt („Adding a new language =
  ///   just populate `_i18n.<code>`; no screen change needed"). Ein Modell, das
  ///   alle mitträgt, hält das ein.
  ///
  /// Deshalb ist der Parameter ein nackter Sprachcode und kein `AppLanguage`:
  /// die Domäne darf `lib/app/` nicht kennen. Die Präsentation gibt
  /// `AppLanguage.code` und `AppLanguage.fallback.code` hinein.
  FactText contentFor(String languageCode, {String? fallbackLanguageCode}) {
    var resolved = content;
    if (fallbackLanguageCode != null &&
        fallbackLanguageCode != languageCode &&
        translations.containsKey(fallbackLanguageCode)) {
      resolved = resolved.overriddenBy(translations[fallbackLanguageCode]);
    }
    return resolved.overriddenBy(translations[languageCode]);
  }

  /// Kopie mit einzelnen geänderten Feldern.
  Fact copyWith({
    FactId? id,
    FactText? content,
    String? number,
    Map<String, FactText>? translations,
    FactCoordinates? coordinates,
    FactCity? city,
    int? zone,
    String? categoryId,
    String? genre,
    int? qualityScore,
    List<String>? heroColors,
    double? rating,
    int? ratingCount,
    bool? isUserCreated,
    bool? isApproved,
    bool? isArchived,
    bool? isMine,
    String? mineFor,
    String? authorName,
    String? createdBy,
    DateTime? createdAtUtc,
    FactMedia? media,
    List<String>? stationHints,
    Map<String, String>? stationHintByLanguage,
    String? nextStationHint,
    List<FactPuzzle>? puzzles,
  }) {
    return Fact(
      id: id ?? this.id,
      content: content ?? this.content,
      number: number ?? this.number,
      translations: translations ?? this.translations,
      coordinates: coordinates ?? this.coordinates,
      city: city ?? this.city,
      zone: zone ?? this.zone,
      categoryId: categoryId ?? this.categoryId,
      genre: genre ?? this.genre,
      qualityScore: qualityScore ?? this.qualityScore,
      heroColors: heroColors ?? this.heroColors,
      rating: rating ?? this.rating,
      ratingCount: ratingCount ?? this.ratingCount,
      isUserCreated: isUserCreated ?? this.isUserCreated,
      isApproved: isApproved ?? this.isApproved,
      isArchived: isArchived ?? this.isArchived,
      isMine: isMine ?? this.isMine,
      mineFor: mineFor ?? this.mineFor,
      authorName: authorName ?? this.authorName,
      createdBy: createdBy ?? this.createdBy,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      media: media ?? this.media,
      stationHints: stationHints ?? this.stationHints,
      stationHintByLanguage:
          stationHintByLanguage ?? this.stationHintByLanguage,
      nextStationHint: nextStationHint ?? this.nextStationHint,
      puzzles: puzzles ?? this.puzzles,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Fact &&
      other.id == id &&
      other.content == content &&
      other.number == number &&
      mapsEqual(other.translations, translations) &&
      other.coordinates == coordinates &&
      other.city == city &&
      other.zone == zone &&
      other.categoryId == categoryId &&
      other.genre == genre &&
      other.qualityScore == qualityScore &&
      listsEqual(other.heroColors, heroColors) &&
      other.rating == rating &&
      other.ratingCount == ratingCount &&
      other.isUserCreated == isUserCreated &&
      other.isApproved == isApproved &&
      other.isArchived == isArchived &&
      other.isMine == isMine &&
      other.mineFor == mineFor &&
      other.authorName == authorName &&
      other.createdBy == createdBy &&
      other.createdAtUtc == createdAtUtc &&
      other.media == media &&
      listsEqual(other.stationHints, stationHints) &&
      mapsEqual(other.stationHintByLanguage, stationHintByLanguage) &&
      other.nextStationHint == nextStationHint &&
      listsEqual(other.puzzles, puzzles);

  @override
  int get hashCode => Object.hashAll(<Object?>[
    id,
    content,
    number,
    hashMap(translations),
    coordinates,
    city,
    zone,
    categoryId,
    genre,
    qualityScore,
    hashList(heroColors),
    rating,
    ratingCount,
    isUserCreated,
    isApproved,
    isArchived,
    isMine,
    mineFor,
    authorName,
    createdBy,
    createdAtUtc,
    media,
    hashList(stationHints),
    hashMap(stationHintByLanguage),
    nextStationHint,
    hashList(puzzles),
  ]);

  /// Bewusst ohne Inhalt und ohne Koordinate.
  ///
  /// `toString()` landet in Logs. Titel und Text sind zwar öffentlicher
  /// Inhalt, aber eine Log-Zeile pro Fakt bei 600 Fakten ist nur Lärm, und die
  /// Koordinate hat dort nach `security.md` §6 nichts zu suchen.
  @override
  String toString() =>
      'Fact(${id.value}, nr: $number, Rätsel: ${puzzles.length})';
}
