/// Reiseliste, Fortsetzen, Zeitzone und was das Vollbild von anderen Features
/// wissen muss (P64).
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/daily_resume.dart';
import 'package:fact_app/features/daily/domain/daily_time_zone.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/daily/domain/trip_wishlist.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ── Andere Features, über die App-Komposition ────────────────────────────

/// Eine Stadt, wie das Vollbild sie braucht.
final class DailyCityInfo {
  /// Erzeugt den Eintrag.
  const DailyCityInfo({
    required this.name,
    this.names = const <String, String>{},
    this.hasIntro = false,
    this.pictureAsset,
    this.gradientStart = 0xFF5C4A30,
    this.gradientEnd = 0xFFA08860,
  });

  /// Der Grundname.
  final String name;

  /// Name je Sprachkürzel.
  final Map<String, String> names;

  /// Hat die Stadt ein Willkommens-Intro? Nur dann „Mehr über …“
  /// (`daily-story.jsx:596`).
  final bool hasIntro;

  /// Das Stadtbild im Bundle, `null` ohne eigenes Bild (P95).
  final String? pictureAsset;

  /// Der Verlauf hinter dem Bild, ARGB. Vorgabe ist der der Quelle für
  /// Städte ohne Intro (`dailyCityVisual`, `daily-story.jsx:121`).
  final int gradientStart;

  /// Das Ende des Verlaufs, ARGB.
  final int gradientEnd;

  /// Der Name in [languageCode], sonst der Grundname.
  String nameIn(String languageCode) => names[languageCode] ?? name;
}

/// Die Städte nach Kennung (`app.cities`). `lib/app/daily/` setzt sie aus
/// `city` ein; ohne Eintrag zeigt das Vollbild keinen Stadtnamen.
final dailyCitiesProvider = Provider<Map<String, DailyCityInfo>>(
  (ref) => const <String, DailyCityInfo>{},
);

/// Die gesammelten Fakten des Kontos oder Gastes. `lib/app/daily/` setzt sie
/// aus `facts` ein, für „Hast du schon vor Ort gesammelt“.
final dailyCollectedFactIdsProvider = Provider<Set<int>>(
  (ref) => const <int>{},
);

// ── Reiseliste ───────────────────────────────────────────────────────────

/// Wo die Reiseliste liegt. `bootstrap.dart` setzt den Gerätespeicher ein.
final tripWishlistStoreProvider = Provider<TripWishlistStore>(
  (ref) => InMemoryTripWishlistStore(),
);

/// Die Reiseliste des Gastes oder des angemeldeten Kontos.
final tripWishlistProvider = NotifierProvider<TripWishlist, List<String>>(
  TripWishlist.new,
);

/// Besitzer von [tripWishlistProvider].
///
/// Meldet sich ein Gast an, wandert seine Liste ins Konto, wie seine Funde
/// (J2): danach liegt sie unter dem Schlüssel des Kontos, und das Abmelden
/// nimmt sie mit.
class TripWishlist extends Notifier<List<String>> {
  @override
  List<String> build() {
    final String? account = ref.watch(dailyAccountProvider);
    final TripWishlistStore store = ref.watch(tripWishlistStoreProvider);
    final List<String> own = store.read(account);
    if (account == null) {
      return own;
    }
    final List<String> guest = store.read(null);
    if (guest.isEmpty) {
      return own;
    }
    final List<String> merged = mergeTripLists(account: own, guest: guest);
    reportDetached(
      Future<void>(() async {
        await store.write(account, merged);
        await store.write(null, const <String>[]);
      }),
      origin: 'daily.trip_wishlist.handover',
    );
    return merged;
  }

  /// Merkt [cityId] oder nimmt sie heraus. Liefert, ob sie danach drin ist.
  Future<bool> toggle(String cityId) async {
    final List<String> next = toggleTripCity(state, cityId);
    state = next;
    await ref
        .read(tripWishlistStoreProvider)
        .write(ref.read(dailyAccountProvider), next);
    return next.contains(cityId);
  }
}

// ── Fortsetzen ───────────────────────────────────────────────────────────

/// Wo jemand im Vollbild zuletzt war, nur im Speicher. Ein Kontowechsel
/// beginnt leer.
final dailyResumeProvider = NotifierProvider<DailyResumeMemory, DailyResume?>(
  DailyResumeMemory.new,
);

/// Besitzer von [dailyResumeProvider].
class DailyResumeMemory extends Notifier<DailyResume?> {
  @override
  DailyResume? build() {
    ref.watch(dailyAccountProvider);
    return null;
  }

  /// Merkt [resume].
  void save(DailyResume resume) => state = resume;

  /// Merkt, dass das Vollbild um [now] geschlossen wurde.
  ///
  /// Wird der ganze Container abgebaut, ist dieser Speicher womöglich schon
  /// fort; dann gibt es nichts mehr zu merken.
  void closedAt(DateTime now) {
    if (ref.mounted) {
      state = state?.seenAt(now);
    }
  }
}

// ── Zeitzone ─────────────────────────────────────────────────────────────

/// Die IANA-Zone des Geräts, `null` wenn sie sich nicht lesen lässt.
/// `bootstrap.dart` setzt den Kanal zur Plattform ein.
final dailyDeviceZoneProvider = Provider<Future<String?> Function()>(
  (ref) =>
      () async => null,
);

/// Die zuletzt bestätigte Fassung der Zone je Konto.
final dailyZoneVersionStoreProvider = Provider<DailyZoneVersionStore>(
  (ref) => InMemoryDailyZoneVersionStore(),
);

/// Welche Zonen in diesem Lauf schon versucht wurden, je Konto. Ein Konflikt
/// oder eine Ablehnung wird so nicht bei jedem Öffnen wiederholt.
final _zoneAttemptsProvider = Provider<Set<String>>((ref) {
  ref.watch(dailyAccountProvider);
  return <String>{};
});

/// Lädt den Feed für [key]. Für ein Konto, dessen Gerät in einer anderen
/// Zone steht als der Server rechnet, wird die Zone gesetzt und der Feed neu
/// geholt, denn mit der Zone kann sich der Tag ändern.
///
/// Scheitert das Setzen, bleibt der erste Feed; das Vollbild läuft weiter.
Future<DailyFeed> loadDailyFeed(
  Ref ref,
  DailyKey key, {
  required Set<String> exclude,
}) async {
  final DailyRepository repository = ref.read(dailyRepositoryProvider);
  final Future<String?> Function() deviceZone = ref.read(
    dailyDeviceZoneProvider,
  );
  final DailyZoneVersionStore versions = ref.read(
    dailyZoneVersionStoreProvider,
  );
  final Set<String> attempts = ref.read(_zoneAttemptsProvider);
  final String Function() operationIds = ref.read(dailyOperationIdsProvider);

  final DailyFeed feed = await repository.feed(
    languageCode: key.languageCode,
    exclude: exclude,
  );
  final String? account = key.account;
  if (account == null) {
    // Gäste rechnen nach `Europe/Berlin`; setzen darf die Zone nur ein Konto
    // (D26).
    return feed;
  }
  final String? zone = dailyZoneToSet(
    deviceZone: await deviceZone(),
    serverZone: feed.timezone,
  );
  if (zone == null || !attempts.add('$account|$zone')) {
    return feed;
  }
  try {
    final int version = await repository.setTimezone(
      zone: zone,
      expectedVersion: versions.read(account) ?? 0,
      operationId: operationIds(),
    );
    await versions.write(account, version);
  } on DailyFailure {
    return feed;
  }
  return repository.feed(languageCode: key.languageCode, exclude: exclude);
}
