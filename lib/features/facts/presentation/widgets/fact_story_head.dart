/// Der Kopf einer Geschichte ohne eigenes Bild (J172).
///
/// Bis zum 23.12. stand dort ein halber Bildschirm Farbverlauf. Jetzt springt
/// das Bild der Stadt ein ([FactCityHead]), mit dem Ort darauf und einer Zeile,
/// die sagt, was zu sehen ist. Hat die Stadt keines oder lässt es sich nicht
/// lesen, bleibt ein schmales Band in der Farbe der Kategorie
/// ([FactFlatHead]). Ziel ist ein echtes Bild zu jeder Geschichte.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/picture_credit.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/presentation/fact_category_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Das Bild einer Stadt, fertig für den Kopf einer Geschichte.
@immutable
final class FactCityPicture {
  /// Erzeugt es.
  const FactCityPicture({
    required this.image,
    required this.caption,
    required this.credit,
  });

  /// Das Bild. Es kommt mit der App, nie aus dem Netz.
  final ImageProvider<Object> image;

  /// Was zu sehen ist, etwa „Blick über München“. Ohne sie hielte man das Bild
  /// für ein Foto des Ortes.
  final String caption;

  /// Wem es gehört.
  final PictureCredit credit;
}

/// Das Nutzerfoto im Kopf einer Geschichte (P127, F14).
///
/// Es liegt über dem Kopf, der sonst dastünde, und ändert dessen Höhe nicht:
/// der Platz für Zeile und Fähnchen ist von Anfang an da, auch bei großer
/// Schrift. Ohne [image] steht noch alles wie ohne Foto.
@immutable
final class FactHeadPhoto {
  /// Erzeugt es.
  const FactHeadPhoto({
    required this.line,
    this.image,
    this.label,
    this.report,
  });

  /// Das Foto, `null` bis es da ist.
  final ui.Image? image;

  /// Von wem es ist. Vorher, was vermutlich dastehen wird: das hält den Platz.
  final String line;

  /// Die Zeile samt Bildbeschreibung für Bildschirmleser.
  final String? label;

  /// Der Knopf darauf: melden, am eigenen entfernen. Höchstens
  /// [FactStoryHead.reportSize] groß.
  final Widget? report;
}

/// Maße, Farben und Kennungen der beiden Köpfe.
abstract final class FactStoryHead {
  /// Das Stadtbild.
  static const Key cityImageKey = Key('fact-head-city-image');

  /// Das Farbband.
  static const Key flatKey = Key('fact-head-flat');

  /// Die Münze auf der Kante des Farbbands.
  static const Key coinKey = Key('fact-head-coin');

  /// Der Name des Ortes.
  static const Key placeKey = Key('fact-head-place');

  /// Die Zeile zum Stadtbild.
  static const Key captionKey = Key('fact-head-caption');

  /// Das Nutzerfoto.
  static const Key photoKey = Key('fact-head-photo');

  /// Die Zeile dazu.
  static const Key photoLineKey = Key('fact-head-photo-line');

  /// Der Platz für den Knopf zum Melden auf dem Foto.
  static const double reportSize = 48;

  /// So lange blendet das Foto ein.
  static const Duration photoFade = Duration(milliseconds: 300);

  /// Die Fläche hinter der Uhr, sobald der Text dort ankommt.
  static const Key statusCoverKey = Key('fact-status-cover');

  /// Unter der Schrift auf dem Bild. Weiß hält darauf auch über dem hellsten
  /// Himmel 4,7 : 1.
  static const Color textScrim = Color(0x8C000000);

  /// Unter den Knöpfen. Die Quelle nimmt `rgba(0,0,0,0.28)`; über einem hellen
  /// Himmel käme das weiße Zeichen damit nur auf 1,9 : 1.
  static const Color buttonGround = Color(0x8C000000);

  /// Der Platz für die Knöpfe unter der Uhr, mit Luft zur Schrift darunter.
  static const double buttonRowHeight = 66;

  /// So weit reicht der Kopf unter die runden Ecken des Blatts.
  static const double hang = 24;

  /// Durchmesser der Münze.
  static const double coinSize = 72;

  /// Wie hoch der Kopf mit Stadtbild über dem Blatt mindestens steht: ein
  /// knappes Drittel des Bildschirms, damit Titel und erste Zeile gleich zu
  /// sehen sind.
  static double cityHeightOf(double screenHeight) =>
      (screenHeight * 0.32).clamp(170, 300);
}

/// Der Ausschnitt des Stadtbilds zu einer Geschichte: für jede ihr eigener, und
/// immer derselbe, damit fünfzig Geschichten einer Stadt nicht gleich aussehen.
///
/// Fünfzehn Ausschnitte. Mit dem Schritt 7 liegen zwei aufeinanderfolgende
/// Kennungen immer weit auseinander.
({Alignment alignment, double zoom}) cityPictureCropOf(int factId) {
  final int index = factId * 7 % 15;
  return (
    // Etwas über der Mitte: unten steht die Schrift.
    alignment: Alignment((index % 5 - 2) / 2, -0.2),
    zoom: const <double>[1.08, 1.16, 1.24][index ~/ 5],
  );
}

/// Der Verlauf des Farbbands: die beiden Farben der Kategorie, so weit
/// abgedunkelt, dass weiße Schrift überall 4,5 : 1 hält.
List<Color> flatHeadColorsOf(Color color, Color dark) => <Color>[
  for (final Color ground in <Color>[dark, color])
    readableInkOn(ground, grounds: const <Color>[Color(0xFFFFFFFF)]),
];

const TextStyle _onPicture = TextStyle(color: Color(0xFFFFFFFF));

/// Die Schatten machen die Schrift auf einem unruhigen Bild ruhiger.
const List<Shadow> _shadows = <Shadow>[
  Shadow(color: Color(0x80000000), blurRadius: 4),
];

/// Die Zeile unter dem Ort.
final TextStyle _lineStyle = FactTypography.bodyText
    .merge(_onPicture)
    .copyWith(fontSize: 14, height: 1.4, shadows: _shadows);

class _Place extends StatelessWidget {
  const _Place(this.text, {this.textAlign});

  final String text;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => WholeWordText(
    text,
    key: FactStoryHead.placeKey,
    textAlign: textAlign,
    style: FactTypography.emphasis
        .merge(_onPicture)
        .copyWith(fontSize: 22, height: 1.2, shadows: _shadows),
  );
}

/// Zeigt [other], bis das Foto da ist, dann [own]. Beide halten ihren Platz von
/// Anfang an, damit nichts springt.
class _UntilPhoto extends StatelessWidget {
  const _UntilPhoto({
    required this.photo,
    required this.other,
    required this.own,
    this.alignment = AlignmentDirectional.topStart,
  });

  final FactHeadPhoto photo;
  final Widget other;
  final Widget own;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: photo.image == null ? 0 : 1,
    alignment: alignment,
    children: <Widget>[other, own],
  );
}

class _PhotoLine extends StatelessWidget {
  const _PhotoLine(this.photo, {this.textAlign});

  final FactHeadPhoto photo;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Semantics(
    key: FactStoryHead.photoLineKey,
    container: true,
    excludeSemantics: true,
    label: photo.label ?? photo.line,
    child: WholeWordText(photo.line, textAlign: textAlign, style: _lineStyle),
  );
}

/// Das Foto selbst, mittig beschnitten wie in der Vorschau beim Schreiben.
class _PhotoLayer extends StatelessWidget {
  const _PhotoLayer(this.image);

  final ui.Image image;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : FactStoryHead.photoFade,
    curve: Curves.easeOut,
    builder: (_, double opacity, Widget? child) =>
        Opacity(opacity: opacity, child: child),
    child: RawImage(
      key: FactStoryHead.photoKey,
      image: image,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Leicht abgedunkelt, oben etwas mehr: dort stehen Uhr und Akku. Nur
/// darübergelegt, das Bild selbst bleibt unverändert (P95).
class _Veil extends StatelessWidget {
  const _Veil();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: <Widget>[
      const ColoredBox(color: Color(0x1F000000)),
      Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: double.infinity,
          height:
              MediaQuery.paddingOf(context).top + FactStoryHead.buttonRowHeight,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x80000000), Color(0x00000000)],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

/// Der Kopf mit dem Bild der Stadt.
class FactCityHead extends StatelessWidget {
  /// Erzeugt ihn.
  const FactCityHead({
    required this.picture,
    required this.place,
    required this.captionLabel,
    required this.crop,
    required this.ground,
    required this.onBroken,
    required this.onOpenLink,
    required this.buttons,
    this.photo,
    super.key,
  });

  /// Das Bild mit Zeile und Nachweis.
  final FactCityPicture picture;

  /// Der Ort der Geschichte, leer ohne.
  final String place;

  /// Die Zeile, wie ein Bildschirmleser sie vorliest.
  final String captionLabel;

  /// Der Ausschnitt.
  final ({Alignment alignment, double zoom}) crop;

  /// Was unter dem Bild liegt, bis es da ist.
  final List<Color> ground;

  /// Das Bild ließ sich nicht lesen.
  final VoidCallback onBroken;

  /// Öffnet Quelle und Lizenz.
  final OpenLink onOpenLink;

  /// Zurück, Merken und Teilen, jeder mit seinem Platz.
  final List<Widget> buttons;

  /// Das Nutzerfoto, `null` wenn es an dieser Geschichte keines geben kann.
  final FactHeadPhoto? photo;

  @override
  Widget build(BuildContext context) {
    final FactHeadPhoto? photo = this.photo;
    final double top = MediaQuery.paddingOf(context).top;
    // Bei großer Schrift ist neben dem Nachweis kein Platz mehr.
    final bool stacked = MediaQuery.textScalerOf(context).scale(10) > 14;
    final Widget cityCredit = PictureCreditBadge(
      credit: picture.credit,
      onOpenLink: onOpenLink,
      // Gestapelt darf er ganz dastehen, die Lizenz soll nicht wegfallen.
      maxLines: stacked ? null : 2,
    );
    final Widget credit = photo == null
        ? cityCredit
        : _UntilPhoto(
            photo: photo,
            alignment: AlignmentDirectional.bottomEnd,
            other: cityCredit,
            own: SizedBox.square(
              dimension: FactStoryHead.reportSize,
              child: photo.report,
            ),
          );
    final Widget caption = Semantics(
      key: FactStoryHead.captionKey,
      container: true,
      excludeSemantics: true,
      label: captionLabel,
      child: WholeWordText(picture.caption, style: _lineStyle),
    );
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (place.isNotEmpty) _Place(place),
        if (photo == null)
          caption
        else
          _UntilPhoto(photo: photo, other: caption, own: _PhotoLine(photo)),
      ],
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: -FactStoryHead.hang,
            child: _backdrop(),
          ),
          Container(
            constraints: BoxConstraints(
              minHeight: FactStoryHead.cityHeightOf(
                MediaQuery.sizeOf(context).height,
              ),
            ),
            padding: EdgeInsets.only(top: top + FactStoryHead.buttonRowHeight),
            alignment: Alignment.bottomLeft,
            child: CustomPaint(
              painter: const _TextScrim(),
              child: Padding(
                // Das Schild bringt acht Pixel Rand für den Finger mit.
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
                child: stacked
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: words,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: credit,
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: words,
                            ),
                          ),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 128),
                            child: credit,
                          ),
                        ],
                      ),
              ),
            ),
          ),
          ...buttons,
        ],
      ),
    );
  }

  Widget _backdrop() => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(colors: ground)),
        ),
        Transform.scale(
          scale: crop.zoom,
          // Vom oberen Rand aus: so rücken Dächer und Türme unter die Knöpfe
          // statt dahinter.
          alignment: Alignment(crop.alignment.x, -1),
          child: Image(
            key: FactStoryHead.cityImageKey,
            image: picture.image,
            fit: BoxFit.cover,
            alignment: crop.alignment,
            // Die Datei ist kleiner als der Bildschirm Punkte hat.
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) {
              onBroken();
              return const SizedBox.shrink();
            },
          ),
        ),
        if (photo?.image case final ui.Image image) _PhotoLayer(image),
        const _Veil(),
      ],
    ),
  );
}

/// Dunkelt das Bild hinter der Schrift ab: weich hinein, dahinter gleichmäßig
/// bis unter das Blatt.
class _TextScrim extends CustomPainter {
  const _TextScrim();

  static const double _fade = 56;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect area = Rect.fromLTRB(
      0,
      -_fade,
      size.width,
      size.height + FactStoryHead.hang,
    );
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            FactStoryHead.textScrim.withAlpha(0),
            FactStoryHead.textScrim,
          ],
          stops: <double>[0, math.min(1, _fade / area.height)],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_TextScrim oldDelegate) => false;
}

/// Das schmale Band in der Farbe der Kategorie. Die Münze dazu sitzt auf der
/// Kante des Blatts, siehe [FactHeadCoin].
class FactFlatHead extends StatelessWidget {
  /// Erzeugt es.
  const FactFlatHead({
    required this.look,
    required this.place,
    required this.buttons,
    this.photo,
    super.key,
  });

  /// Farbe der Kategorie.
  final FactCategory look;

  /// Der Ort der Geschichte, leer ohne.
  final String place;

  /// Zurück, Merken und Teilen, jeder mit seinem Platz.
  final List<Widget> buttons;

  /// Das Nutzerfoto, `null` wenn es an dieser Geschichte keines geben kann.
  final FactHeadPhoto? photo;

  /// Unter der Schrift: die halbe Münze und etwas Luft.
  static const double _below = FactStoryHead.coinSize / 2 + 10;

  @override
  Widget build(BuildContext context) {
    final FactHeadPhoto? photo = this.photo;
    final Widget words = place.isEmpty
        ? const SizedBox(width: double.infinity)
        : Center(
            heightFactor: 1,
            child: _Place(place, textAlign: TextAlign.center),
          );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        key: FactStoryHead.flatKey,
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: -FactStoryHead.hang,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: flatHeadColorsOf(look.color, look.darkColor),
                ),
              ),
            ),
          ),
          if (photo?.image case final ui.Image image)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: -FactStoryHead.hang,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[_PhotoLayer(image), const _Veil()],
              ),
            ),
          Padding(
            padding: EdgeInsets.only(
              top:
                  MediaQuery.paddingOf(context).top +
                  FactStoryHead.buttonRowHeight,
            ),
            child: CustomPaint(
              painter: photo?.image == null ? null : const _TextScrim(),
              child: Padding(
                // Mit Foto liegt rechts neben der Münze das Fähnchen.
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  photo == null
                      ? _below
                      : math.max(_below, FactStoryHead.reportSize),
                ),
                child: photo == null
                    ? words
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          words,
                          _UntilPhoto(
                            photo: photo,
                            alignment: Alignment.topCenter,
                            other: const SizedBox.shrink(),
                            own: _PhotoLine(photo, textAlign: TextAlign.center),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (photo != null && photo.image != null)
            Positioned(
              right: 12,
              bottom: 0,
              width: FactStoryHead.reportSize,
              height: FactStoryHead.reportSize,
              child: photo.report ?? const SizedBox.shrink(),
            ),
          ...buttons,
        ],
      ),
    );
  }
}

/// Die goldene Münze mit dem Zeichen der Kategorie.
class FactHeadCoin extends StatelessWidget {
  /// Erzeugt sie auf [ground], der Farbe des Blatts.
  const FactHeadCoin({required this.look, required this.ground, super.key});

  /// Das Zeichen.
  final FactCategory look;

  /// Die Farbe des Rands.
  final Color ground;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      key: FactStoryHead.coinKey,
      width: FactStoryHead.coinSize,
      height: FactStoryHead.coinSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.factColors.gold,
        border: Border.all(color: ground, width: 4),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x33000000),
            offset: Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      // Gold ist hell und dunkel dasselbe Gold, also auch die Tinte darauf.
      child: SymbolIcon(
        look.symbol,
        size: 36,
        colors: SymbolColors.ink(FactColors.light.ink),
      ),
    ),
  );
}

/// Legt die Farbe des Blatts hinter Uhr und Akku, sobald das Blatt beim
/// Scrollen dort ankommt. Der Kopf darf unter die Uhr reichen, der Text nicht.
class FactStatusCover extends StatelessWidget {
  /// Erzeugt sie.
  const FactStatusCover({
    required this.scrolled,
    required this.head,
    required this.color,
    super.key,
  });

  /// Wie weit gescrollt ist.
  final ValueNotifier<double> scrolled;

  /// Der Kopf. Sein unterer Rand ist die Oberkante des Blatts.
  final GlobalKey head;

  /// Die Farbe des Blatts.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final double height = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<double>(
      valueListenable: scrolled,
      builder: (BuildContext context, double offset, _) {
        final RenderObject? box = head.currentContext?.findRenderObject();
        final double sheetTop = box is RenderBox && box.hasSize
            ? box.size.height - offset
            : double.infinity;
        // Auf 16 Pixeln eingeblendet; die Schrift beginnt erst 32 unter der
        // Kante des Blatts.
        final double opacity = ((height - sheetTop) / 16).clamp(0, 1);
        return IgnorePointer(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value:
                opacity < 0.5 || Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: SizedBox(
              key: FactStoryHead.statusCoverKey,
              width: double.infinity,
              height: height,
              child: Opacity(
                opacity: opacity,
                child: ColoredBox(color: color),
              ),
            ),
          ),
        );
      },
    );
  }
}
