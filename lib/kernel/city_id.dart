/// Kennung einer Stadt, `app.cities.id` (uuid).
///
/// ## Warum im geteilten Kern
///
/// Zwei Domänen brauchen ihn: `facts` (die Stadt, in der ein Fakt liegt,
/// `public.facts.city_id`) und `city` (die Stadt selbst, `public.cities.id`).
/// Gate 6 lässt eine Feature-Domäne keine andere importieren, und der Vergleich
/// beider Seiten ist genau der Zweck. Eigentümer der **Stadt** bleibt `city`
/// (`domain-map.md`), hier liegt nur ihre Kennung. Aufgenommen mit P11, siehe
/// ADR-008.
///
/// Ein eigener Typ und kein `String`, weil daneben Slug und Anzeigename
/// umlaufen, und genau die Verwechslung dieser drei war E-11.
///
/// Geprüft wird hier nichts: den Rohwert prüft der Mapper, der einen defekten
/// Datensatz melden kann, statt zu werfen.
final class CityId {
  /// Erzeugt die Kennung aus dem Wert der Datenbank.
  const CityId(this.value);

  /// Die uuid als Text, wie PostgREST sie liefert.
  final String value;

  @override
  bool operator ==(Object other) => other is CityId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'CityId($value)';
}
