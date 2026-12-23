/// Die Ballons der Fakten: ihre Maße, ihr Pinsel und die stehenden Bilder, mit
/// denen der Symbol-Layer sie zeichnet.
///
/// ## Zwei Entscheidungen des Product Owners stecken hier drin
///
/// 1. **Die Ballons werden nativ gezeichnet**, nicht als Flutter-Widgets über
///    der Karte. Ein Symbol-Layer kostet bei 600 Fakten null Widgets und null
///    Aufbauten je Bild; 600 Positionswidgets kosten beides bei jeder
///    Kamerabewegung.
/// 2. **Die Bilder entstehen zur Laufzeit und liegen nicht als Dateien im
///    Repository.** So folgen sie den Design-Tokens: eine Kategoriefarbe
///    ändert sich an einer Stelle und nicht in zwölf PNG-Dateien.
///
/// ## Die Auflage zu Punkt 1
///
/// Die native Zeichnung gilt nur mit Animation, Glühen und Drehung (Auflage
/// des Product Owners, siehe `REBUILD_STATUS.md`). Deshalb verlässt die
/// Handvoll Ballons innerhalb von 150 Metern die native Überlagerung und wird
/// von `fact_balloon_overlay.dart` als Flutter-Widget gezeichnet; alles
/// darüber hinaus bleibt nativ.
///
/// **Und deshalb malt beides derselbe Pinsel.** [paintFactBalloon] zeichnet
/// sowohl in die `Picture` dieser Fabrik als auch auf die Leinwand des
/// lebenden Widgets. Zwei Umsetzungen desselben Ballons wären nie gleichzeitig
/// sichtbar und liefen deshalb unbemerkt auseinander; sichtbar würde es erst
/// als Sprung beim Überqueren der 150-Meter-Grenze.
///
/// ## Warum die Maße hier stufenlos sind, die Bilder aber nicht
///
/// [FactBalloonMetrics] rechnet den Kopf stufenlos von 26 auf 48 Pixel
/// (`screen-map.jsx:2252-2256`). Stufenlos heißt: unendlich viele Bilder. Die
/// Achsen dieser **Fabrik** sind deshalb Kategorie mal
/// Sammelzustand und nichts sonst, also eine zweistellige Zahl von Bildern;
/// sie zeichnet allein den ruhenden Ballon ([FactBalloonMetrics.resting]). Die
/// Betonung dazwischen zeichnet das Widget.
library;

import 'dart:ui' as ui;

import 'package:fact_app/core/theme/map_colors.dart';
import 'package:fact_app/core/widgets/balloon_painter.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

// Maße und Pinsel zogen mit P107 nach `core/widgets`, weil auch der Creator den
// Ballon zeichnet. Wer die Ballons der Karte braucht, bekommt beides hier.
export 'package:fact_app/core/widgets/balloon_painter.dart';

/// Der Sammelzustand „noch nicht gesammelt", siehe auch [factCollectedState].
const String factNotCollectedState = 'uncollected';

/// Der Sammelzustand „schon gesammelt", `screen-map.jsx:2147-2181`.
///
/// Ohne diesen Zustand sähe ein gesammelter Fakt aus wie ein neuer, und es
/// fehlte die einzige Rückmeldung, die dem Nutzer auf der Karte zeigt, wo er
/// schon war.
const String factCollectedState = 'collected';

/// Alle Sammelzustände, in der Reihenfolge, in der die Bilder entstehen.
const List<String> factBalloonStates = <String>[
  factNotCollectedState,
  factCollectedState,
];

/// Die drei Farbstufen des goldenen Kopfes,
/// `radial-gradient(circle at 35% 28%,#EAD58E 0%,#B0974A 45%,#6E5826 100%)`.
const List<Color> factGoldHeadColors = <Color>[
  Color(0xFFEAD58E),
  Color(0xFFB0974A),
  Color(0xFF6E5826),
];

/// Die Haltepunkte dazu.
const List<double> factGoldHeadStops = <double>[0, 0.45, 1];

/// Wo die Mitte des Verlaufs liegt, als Anteil des Kopfdurchmessers.
///
/// `circle at 35% 28%`. Der Ursprung ist die linke obere Ecke des Kopfkastens,
/// die Kreismitte liegt bei 50/50; die Verschiebung ist also die Differenz.
const Offset factGoldHeadGradientCenter = Offset(0.35 - 0.5, 0.28 - 0.5);

/// Der Radius des Verlaufs, als Anteil des Kopfdurchmessers.
///
/// CSS ohne Größenangabe heißt `farthest-corner`. Vom Punkt (0,35 | 0,28) ist
/// die entfernteste Ecke des Kopfkastens (1 | 1), und
/// `sqrt(0,65² + 0,72²) = 0,9702`.
const double factGoldHeadGradientRadius = 0.9702;

/// Die Sättigung des goldenen Kopfes, `filter: saturate(0.62)`.
const double factGoldHeadSaturation = 0.62;

/// Der Rahmen des goldenen Kopfes, `2px solid rgba(240,220,150,0.55)`.
///
/// 0,55 · 255 = 140,25, also `0x8C`.
const Color factGoldBorderColor = Color(0x8CF0DC96);

/// Die harte Kante unter dem goldenen Kopf, `0 3px 0 rgba(85,65,20,0.65)`.
///
/// 0,65 · 255 = 165,75, also `0xA6`.
const Color factGoldEdgeColor = Color(0xA6554114);

/// Der Ring um den goldenen Kopf, `0 0 0 4px rgba(205,180,105,0.2)`.
///
/// Ein `box-shadow` mit Streuung und ohne Versatz und Weichzeichnung ist ein
/// gleichmäßiger Ring; 0,2 · 255 = 51, also `0x33`.
const Color factGoldRingColor = Color(0x33CDB469);

/// Wie breit dieser Ring ist.
const double factGoldRingWidth = 4;

/// Der schwarze Schlagschatten des goldenen Kopfes,
/// `0 3px 10px rgba(0,0,0,0.2)`.
const double factGoldShadowAlpha = 0.2;

/// Die Farbe des goldenen Bodenschattens, `rgba(110,90,40,…)`.
const Color factGoldGroundShadowColor = Color(0xFF6E5A28);

/// Die beiden Deckkraftstufen des goldenen Bodenschattens, 0,4 und 0,1.
///
/// Der ungesammelte Ballon nimmt an denselben Haltepunkten `0x44` und `0x11`,
/// der goldene ist also **kräftiger**. Das ist gemessen und keine
/// Angleichung.
const int factGoldGroundShadowNearAlpha = 0x66;

/// Siehe [factGoldGroundShadowNearAlpha].
const int factGoldGroundShadowFarAlpha = 0x1A;

/// Die Deckkraft des Emojis auf einem goldenen Ballon, `opacity: 0.8`.
const double factGoldEmojiOpacity = 0.8;

/// Wie stark das Emoji entfärbt wird, `filter: grayscale(0.38)`.
const double factGoldEmojiGrayscale = 0.38;

/// Der Durchmesser des grünen Hakens, `width:14px;height:14px`.
const double factGoldCheckDiameter = 14;

/// Die Breite seines weißen Rahmens, `border:1.5px solid #fff`.
///
/// **Außen und nicht innen.** CSS rechnet mit `box-sizing: content-box`, die
/// 14 Pixel sind also der Inhalt und der Rahmen kommt darauf; der Kreis ist
/// damit 17 Pixel breit.
const double factGoldCheckBorderWidth = 1.5;

/// Das Grün des Hakens, `#1f8a3a`.
const Color factGoldCheckColor = Color(0xFF1F8A3A);

/// Wie weit der Haken über die rechte obere Ecke des Kopfkastens hinausragt,
/// `top:-5px;right:-6px`.
const Offset factGoldCheckOverhang = Offset(6, -5);

/// Die Stil-Kennung eines Ballons.
///
/// **Mit `fact.` davor, und das ist kein Schmuck.** Bilder gehören der Karte
/// und nicht einer Überlagerung: `MapLibreMapController.addImage` legt sie in
/// einen gemeinsamen Namensraum, den sich alle Layer teilen. Ohne Präfix hieße
/// das erste Bild des nächsten Features vielleicht ebenfalls `hist`, und eines
/// von beiden verschwände lautlos.
String factBalloonStyleId(String categoryKey, String state) =>
    'fact.$categoryKey.$state';

/// Die Stil-Kennung desselben Ballons mit Ring am Ziel (P65).
///
/// Ein eigenes Bild und keine Eigenschaft im GeoJSON, weil `maplibre_gl
/// 0.26.2` keine Malwerte zur Laufzeit ändern kann (`setPaintProperty` fehlt,
/// siehe `map_surface.dart`). Der Zustand im GeoJSON bleibt der Sammelzustand;
/// das Ziel ist keine Eigenschaft des Fakts, sondern der Karte unten.
///
/// Drei Teile wie [factBalloonStyleId], damit [factBalloonCategoryOf] auch
/// diese Kennung zurückführt.
String factBalloonTargetStyleId(String categoryKey, String state) =>
    'fact.$categoryKey.$state-target';

/// Der Rückweg: welche Kategorie hinter einer Stil-Kennung steckt.
///
/// Gibt `null` zurück, wenn die Kennung nicht von [factBalloonStyleId] stammt
/// oder auf eine unbekannte Kategorie zeigt.
///
/// **Warum es den Rückweg gibt.** Die Näherungs-Animation zeichnet ihre
/// Ballons selbst und braucht dafür Farbe und Zeichen; was sie in der Hand
/// hält, ist ein `MapOverlayPoint`, und der trägt laut Vertrag nur eine
/// Zeichenkette. Der Vertrag darf keine Fakt-Kategorie kennen (Regel 18), also
/// bleibt der Weg zurück über den Namen.
///
/// **Er zerlegt und rät nicht.** Drei Teile, der erste `fact`, der zweite die
/// Kategorie: ein Name mit einem Punkt mehr oder weniger fällt heraus, statt
/// als Kategorie durchzugehen. Dass Hin- und Rückweg zusammenpassen, ist für
/// alle zwölf Kategorien zugesichert.
FactCategoryStyle? factBalloonCategoryOf(String styleId) {
  final List<String> parts = styleId.split('.');
  if (parts.length != 3 || parts.first != 'fact') {
    return null;
  }
  return factCategoryStylesByKey[parts[1]];
}

// -----------------------------------------------------------------------------
// Fabrik
// -----------------------------------------------------------------------------

/// Die Gestalt von [buildFactBalloonImages].
///
/// Benannt, damit `MapPage` sie als Naht annehmen kann: ein Test braucht ein
/// Zeichnen, das einmal scheitert, und das echte scheitert nicht auf Zuruf.
typedef BalloonImageBuilder =
    Future<List<MapOverlayImage>> Function({required double pixelRatio});

/// Zeichnet je Kategorie einen Ballon, für ein Gerät mit [pixelRatio].
///
/// Der Reihe nach und nicht nebenläufig: zwölf kleine Bilder sind in Summe
/// wenige Millisekunden, und `Picture.toImage` gleichzeitig zwölfmal zu
/// starten spart nichts, was der Aufwand wert wäre.
Future<List<MapOverlayImage>> buildFactBalloonImages({
  required double pixelRatio,
}) async {
  final List<MapOverlayImage> images = <MapOverlayImage>[];
  for (final bool targeted in <bool>[false, true]) {
    for (final FactCategoryStyle style in factCategoryStyles) {
      for (final String state in factBalloonStates) {
        images.add(
          await buildFactBalloonImage(
            style,
            pixelRatio: pixelRatio,
            state: state,
            targeted: targeted,
          ),
        );
      }
    }
  }
  return images;
}

/// Zeichnet einen einzelnen ruhenden Ballon.
///
/// [pixelRatio] ist das Bildverhältnis des Bildschirms. Das Bild wird
/// entsprechend größer gerechnet und meldet sein Verhältnis mit, damit
/// MapLibre es wieder auf die logische Größe bringt. Wer hier immer 1 liefert,
/// bekommt auf einem 3x-Gerät matschige Ballons; wer das Verhältnis
/// verschweigt, dreifach zu große.
Future<MapOverlayImage> buildFactBalloonImage(
  FactCategoryStyle style, {
  required double pixelRatio,
  String state = factNotCollectedState,
  bool targeted = false,
}) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  canvas.scale(pixelRatio);
  paintFactBalloon(canvas, style, state: state, targeted: targeted);

  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage(
    (factBalloonWidth * pixelRatio).round(),
    (factBalloonHeight * pixelRatio).round(),
  );
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();

  if (data == null) {
    // `toByteData` gibt `null` zurück, wenn das Bild nicht kodiert werden
    // konnte. Ein leeres Bild wäre ein Symbol-Layer, der lautlos nichts
    // zeichnet, also genau der Ausfall, gegen den dieser ganze Schritt gebaut
    // ist.
    throw StateError(
      'Ballonbild für ${style.key}/$state ließ sich nicht kodieren',
    );
  }

  return MapOverlayImage(
    styleId: targeted
        ? factBalloonTargetStyleId(style.key, state)
        : factBalloonStyleId(style.key, state),
    bytes: data.buffer.asUint8List(),
    pixelRatio: pixelRatio,
  );
}

// -----------------------------------------------------------------------------
// Der gemeinsame Pinsel
// -----------------------------------------------------------------------------

/// Zeichnet den Ballon in logischen Pixeln, mit der linken oberen Ecke seiner
/// Fläche im Ursprung.
///
/// **Diese eine Funktion malt beide Ballons**, das stehende PNG des
/// Symbol-Layers und den lebenden Ballon über der Karte. Ohne das gäbe es zwei
/// Umsetzungen desselben Bildes, die **nie gleichzeitig sichtbar sind** und
/// deshalb unbemerkt auseinanderlaufen; auffallen würde es erst als Sprung an
/// der 150-Meter-Grenze.
///
/// [spinDegrees] dreht **allein den Kopf** um seine senkrechte Achse, samt
/// seinen Schatten und seinem Zeichen: in der Quelle sitzt das `rotateY` an
/// `.coin-head` (`screen-map.jsx:2279`), und ein `box-shadow` gehört zum
/// Element und dreht sich mit.
///
/// [floatProgress] ist der Stand des Hüpfens, 0 am Boden und 1 im Scheitel.
/// Er treibt **zwei** Dinge, und beide gehören zusammen: der Kopf steigt um
/// [factBalloonFloatRise], und der Bodenschatten schrumpft und verblasst.
/// `screen-map.jsx:2300-2303` schaltet `coinFloatNear` und `coinShadowNear`
/// gemeinsam ein.
///
/// **Gehoben wird allein der Kopf.** `transform` verändert kein Layout, in der
/// Quelle bleiben Stiel und Bodenschatten deshalb an Ort und Stelle, wenn
/// `.coin-float-wrap` schwebt; der Schatten ändert nur seine Größe, nicht
/// seinen Platz.
///
/// [targeted] gibt dem Kopf den Ring des Fakts, der unten in der Karte steht
/// (P65, `screen-map.jsx:4955-4966`), statt seiner üblichen Schatten.
///
/// Die Zeichenreihenfolge ist die von CSS: Schatten liegen hinter dem Element,
/// und unter mehreren `box-shadow`-Einträgen liegt der zuerst genannte oben.
/// Gezeichnet wird deshalb von hinten nach vorn.
void paintFactBalloon(
  Canvas canvas,
  FactCategoryStyle style, {
  FactBalloonMetrics metrics = FactBalloonMetrics.resting,
  double spinDegrees = 0,
  double floatProgress = 0,
  String state = factNotCollectedState,
  bool targeted = false,
}) {
  final bool collected = state == factCollectedState;
  if (!collected && !targeted) {
    paintBalloon(
      canvas,
      color: style.color,
      darkColor: style.darkColor,
      glyph: style.emoji,
      metrics: metrics,
      spinDegrees: spinDegrees,
      floatProgress: floatProgress,
    );
    return;
  }
  final double headRadius = metrics.headDiameter / 2;
  final Offset headCenter = balloonHeadCenter(metrics, floatProgress);

  canvas.save();
  applyBalloonSpin(canvas, headCenter, spinDegrees);
  if (collected && !targeted) {
    paintCollectedBalloonHead(canvas, style, metrics, headCenter);
  } else {
    // P65: `!important` in der Quelle, der Ring ersetzt jeden anderen
    // Schatten des Kopfes, auch den Schein in der Nähe.
    _paintTargetRing(canvas, headCenter, headRadius);
    if (collected) {
      _paintGoldHead(canvas, style, metrics, headCenter);
    } else {
      canvas.drawCircle(headCenter, headRadius, Paint()..color = style.color);
      paintBalloonBorder(
        canvas,
        headCenter,
        headRadius,
        const Color(0x4DFFFFFF),
      );
      paintBalloonGlyph(canvas, style.emoji, headCenter, metrics.emojiSize);
    }
  }
  canvas.restore();

  paintBalloonStem(canvas, style.color, metrics);
  paintBalloonGroundShadow(
    canvas,
    collected ? factGoldGroundShadowColor : style.color,
    metrics,
    metrics.height - factBalloonGroundShadowHeight,
    floatProgress: floatProgress,
    nearAlpha: collected ? factGoldGroundShadowNearAlpha : 0x44,
    farAlpha: collected ? factGoldGroundShadowFarAlpha : 0x11,
  );
}

/// Zeichnet allein den goldenen Kopf eines gesammelten Ballons, mit seinen
/// Schatten, um [headCenter].
///
/// Eigene Funktion, weil er sich beim Einsammeln über der Karte dreht, ohne
/// Stiel und Bodenschatten (`fact_collect_spin.dart`, P123).
void paintCollectedBalloonHead(
  Canvas canvas,
  FactCategoryStyle style,
  FactBalloonMetrics metrics,
  Offset headCenter,
) {
  _paintGoldHeadShadows(canvas, metrics, headCenter);
  _paintGoldHead(canvas, style, metrics, headCenter);
}

void _paintGoldHead(
  Canvas canvas,
  FactCategoryStyle style,
  FactBalloonMetrics metrics,
  Offset headCenter,
) {
  final double headRadius = metrics.headDiameter / 2;
  canvas.drawCircle(
    headCenter,
    headRadius,
    _goldHeadPaint(headCenter, metrics.headDiameter),
  );
  // `rgba(240,220,150,0.55)` beim goldenen, sonst wie jeder Ballon.
  paintBalloonBorder(canvas, headCenter, headRadius, factGoldBorderColor);
  _paintGoldEmoji(canvas, style.emoji, headCenter, metrics.emojiSize);
  _paintCollectedCheck(canvas, headCenter, headRadius);
}

/// Der Pinsel des goldenen Kopfes.
///
/// **Der Verlauf und die Sättigung in einem Zug.** CSS legt beides
/// übereinander (`background: radial-gradient(...)` plus
/// `filter: saturate(0.62)`), und `Paint.colorFilter` tut genau das: er wirkt
/// auf die Farben dieses einen Zeichenbefehls, ohne eine eigene Ebene. Wer
/// stattdessen die drei Farbstufen vorab entsättigt, bekommt dasselbe
/// Ergebnis, weil die Sättigungsmatrix linear ist; er verliert aber die
/// Ähnlichkeit zur Quelle, und beim nächsten Lesen ist nicht mehr zu sehen,
/// woher die Zahlen kommen.
Paint _goldHeadPaint(Offset headCenter, double headDiameter) => Paint()
  ..shader = ui.Gradient.radial(
    headCenter + factGoldHeadGradientCenter * headDiameter,
    factGoldHeadGradientRadius * headDiameter,
    factGoldHeadColors,
    factGoldHeadStops,
  )
  ..colorFilter = _saturationFilter(factGoldHeadSaturation);

/// Die drei Schatten des goldenen Kopfes,
/// `0 3px 0 rgba(85,65,20,0.65), 0 0 0 4px rgba(205,180,105,0.2),
/// 0 3px 10px rgba(0,0,0,0.2)`.
///
/// Gezeichnet wird von hinten nach vorn, also in der umgekehrten Reihenfolge
/// der CSS-Liste: dort liegt der erste Schatten obenauf.
void _paintGoldHeadShadows(
  Canvas canvas,
  FactBalloonMetrics metrics,
  Offset headCenter,
) {
  final double headRadius = metrics.headDiameter / 2;
  canvas
    // `0 3px 10px rgba(0,0,0,0.2)`. Blur-Radius 10 heißt Standardabweichung 5.
    ..drawCircle(
      headCenter.translate(0, factBalloonRestingShadowOffsetY),
      headRadius,
      Paint()
        ..color = const Color(0xFF000000).withValues(alpha: factGoldShadowAlpha)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          factBalloonRestingShadowBlur / 2,
        ),
    )
    // `0 0 0 4px rgba(205,180,105,0.2)`: kein Versatz, keine Weichzeichnung,
    // nur Streuung. Das ist ein gleichmäßiger Ring um den Kopf.
    ..drawCircle(
      headCenter,
      headRadius + factGoldRingWidth,
      Paint()..color = factGoldRingColor,
    )
    // `0 3px 0 rgba(85,65,20,0.65)`: die harte Kante, wie beim ungesammelten
    // Ballon, nur in Braun statt in der Kategoriefarbe.
    ..drawCircle(
      headCenter.translate(0, factBalloonRestingEdgeOffsetY),
      headRadius,
      Paint()..color = factGoldEdgeColor,
    );
}

/// Der grüne Haken oben rechts am goldenen Kopf.
///
/// CSS setzt ihn mit `top:-5px;right:-6px` an die **rechte obere Ecke des
/// Kopfkastens**, nicht an den Kreis. Der Kasten ist das Quadrat um den Kopf,
/// seine rechte obere Ecke liegt also bei `(mitte + radius, mitte - radius)`.
void _paintCollectedCheck(Canvas canvas, Offset headCenter, double headRadius) {
  final double inner = factGoldCheckDiameter / 2;
  final double outer = inner + factGoldCheckBorderWidth;
  final Offset boxTopRight = Offset(
    headCenter.dx + headRadius,
    headCenter.dy - headRadius,
  );
  final Offset center = Offset(
    boxTopRight.dx + factGoldCheckOverhang.dx - inner,
    boxTopRight.dy + factGoldCheckOverhang.dy + inner,
  );

  canvas
    // `box-shadow: 0 1px 3px rgba(0,0,0,0.35)`.
    ..drawCircle(
      center.translate(0, 1),
      outer,
      Paint()
        ..color = const Color(0x59000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    )
    ..drawCircle(center, outer, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(center, inner, Paint()..color = factGoldCheckColor);

  final TextPainter painter = TextPainter(
    text: const TextSpan(
      text: '✓',
      style: TextStyle(
        fontSize: 9,
        height: 1,
        fontWeight: FontWeight.w900,
        color: Color(0xFFFFFFFF),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
}

/// Die Sättigungsmatrix von CSS, `filter: saturate(s)`.
///
/// Die Gewichte sind die der Filter-Spezifikation (0,213 | 0,715 | 0,072).
/// Bei `s = 1` ist das die Einheitsmatrix, bei `s = 0` bleibt die Helligkeit.
ColorFilter _saturationFilter(double s) => ColorFilter.matrix(<double>[
  0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, 0, //
  0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, 0, //
  0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// Die Entfärbungsmatrix von CSS, `filter: grayscale(g)`.
///
/// `grayscale(g)` ist in der Spezifikation dasselbe wie `saturate(1 - g)`.
ColorFilter _grayscaleFilter(double g) => _saturationFilter(1 - g);

/// Der Ring um den Kopf des Fakts, der unten in der Karte steht (P65).
///
/// `box-shadow: 0 0 0 3px #fff, 0 0 0 6px #E8380D, 0 3px 12px
/// rgba(0,0,0,0.45)` (`screen-map.jsx:4964`), von hinten nach vorn: erst der
/// Schlagschatten, dann Rot mit Streuung 6, darüber Weiß mit Streuung 3. Die
/// Kopffüllung deckt danach die Mitte. Im ruhenden Bild reicht der Ring bis 6
/// Pixel über den Kopf hinaus und bleibt damit im freien Rand von 12.
void _paintTargetRing(Canvas canvas, Offset headCenter, double headRadius) {
  canvas
    ..drawCircle(
      headCenter.translate(0, 3),
      headRadius,
      Paint()
        ..color = FactMapColors.targetRingShadow
        // Blur-Radius 12 heißt Standardabweichung 6.
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    )
    ..drawCircle(
      headCenter,
      headRadius + 6,
      Paint()..color = FactMapColors.targetRingOuter,
    )
    ..drawCircle(
      headCenter,
      headRadius + 3,
      Paint()..color = FactMapColors.targetRingInner,
    );
}

/// Das Zeichen auf dem goldenen Ballon, blasser und entsättigt.
void _paintGoldEmoji(
  Canvas canvas,
  String glyph,
  Offset center,
  double fontSize,
) {
  // `opacity: 0.8` und `filter: grayscale(0.38)` auf dem inneren Element.
  // **Eine eigene Ebene ist hier nötig und beim Kopf nicht:** ein
  // `colorFilter` am `Paint` wirkt nur auf einen Zeichenbefehl, und ein
  // `TextPainter` malt mehrere. Die Deckkraft trägt die Ebene selbst.
  canvas.saveLayer(
    Rect.fromCircle(center: center, radius: fontSize),
    Paint()
      ..colorFilter = _grayscaleFilter(factGoldEmojiGrayscale)
      ..color = const Color(0xFF000000).withValues(alpha: factGoldEmojiOpacity),
  );
  paintBalloonGlyph(canvas, glyph, center, fontSize);
  canvas.restore();
}
