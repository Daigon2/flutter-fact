/// Der Kopf des Vollbilds: Bild der Stadt, Name, Schließen und der Stempel
/// (`daily-story.jsx:830-860`).
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_over_gradient.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Das Bild einer Stadt als Fläche: ihr Bild aus dem Bundle, sonst der
/// Verlauf ihres Intros, sonst der braune der Quelle (`dailyCityVisual`).
class DailyCityPicture extends StatelessWidget {
  /// Erzeugt die Fläche, `null` für „noch nicht verraten“.
  const DailyCityPicture(this.city, {super.key});

  /// `DAILY_MYSTERY_GRAD`.
  static const (Color, Color) mystery = (Color(0xFF3B2A1E), Color(0xFF8A6A4A));

  /// Die Stadt.
  final DailyCityInfo? city;

  @override
  Widget build(BuildContext context) {
    final DailyCityInfo? info = city;
    return PictureOverGradient(
      start: info == null ? mystery.$1 : Color(info.gradientStart),
      end: info == null ? mystery.$2 : Color(info.gradientEnd),
      asset: info?.pictureAsset,
    );
  }
}

/// Was auf dem Stempel steht und in welcher Farbe.
typedef DailyStamp = ({String text, Color color});

/// Der Kopf.
class DailyHeader extends ConsumerStatefulWidget {
  /// Erzeugt den Kopf.
  const DailyHeader({
    required this.kicker,
    required this.onClose,
    this.cityId,
    this.hidesCity = false,
    this.stamp,
    this.animatesStamp = false,
    this.creditBuilder,
    super.key,
  });

  /// `height: 230`. Mit großer Schrift wächst der Kopf.
  static const double height = 230;

  /// Kennung des Stempels.
  static const Key stampKey = Key('daily-stamp');

  /// Kennung des Fragezeichens, solange die Stadt nicht verraten ist.
  static const Key mysteryKey = Key('daily-mystery');

  /// `dailyStampIn 0.42s`, `animation-delay: .12s`.
  static const Duration stampDuration = Duration(milliseconds: 420);

  /// Die Pause vor dem Stempel.
  static const Duration stampDelay = Duration(milliseconds: 120);

  /// Die Zeile über dem Namen.
  final String kicker;

  /// Schließt das Vollbild.
  final VoidCallback onClose;

  /// Die Stadt, `null` ohne.
  final String? cityId;

  /// „Welche Stadt?“ vor der Antwort: kein Bild, kein Name.
  final bool hidesCity;

  /// Der Stempel, `null` ohne.
  final DailyStamp? stamp;

  /// Fällt der Stempel gerade auf das Bild?
  final bool animatesStamp;

  /// Der Bildnachweis zur Stadt, von der App-Komposition (P95).
  final Widget? Function(BuildContext context, String cityId)? creditBuilder;

  @override
  ConsumerState<DailyHeader> createState() => _DailyHeaderState();
}

class _DailyHeaderState extends ConsumerState<DailyHeader> {
  /// Das Bild blendet nur ein, wenn die Stadt vorher verborgen war.
  bool _revealed = false;

  @override
  void didUpdateWidget(DailyHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hidesCity && !widget.hidesCity) {
      _revealed = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final String language = ref.watch(appLanguageProvider).code;
    final String? id = widget.hidesCity ? null : widget.cityId;
    final DailyCityInfo? city = id == null
        ? null
        : ref.watch(dailyCitiesProvider)[id];
    final String? name = widget.hidesCity
        ? strings.text('daily.mystery')
        : city?.nameIn(language);
    final double top = MediaQuery.paddingOf(context).top;
    final bool still = MediaQuery.disableAnimationsOf(context);
    final Widget? credit = id == null || city?.pictureAsset == null
        ? null
        : widget.creditBuilder?.call(context, id);
    const TextStyle nameStyle = TextStyle(
      fontFamily: FactFont.display,
      fontWeight: FontWeight.w900,
      fontSize: 30,
      height: 1.05,
      letterSpacing: -0.3,
      color: Colors.white,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final DailyStamp? stamp = widget.stamp;
          final Widget? mark = stamp == null
              ? null
              : _StampMark(
                  stamp: stamp,
                  animates: widget.animatesStamp && !still,
                  announces: widget.animatesStamp,
                );
          // Neben dem Namen, wo er hinpasst. Sonst darüber, damit er keinen
          // langen Stadtnamen verdeckt.
          final bool beside =
              stamp != null &&
              _lineWidth(context, name ?? '', nameStyle) +
                      _lineWidth(context, stamp.text, _StampMark.style) +
                      70 <=
                  constraints.maxWidth;
          return Stack(
            children: <Widget>[
              const Positioned.fill(child: DailyCityPicture(null)),
              if (city != null)
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: _revealed ? 0 : 1, end: 1),
                    duration: still
                        ? Duration.zero
                        : const Duration(milliseconds: 600),
                    curve: Curves.ease,
                    builder: (BuildContext context, double t, Widget? child) =>
                        Opacity(opacity: t, child: child),
                    child: DailyCityPicture(city),
                  ),
                ),
              if (widget.hidesCity)
                const Positioned.fill(
                  child: ExcludeSemantics(
                    child: Center(
                      child: Text(
                        '?',
                        key: DailyHeader.mysteryKey,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: FactFont.display,
                          fontWeight: FontWeight.w900,
                          fontSize: 96,
                          color: Color(0xE6F5C518),
                        ),
                      ),
                    ),
                  ),
                ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: <double>[0, 0.35, 1],
                      colors: <Color>[
                        Color(0x590E0B09),
                        Color(0x000E0B09),
                        Color(0xB80E0B09),
                      ],
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: DailyHeader.height,
                  minWidth: double.infinity,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    // Der Nachweis steht im Fluss und nicht darüber: bei großer
                    // Schrift wird er zweizeilig und läge sonst auf der Zeile
                    // über dem Namen. 60 hoch, damit das × Platz hat.
                    Container(
                      width: double.infinity,
                      constraints: BoxConstraints(minHeight: top + 60),
                      // Rechts steht das ×.
                      padding: EdgeInsets.fromLTRB(4, top, 62, 0),
                      alignment: Alignment.topLeft,
                      child: credit,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (mark != null && !beside)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: mark,
                                  ),
                                ),
                              ),
                            Text(
                              widget.kicker.toUpperCase(),
                              style: FactTypography.mono.copyWith(
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                                letterSpacing: 1.1,
                                color: Colors.white,
                              ),
                            ),
                            if (name != null) ...<Widget>[
                              const SizedBox(height: 2),
                              WholeWordText(name, style: nameStyle),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (mark != null && beside)
                Positioned(right: 18, bottom: 22, child: mark),
              Positioned(
                // Sichtbar 44, für den Finger 48.
                top: top + 6,
                right: 10,
                child: IconButton(
                  tooltip: strings.text('daily.close'),
                  onPressed: widget.onClose,
                  style: IconButton.styleFrom(
                    fixedSize: const Size.square(44),
                    backgroundColor: const Color(0x730E0B09),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

double _lineWidth(BuildContext context, String text, TextStyle style) =>
    // Geschützte Leerzeichen: die ganze Zeile zählt als ein Wort.
    longestWordWidth(context, text.replaceAll(' ', '\u00A0'), style);

/// RICHTIG / KNAPP DANEBEN / ERWISCHT / NICHT GANZ / GELESEN, schräg aufs
/// Bild gestempelt.
class _StampMark extends StatelessWidget {
  const _StampMark({
    required this.stamp,
    required this.animates,
    required this.announces,
  });

  static const TextStyle style = TextStyle(
    fontFamily: FactFont.display,
    fontWeight: FontWeight.w900,
    fontSize: 19,
    height: 1,
    letterSpacing: 1.5,
  );

  /// `cubic-bezier(.2,.9,.3,1.2)`.
  static const Cubic _curve = Cubic(0.2, 0.9, 0.3, 1.2);

  final DailyStamp stamp;
  final bool animates;
  final bool announces;

  @override
  Widget build(BuildContext context) {
    final Widget mark = Transform.rotate(
      angle: -9 * math.pi / 180,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xEBFFFAF0),
          border: Border.all(color: stamp.color, width: 3.5),
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x40000000),
              offset: Offset(0, 6),
              blurRadius: 18,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15.5, 10.5, 15.5, 9.5),
          child: Text(stamp.text, style: style.copyWith(color: stamp.color)),
        ),
      ),
    );
    final int delay = DailyHeader.stampDelay.inMilliseconds;
    final int total = delay + DailyHeader.stampDuration.inMilliseconds;
    return Semantics(
      key: DailyHeader.stampKey,
      container: true,
      liveRegion: announces,
      child: !animates
          ? mark
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: Duration(milliseconds: total),
              builder: (BuildContext context, double t, Widget? child) {
                final double at = ((t * total - delay) / (total - delay)).clamp(
                  0,
                  1,
                );
                // `dailyStampIn`: 2.3 → 0.94 bei 60 %, dann 1.
                final (double opacity, double scale) = at < 0.6
                    ? (
                        _curve.transform(at / 0.6),
                        2.3 - 1.36 * _curve.transform(at / 0.6),
                      )
                    : (
                        1,
                        0.94 +
                            0.06 *
                                _curve.transform(
                                  ((at - 0.6) / 0.4).clamp(0.0, 1.0),
                                ),
                      );
                return Opacity(
                  opacity: opacity.clamp(0, 1),
                  child: Transform.scale(scale: scale, child: child),
                );
              },
              child: mark,
            ),
    );
  }
}
