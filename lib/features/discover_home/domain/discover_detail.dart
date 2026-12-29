/// Was hinter einer Karte steht (P168): eine Tour oder ein Thema
/// beziehungsweise Viertel. Vorschlag, die echten Tabellen gibt es noch nicht.
library;

import 'package:fact_app/features/discover_home/domain/discover_content.dart';

/// Ein Halt einer gehbaren Tour: eine Geschichte, dazu höchstens eine Zeile
/// in der Sprache der App.
typedef DiscoverWalkStop = ({int factId, String? line});

/// Start oder Ziel einer gehbaren Tour.
typedef DiscoverPlace = ({String name, double latitude, double longitude});

/// Was zum Gehen einer Tour nötig ist (P170).
typedef DiscoverWalk = ({
  List<DiscoverWalkStop> stops,
  DiscoverPlace start,
  DiscoverPlace goal,
});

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
    this.walk,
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

  /// Womit man die Tour gehen kann, `null` bei den Beispieltouren: Ihre Halte
  /// haben keine Geschichten.
  final DiscoverWalk? walk;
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
