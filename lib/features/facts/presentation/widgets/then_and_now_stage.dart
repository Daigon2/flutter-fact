import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/picture_zoom.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:flutter/material.dart';

/// Das alte Bild zum Zoomen, mit einem Bild von heute unter dem Vorhang (F2).
///
/// Beide liegen im Rahmen des alten Bildes und zoomen gemeinsam. Der Vorhang
/// steht dabei fest auf dem Schirm, sonst wäre der Griff beim Zoomen weg.
class ThenAndNowStage extends StatefulWidget {
  /// Erzeugt die Ansicht.
  const ThenAndNowStage({
    required this.then,
    required this.thenImage,
    required this.strings,
    this.now,
    this.nowImage,
    this.frameColor,
    super.key,
  });

  /// Der Rahmen kommt von diesem Bild.
  final PlacePicture then;

  /// Das geladene alte Bild.
  final ImageProvider thenImage;

  /// Das Bild von heute.
  final PlacePicture? now;

  /// Das geladene Bild von heute. Ohne eines gibt es keinen Vorhang.
  final ImageProvider? nowImage;

  /// Die Texte.
  final AppStrings strings;

  /// Der Rahmen um das Bild, wenn man richtig steht.
  final Color? frameColor;

  /// Der Griff des Vorhangs.
  @visibleForTesting
  static const Key handleKey = Key('then-and-now-handle');

  /// Das alte Bild.
  @visibleForTesting
  static const Key thenKey = Key('then-and-now-then');

  /// Das Bild von heute.
  @visibleForTesting
  static const Key nowKey = Key('then-and-now-now');

  @override
  State<ThenAndNowStage> createState() => _ThenAndNowStageState();
}

class _ThenAndNowStageState extends State<ThenAndNowStage>
    with SingleTickerProviderStateMixin {
  late final PictureZoom _zoom = PictureZoom(vsync: this);

  /// Wie viel vom alten Bild offen liegt, 0 bis 1.
  double _open = 0.5;
  int _quarterTurns = 0;
  Offset _tapped = Offset.zero;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _zoomTo(double scale, {Offset? around}) => _zoom.zoomTo(
    scale,
    around: around,
    animate: !MediaQuery.disableAnimationsOf(context),
  );

  void _rotate() {
    _zoom.reset();
    setState(() => _quarterTurns = 1 - _quarterTurns);
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = widget.strings;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RotatedBox(
          quarterTurns: _quarterTurns,
          child: LayoutBuilder(builder: _picture),
        ),
        Positioned(
          right: 8,
          bottom: 8,
          child: Row(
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
              PictureButton(
                icon: Icons.screen_rotation_alt,
                label: strings.text('thenAndNow.rotate'),
                onPressed: _rotate,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _picture(BuildContext context, BoxConstraints box) {
    final Size size = _zoom.size = box.biggest;
    final String language = widget.strings.language.code;
    final ImageProvider? nowImage = widget.nowImage;
    final Size frame = applyBoxFit(
      BoxFit.contain,
      Size(widget.then.aspectRatio, 1),
      size,
    ).destination;
    final double left = (size.width - frame.width) / 2;
    final bool turned = _quarterTurns.isOdd;
    final double curtain = left + frame.width * _open;

    Widget picture(ImageProvider image, Key key, String? altText) => Center(
      child: SizedBox.fromSize(
        size: frame,
        child: Image(
          key: key,
          image: image,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          semanticLabel: altText,
        ),
      ),
    );
    final Widget old = picture(
      widget.thenImage,
      ThenAndNowStage.thenKey,
      widget.then.textIn(language).altText,
    );

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        GestureDetector(
          onDoubleTapDown: (TapDownDetails details) =>
              _tapped = details.localPosition,
          onDoubleTap: () =>
              _zoomTo(_zoom.scale > 1.01 ? 1 : 2, around: _tapped),
          child: InteractiveViewer(
            transformationController: _zoom,
            maxScale: PictureZoom.maxScale,
            minScale: 1,
            onInteractionStart: (_) => _zoom.stop(),
            child: nowImage == null
                ? old
                : picture(
                    nowImage,
                    ThenAndNowStage.nowKey,
                    widget.now?.textIn(language).altText,
                  ),
          ),
        ),
        if (nowImage != null) ...<Widget>[
          IgnorePointer(
            child: ClipRect(
              clipper: _UpTo(curtain),
              child: AnimatedBuilder(
                animation: _zoom,
                builder: (_, Widget? child) =>
                    Transform(transform: _zoom.value, child: child),
                child: old,
              ),
            ),
          ),
          // Gedreht liegen die Knöpfe auf der oberen rechten Ecke des Bildes.
          Align(
            alignment: turned ? Alignment.bottomLeft : Alignment.topLeft,
            child: _Corner(_word('dh.then')),
          ),
          Align(
            alignment: turned ? Alignment.bottomRight : Alignment.topRight,
            child: _Corner(_word('dh.now')),
          ),
          _handle(curtain, left, frame.width),
        ],
        if (widget.frameColor case final Color color)
          IgnorePointer(
            child: Center(
              child: SizedBox.fromSize(
                size: frame,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: color, width: 4),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _word(String key) => widget.strings.text(key);

  Widget _handle(double curtain, double left, double width) {
    String share(double open) => widget.strings.text(
      'thenAndNow.share',
      params: <String, String>{'percent': '${(open * 100).round()}'},
    );
    double step(double by) => ((_open * 100).round() / 100 + by).clamp(0, 1);
    void set(double open) => setState(() => _open = open.clamp(0, 1));
    return Positioned(
      left: curtain - 24,
      width: 48,
      top: 0,
      bottom: 0,
      child: Semantics(
        container: true,
        slider: true,
        label: _word('thenAndNow.curtain'),
        value: share(_open),
        increasedValue: share(step(0.1)),
        decreasedValue: share(step(-0.1)),
        onIncrease: () => set(step(0.1)),
        onDecrease: () => set(step(-0.1)),
        child: GestureDetector(
          key: ThenAndNowStage.handleKey,
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (DragUpdateDetails details) =>
              set(_open + details.primaryDelta! / math.max(width, 1)),
          child: const Stack(
            alignment: Alignment.center,
            children: <Widget>[
              SizedBox(
                width: 3,
                height: double.infinity,
                child: ColoredBox(color: Color(0xFFFFFFFF)),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFFFFFFF),
                  shape: BoxShape.circle,
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: Color(0x66000000), blurRadius: 6),
                  ],
                ),
                child: SizedBox.square(
                  dimension: 40,
                  child: Icon(Icons.swap_horiz, color: Color(0xFF1A1208)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Alles links von [right].
class _UpTo extends CustomClipper<Rect> {
  const _UpTo(this.right);

  final double right;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, 0, right, size.height);

  @override
  bool shouldReclip(_UpTo oldClipper) => oldClipper.right != right;
}

class _Corner extends StatelessWidget {
  const _Corner(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      margin: const EdgeInsets.all(8),
      decoration: const BoxDecoration(
        color: Color(0xCC000000),
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          text,
          // Über dem Bild ist wenig Platz, den vollen Text hat die Liste
          // darunter.
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.5),
          style: FactTypography.bodyEmphasis.copyWith(
            fontSize: 13,
            color: const Color(0xFFFFFFFF),
          ),
        ),
      ),
    ),
  );
}
