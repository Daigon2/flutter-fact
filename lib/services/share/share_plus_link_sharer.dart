/// [LinkSharer] auf `share_plus`, P94.
///
/// ## Vier Entscheidungen, im Quelltext von `share_plus 13.3.1` nachgelesen
///
/// 1. **Text mit Link, nicht `ShareParams.uri`.** `SharePlus.share` wirft
///    einen `ArgumentError`, wenn `uri` und `text` zusammen kommen
///    (`share_plus.dart`, „uri and text cannot be provided at the same
///    time“). Mit `uri` allein holt iOS die Seite ab und zeigt ihre
///    Vorschau, und genau diese Seite liefert die Website noch nicht aus
///    (J80). Der Text kommt in jeder Ziel-App an, mit dem Satz davor.
/// 2. **`subject` ist der Satz ohne Link.** Mail-Programme machen daraus den
///    Betreff; andere Ziele übergehen ihn.
/// 3. **Scheitert das Menü, kommt der Text in die Zwischenablage**, wie in
///    der PWA ohne `navigator.share` (`screen-fact.jsx:318-324`,
///    `daily-story.jsx:664-665`). Die Zwischenablage ist Flutter selbst
///    (`Clipboard`), kein weiteres Paket.
///
/// 4. **Das Bild geht als Daten hinein (P131f).** `share_plus` legt es selbst
///    in den Zwischenspeicher der App, den das System aufräumt. Scheitert
///    das (kein Platz, Ziel nimmt keine Bilder), geht das Menü ohne Bild auf.
///
/// `ShareResultStatus.dismissed` und `.unavailable` gelten beide als
/// [ShareOutcome.opened]: das Menü war da, mehr muss die App nicht wissen.
library;

import 'package:fact_app/services/share/link_sharer.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

/// Das Teilen, wie `SharePlus.instance.share` es anbietet.
typedef ShareFunction = Future<void> Function(ShareParams params);

/// Das Kopieren in die Zwischenablage.
typedef CopyFunction = Future<void> Function(String text);

/// [LinkSharer] über `share_plus`.
final class SharePlusLinkSharer implements LinkSharer {
  /// Erzeugt den Adapter.
  ///
  /// `share` und `copy` sind überschreibbar, damit ein Test den
  /// Plattformkanal nicht braucht; ohne Angabe ruft der Adapter
  /// `SharePlus.instance.share` und `Clipboard.setData`.
  const SharePlusLinkSharer({
    this._share = _sharePlus,
    this._copy = _clipboard,
  });

  final ShareFunction _share;
  final CopyFunction _copy;

  static Future<void> _sharePlus(ShareParams params) async {
    await SharePlus.instance.share(params);
  }

  static Future<void> _clipboard(String text) =>
      Clipboard.setData(ClipboardData(text: text));

  @override
  Future<ShareOutcome> share(ShareMessage message) async {
    final String body = message.body;
    for (final ShareImage? image in <ShareImage?>[?message.image, null]) {
      try {
        await _share(
          ShareParams(
            text: body,
            subject: message.text,
            sharePositionOrigin: message.origin,
            files: image == null
                ? null
                : <XFile>[XFile.fromData(image.png, mimeType: 'image/png')],
            fileNameOverrides: image == null ? null : <String>[image.name],
          ),
        );
        return ShareOutcome.opened;
      } on Object {
        // Absichtlich alles, wie beim Link-Dienst: ein fehlender Kanal kommt
        // als `MissingPluginException`, eine fehlende Aktivität als
        // `PlatformException`. Ein Menü, das nicht aufgeht, ist kein Grund,
        // den Bildschirm mitzunehmen.
      }
    }
    try {
      await _copy(body);
      return ShareOutcome.copied;
    } on Object {
      return ShareOutcome.failed;
    }
  }
}
