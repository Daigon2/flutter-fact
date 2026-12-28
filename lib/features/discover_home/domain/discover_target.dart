/// Wohin eine Karte auf „Entdecken“ führt (P168). Die Domäne nennt nur das
/// Ziel, die App-Komposition macht daraus eine Route.
library;

/// Ein Ziel. Gleiche Art und gleiche Kennung sind gleich.
sealed class DiscoverTarget {
  const DiscoverTarget();
}

/// Eine Tour.
final class TourTarget extends DiscoverTarget {
  /// Die Tour [id].
  const TourTarget(this.id);

  /// Ihre Kennung.
  final String id;

  @override
  bool operator ==(Object other) => other is TourTarget && other.id == id;

  @override
  int get hashCode => Object.hash(TourTarget, id);

  @override
  String toString() => 'TourTarget($id)';
}

/// Ein Thema.
final class ThemeTarget extends DiscoverTarget {
  /// Das Thema [id].
  const ThemeTarget(this.id);

  /// Seine Kennung.
  final String id;

  @override
  bool operator ==(Object other) => other is ThemeTarget && other.id == id;

  @override
  int get hashCode => Object.hash(ThemeTarget, id);

  @override
  String toString() => 'ThemeTarget($id)';
}

/// Ein Viertel.
final class DistrictTarget extends DiscoverTarget {
  /// Das Viertel [id].
  const DistrictTarget(this.id);

  /// Seine Kennung.
  final String id;

  @override
  bool operator ==(Object other) => other is DistrictTarget && other.id == id;

  @override
  int get hashCode => Object.hash(DistrictTarget, id);

  @override
  String toString() => 'DistrictTarget($id)';
}

/// Eine Geschichte.
final class StoryTarget extends DiscoverTarget {
  /// Die Geschichte zum Fakt [factId].
  const StoryTarget(this.factId);

  /// Die Kennung des Fakts.
  final int factId;

  @override
  bool operator ==(Object other) =>
      other is StoryTarget && other.factId == factId;

  @override
  int get hashCode => Object.hash(StoryTarget, factId);

  @override
  String toString() => 'StoryTarget($factId)';
}

/// Eine Stadt.
final class CityTarget extends DiscoverTarget {
  /// Die Stadt [slug].
  const CityTarget(this.slug);

  /// Ihr fester Schlüssel.
  final String slug;

  @override
  bool operator ==(Object other) => other is CityTarget && other.slug == slug;

  @override
  int get hashCode => Object.hash(CityTarget, slug);

  @override
  String toString() => 'CityTarget($slug)';
}

/// Geschichte des Tages samt Feed.
final class DailyTarget extends DiscoverTarget {
  /// Erzeugt das Ziel.
  const DailyTarget();
}

/// „Spielen“.
final class PlayTarget extends DiscoverTarget {
  /// Erzeugt das Ziel.
  const PlayTarget();
}

/// Das Reisebuch.
final class BookTarget extends DiscoverTarget {
  /// Erzeugt das Ziel.
  const BookTarget();
}
