/// Der Zugang zu Kamera, Aufbereitung und Ablage als Riverpod-Komposition
/// (ADR-005). Die Standards sind untätig, weil `flutter test` keinen
/// Plattformkanal hat; die echten Fassungen setzt `lib/app/bootstrap.dart` ein.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/services/photos/photo_files.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kamera und Mediathek.
final Provider<PhotoSource> photoSourceProvider = Provider<PhotoSource>(
  (ref) => unavailablePhotoSource,
);

/// Zuschneiden und neu schreiben.
final Provider<PhotoPreparer> photoPreparerProvider = Provider<PhotoPreparer>(
  (ref) => unavailablePhotoPreparer,
);

/// Macht aus einer Datei ein Bild. Tests setzen ein fertiges ein.
final photoDecoderProvider = Provider<Future<ui.Image> Function(Uint8List)>(
  (ref) => (Uint8List bytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  },
);

/// Wo fertige Fotos liegen.
final Provider<PhotoFiles> photoFilesProvider = Provider<PhotoFiles>(
  (ref) => unavailablePhotoFiles,
);
