import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/picture_zoom.dart';
import 'package:fact_app/features/editorial/application/editorial_photos.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:fact_app/features/editorial/presentation/widgets/editorial_pieces.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Bild zu [photo], wenn es gerade zu sehen ist.
///
/// Lädt es neu, gehört das alte schon niemandem mehr und zählt nicht.
ui.Image? shownPictureOf(WidgetRef ref, ReviewPhoto photo) {
  final AsyncValue<ui.Image?> picture = ref.watch(
    reviewPictureProvider(photo.path),
  );
  return picture.isLoading || picture.hasError ? null : picture.value;
}

/// Ein Foto zum Prüfen: so groß es geht, mit Zoom für Gesichter und
/// Kennzeichen (P127, F11).
class PhotoStage extends ConsumerStatefulWidget {
  /// Erzeugt es.
  const PhotoStage({
    required this.photo,
    this.heightShare = 0.6,
    this.hasZoom = true,
    super.key,
  });

  /// Das Bild selbst.
  @visibleForTesting
  static const Key pictureKey = Key('editorial-photo-picture');

  /// Welches.
  final ReviewPhoto photo;

  /// So viel vom Bildschirm darf es in der Höhe einnehmen.
  final double heightShare;

  /// Ob es sich vergrößern lässt.
  final bool hasZoom;

  @override
  ConsumerState<PhotoStage> createState() => _PhotoStageState();
}

class _PhotoStageState extends ConsumerState<PhotoStage>
    with SingleTickerProviderStateMixin {
  late final PictureZoom _zoom;
  Offset _tappedAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _zoom = PictureZoom(vsync: this);
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _zoomTo(double scale, {Offset? around}) => _zoom.zoomTo(
    scale,
    animate: !MediaQuery.disableAnimationsOf(context),
    around: around,
  );

  void _retry() => ref
      .read(loadRecoveryProvider)
      .retryNow(also: reviewPictureProvider(widget.photo.path));

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final AsyncValue<ui.Image?> picture = ref.watch(
      reviewPictureProvider(widget.photo.path),
    );
    if (shownPictureOf(ref, widget.photo) case final ui.Image shown) {
      return _shown(strings, shown);
    }
    return Container(
      constraints: const BoxConstraints(minHeight: 200),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.factColors.surface2,
        borderRadius: const BorderRadius.all(Radius.circular(18)),
        border: Border.all(color: context.factColors.border),
      ),
      child: picture.isLoading
          ? CircularProgressIndicator(
              semanticsLabel: strings.text('editorial.photo.loading'),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: StoryWords(
                    strings.text(
                      picture.hasError
                          ? 'editorial.photo.failed'
                          : 'editorial.photo.missing',
                    ),
                    style: editorialText(
                      context.factColors,
                    ).copyWith(color: context.factColors.ink),
                  ),
                ),
                EditorialQuietButton(
                  label: strings.text('editorial.retry'),
                  onPressed: _retry,
                ),
              ],
            ),
    );
  }

  Widget _shown(AppStrings strings, ui.Image shown) {
    final String language = ref.watch(appLanguageProvider).code;
    final Widget raw = RawImage(
      key: PhotoStage.pictureKey,
      image: shown,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double ratio = widget.photo.aspectRatio;
            final double height = math.min(
              box.maxWidth / ratio,
              MediaQuery.sizeOf(context).height * widget.heightShare,
            );
            final Size area = Size(
              math.min(box.maxWidth, height * ratio),
              height,
            );
            _zoom.size = area;
            return Center(
              child: Semantics(
                container: true,
                image: true,
                label:
                    widget.photo.altTexts[language] ??
                    strings.text('editorial.photo.label'),
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(18)),
                  child: SizedBox.fromSize(
                    size: area,
                    child: widget.hasZoom ? _zoomable(raw) : raw,
                  ),
                ),
              ),
            );
          },
        ),
        if (widget.hasZoom) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 8,
            children: <Widget>[
              PictureButton(
                icon: Icons.remove,
                label: strings.text('thenAndNow.zoomOut'),
                onPressed: () => _zoomTo(_zoom.scale / 2),
              ),
              PictureButton(
                icon: Icons.add,
                label: strings.text('thenAndNow.zoomIn'),
                onPressed: () => _zoomTo(_zoom.scale * 2),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _zoomable(Widget picture) => GestureDetector(
    excludeFromSemantics: true,
    onDoubleTapDown: (TapDownDetails tap) => _tappedAt = tap.localPosition,
    onDoubleTap: () => _zoomTo(_zoom.scale > 1.01 ? 1 : 3, around: _tappedAt),
    child: ValueListenableBuilder<Matrix4>(
      valueListenable: _zoom,
      builder: (BuildContext context, _, Widget? child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          gestureSettings: DeviceGestureSettings(
            // Vergrößert schiebt ein Finger das Bild, sonst rollt er die Seite,
            // wie beim Bildrätsel.
            touchSlop: _zoom.scale > 1.01 ? kTouchSlop / 2 - 0.01 : kTouchSlop,
          ),
        ),
        child: child!,
      ),
      child: InteractiveViewer(
        transformationController: _zoom,
        maxScale: PictureZoom.maxScale,
        minScale: 1,
        onInteractionStart: (_) => _zoom.stop(),
        child: SizedBox.expand(child: picture),
      ),
    ),
  );
}
