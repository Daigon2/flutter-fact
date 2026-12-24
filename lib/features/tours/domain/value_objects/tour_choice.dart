/// Was jemand beim letzten Rundgang sehen wollte
/// (`docs/rebuild/p133-einrichten.md`, Abschnitt 5).
///
/// Kein Ort und keine Zeit, nur die Wahl.
final class TourChoice {
  /// Erzeugt die Wahl.
  const TourChoice({required this.hasHighlights, required this.topics});

  /// Liest eine gespeicherte Wahl, `null` bei jeder kaputten Form.
  static TourChoice? tryFromPayload(Object? payload) => switch (payload) {
    {
      'highlights': final bool hasHighlights,
      'topics': final List<Object?> topics,
    }
        when topics.every((Object? topic) => topic is String) =>
      TourChoice(
        hasHighlights: hasHighlights,
        topics: topics.cast<String>().toSet(),
      ),
    _ => null,
  };

  /// Ob Highlights gewählt waren.
  final bool hasHighlights;

  /// Die Namen der gewählten Themen. Leer heißt keines.
  final Set<String> topics;

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'highlights': hasHighlights,
    'topics': topics.toList(),
  };

  @override
  bool operator ==(Object other) =>
      other is TourChoice &&
      other.hasHighlights == hasHighlights &&
      other.topics.length == topics.length &&
      other.topics.containsAll(topics);

  @override
  int get hashCode =>
      Object.hash(hasHighlights, Object.hashAllUnordered(topics));
}
