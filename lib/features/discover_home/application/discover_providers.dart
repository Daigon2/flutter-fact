/// Die Provider von „Entdecken“. Echte Umsetzungen setzt `bootstrap.dart` ein.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discover_home/domain/live_content.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Woher der Inhalt kommt.
final Provider<DiscoverRepository> discoverRepositoryProvider =
    Provider<DiscoverRepository>((ref) => noDiscoverRepository);

/// Wo die Mischung liegt.
final Provider<DiscoverMixStore> discoverMixStoreProvider =
    Provider<DiscoverMixStore>((ref) => InMemoryDiscoverMixStore());

/// Die Uhr, in Tests fest.
final Provider<DateTime Function()> discoverClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Was die Seite für eine Stadt und Sprache zeigt.
final discoverContentProvider =
    FutureProvider.family<
      DiscoverContent,
      ({String? citySlug, String languageCode})
    >(
      (ref, key) => ref
          .watch(discoverRepositoryProvider)
          .load(citySlug: key.citySlug, languageCode: key.languageCode),
    );

/// Was es je Sprache schon echt gibt (P171). Die Quellen kennt nur
/// `lib/app/`, ohne sie bleibt alles beim Beispiel.
final discoverLiveProvider = Provider.autoDispose.family<DiscoverLive, String>(
  (ref, languageCode) => const DiscoverLive(),
);

/// Die Kandidaten für „Weiter“ unter einer Geschichte, je Sprache.
final discoverStoryNextProvider = FutureProvider.autoDispose
    .family<List<DiscoverItem>, String>(
      (ref, languageCode) => ref
          .watch(discoverRepositoryProvider)
          .loadStoryNext(languageCode: languageCode),
    );

/// Kennung und Sprache einer Detailseite.
typedef DiscoverDetailKey = ({String id, String languageCode});

/// Eine Tour, `null`, wenn es sie nicht gibt.
final discoverTourProvider = FutureProvider.autoDispose
    .family<TourDetail?, DiscoverDetailKey>(
      (ref, key) => ref
          .watch(discoverRepositoryProvider)
          .loadTour(key.id, languageCode: key.languageCode),
    );

/// Ein Thema, `null`, wenn es es nicht gibt.
final discoverTopicProvider = FutureProvider.autoDispose
    .family<TopicDetail?, DiscoverDetailKey>(
      (ref, key) => ref
          .watch(discoverRepositoryProvider)
          .loadTopic(key.id, languageCode: key.languageCode),
    );

/// Ein Viertel, `null`, wenn es es nicht gibt.
final discoverDistrictProvider = FutureProvider.autoDispose
    .family<TopicDetail?, DiscoverDetailKey>(
      (ref, key) => ref
          .watch(discoverRepositoryProvider)
          .loadDistrict(key.id, languageCode: key.languageCode),
    );

/// Die Mischungsnummer. Der erste Zugriff zählt als Besuch.
final NotifierProvider<DiscoverMixNotifier, int> discoverMixProvider =
    NotifierProvider<DiscoverMixNotifier, int>(DiscoverMixNotifier.new);

/// Besitzer von [discoverMixProvider].
class DiscoverMixNotifier extends Notifier<int> {
  @override
  int build() {
    final DiscoverMix next = mixOnVisit(
      ref.watch(discoverMixStoreProvider).read(),
      now: ref.watch(discoverClockProvider)(),
    );
    _remember(next);
    return next.number;
  }

  /// Wo der Inhalt gerade zu sehen ist. Reiter und Blatt stehen zugleich im
  /// Baum und überlappen sich beim Überblenden, das ist ein Besuch.
  final Set<Object> _viewers = <Object>{};

  /// Bei [viewer] ist der Inhalt zu sehen.
  void enter(Object viewer) {
    if (ref.mounted && _viewers.add(viewer) && _viewers.length == 1) {
      _apply(mixOnVisit(_stored, now: _now));
    }
  }

  /// Bei [viewer] nicht mehr. War es der letzte, läuft ab jetzt die Pause.
  void exit(Object viewer) {
    if (ref.mounted && _viewers.remove(viewer) && _viewers.isEmpty) {
      _apply(DiscoverMix(number: state, seenAt: _now));
    }
  }

  /// Von Hand neu mischen.
  void reshuffle() => _apply(reshuffledMix(_stored, now: _now));

  DiscoverMix? get _stored => ref.read(discoverMixStoreProvider).read();

  DateTime get _now => ref.read(discoverClockProvider)();

  void _apply(DiscoverMix mix) {
    state = mix.number;
    _remember(mix);
  }

  void _remember(DiscoverMix mix) => reportDetached(
    ref.read(discoverMixStoreProvider).write(mix),
    origin: 'discover_home.mix',
  );
}
