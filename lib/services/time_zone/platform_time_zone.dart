import 'package:flutter/services.dart';

/// Die IANA-Zone des Geräts, etwa `Europe/Berlin` (P64).
///
/// Dart selbst kennt nur Abkürzung und Versatz (`DateTime.timeZoneName`
/// liefert `CET` oder `MEZ`), die Daily-Funktionen des Servers wollen aber
/// einen IANA-Namen. Den liefert die Plattform über diesen Kanal:
/// `TimeZone.getDefault().id` in `MainActivity.kt`, `TimeZone.current
/// .identifier` in `AppDelegate.swift`. Ein eigenes Paket braucht es dafür
/// nicht.
///
/// `null`, wenn die Plattform nicht antwortet (Tests, ein Desktop-Lauf) oder
/// etwas anderes als Text schickt.
class PlatformTimeZone {
  /// Erzeugt den Leser über [channel].
  const PlatformTimeZone({this.channel = const MethodChannel(channelName)});

  /// Der Name des Kanals, auf beiden Plattformen gleich.
  static const String channelName = 'fact/time_zone';

  /// Die Methode, die die Zone liefert.
  static const String method = 'current';

  /// Der Kanal.
  final MethodChannel channel;

  /// Liest die Zone.
  Future<String?> read() async {
    try {
      final Object? zone = await channel.invokeMethod<Object?>(method);
      return zone is String && zone.isNotEmpty ? zone : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
