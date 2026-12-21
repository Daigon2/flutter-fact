/// [LinkOpener] auf `url_launcher`, P72.
///
/// ## Zwei Entscheidungen, beide im Quelltext des Pakets nachgelesen
///
/// 1. **Kein `canLaunchUrl` vorher.** Auf Android ab 11 antwortet es ohne
///    `<queries>`-Eintrag immer `false`, auf iOS verlangt es für jedes Schema
///    einen Eintrag in `LSApplicationQueriesSchemes`. `launchUrl` dagegen
///    startet die Aktivität direkt und fängt `ActivityNotFoundException`
///    selbst ab (`UrlLauncher.java:95-97` in `url_launcher_android 6.3.32`):
///    kein Browser heißt `false`, kein Absturz. Der Eintrag im Manifest steht
///    trotzdem da, wie die Paketbeschreibung es empfiehlt.
/// 2. **`LaunchMode.externalApplication`.** Der Standard öffnet https auf
///    Android in einem Custom Tab, und der braucht für die Paketsuche einen
///    eigenen `<queries>`-Eintrag, sonst fällt er still auf eine eingebaute
///    WebView zurück. Eine Datenschutzerklärung gehört in den Browser, in dem
///    man sie auch speichern und teilen kann.
library;

import 'package:fact_app/services/links/link_opener.dart';
import 'package:url_launcher/url_launcher.dart';

/// Die Startfunktion, wie `launchUrl` sie anbietet.
typedef LaunchFunction = Future<bool> Function(Uri uri, LaunchMode mode);

/// [LinkOpener] über `url_launcher`.
final class UrlLauncherLinkOpener implements LinkOpener {
  /// Erzeugt den Adapter.
  ///
  /// `launch` ist überschreibbar, damit ein Test den Plattformkanal nicht
  /// braucht; ohne Angabe ruft der Adapter `launchUrl`.
  ///
  /// Der Parameter heißt `_launch` wie beim Ton-Dienst, damit
  /// `prefer_initializing_formals` nicht anschlägt; am Aufrufer steht
  /// trotzdem `launch:`.
  const UrlLauncherLinkOpener({this._launch = _launchUrl});

  final LaunchFunction _launch;

  static Future<bool> _launchUrl(Uri uri, LaunchMode mode) =>
      launchUrl(uri, mode: mode);

  @override
  Future<bool> open(Uri address) async {
    try {
      return await _launch(address, LaunchMode.externalApplication);
    } on Object {
      // Absichtlich alles, wie beim Ton- und Sprachdienst: ein fehlender
      // Kanal kommt als `MissingPluginException`, eine fehlende Aktivität
      // auf Android als `PlatformException`. Eine Seite, die nicht aufgeht,
      // ist kein Grund, den Bildschirm mitzunehmen.
      return false;
    }
  }
}
