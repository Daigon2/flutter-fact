/// Was vom Rundgang am Gerät liegt: ein Vorschlag oder ein Rundgang, nie
/// beides (`nv1-rundgang.md` 4b).
library;

import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';

/// Der gespeicherte Stand.
sealed class SavedTour {
  const SavedTour();

  /// Version der gespeicherten Form. Eine andere wird verworfen.
  static const int version = 1;

  /// Liest einen gespeicherten Stand, `null` bei jeder kaputten Form.
  static SavedTour? tryFromPayload(Object? payload) {
    if (payload case <Object?, Object?>{
      'version': version,
      'kind': final Object? kind,
      'content': final Object? content,
    }) {
      return switch (kind) {
        _proposalKind => SavedTourProposal._tryFrom(content),
        _runKind => SavedTourRun._tryFrom(content),
        _ => null,
      };
    }
    return null;
  }

  static const String _proposalKind = 'proposal';
  static const String _runKind = 'run';

  /// Ob der Stand beim Öffnen still verschwindet.
  bool isExpiredAt(DateTime now);

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'version': version,
    'kind': switch (this) {
      SavedTourProposal() => _proposalKind,
      SavedTourRun() => _runKind,
    },
    'content': _content(),
  };

  Map<String, Object?> _content();
}

/// Ein Vorschlag, mit dem noch niemand losgegangen ist. Er gilt 24 Stunden.
final class SavedTourProposal extends SavedTour {
  /// Erzeugt den Stand.
  const SavedTourProposal({
    required this.start,
    required this.minutes,
    required this.topics,
    required this.stops,
    required this.removed,
    required this.changedAt,
    this.hasHighlights = false,
  });

  static SavedTourProposal? _tryFrom(Object? content) {
    if (content is! Map<Object?, Object?>) {
      return null;
    }
    final TourStart? start = TourStart.tryFromPayload(content['start']);
    final Object? minutes = content['minutes'];
    final Object? topics = content['topics'];
    // Vorschläge von vor P133 haben das Feld nicht.
    final Object hasHighlights = content['highlights'] ?? false;
    final List<int>? stops = tryTourFactIds(content['stops']);
    final List<int>? removed = tryTourFactIds(content['removed']);
    final DateTime? changedAt = tryTourTime(content['changedAt']);
    if (start == null ||
        minutes is! int ||
        topics is! List<Object?> ||
        topics.any((Object? topic) => topic is! String) ||
        hasHighlights is! bool ||
        stops == null ||
        !isTourStopList(stops) ||
        removed == null ||
        changedAt == null) {
      return null;
    }
    return SavedTourProposal(
      start: start,
      minutes: minutes,
      topics: topics.cast<String>(),
      hasHighlights: hasHighlights,
      stops: stops,
      removed: removed,
      changedAt: changedAt,
    );
  }

  static const Duration _kept = Duration(hours: 24);

  /// Wo es losgehen soll. Der Suchtext steht hier nie.
  final TourStart start;

  /// Die gewünschte Zeit.
  final int minutes;

  /// Die Namen der gewählten Themen.
  final List<String> topics;

  /// Ob Highlights gewählt waren. Welche es sind, sagt die Liste der App.
  final bool hasHighlights;

  /// Die Fakten der Stopps in Gehreihenfolge.
  final List<int> stops;

  /// Was jemand entfernt hat.
  final List<int> removed;

  /// Wann der Vorschlag zuletzt geändert wurde, in UTC.
  final DateTime changedAt;

  @override
  bool isExpiredAt(DateTime now) => now.difference(changedAt) > _kept;

  @override
  Map<String, Object?> _content() => <String, Object?>{
    'start': start.toPayload(),
    'minutes': minutes,
    'topics': topics,
    'highlights': hasHighlights,
    'stops': stops,
    'removed': removed,
    'changedAt': changedAt.toIso8601String(),
  };
}

/// Ein laufender oder beendeter Rundgang.
final class SavedTourRun extends SavedTour {
  /// Erzeugt den Stand.
  const SavedTourRun(this.run);

  static SavedTourRun? _tryFrom(Object? content) {
    final TourRun? run = TourRun.tryFromPayload(content);
    return run == null ? null : SavedTourRun(run);
  }

  /// Der Rundgang.
  final TourRun run;

  @override
  bool isExpiredAt(DateTime now) => run.isExpiredAt(now);

  @override
  Map<String, Object?> _content() => run.toPayload();
}
