/// Der Zugang zum Teilen als Riverpod-Komposition (ADR-005).
///
/// Dieselbe Bauform wie `linkOpenerProvider`: der Provider steht neben dem
/// Vertrag, nicht bei einem Verbraucher, weil Akte und Tagesgeschichte ihn
/// beide brauchen.
library;

import 'package:fact_app/services/share/link_sharer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Womit die App teilt.
///
/// Der Standard ist [unavailableLinkSharer], weil `flutter test` keinen
/// Plattformkanal hat. Die echte Fassung setzt `lib/app/bootstrap.dart` per
/// Override ein.
final Provider<LinkSharer> linkSharerProvider = Provider<LinkSharer>(
  (ref) => unavailableLinkSharer,
);
