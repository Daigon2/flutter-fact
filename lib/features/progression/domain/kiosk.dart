/// Der Kiosk (P44b): Teile gegen Münzen, Preis und Bedingungen vom Server.
///
/// Vertrag: `public.get_kiosk`, `public.buy_cosmetic_item` und
/// `public.set_equipment` (Migrationen `20261219090000_kiosk_level_rewards`
/// und `20261023094152_public_progression_foundation`), beschrieben in
/// `docs/rebuild/p44-kiosk.md`. Die PWA prüft Preis und Bedingungen nur im
/// Gerät (E-180); hier entscheidet der Server, und die App zeigt nur an.
library;

/// Ein Teil im Kiosk, so wie `get_kiosk` es liefert.
final class KioskItem {
  /// Erzeugt das Teil.
  const KioskItem({
    required this.id,
    required this.key,
    required this.slot,
    required this.price,
    this.label = '',
    this.minLevel,
    this.requiredCity,
    this.requiredStories,
    this.owned = false,
  });

  /// Kennung auf dem Server. Leer im Katalog für Gäste, die nicht kaufen.
  final String id;

  /// Stabiler Schlüssel wie `shirt_navy`, über ihn findet die App Name,
  /// Farbe und Symbol.
  final String key;

  /// Der Platz, etwa `shirt` oder `cover`.
  final String slot;

  /// Der Preis in Münzen, den der Server verlangt.
  final int price;

  /// Der deutsche Name aus der Datenbank. Die App nennt Teile über [key] in
  /// der Sprache des Nutzers; der Name hier hilft nur bei einem Teil, das
  /// die App noch nicht kennt.
  final String label;

  /// Ab welchem Level das Teil zu kaufen ist, `null` für jedes Level.
  final int? minLevel;

  /// Kennung der Stadt, in der Geschichten verlangt sind.
  final String? requiredCity;

  /// Wie viele Geschichten in [requiredCity] verlangt sind.
  final int? requiredStories;

  /// Ob das Teil dem Konto schon gehört.
  final bool owned;

  /// Eine Kopie mit anderem Besitz.
  KioskItem copyWith({bool? owned}) => KioskItem(
    id: id,
    key: key,
    slot: slot,
    price: price,
    label: label,
    minLevel: minLevel,
    requiredCity: requiredCity,
    requiredStories: requiredStories,
    owned: owned ?? this.owned,
  );

  @override
  String toString() => 'KioskItem($key, $price)';
}

/// Was der Kiosk gerade anbietet.
final class KioskCatalog {
  /// Erzeugt den Katalog.
  const KioskCatalog({required this.items, this.level, this.coinBalance});

  /// Das Level des Kontos, `null` für Gäste.
  final int? level;

  /// Das Guthaben des Kontos, `null` für Gäste.
  final int? coinBalance;

  /// Alle Teile in der Reihenfolge des Servers.
  final List<KioskItem> items;

  /// Ob ein Konto angemeldet ist. Nur ein Konto kann kaufen (Runde 2).
  bool get isAccount => level != null && coinBalance != null;

  /// Die Teile auf [slot].
  List<KioskItem> inSlot(String slot) => <KioskItem>[
    for (final KioskItem item in items)
      if (item.slot == slot) item,
  ];
}

/// Das Level, ab dem [item] zu kaufen ist, wenn [level] noch darunter liegt;
/// sonst `null`.
///
/// Nur das Level sperrt in der App. Für Stadt-Teile kennt `get_kiosk` die
/// Zahl der Geschichten des Kontos nicht, die App zeigt die Bedingung an und
/// lässt den Server entscheiden (`city stories required` nennt, was fehlt).
/// Eine Sperre aus geratenen Zahlen hielte sonst jemanden auf, der die
/// Bedingung längst erfüllt.
int? kioskLevelLockOf(KioskItem item, {required int level}) {
  if (item.owned) {
    return null;
  }
  final int? min = item.minLevel;
  return min != null && level < min ? min : null;
}

/// Die Antwort auf einen Kauf.
final class KioskPurchase {
  /// Erzeugt die Antwort.
  const KioskPurchase({
    required this.itemKey,
    required this.slot,
    required this.alreadyOwned,
    required this.paidCoins,
    required this.coinBalance,
  });

  /// Schlüssel des Teils.
  final String itemKey;

  /// Platz des Teils.
  final String slot;

  /// Das Teil gehörte schon; es wurde nichts abgebucht.
  final bool alreadyOwned;

  /// Abgebuchte Münzen.
  final int paidCoins;

  /// Guthaben nach dem Kauf, aus derselben Transaktion.
  final int coinBalance;
}

/// Was das Konto gerade angezogen hat, `get_my_customization`.
final class KioskEquipment {
  /// Erzeugt den Stand.
  const KioskEquipment({
    required this.version,
    required this.itemsBySlot,
    this.ownedKeys = const <String>{},
  });

  /// Kein Konto oder noch nichts gewählt.
  static const KioskEquipment none = KioskEquipment(
    version: 0,
    itemsBySlot: <String, String>{},
  );

  /// Fassung der Auswahl; `set_equipment` verlangt sie zurück.
  final int version;

  /// Schlüssel des Teils je Platz. Ein fehlender Platz trägt „Standard“.
  final Map<String, String> itemsBySlot;

  /// Schlüssel aller Teile im Besitz (`owned_items`), unabhängig davon, ob
  /// das Teil gerade im Katalog steht (P70): ein Teil, das auf Entwurf
  /// zurückgeht, bleibt gekauft.
  final Set<String> ownedKeys;
}

/// Warum der Kiosk etwas nicht konnte.
sealed class KioskFailure implements Exception {
  const KioskFailure();
}

/// Kaufen und Anziehen gehen nur mit Konto (42501).
final class KioskNeedsAccount extends KioskFailure {
  /// Erzeugt den Fehler.
  const KioskNeedsAccount();
}

/// Der Preis hat sich geändert (40001); nichts wurde gebucht.
final class KioskPriceChanged extends KioskFailure {
  /// [price] ist der Preis des Servers, `null`, wenn er unlesbar war.
  const KioskPriceChanged(this.price);

  /// Der neue Preis.
  final int? price;
}

/// Das Guthaben reicht nicht (55000).
final class KioskNotEnoughCoins extends KioskFailure {
  /// [balance] ist das Guthaben laut Server.
  const KioskNotEnoughCoins(this.balance);

  /// Das Guthaben.
  final int? balance;
}

/// Das Level reicht nicht (55000).
final class KioskLevelRequired extends KioskFailure {
  /// [level] ist das verlangte Level.
  const KioskLevelRequired(this.level);

  /// Das verlangte Level.
  final int? level;
}

/// Es fehlen Geschichten in der Stadt des Teils (55000).
final class KioskCityStoriesRequired extends KioskFailure {
  /// [missing] ist die Zahl der fehlenden Geschichten.
  const KioskCityStoriesRequired(this.missing);

  /// Fehlende Geschichten.
  final int? missing;
}

/// Die Auswahl hat ein anderes Gerät inzwischen geändert (40001 bei
/// `set_equipment`).
final class KioskEquipConflict extends KioskFailure {
  /// Erzeugt den Fehler.
  const KioskEquipConflict();
}

/// Der Server lehnt ab, und Warten ändert nichts daran (22023 und Unbekanntes
/// mit Code).
final class KioskRejected extends KioskFailure {
  /// [code] ist der Fehlercode des Servers.
  const KioskRejected(this.code);

  /// Maschinenlesbarer Grund.
  final String code;
}

/// Keine Antwort oder eine unlesbare. Ob gebucht wurde, ist offen; ein
/// neuer Versuch mit derselben Operation bucht nicht doppelt.
final class KioskUnreachable extends KioskFailure {
  /// [code] nennt die Art des Fehlers.
  const KioskUnreachable(this.code);

  /// Maschinenlesbarer Grund.
  final String code;
}

/// Die Sitzung gehört inzwischen einem anderen Konto; die Antwort zählt nicht.
final class KioskAccountChanged extends KioskFailure {
  /// Erzeugt den Fehler.
  const KioskAccountChanged();
}
