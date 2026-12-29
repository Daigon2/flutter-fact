/// Die Verträge von „Entdecken“: der Inhalt der Seite und die gemerkte
/// Mischung. Vorschlag, die echten Tabellen gibt es noch nicht.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/remix_rule.dart';

/// Woher der Inhalt kommt.
abstract interface class DiscoverRepository {
  /// Der Inhalt für die Stadt [citySlug] (`null`: keine gewählt) in der
  /// Sprache [languageCode].
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  });

  /// Die Kandidaten für „Weiter“ unter einer Geschichte.
  Future<List<DiscoverItem>> loadStoryNext({required String languageCode});

  /// Die Tour [id], `null`, wenn es sie nicht gibt.
  Future<TourDetail?> loadTour(String id, {required String languageCode});

  /// Das Thema [id], `null`, wenn es es nicht gibt.
  Future<TopicDetail?> loadTopic(String id, {required String languageCode});

  /// Das Viertel [id], `null`, wenn es es nicht gibt.
  Future<TopicDetail?> loadDistrict(String id, {required String languageCode});
}

/// Der untätige Standard: nichts zu zeigen.
const DiscoverRepository noDiscoverRepository = _NoDiscoverRepository();

final class _NoDiscoverRepository implements DiscoverRepository {
  const _NoDiscoverRepository();

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) async => DiscoverContent();

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async => const <DiscoverItem>[];

  @override
  Future<TourDetail?> loadTour(
    String id, {
    required String languageCode,
  }) async => null;

  @override
  Future<TopicDetail?> loadTopic(
    String id, {
    required String languageCode,
  }) async => null;

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) async => null;
}

/// Merkt die Mischung am Gerät, damit kurzes Schließen nichts ändert.
abstract interface class DiscoverMixStore {
  /// Der gemerkte Stand, `null` ohne.
  DiscoverMix? read();

  /// Merkt [mix].
  Future<void> write(DiscoverMix mix);
}

/// Flüchtig, für Tests und als Standard.
final class InMemoryDiscoverMixStore implements DiscoverMixStore {
  /// Erzeugt den Speicher.
  InMemoryDiscoverMixStore([this._mix]);

  DiscoverMix? _mix;

  @override
  DiscoverMix? read() => _mix;

  @override
  Future<void> write(DiscoverMix mix) async => _mix = mix;
}
