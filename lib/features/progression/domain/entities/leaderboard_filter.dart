import 'package:fact_app/kernel/city_id.dart';

/// Über welchen Zeitraum die Rangliste zählt (P24).
enum RankingPeriod {
  /// Die laufende Woche, Montag 0 Uhr bis Montag 0 Uhr in der Zeitzone der
  /// Stadt. Global zählt jede Buchung in der Woche ihrer Stadt.
  week,

  /// Alles seit dem ersten Punkt.
  allTime,
}

/// Welche Rangliste gezeigt wird: Zeitraum und Stadt, ohne Stadt global.
///
/// Die Vorgabe ist die der PWA: Woche und global (`screen-profil.jsx:76-77`).
final class LeaderboardFilter {
  /// Erzeugt den Filter.
  const LeaderboardFilter({this.period = RankingPeriod.week, this.city});

  /// Was die Rangliste beim Öffnen zeigt.
  static const LeaderboardFilter initial = LeaderboardFilter();

  /// Wonach der eigene Platz im Reisebuch fragt, `getMyRank('global',
  /// 'weekly')` der PWA.
  static const LeaderboardFilter globalWeek = LeaderboardFilter();

  /// Der Zeitraum.
  final RankingPeriod period;

  /// Die Stadt, `null` für global.
  final CityId? city;

  /// Derselbe Filter mit anderem Zeitraum.
  LeaderboardFilter withPeriod(RankingPeriod next) =>
      LeaderboardFilter(period: next, city: city);

  /// Derselbe Filter mit anderer Stadt, `null` für global.
  LeaderboardFilter withCity(CityId? next) =>
      LeaderboardFilter(period: period, city: next);

  @override
  bool operator ==(Object other) =>
      other is LeaderboardFilter &&
      other.period == period &&
      other.city == city;

  @override
  int get hashCode => Object.hash(period, city);

  @override
  String toString() => 'LeaderboardFilter($period, ${city?.value ?? 'global'})';
}

/// Eine Stadt, nach der die Rangliste filtern kann.
final class RankingCity {
  /// Erzeugt den Eintrag.
  const RankingCity({required this.id, required this.name});

  /// Die Kennung, wie der Server sie erwartet.
  final CityId id;

  /// Der Name in der Sprache der App.
  final String name;
}
