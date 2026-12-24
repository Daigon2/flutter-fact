import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/features/facts/domain/entities/user_photo.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';

const UserPhoto testUserPhoto = UserPhoto(
  id: '55555555-5555-4555-8555-555555555555',
  path: 'story-photos/55555555-5555-4555-8555-555555555555.jpg',
  altTexts: <String, String>{
    'de': 'Ein Brunnen mit drei Fischen aus Stein.',
    'en': 'A fountain with three stone fish.',
  },
  authorName: 'anna_9',
);

/// Antwortet, wie der Test es einstellt, und merkt sich jede Frage.
class FakeUserPhotoRepository implements UserPhotoRepository {
  FakeUserPhotoRepository([this.photo = testUserPhoto]);

  UserPhoto? photo;

  /// Wirft bei beiden Fragen, wenn gesetzt.
  UserPhotoFailure? failure;

  /// Halten die Antwort zurück, bis der Test sie freigibt.
  Completer<void>? gate;
  Completer<void>? pictureGate;

  /// Ob die Datei noch zu lesen ist.
  bool hasFile = true;

  final List<FactId> asked = <FactId>[];
  final List<String> pictures = <String>[];

  @override
  Future<UserPhoto?> of(FactId id) async {
    asked.add(id);
    final UserPhoto? answer = photo;
    await gate?.future;
    return failure == null ? answer : throw failure!;
  }

  @override
  Future<Uint8List?> picture(String path) async {
    pictures.add(path);
    await pictureGate?.future;
    if (failure case final UserPhotoFailure failure) {
      throw failure;
    }
    return hasFile ? Uint8List.fromList(<int>[1]) : null;
  }
}

/// Ein gezeichnetes Foto: Himmel, Häuser, ein Brunnen. Kein echter Ort.
Future<ui.Image> drawUserPhoto({int width = 1200, int height = 900}) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder);
  final double w = width.toDouble();
  final double h = height.toDouble();
  void box(double l, double t, double r, double b, int color) =>
      canvas.drawRect(
        ui.Rect.fromLTRB(l * w, t * h, r * w, b * h),
        ui.Paint()..color = ui.Color(color),
      );
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, w, h),
    ui.Paint()
      ..shader = ui.Gradient.linear(
        ui.Offset.zero,
        ui.Offset(0, h * 0.7),
        const <ui.Color>[ui.Color(0xFF7FB2DD), ui.Color(0xFFF3E3C8)],
      ),
  );
  box(0, 0.28, 0.24, 0.72, 0xFFC98B5E);
  box(0.24, 0.2, 0.46, 0.72, 0xFFE0C08B);
  box(0.62, 0.24, 0.82, 0.72, 0xFFB9745A);
  box(0.82, 0.32, 1, 0.72, 0xFFD9B48A);
  for (double x = 0.03; x < 1; x += 0.055) {
    if (x < 0.44 || x > 0.63) {
      box(x, 0.38, x + 0.025, 0.46, 0xFF5B4636);
      box(x, 0.52, x + 0.025, 0.6, 0xFF5B4636);
    }
  }
  box(0, 0.7, 1, 1, 0xFFA79A88);
  canvas
    ..drawOval(
      ui.Rect.fromLTRB(w * 0.28, h * 0.68, w * 0.72, h * 0.86),
      ui.Paint()..color = const ui.Color(0xFF7D7468),
    )
    ..drawOval(
      ui.Rect.fromLTRB(w * 0.31, h * 0.69, w * 0.69, h * 0.82),
      ui.Paint()..color = const ui.Color(0xFF6FA7B8),
    );
  box(0.47, 0.42, 0.53, 0.76, 0xFF8C8377);
  canvas.drawCircle(
    ui.Offset(w * 0.5, h * 0.4),
    w * 0.05,
    ui.Paint()..color = const ui.Color(0xFF9A9184),
  );
  return recorder.endRecording().toImage(width, height);
}
