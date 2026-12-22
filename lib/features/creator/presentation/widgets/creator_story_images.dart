import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_balloon.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:flutter/material.dart';

/// Zeichnet die blassen Ballons der eigenen Geschichten als Bilder für die
/// Karte, mit und ohne Schild darunter.
class CreatorStoryImages {
  /// Zu einem Aussehen. [tag] ist die Schrift auf dem Schild.
  const CreatorStoryImages({
    required this.isDark,
    required this.languageCode,
    required this.tag,
    required this.textScaler,
    required this.pixelRatio,
  });

  /// Ob das Schild dunkel ist.
  final bool isDark;

  /// Die Sprache von [tag].
  final String languageCode;

  /// Was auf dem Schild steht.
  final String tag;

  /// Wie groß die Schrift ist.
  final TextScaler textScaler;

  /// Bildpunkte je Punkt.
  final double pixelRatio;

  static const double _head = 32;

  /// Die Bildkennung. Sie nennt alles, was am Bild anders sein kann: die Karte
  /// behält ein Bild, solange sie lebt.
  String idOf(String? categoryId, {required bool hasTag}) => <Object>[
    'submission',
    categoryId ?? 'open',
    if (isDark) 'dark' else 'light',
    pixelRatio,
    if (hasTag) ...<Object>[languageCode, textScaler.scale(12)],
  ].join('.');

  /// Zeichnet das Bild zu [idOf].
  Future<MapOverlayImage> draw(
    String? categoryId, {
    required bool hasTag,
  }) async {
    final FactColors colors = isDark ? FactColors.dark : FactColors.light;
    final CreatorBalloon balloon = CreatorBalloon(
      headSize: _head,
      category: categoryId == null ? null : FactCategory.ofId(categoryId),
      isGlowing: false,
      paleness: 1,
    );
    final TextPainter? text = hasTag
        ? (TextPainter(
            text: TextSpan(
              text: tag,
              style: FactTypography.heading.copyWith(
                fontSize: 12,
                color: colors.ink,
              ),
            ),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
          )..layout())
        : null;
    final double tagWidth = text == null ? 0 : text.width + 2 * 9;
    final Size size = Size(
      math.max(balloon.size.width, tagWidth + 2),
      balloon.size.height,
    );

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder)
      ..scale(pixelRatio)
      ..save()
      ..translate((size.width - balloon.size.width) / 2, 0);
    balloon.paintOn(canvas, colors);
    canvas.restore();
    if (text != null) {
      final RRect pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          (size.width - tagWidth) / 2,
          // Gleich unter dem Kopf: am Boden gehörte es optisch zur Straße.
          balloon.headY + _head / 2 + 4,
          tagWidth,
          text.height + 2 * 3,
        ),
        const Radius.circular(999),
      );
      canvas
        ..drawRRect(pill, Paint()..color = colors.surface)
        ..drawRRect(
          pill.deflate(0.5),
          Paint()
            ..color = colors.border
            ..style = PaintingStyle.stroke,
        );
      text
        ..paint(canvas, Offset(pill.left + 9, pill.top + 3))
        ..dispose();
    }

    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(
      (size.width * pixelRatio).ceil(),
      (size.height * pixelRatio).ceil(),
    );
    final ByteData? data = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    picture.dispose();
    final String id = idOf(categoryId, hasTag: hasTag);
    if (data == null) {
      throw StateError('Bild $id ließ sich nicht kodieren');
    }
    return MapOverlayImage(
      styleId: id,
      bytes: data.buffer.asUint8List(),
      pixelRatio: pixelRatio,
    );
  }
}
