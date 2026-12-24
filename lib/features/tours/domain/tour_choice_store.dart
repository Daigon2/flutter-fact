/// Wo die letzte Wahl von Highlights und Themen am Gerät liegt.
library;

import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';

/// Speicher mit genau einem Platz.
abstract interface class TourChoiceStore {
  /// Die letzte Wahl, `null` ohne lesbaren Eintrag.
  TourChoice? read();

  /// Ersetzt die letzte Wahl durch [choice].
  Future<void> write(TourChoice choice);
}

/// Flüchtige Umsetzung für Tests und als Standard ohne Gerätespeicher.
final class InMemoryTourChoiceStore implements TourChoiceStore {
  TourChoice? _choice;

  @override
  TourChoice? read() => _choice;

  @override
  Future<void> write(TourChoice choice) async => _choice = choice;
}
