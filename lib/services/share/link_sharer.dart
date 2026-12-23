/// Teilt einen kurzen Text mit Link über das Teilen-Menü des Geräts, P94.
///
/// **Das einzige Verzeichnis, in dem `share_plus` vorkommen darf**, Regel 29
/// in `docs/architecture/dependency-rules.md`. Dieselbe Bauform wie
/// `lib/services/links/` für `url_launcher` (Regel 28): ein Vertrag ohne
/// Vendor-Typ, ein Adapter, ein Provider mit stillem Standard, und die echte
/// Fassung setzt `lib/app/bootstrap.dart` per Override ein.
library;

import 'dart:typed_data' show Uint8List;
import 'dart:ui' show Rect;

/// Was beim Teilen herauskam.
enum ShareOutcome {
  /// Das Teilen-Menü des Geräts ging auf. Ob die Person dort etwas gewählt
  /// oder es wieder geschlossen hat, spielt für die App keine Rolle.
  opened,

  /// Kein Teilen-Menü, aber [ShareMessage.body] liegt in der Zwischenablage.
  /// Wie die PWA ohne `navigator.share` (`screen-fact.jsx:318-324`).
  copied,

  /// Weder Menü noch Zwischenablage. Die Oberfläche zeigt dann den Link
  /// selbst, damit man ihn wenigstens abschreiben kann.
  failed,
}

/// Ein Bild, das mitgeht (P131f).
final class ShareImage {
  /// Erzeugt das Bild.
  const ShareImage({required this.png, required this.name});

  /// Der Inhalt als PNG.
  final Uint8List png;

  /// Der Dateiname mit Endung. Manche Ziele zeigen ihn an.
  final String name;
}

/// Was geteilt wird: ein Satz und meist ein Link, auf Wunsch mit Bild.
final class ShareMessage {
  /// Erzeugt die Nachricht.
  const ShareMessage({
    required this.text,
    required this.link,
    this.origin,
    this.image,
  });

  /// Der Satz vor dem Link, schon übersetzt.
  final String text;

  /// Der Link auf die Website, siehe `share_links.dart`. `null`, wenn der
  /// Satz allein reicht, etwa der Code einer Runde (P126).
  final Uri? link;

  /// Wo der Knopf liegt, in globalen Koordinaten. Das iPad hängt das Menü
  /// daran auf; ohne Angabe erscheint es in der Bildschirmmitte. Andere
  /// Geräte übergehen den Wert.
  final Rect? origin;

  /// Geht als Datei mit, der Satz mit Link steht darunter. Geht es mit Bild
  /// nicht, teilt der Adapter ohne.
  final ShareImage? image;

  /// Was in der Ziel-App ankommt: der Satz, darunter der Link.
  String get body => link == null ? text : '$text\n$link';
}

/// Teilt Nachrichten über das Gerät.
abstract interface class LinkSharer {
  /// Teilt [message] und meldet, wie es ausging.
  ///
  /// **Wirft nicht.** Ein fehlender Plattformkanal oder eine abgelehnte
  /// Aktivität kommen als [ShareOutcome.copied] oder [ShareOutcome.failed]
  /// zurück. Was dann zu sagen ist, entscheidet die Oberfläche.
  Future<ShareOutcome> share(ShareMessage message);
}

/// Der Standard ohne Plattform: teilt nichts und sagt das.
///
/// [ShareOutcome.failed] und nicht stilles [ShareOutcome.opened], damit ein
/// Test ohne Override nicht glaubt, es sei geteilt worden.
const LinkSharer unavailableLinkSharer = _UnavailableLinkSharer();

final class _UnavailableLinkSharer implements LinkSharer {
  const _UnavailableLinkSharer();

  @override
  Future<ShareOutcome> share(ShareMessage message) async => ShareOutcome.failed;
}
