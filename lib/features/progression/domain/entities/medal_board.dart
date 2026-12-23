/// Medaillen mit vier Stufen (P23), `02_Frontend/app/medals.jsx`.
///
/// Welche Stufe gilt, entscheidet allein der Server (`get_my_medals`). Die
/// App rechnet hier nur aus, was die Anzeige braucht: das nächste Ziel und wie
/// weit der Balken bis dahin steht.
library;

/// Die vier Stufen, `FACT_MEDAL_TIERS` in `medals.jsx`.
enum MedalTier {
  /// Stufe 0.
  bronze,

  /// Stufe 1.
  silver,

  /// Stufe 2.
  gold,

  /// Stufe 3.
  platinum;

  /// Die Stufe zu einer Zahl des Servers, `null` für -1 (noch keine).
  ///
  /// Wirft bei allem außerhalb von -1 bis 3, denn das wäre ein Vertragsbruch
  /// und keine Stufe.
  static MedalTier? fromServer(int index) {
    if (index == -1) {
      return null;
    }
    if (index < 0 || index >= values.length) {
      throw RangeError.range(index, -1, values.length - 1, 'tier');
    }
    return values[index];
  }
}

/// Eine Medaille mit Stand des eigenen Kontos.
final class MedalProgress {
  /// Erzeugt den Stand.
  const MedalProgress({
    required this.key,
    required this.title,
    required this.thresholds,
    required this.value,
    this.tier,
  });

  /// Schlüssel wie `collector`.
  final String key;

  /// Name aus der Datenbank, für eine Medaille, die diese App noch nicht kennt.
  final String title;

  /// Die vier Schwellen, Bronze bis Platin.
  final List<int> thresholds;

  /// Der Zähler, wie der Server ihn jetzt sieht.
  final int value;

  /// Die erreichte Stufe, `null` für noch keine.
  final MedalTier? tier;

  /// Ob die Medaille verdient ist.
  bool get isEarned => tier != null;

  /// Das nächste Ziel, `null` mit Platin (`progressText` in `ProfMedalBoard`).
  int? get nextTarget {
    final MedalTier? current = tier;
    if (current == null) {
      return thresholds.first;
    }
    return current == MedalTier.platinum ? null : thresholds[current.index + 1];
  }

  /// Wie weit der Balken steht, 0 bis 1 (`progressPct` in `ProfMedalBoard`).
  ///
  /// Gemessen von der erreichten Schwelle bis zur nächsten. Mit Platin voll.
  double get progressToNext {
    final int? target = nextTarget;
    if (target == null) {
      return 1;
    }
    final MedalTier? current = tier;
    final int from = current == null ? 0 : thresholds[current.index];
    final int span = target - from < 1 ? 1 : target - from;
    return ((value - from) / span).clamp(0, 1).toDouble();
  }

  /// Ob die Stufe [index] erreicht ist. Nach dem Server, nicht nach dem
  /// Zähler: der darf sinken, eine Stufe nicht.
  bool reached(int index) {
    final MedalTier? current = tier;
    return current != null && current.index >= index;
  }
}

/// Der Stadtkenner für eine Stadt, `factMedalList(...).cities`.
final class CityMedalProgress {
  /// Erzeugt den Stand.
  const CityMedalProgress({
    required this.slug,
    required this.names,
    required this.have,
    required this.total,
    required this.percent,
    required this.sealed,
    this.tier,
  });

  /// Kennung der Stadt.
  final String slug;

  /// Name je Sprachcode, etwa `de` und `en`. Kann leer sein.
  final Map<String, String> names;

  /// Gesammelte Geschichten dort.
  final int have;

  /// Veröffentlichte Geschichten dort.
  final int total;

  /// Anteil in Prozent, abgerundet.
  final int percent;

  /// Die Stufe, `null` für noch keine.
  final MedalTier? tier;

  /// Ob das Stadtsiegel erreicht ist.
  final bool sealed;

  /// Der Name in [languageCode], sonst auf Deutsch, sonst die Kennung.
  String nameIn(String languageCode) =>
      names[languageCode] ?? names['de'] ?? slug;
}

/// Alles, was die Medaillen-Anzeige zeigt.
final class MedalBoard {
  /// Erzeugt die Übersicht.
  const MedalBoard({
    required this.medals,
    required this.cities,
    required this.citySteps,
  });

  /// Die Medaillen in Anzeigereihenfolge. Nur verdienbare und schon verdiente
  /// (E-95), der Server wählt sie aus.
  final List<MedalProgress> medals;

  /// Der Stadtkenner je Stadt, nach Anteil absteigend.
  final List<CityMedalProgress> cities;

  /// Die Stufen des Stadtkenners in Prozent.
  final List<int> citySteps;

  /// Wie viele Medaillen verdient sind, das „x“ in „x / y“.
  ///
  /// Der Stadtkenner zählt je Stadt mit: er wird als „Neue Medaille“ gefeiert
  /// (P121, E-508).
  int get earnedCount =>
      medals.where((MedalProgress m) => m.isEarned).length +
      cities.where((CityMedalProgress c) => c.tier != null).length;

  /// Wie viele Medaillen die Anzeige aufzählt, das „y“ in „x / y“.
  ///
  /// Mit den angefangenen Städten. Unberührte bleiben draußen, sonst stünde
  /// jede neue Stadt als weiterer Fehlbetrag da.
  int get shownCount => medals.length + startedCities.length;

  /// Die höchste Stufe über Medaillen und Stadtkenner, `null` ohne eine
  /// (`factBestMedalTier` in `medals.jsx:112`). Sie färbt den Profilrahmen
  /// (P62).
  MedalTier? get bestTier {
    MedalTier? best;
    for (final MedalTier? tier in <MedalTier?>[
      for (final MedalProgress m in medals) m.tier,
      for (final CityMedalProgress c in cities) c.tier,
    ]) {
      if (tier != null && (best == null || tier.index > best.index)) {
        best = tier;
      }
    }
    return best;
  }

  /// Kennungen der Städte mit Stadtsiegel, für den Stempel am Buchdeckel und
  /// die Siegel-Ecke im Profil (P62).
  Set<String> get sealedCitySlugs => <String>{
    for (final CityMedalProgress c in cities)
      if (c.sealed) c.slug,
  };

  /// Städte, in denen schon etwas gesammelt ist.
  List<CityMedalProgress> get startedCities =>
      cities.where((CityMedalProgress c) => c.have > 0).toList();

  /// Städte ohne gesammelte Geschichte.
  List<CityMedalProgress> get untouchedCities =>
      cities.where((CityMedalProgress c) => c.have == 0).toList();

  /// Die nächste Stufe einer Stadt in Prozent, `null` mit Platin.
  int? nextCityStep(CityMedalProgress city) {
    final MedalTier? current = city.tier;
    if (current == null) {
      return citySteps.first;
    }
    final int next = current.index + 1;
    return next < citySteps.length ? citySteps[next] : null;
  }
}
