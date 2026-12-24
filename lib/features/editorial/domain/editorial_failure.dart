import 'package:fact_app/features/editorial/domain/review_photo.dart';

/// Warum etwas auf der Redaktionsseite nicht ging.
enum EditorialFailureKind {
  /// Kein Konto oder keine Rolle.
  notAllowed,

  /// Schon entschieden, zurückgezogen oder gelöscht.
  gone,

  /// Zu weit weg von der Stadt.
  tooFar,

  /// Dem Server fehlt etwas für die Karte.
  incomplete,

  /// Der Server nimmt die Angaben so nicht an.
  refused,

  /// Kein Netz oder keine Antwort. Vielleicht ist es trotzdem angekommen.
  offline,

  /// Der Server kennt die Funktion noch nicht.
  notAvailableYet,

  /// Alles andere.
  unexpected,
}

/// Ein Fehlschlag der Redaktionsseite.
final class EditorialFailure implements Exception {
  /// Erzeugt ihn.
  const EditorialFailure(this.kind, {this.code, this.photoNow});

  /// Warum.
  final EditorialFailureKind kind;

  /// Der Code des Servers, für die Diagnose.
  final String? code;

  /// Wie ein Foto jetzt steht, über das schon jemand entschieden hat.
  final ReviewPhotoState? photoNow;

  @override
  String toString() => 'EditorialFailure(${kind.name}, $code)';
}
