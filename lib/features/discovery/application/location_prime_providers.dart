/// Die zwei Größen, die die Komposition zur Erklärkarte beisteuert (P36).
library;

import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo `fact_loc_primed` liegt. Flüchtig, bis `bootstrap()` den Speicher des
/// Geräts einsetzt, wie `mapOrientationStoreProvider`.
final locationPrimeStoreProvider = Provider<LocationPrimeStore>(
  (ref) => InMemoryLocationPrimeStore(),
);

/// Ob die Erklärkarte zurückgehalten wird, weil das Tutorial noch kommen kann.
///
/// Die Quelle wartet auf `mapTourDone` (`screen-map.jsx:2253`, `:5856`). Das
/// Tutorial liegt in `lib/app/onboarding/`, und ein Feature sieht die
/// Komposition nicht; deshalb steht hier nur die Frage, und `bootstrap.dart`
/// beantwortet sie, wie `collectionSignedInProvider`. Der Standard `false`
/// zeigt die Karte sofort.
final locationPrimeHeldProvider = Provider<bool>((ref) => false);
