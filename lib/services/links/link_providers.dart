/// Der Zugang zum Öffnen von Webadressen als Riverpod-Komposition (ADR-005).
///
/// Dieselbe Bauform wie `toneServiceProvider`: der Provider steht neben dem
/// Vertrag, nicht bei einem Verbraucher, weil Profil und Registrierung ihn
/// beide brauchen.
library;

import 'package:fact_app/services/links/link_opener.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Womit die App Webadressen öffnet.
///
/// Der Standard ist [unavailableLinkOpener], weil `flutter test` keinen
/// Plattformkanal hat. Die echte Fassung setzt `lib/app/bootstrap.dart` per
/// Override ein.
final Provider<LinkOpener> linkOpenerProvider = Provider<LinkOpener>(
  (ref) => unavailableLinkOpener,
);
