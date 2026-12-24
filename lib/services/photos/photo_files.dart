/// Wo fertige Fotos liegen, bis die Geschichte abgeschickt ist (P127, F7).
library;

import 'dart:typed_data';

/// Die Ablage im privaten Ordner der App, je Konto getrennt.
///
/// Nicht im Zwischenspeicher, den räumt das System, und nicht in der
/// Cloud-Sicherung des Handys. Was hier liegt, ist schon aufbereitet und trägt
/// keine Angaben mehr außer dem Bild.
abstract interface class PhotoFiles {
  /// Legt [jpeg] für [account] ab und nennt den Namen der Datei. Den Namen
  /// merkt sich der Entwurf, nicht den Pfad: der ändert sich auf iOS mit jeder
  /// Aktualisierung der App. Scheitert mit `PhotoFailure`, dann liegt nichts da.
  Future<String> keep(String account, Uint8List jpeg);

  /// Der Inhalt von [file], `null` wenn es sie nicht mehr gibt.
  Future<Uint8List?> read(String account, String file);

  /// Löscht [file]. Eine schon gelöschte ist kein Fehler.
  Future<void> delete(String account, String file);

  /// Löscht alles von [account].
  Future<void> deleteAll(String account);

  /// Räumt beim Start auf: alles, was [inUse] für sein Konto nicht nennt, und
  /// jedes gewählte Foto, das beim Zuschneiden liegen blieb.
  Future<void> sweep(String? Function(String account) inUse);
}

/// Der untätige Standard: es liegt nichts da, und nichts lässt sich ablegen.
const PhotoFiles unavailablePhotoFiles = _UnavailablePhotoFiles();

final class _UnavailablePhotoFiles implements PhotoFiles {
  const _UnavailablePhotoFiles();

  @override
  Future<String> keep(String account, Uint8List jpeg) async =>
      throw UnsupportedError('photo_files_not_configured');

  @override
  Future<Uint8List?> read(String account, String file) async => null;

  @override
  Future<void> delete(String account, String file) async {}

  @override
  Future<void> deleteAll(String account) async {}

  @override
  Future<void> sweep(String? Function(String account) inUse) async {}
}
