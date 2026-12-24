import 'dart:typed_data';

import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';

/// Der Server-Vertrag für Fotos in der Redaktion (P127, F11).
///
/// Alle Methoden werfen [EditorialFailure].
abstract interface class EditorialPhotoRepository {
  /// Alle Fotos, die auf eine Entscheidung warten, das Dringende zuerst.
  Future<List<ReviewPhoto>> photosToReview(String account);

  /// Die private Datei unter [path]. Sie bleibt im Arbeitsspeicher.
  Future<Uint8List> picture(String account, String path);

  /// Entscheidet über ein Foto. War jemand schneller, sagt
  /// [EditorialFailure.photoNow], wie es jetzt steht.
  Future<void> review(
    String account,
    PhotoReview review, {
    required String operation,
  });
}

/// Der Standard ohne Adapter. Er stellt keine Anfrage.
const EditorialPhotoRepository unavailableEditorialPhotoRepository =
    _UnavailableEditorialPhotoRepository();

class _UnavailableEditorialPhotoRepository implements EditorialPhotoRepository {
  const _UnavailableEditorialPhotoRepository();

  static const EditorialFailure _failure = EditorialFailure(
    EditorialFailureKind.notAvailableYet,
    code: 'editorial_photos_not_configured',
  );

  @override
  Future<List<ReviewPhoto>> photosToReview(String account) async =>
      throw _failure;

  @override
  Future<Uint8List> picture(String account, String path) async =>
      throw _failure;

  @override
  Future<void> review(
    String account,
    PhotoReview review, {
    required String operation,
  }) async => throw _failure;
}

/// Die halbe Arbeit an Fotos am Gerät, je Konto.
abstract interface class PhotoWorkStore {
  /// Alles von [account].
  Map<String, PhotoWork> read(String account);

  /// Ersetzt alles von [account]. Leer heißt weg.
  Future<void> write(String account, Map<String, PhotoWork> works);
}

/// Der Standard: hält bis zum Ende der App.
final class InMemoryPhotoWorkStore implements PhotoWorkStore {
  final Map<String, Map<String, PhotoWork>> _works =
      <String, Map<String, PhotoWork>>{};

  @override
  Map<String, PhotoWork> read(String account) =>
      Map<String, PhotoWork>.of(_works[account] ?? const <String, PhotoWork>{});

  @override
  Future<void> write(String account, Map<String, PhotoWork> works) async =>
      _works[account] = Map<String, PhotoWork>.of(works);
}
