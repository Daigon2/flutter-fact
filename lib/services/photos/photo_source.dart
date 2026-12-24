/// Woher ein eigenes Foto kommt: Kamera oder Auswahl des Systems (P127, F6).
///
/// Nur `lib/services/photos/` kennt `image_picker` (Regel 31). Der Rest der App
/// spricht mit [PhotoSource] und weiß weder von Kanälen noch von Erlaubnissen.
library;

/// Warum ein Foto nicht dazukam.
enum PhotoTrouble {
  /// Jemand hat es sich anders überlegt. Kein Fehler, die App sagt dazu nichts.
  cancelled,

  /// Die Kamera ist gesperrt, und Einstellungen der App helfen nicht, zum
  /// Beispiel bei der Kindersicherung von iOS.
  denied,

  /// Die Kamera ist für FACT ausgeschaltet. Nur die Einstellungen ändern das;
  /// iOS fragt kein zweites Mal.
  deniedForever,

  /// Hier gibt es keine Kamera.
  noCamera,

  /// Kein lesbares Bild: leer, halb übertragen oder gar kein Bild.
  unreadable,

  /// Die kurze Seite hat weniger als 600 Punkte.
  tooSmall,

  /// Datei oder Bild größer, als ein Handy es sicher öffnet.
  tooLarge,

  /// Das Foto ließ sich nicht ablegen, meist weil der Speicher voll ist.
  notSaved,
}

/// Der einzige Fehler, den die Fotodienste werfen. Er nennt keinen Pfad und
/// keine Ursache: beides könnte in einen Absturzbericht geraten.
final class PhotoFailure implements Exception {
  /// Erzeugt den Fehler.
  const PhotoFailure(this.trouble);

  /// Was los war.
  final PhotoTrouble trouble;

  @override
  String toString() => 'PhotoFailure(${trouble.name})';
}

/// Ein gewähltes Foto, unverändert, wie Kamera oder Mediathek es liefern.
///
/// Darin stehen noch Aufnahmeort und Kamera. Die Datei verlässt das Handy nie;
/// hinaus geht nur, was `PhotoPreparer` daraus neu zeichnet. Wer eines bekommt,
/// gibt es mit [PhotoSource.discard] wieder her.
final class PickedPhoto {
  /// Erzeugt es.
  const PickedPhoto(this.path);

  /// Wo die Datei liegt.
  final String path;

  @override
  bool operator ==(Object other) => other is PickedPhoto && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// Kamera und Mediathek.
abstract interface class PhotoSource {
  /// Öffnet die Kamera. Scheitert nur mit [PhotoFailure].
  Future<PickedPhoto> take();

  /// Öffnet die Auswahl des Systems. Dafür braucht die App keine Erlaubnis: sie
  /// sieht nur das eine Bild. Scheitert nur mit [PhotoFailure].
  Future<PickedPhoto> choose();

  /// Holt ein Foto, das ankam, während Android die App beendet hatte, oder
  /// `null`. Wer es holt, muss es nehmen: ein zweites Mal kommt es nicht.
  Future<PickedPhoto?> recoverLost();

  /// Löscht die gewählte Datei. Eine schon gelöschte ist kein Fehler.
  Future<void> discard(PickedPhoto photo);
}

/// Der untätige Standard: `flutter test` hat keinen Plattformkanal.
const PhotoSource unavailablePhotoSource = _UnavailablePhotoSource();

final class _UnavailablePhotoSource implements PhotoSource {
  const _UnavailablePhotoSource();

  @override
  Future<PickedPhoto> take() async =>
      throw const PhotoFailure(PhotoTrouble.noCamera);

  @override
  Future<PickedPhoto> choose() async =>
      throw const PhotoFailure(PhotoTrouble.unreadable);

  @override
  Future<PickedPhoto?> recoverLost() async => null;

  @override
  Future<void> discard(PickedPhoto photo) async {}
}
