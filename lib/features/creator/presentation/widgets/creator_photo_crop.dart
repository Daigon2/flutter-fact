import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_chrome.dart';
import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_crop_painting.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ein gewähltes Foto zuschneiden und bestätigen (P127, F7).
///
/// Alles, was zwei Finger können, geht auch mit den Knöpfen darunter. Der Haken
/// steht nie vorher: ohne ihn kommt kein Foto an die Geschichte, und bei einem
/// neuen Bild wird neu gefragt.
class CreatorPhotoCrop extends ConsumerStatefulWidget {
  /// Zu [photo].
  const CreatorPhotoCrop({required this.photo, super.key});

  /// Das geöffnete Foto.
  final OpenPhoto photo;

  /// Der Rahmen.
  static const Key frameKey = Key('creator-photo-frame');

  /// Näher heran.
  static const Key zoomInKey = Key('creator-photo-zoom-in');

  /// Weiter weg.
  static const Key zoomOutKey = Key('creator-photo-zoom-out');

  /// Eine Viertel-Drehung.
  static const Key turnKey = Key('creator-photo-turn');

  /// Der Knopf, der den Ausschnitt nach [side] schiebt: `left`, `right`, `up`
  /// oder `down`.
  static Key moveKey(String side) => Key('creator-photo-$side');

  /// Der Haken.
  static const Key consentKey = Key('creator-photo-consent');

  /// „Dieses Foto nehmen“.
  static const Key keepKey = Key('creator-photo-keep');

  /// „Ohne Foto weiter“ oder „Altes Foto behalten“.
  static const Key withoutKey = Key('creator-photo-without');

  @override
  ConsumerState<CreatorPhotoCrop> createState() => _CreatorPhotoCropState();
}

class _CreatorPhotoCropState extends ConsumerState<CreatorPhotoCrop> {
  static const double _zoomStep = 1.25;
  static const double _moveStep = 0.15;

  /// Eine eigene Kopie: beim Ausblenden der Seite ist das Foto schon
  /// hergegeben.
  late final ui.Image _picture = widget.photo.picture.clone();
  late PhotoCrop _crop = PhotoCrop.whole(
    widget.photo.width,
    widget.photo.height,
  );
  final GlobalKey _consent = GlobalKey();
  bool _isMine = false;
  bool _asksForConsent = false;
  double _scale = 1;

  @override
  void dispose() {
    _picture.dispose();
    super.dispose();
  }

  void _by(PhotoCrop next, String announcement) {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _crop = next);
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        ref
            .read(appStringsProvider)
            .text(
              announcement,
              params: <String, String>{'n': '${(next.zoom * 100).round()}'},
            ),
        Directionality.of(context),
      ),
    );
  }

  void _keep() {
    if (!_isMine) {
      setState(() => _asksForConsent = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final BuildContext? at = _consent.currentContext;
        if (at != null && at.mounted) {
          unawaited(
            Scrollable.ensureVisible(
              at,
              alignment: 0.5,
              duration: creatorMotion(at, 200),
            ),
          );
        }
      });
      return;
    }
    unawaited(ref.read(creatorPhotoDeskProvider.notifier).keep(_crop));
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final bool isBusy = ref.watch(
      creatorPhotoDeskProvider.select((PhotoDesk desk) => desk.isBusy),
    );
    final bool hadPhoto = ref.watch(
      creatorDraftProvider.select((StoryDraft draft) => draft.photo != null),
    );
    final CreatorPhotoDesk desk = ref.read(creatorPhotoDeskProvider.notifier);
    final Widget footer = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PrimaryButton(
          key: CreatorPhotoCrop.keepKey,
          label: strings.text(
            isBusy ? 'creator.photo.busy' : 'creator.photo.keep',
          ),
          onPressed: isBusy ? null : _keep,
        ),
        const SizedBox(height: 4),
        CreatorQuietButton(
          key: CreatorPhotoCrop.withoutKey,
          label: strings.text(
            hadPhoto ? 'creator.photo.keepOld' : 'creator.photo.without',
          ),
          onPressed: desk.cancel,
        ),
      ],
    );
    final bool isTight = isCreatorTight(context);
    return ColoredBox(
      color: colors.bg,
      child: Padding(
        padding: EdgeInsets.only(top: safe.top),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            CreatorTopBar(
              backLabel: strings.text('common.back'),
              closeLabel: strings.text('common.close'),
              onBack: desk.cancel,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  isTight ? math.max(safe.bottom, 12) + 8 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: CreatorHeadline(
                        strings.text('creator.photo.cropTitle'),
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _frame(strings),
                    const SizedBox(height: 4),
                    _buttons(strings, isBusy: isBusy),
                    const SizedBox(height: 8),
                    _mine(strings, colors, isBusy: isBusy),
                    if (isTight) ...<Widget>[
                      const SizedBox(height: 16),
                      footer,
                    ],
                  ],
                ),
              ),
            ),
            // Bei großer Schrift füllte er den halben Schirm; dann steht er
            // unter dem Haken.
            if (!isTight)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    math.max(safe.bottom, 12),
                  ),
                  child: footer,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _frame(AppStrings strings) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) => SizedBox(
      // Auch ein hoher Ausschnitt füllt nicht den ganzen Schirm.
      height: box.maxWidth * 3 / 4,
      child: Center(
        child: AspectRatio(
          aspectRatio: _crop.ratio,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) => Semantics(
              image: true,
              label: strings.text('creator.photo.frame'),
              child: RawGestureDetector(
                key: CreatorPhotoCrop.frameKey,
                gestures: <Type, GestureRecognizerFactory>{
                  _FrameGesture:
                      GestureRecognizerFactoryWithHandlers<_FrameGesture>(
                        _FrameGesture.new,
                        (_FrameGesture gesture) => gesture
                          ..onStart = ((_) => _scale = 1)
                          ..onUpdate = (ScaleUpdateDetails now) =>
                              _pull(now, box.biggest),
                      ),
                },
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(18)),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _CropPainter(_picture, _crop),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  void _pull(ScaleUpdateDetails now, Size frame) {
    if (ref.read(creatorPhotoDeskProvider).isBusy) {
      return;
    }
    final double factor = now.scale / _scale;
    _scale = now.scale;
    setState(() {
      _crop = _crop
          .zoomedBy(
            factor,
            x: now.localFocalPoint.dx / frame.width,
            y: now.localFocalPoint.dy / frame.height,
          )
          // Das Bild folgt dem Finger, der Ausschnitt geht also dagegen.
          .movedBy(
            -now.focalPointDelta.dx / frame.width,
            -now.focalPointDelta.dy / frame.height,
          );
    });
  }

  Widget _buttons(AppStrings strings, {required bool isBusy}) {
    Widget button(
      Key key,
      IconData icon,
      String label,
      PhotoCrop next,
      String announcement,
    ) => IconButton(
      key: key,
      icon: Icon(icon, size: 24),
      color: context.factColors.ink,
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      tooltip: strings.text(label),
      // Wo es nicht weitergeht, ist der Knopf blass.
      onPressed: isBusy || next == _crop ? null : () => _by(next, announcement),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      children: <Widget>[
        button(
          CreatorPhotoCrop.zoomOutKey,
          Icons.remove,
          'creator.place.zoomOut',
          _crop.zoomedBy(1 / _zoomStep),
          'creator.photo.zoomed',
        ),
        button(
          CreatorPhotoCrop.zoomInKey,
          Icons.add,
          'creator.place.zoomIn',
          _crop.zoomedBy(_zoomStep),
          'creator.photo.zoomed',
        ),
        button(
          CreatorPhotoCrop.turnKey,
          Icons.rotate_90_degrees_cw_outlined,
          'creator.photo.turn',
          _crop.turned(),
          'creator.photo.turned',
        ),
        for (final (String side, IconData icon, double x, double y)
            in <(String, IconData, double, double)>[
              ('left', Icons.arrow_back, -_moveStep, 0),
              ('right', Icons.arrow_forward, _moveStep, 0),
              ('up', Icons.arrow_upward, 0, -_moveStep),
              ('down', Icons.arrow_downward, 0, _moveStep),
            ])
          button(
            CreatorPhotoCrop.moveKey(side),
            icon,
            'creator.photo.$side',
            _crop.movedBy(x, y),
            'creator.photo.moved.$side',
          ),
      ],
    );
  }

  Widget _mine(AppStrings strings, FactColors colors, {required bool isBusy}) {
    void set(bool isMine) => setState(() {
      _isMine = isMine;
      _asksForConsent = false;
    });
    return Column(
      key: _consent,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MergeSemantics(
          child: InkWell(
            onTap: isBusy ? null : () => set(!_isMine),
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Checkbox(
                  key: CreatorPhotoCrop.consentKey,
                  value: _isMine,
                  isError: _asksForConsent,
                  onChanged: isBusy ? null : (bool? now) => set(now ?? false),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 0, 8),
                    child: KeepWordsWhole(
                      child: Text(
                        strings.text('creator.photo.mine'),
                        style: creatorText(
                          colors,
                          15,
                        ).copyWith(color: colors.ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_asksForConsent)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
            child: Semantics(
              liveRegion: true,
              child: KeepWordsWhole(
                child: Text(
                  strings.text('creator.photo.mineMissing'),
                  style: creatorText(colors).copyWith(color: colors.redText),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 0, 0),
          child: KeepWordsWhole(
            child: Text(
              strings.text('creator.photo.people'),
              style: creatorText(colors),
            ),
          ),
        ),
      ],
    );
  }
}

/// Zwei Finger oder einer auf dem Rahmen. Nimmt die Berührung sofort: auf einem
/// kleinen Handy scrollt die Seite darunter, und wer das Bild nach unten zieht,
/// verschöbe sonst sie.
class _FrameGesture extends ScaleGestureRecognizer {
  _FrameGesture();

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.picture, this.crop);

  final ui.Image picture;
  final PhotoCrop crop;

  @override
  void paint(Canvas canvas, Size size) =>
      paintPhotoCrop(canvas, size, picture, crop);

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.crop != crop || old.picture != picture;
}
