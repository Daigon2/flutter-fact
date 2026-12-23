/// Wo der Vorschlag oder der laufende Rundgang am Gerät liegt.
library;

import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';

/// Speicher mit genau einem Platz.
abstract interface class ActiveTourStore {
  /// Der gespeicherte Stand. `null` heißt keiner, oder er war unlesbar und ist
  /// verworfen; das zweite meldet die Umsetzung an die Diagnose.
  SavedTour? read();

  /// Ersetzt den gespeicherten Stand durch [tour].
  ///
  /// [write] und [clear] wirken in der Reihenfolge der Aufrufe, auch ohne
  /// `await`. Ein hängendes Schreiben holt also nichts zurück, was danach
  /// gelöscht wurde.
  Future<void> write(SavedTour tour);

  /// Löscht den Stand. Ohne Stand passiert nichts.
  Future<void> clear();
}

/// Flüchtige Umsetzung für Tests und als Standard ohne Gerätespeicher.
final class InMemoryActiveTourStore implements ActiveTourStore {
  SavedTour? _tour;

  @override
  SavedTour? read() => _tour;

  @override
  Future<void> write(SavedTour tour) async => _tour = tour;

  @override
  Future<void> clear() async => _tour = null;
}
