import 'dart:typed_data';

import 'package:fact_app/features/facts/domain/entities/user_photo.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';

/// Woher das Foto zu einer Geschichte kommt (P127, F14).
///
/// `null` heißt: es gibt keines, und eine Wiederholung ändert daran nichts. Für
/// alles, was später gelingen kann, werfen beide [UserPhotoFailure].
abstract interface class UserPhotoRepository {
  /// Das Foto zu [id].
  Future<UserPhoto?> of(FactId id);

  /// Die Datei unter [path].
  Future<Uint8List?> picture(String path);
}

/// Das Foto war nicht zu holen.
final class UserPhotoFailure implements Exception {
  /// [code] ist kurz und nennt weder Adresse noch Kennung: er kann in einem
  /// Fehlerbericht landen.
  const UserPhotoFailure(this.code);

  /// Für die Diagnose.
  final String code;

  @override
  String toString() => 'UserPhotoFailure($code)';
}

/// Der Standard: kein Foto und keine Anfrage. Er gilt auch, solange der
/// Schalter aus ist.
const UserPhotoRepository unavailableUserPhotoRepository =
    _UnavailableUserPhotoRepository();

final class _UnavailableUserPhotoRepository implements UserPhotoRepository {
  const _UnavailableUserPhotoRepository();

  @override
  Future<UserPhoto?> of(FactId id) async => null;

  @override
  Future<Uint8List?> picture(String path) async => null;
}
