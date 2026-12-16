import 'package:fact_app/kernel/city_id.dart';

/// Die Stadt, in der ein Fakt liegt, so wie der Fakt sie trägt.
///
/// **Das ist nicht die Stadt selbst.** Die gehört der Domäne `city` (Name je
/// Sprache, Mittelpunkt). Hier steht nur, was `public.facts` an jede Zeile
/// schreibt: `city` (der deutsche Name), `city_slug` und `city_id`.
///
/// ## E-11
///
/// Bis P11 kannte die App nur den Namen und rechnete den Slug selbst aus, mit
/// einem Nachbau der SQL-Funktion `_slugify` der alten Datenbank. Dieser Bruch
/// hat dort schon einmal `create_team_session` mit `not_enough_facts_in_city`
/// scheitern lassen. Jetzt entscheidet die Kennung ([isIn]), danach der Slug
/// der Datenbank, und gerechnet wird nur noch, wenn beides fehlt: in Tests und
/// für kuratierte Dateien im Bundle, die nur Namen kennen.
class FactCity {
  /// [displayName] ist der Wert der Spalte, unverändert.
  const FactCity(this.displayName, {this.id, this.serverSlug});

  /// Anzeigename, genau wie in `facts.city`.
  final String displayName;

  /// Kennung der Stadt, `facts.city_id`. `null`, wenn die Zeile keine trägt.
  final CityId? id;

  /// `facts.city_slug`, unverändert. Zum Vergleichen [slug] nehmen.
  final String? serverSlug;

  /// Liegt der Fakt in der Stadt [id] mit dem Slug [slug]?
  ///
  /// Trägt der Fakt eine Kennung, entscheidet allein sie. Der Slug ist der
  /// Rückfall für Fakten ohne.
  bool isIn(CityId id, {required String slug}) {
    final CityId? own = this.id;
    return own == null ? matchesSlug(slug) : own == id;
  }

  /// Vergleichsschlüssel: [serverSlug], sonst aus dem Namen gerechnet, beides
  /// in der Form von `_slugify`.
  ///
  /// Die SQL-Fassung lautet:
  ///
  /// ```sql
  /// regexp_replace(
  ///   replace(replace(replace(replace(lower(coalesce(p, '')),
  ///     'ü','ue'),'ö','oe'),'ä','ae'),'ß','ss'),
  ///   '[^a-z]', '', 'g')
  /// ```
  ///
  /// Reihenfolge und Umfang sind hier absichtlich gleich: erst kleinschreiben,
  /// dann die vier Ersetzungen in genau dieser Folge, dann alles außer `a`
  /// bis `z` entfernen. Wer das ändert, muss die SQL-Funktion mitändern, und
  /// die liegt in einem anderen Repository.
  ///
  /// Nebenwirkung, die man kennen muss: Ziffern und Akzente fallen weg.
  /// `Sant'Angelo 2` wird zu `santangelo`, `Piran` bleibt `piran`. Das ist
  /// nicht schön, aber es ist das Verhalten des Backends.
  String get slug {
    final lowered = (serverSlug ?? displayName)
        .toLowerCase()
        .replaceAll('ü', 'ue')
        .replaceAll('ö', 'oe')
        .replaceAll('ä', 'ae')
        .replaceAll('ß', 'ss');
    return lowered.replaceAll(_nonLatinLetters, '');
  }

  static final RegExp _nonLatinLetters = RegExp('[^a-z]');

  /// Passt dieser Fakt zu [otherSlug]?
  ///
  /// [otherSlug] wird ebenfalls normalisiert, damit ein Aufrufer sich nicht
  /// merken muss, ob er schon einen Slug oder noch einen Anzeigenamen hält.
  bool matchesSlug(String otherSlug) => slug == FactCity(otherSlug).slug;

  @override
  bool operator ==(Object other) =>
      other is FactCity &&
      other.displayName == displayName &&
      other.id == id &&
      other.serverSlug == serverSlug;

  @override
  int get hashCode => Object.hash(displayName, id, serverSlug);

  @override
  String toString() => 'FactCity($displayName -> $slug)';
}
