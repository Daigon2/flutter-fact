/// Was hinter einer Karte steht (P168): eine Tour oder ein Thema
/// beziehungsweise Viertel. Vorschlag, die echten Tabellen gibt es noch nicht.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// Eine fertige Tour zum Ansehen.
final class TourDetail {
  /// Erzeugt die Tour.
  TourDetail({
    required this.id,
    required this.title,
    required this.question,
    required this.minutes,
    required this.lengthMeters,
    required this.start,
    required this.end,
    Iterable<String> stops = const <String>[],
    Iterable<DiscoverItem> next = const <DiscoverItem>[],
    this.pictureId,
  }) : stops = List<String>.unmodifiable(stops),
       next = List<DiscoverItem>.unmodifiable(next);

  /// Die Kennung.
  final String id;

  /// Der Titel in der Sprache der App.
  final String title;

  /// Die Leitfrage.
  final String question;

  /// Die Kennung eines mitgelieferten Stadtbilds, `null` ohne.
  final String? pictureId;

  /// Dauer in Minuten.
  final int minutes;

  /// Länge in Metern.
  final int lengthMeters;

  /// Wo es losgeht.
  final String start;

  /// Wo es endet.
  final String end;

  /// Die Halte in ihrer Reihenfolge, nur Namen.
  final List<String> stops;

  /// Kandidaten für „Weiter“.
  final List<DiscoverItem> next;
}

/// Ein Thema oder ein Viertel.
final class TopicDetail {
  /// Erzeugt es.
  TopicDetail({
    required this.id,
    required this.title,
    required this.question,
    Iterable<DiscoverItem> stories = const <DiscoverItem>[],
    Iterable<DiscoverItem> tours = const <DiscoverItem>[],
    Iterable<DiscoverItem> next = const <DiscoverItem>[],
    this.pictureId,
  }) : stories = List<DiscoverItem>.unmodifiable(stories),
       tours = List<DiscoverItem>.unmodifiable(tours),
       next = List<DiscoverItem>.unmodifiable(next);

  /// Die Kennung.
  final String id;

  /// Der Titel in der Sprache der App.
  final String title;

  /// Die Leitfrage.
  final String question;

  /// Die Kennung eines mitgelieferten Stadtbilds, `null` ohne.
  final String? pictureId;

  /// Die Geschichten.
  final List<DiscoverItem> stories;

  /// Die Touren dazu.
  final List<DiscoverItem> tours;

  /// Kandidaten für „Weiter“.
  final List<DiscoverItem> next;
}
