/// Öffnet eine Webadresse außerhalb der App, P72.
///
/// **Das einzige Verzeichnis, in dem `url_launcher` vorkommen darf**, Regel 28
/// in `docs/architecture/dependency-rules.md`. Dieselbe Bauform wie
/// `lib/services/audio/` für `audioplayers` (Regel 26): ein Vertrag ohne
/// Vendor-Typ, ein Adapter, ein Provider mit stillem Standard, und die echte
/// Fassung setzt `lib/app/bootstrap.dart` per Override ein.
library;

/// Öffnet Adressen im Browser des Geräts.
abstract interface class LinkOpener {
  /// Öffnet [address] und meldet, ob das gelang.
  ///
  /// **Wirft nicht.** Ein Gerät ohne Browser, ein fehlender Plattformkanal
  /// oder eine abgelehnte Adresse kommen als `false` zurück. Was dann zu
  /// sagen ist, entscheidet die Oberfläche, nicht der Dienst.
  Future<bool> open(Uri address);
}

/// Der Standard ohne Plattform: öffnet nichts und sagt das.
///
/// `false` und nicht stilles `true`, damit ein Test ohne Override nicht
/// glaubt, eine Seite sei offen.
const LinkOpener unavailableLinkOpener = _UnavailableLinkOpener();

final class _UnavailableLinkOpener implements LinkOpener {
  const _UnavailableLinkOpener();

  @override
  Future<bool> open(Uri address) async => false;
}
