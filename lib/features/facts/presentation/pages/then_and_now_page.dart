import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/core/widgets/two_step_picture.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/application/viewing_guide.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/fact_picture_credit.dart';
import 'package:fact_app/features/facts/presentation/widgets/then_and_now_stage.dart';
import 'package:fact_app/features/facts/presentation/widgets/viewing_guide_row.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das alte Bild eines Orts im Vollbild (F2), `damals-heute.jsx` ohne Kamera.
///
/// Immer dunkel wie in der Quelle, damit das Bild wirkt.
class ThenAndNowPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite zum Fakt [factId].
  const ThenAndNowPage({
    required this.factId,
    required this.onClose,
    required this.onUnavailable,
    this.position,
    this.now = DateTime.now,
    super.key,
  });

  /// Der Fakt.
  final FactId factId;

  /// Schließt die Ansicht.
  final VoidCallback onClose;

  /// Der Fakt ist nicht gesammelt, oder es gibt kein Bild: wer die Adresse
  /// direkt öffnet, soll auf die Fakt-Seite.
  final VoidCallback onUnavailable;

  /// Wo man ist, für den Pfeil zum Standpunkt. `null` ohne Freigabe; gefragt
  /// wird hier nie danach.
  final DevicePosition? position;

  /// Die Uhr, gegen die das Alter der Ortung zählt.
  final DateTime Function() now;

  /// Das Feld mit dem Bild.
  @visibleForTesting
  static const Key pictureAreaKey = Key('then-and-now-area');

  @override
  ConsumerState<ThenAndNowPage> createState() => _ThenAndNowPageState();
}

class _ThenAndNowPageState extends ConsumerState<ThenAndNowPage> {
  /// Einmal gezeigt, bleibt das Bild bis zum Schließen, auch wenn der Fakt
  /// inzwischen archiviert ist.
  ThenAndNow? _shown;
  TwoStepPicture? _then;
  TwoStepPicture? _now;
  bool _left = false;

  @override
  void dispose() {
    _then?.dispose();
    _now?.dispose();
    super.dispose();
  }

  void _leave() {
    if (!_left) {
      _left = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onUnavailable();
        }
      });
    }
  }

  static TwoStepPicture _loaderOf(PlacePicture picture) =>
      TwoStepPicture(small: picture.small, large: picture.large);

  void _start(ThenAndNow answer) {
    _shown = answer;
    _then = _loaderOf(answer.then);
    _now = switch (answer.now) {
      final PlacePicture now => _loaderOf(now),
      null => null,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_then!.load(context));
        if (_now case final TwoStepPicture now) {
          unawaited(now.load(context));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_shown == null) {
      if (!ref.watch(isFactCollectedProvider(widget.factId))) {
        _leave();
      } else {
        switch (ref.watch(thenAndNowProvider(widget.factId))) {
          case AsyncData<ThenAndNow?>(:final ThenAndNow value):
            _start(value);
          case AsyncData<ThenAndNow?>() || AsyncError<ThenAndNow?>():
            _leave();
          case AsyncLoading<ThenAndNow?>():
            break;
        }
      }
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: FactTheme.dark(),
        child: Builder(
          builder: (BuildContext context) => Scaffold(
            backgroundColor: context.factColors.surface,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) => Column(
                  children: <Widget>[
                    _header(context, strings),
                    Expanded(
                      child: switch (_shown) {
                        final ThenAndNow shown => ViewingGuideBuilder(
                          standpoint: shown.standpoint,
                          position: widget.position,
                          now: widget.now,
                          builder: (BuildContext context, ViewingGuide guide) =>
                              _content(
                                context,
                                shown,
                                guide,
                                strings,
                                pageHeight: box.maxHeight,
                              ),
                        ),
                        null => const Center(
                          child: CircularProgressIndicator(),
                        ),
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppStrings strings) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              strings.text('dh.button'),
              style: FactTypography.emphasis.copyWith(
                fontSize: 18,
                color: context.factColors.ink,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: widget.onClose,
          tooltip: strings.text('dh.close'),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(Icons.close, color: context.factColors.ink),
        ),
      ],
    ),
  );

  Widget _content(
    BuildContext context,
    ThenAndNow shown,
    ViewingGuide guide,
    AppStrings strings, {
    required double pageHeight,
  }) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: ClipRect(
            key: ThenAndNowPage.pictureAreaKey,
            child: ListenableBuilder(
              listenable: Listenable.merge(<Listenable?>[_then, _now]),
              builder: (BuildContext context, _) =>
                  _pictureArea(context, shown, guide, strings),
            ),
          ),
        ),
        ConstrainedBox(
          // 40 Prozent der Höhe gehören dem Bild.
          constraints: BoxConstraints(
            maxHeight: math.max(0, box.maxHeight - pageHeight * 0.4),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (shown.standpoint case final Standpoint standpoint)
                  ViewingGuideRow(
                    guide: guide,
                    standpoint: standpoint,
                    strings: strings,
                  ),
                _about(context, shown.then, 'dh.then', strings),
                if (shown.now case final PlacePicture now) ...<Widget>[
                  const SizedBox(height: 16),
                  _about(context, now, 'dh.now', strings, cropped: true),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _pictureArea(
    BuildContext context,
    ThenAndNow shown,
    ViewingGuide guide,
    AppStrings strings,
  ) {
    final TwoStepPicture then = _then!;
    if (then.shown case final ImageProvider image) {
      return ThenAndNowStage(
        then: shown.then,
        thenImage: image,
        now: shown.now,
        nowImage: _now?.shown,
        strings: strings,
        frameColor: guide is GuideAligned ? ViewingGuideRow.alignedColor : null,
      );
    }
    if (!then.failed) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Semantics(
              liveRegion: true,
              child: Text(
                strings.text('thenAndNow.loadFailed'),
                textAlign: TextAlign.center,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 15,
                  color: context.factColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                unawaited(then.load(this.context));
                if (_now case final TwoStepPicture now when now.failed) {
                  unawaited(now.load(this.context));
                }
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: context.factColors.ink,
                textStyle: FactTypography.heading.copyWith(fontSize: 15),
              ),
              child: Text(strings.text('thenAndNow.retry')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _about(
    BuildContext context,
    PlacePicture picture,
    String headingKey,
    AppStrings strings, {
    bool cropped = false,
  }) {
    final FactColors colors = context.factColors;
    final PlacePictureText text = picture.textIn(strings.language.code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          <String>[strings.text(headingKey), ?text.year].join(' · '),
          style: FactTypography.emphasis.copyWith(
            fontSize: 16,
            color: colors.ink,
          ),
        ),
        if (text.caption case final String caption) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            caption,
            style: FactTypography.bodyText.copyWith(
              fontSize: 15,
              height: 1.4,
              color: colors.ink,
            ),
          ),
        ],
        const SizedBox(height: 8),
        PictureAttribution(
          credit: placePictureCreditOf(picture, strings, cropped: cropped),
          onOpenLink: ref.watch(linkOpenerProvider).open,
        ),
      ],
    );
  }
}
