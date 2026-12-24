import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/core/widgets/picture_credit_labels.dart';
import 'package:fact_app/core/widgets/picture_zoom.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/presentation/picture_point.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/spot_marks.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Bild über der Frage: zoomen, Nachweis und „Nochmal“, wenn es nicht lädt
/// (F4).
///
/// Nachweis und Knöpfe stehen darunter und nicht darauf, sonst läge etwas von
/// dem Bild, das man absuchen soll, unter einem Schild.
class PuzzlePicture extends ConsumerStatefulWidget {
  /// Erzeugt das Bild.
  const PuzzlePicture({
    required this.image,
    required this.shown,
    required this.failed,
    required this.onRetry,
    required this.needsSight,
    required this.holdsBackSource,
    this.picked,
    this.onPick,
    this.solution = const <List<ImagePoint>>[],
    super.key,
  });

  /// Maße, Beschreibung und Nachweis.
  final PuzzleImage image;

  /// Was schon geladen ist.
  final ImageProvider? shown;

  /// Ob beide Fassungen gescheitert sind.
  final bool failed;

  /// Lädt noch einmal.
  final VoidCallback onRetry;

  /// Ob ein Bildschirmleser dazusagt, dass es ohne das Bild nicht geht.
  final bool needsSight;

  /// Ob der Nachweis Titel und Quelle erst nach einer Warnung zeigt.
  final bool holdsBackSource;

  /// Die gewählte Stelle.
  final ImagePoint? picked;

  /// Meldet die angetippte Stelle, `null`, wenn es nichts anzutippen gibt.
  final ValueChanged<ImagePoint>? onPick;

  /// Die gesuchte Fläche, nach der richtigen Antwort.
  final List<List<ImagePoint>> solution;

  /// Das Feld, in dem das Bild liegt.
  @visibleForTesting
  static const Key areaKey = Key('puzzle-picture-area');

  /// Das Bild selbst.
  @visibleForTesting
  static const Key imageKey = Key('puzzle-picture-image');

  /// Der Ring um die gewählte Stelle.
  @visibleForTesting
  static const Key ringKey = Key('puzzle-picture-ring');

  /// Der Umriss der gesuchten Fläche.
  @visibleForTesting
  static const Key solutionKey = Key('puzzle-picture-solution');

  /// Das Häkchen daran.
  @visibleForTesting
  static const Key checkKey = Key('puzzle-picture-check');

  /// So viel vom Bildschirm gehört dem Feld mindestens und höchstens.
  static const (double, double) _heightShare = (0.4, 0.6);

  @override
  ConsumerState<PuzzlePicture> createState() => _PuzzlePictureState();
}

class _PuzzlePictureState extends ConsumerState<PuzzlePicture>
    with SingleTickerProviderStateMixin {
  late final PictureZoom _zoom = PictureZoom(vsync: this);

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _zoomTo(double scale) =>
      _zoom.zoomTo(scale, animate: !MediaQuery.disableAnimationsOf(context));

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final PuzzleImage image = widget.image;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            container: true,
            image: true,
            label: <String>[
              image.altText,
              if (widget.needsSight) strings.text('puzzle.picture.needsSight'),
            ].join('. '),
            child: _area(context, strings),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: <Widget>[
              PictureCreditBadge(
                credit: pictureCreditOf(
                  strings,
                  title: image.title,
                  author: image.author,
                  license: image.license,
                  licenseUrl: image.licenseUrl,
                  sourceUrl: image.sourceUrl,
                  changes: image.changes,
                ),
                holdsBackSource: widget.holdsBackSource,
                onOpenLink: ref.watch(linkOpenerProvider).open,
              ),
              if (widget.shown != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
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
          ),
        ],
      ),
    );
  }

  Widget _area(BuildContext context, AppStrings strings) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final double page = MediaQuery.sizeOf(context).height;
    final (double least, double most) = PuzzlePicture._heightShare;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final Size area = Size(
          box.maxWidth,
          (box.maxWidth * widget.image.height / widget.image.width).clamp(
            page * least,
            page * most,
          ),
        );
        _zoom.size = area;
        return ConstrainedBox(
          key: PuzzlePicture.areaKey,
          constraints: BoxConstraints(minHeight: area.height),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            child: ColoredBox(
              color: isDark ? const Color(0xFF0E0A05) : const Color(0xFFE9E0D0),
              child: switch (widget.shown) {
                final ImageProvider shown => SizedBox.fromSize(
                  size: area,
                  child: _stage(context, shown, area),
                ),
                null when widget.failed => _failed(context, strings),
                null => SizedBox(
                  height: area.height,
                  child: Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: strings.text('puzzle.picture.loading'),
                    ),
                  ),
                ),
              },
            ),
          ),
        );
      },
    );
  }

  Widget _stage(BuildContext context, ImageProvider shown, Size area) {
    final Rect frame = pictureFrame(
      area,
      widget.image.width / widget.image.height,
    );
    return SpotFinger(
      onTap: widget.onPick == null
          ? null
          : (Offset finger) {
              final ImagePoint? point = pointUnder(
                finger,
                frame: frame,
                zoom: _zoom.value,
              );
              if (point != null) {
                widget.onPick?.call(point);
              }
            },
      child: ValueListenableBuilder<Matrix4>(
        valueListenable: _zoom,
        builder: (BuildContext context, Matrix4 zoom, Widget? picture) {
          Offset place(ImagePoint point) =>
              placeOf(point, frame: frame, zoom: zoom);
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  gestureSettings: DeviceGestureSettings(
                    // Vergrößert schiebt ein Finger das Bild, sonst scrollt er
                    // die Seite. Das Schieben beginnt beim Doppelten dieses
                    // Werts, also einen Hauch vor dem Scrollen.
                    touchSlop: _zoom.scale > 1.01
                        ? kTouchSlop / 2 - 0.01
                        : kTouchSlop,
                  ),
                ),
                child: picture!,
              ),
              if (widget.solution.isNotEmpty)
                IgnorePointer(
                  child: SolutionOutline(
                    key: PuzzlePicture.solutionKey,
                    checkKey: PuzzlePicture.checkKey,
                    polygons: <List<Offset>>[
                      for (final List<ImagePoint> polygon in widget.solution)
                        <Offset>[for (final ImagePoint p in polygon) place(p)],
                    ],
                  ),
                ),
              if (widget.picked case final ImagePoint picked)
                Positioned.fromRect(
                  rect: Rect.fromCircle(
                    center: place(picked),
                    radius: SpotRing.diameter / 2,
                  ),
                  child: const IgnorePointer(
                    child: SpotRing(key: PuzzlePicture.ringKey),
                  ),
                ),
            ],
          );
        },
        child: InteractiveViewer(
          transformationController: _zoom,
          maxScale: PictureZoom.maxScale,
          minScale: 1,
          onInteractionStart: (_) => _zoom.stop(),
          child: Stack(
            children: <Widget>[
              Positioned.fromRect(
                rect: frame,
                child: Image(
                  key: PuzzlePicture.imageKey,
                  image: shown,
                  fit: BoxFit.fill,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _failed(BuildContext context, AppStrings strings) {
    final FactColors colors = context.factColors;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: WholeWordText(
              strings.text('puzzle.picture.failed'),
              textAlign: TextAlign.center,
              style: FactTypography.bodyText.copyWith(
                fontSize: 15,
                height: 1.4,
                color: colors.ink,
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: widget.onRetry,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: colors.ink,
              textStyle: FactTypography.heading.copyWith(fontSize: 15),
            ),
            child: Text(strings.text('thenAndNow.retry')),
          ),
        ],
      ),
    );
  }
}
