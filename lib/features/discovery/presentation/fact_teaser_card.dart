/// Die Karte zum angetippten Ballon, im Aussehen von
/// `NextFactBadge` (`02_Frontend/app/screen-map.jsx:2000-2054`) mit
/// `tone='orange'` (`:1927-1932`). Der PWA-Stand steht in
/// `docs/rebuild/p27-ballon-tipp.md`.
///
/// ## Die ganze Karte ist die Tippfläche, und sie öffnet trotzdem keine Akte
///
/// `onClick={onOpen}` sitzt am äußeren `div` (`:2010`), der Handlungsknopf
/// unten hat keinen eigenen Handler. Was die Handlung **ist**, entscheidet
/// der Aufrufer (`fact_collect_overlay.dart`): fern den Weg zeigen, nah
/// einsammeln, und nah an einem schon gesammelten Fakt das Blatt öffnen
/// (P101). Von fern öffnet sie es nie. Die alte Vorschau trug dazu
/// den Satz der Quelle „KEIN onClick mehr. Die Vorschau IST das Erlebnis fuer
/// entfernte Fakten; der Detail-Screen darf nur vor Ort geoeffnet werden"
/// (`:3882-3885` alt), und die Regel gilt weiter: wer hier einen dritten
/// Gesten-Empfänger einbaut, der die Akte öffnet, hebt die Vor-Ort-Mechanik
/// an der unauffälligsten Stelle auf. Der Test zählt die Empfänger.
///
/// ## Abweichungen von der Quelle
///
/// * **Keine feste Höchsthöhe.** `maxHeight:150` mit `overflow:hidden`
///   (`:2015`) schneidet im Browser still ab. Flutter meldet einen Überlauf,
///   und bei Schriftgröße 2,0 wäre er sicher. Die Zeile ist ohnehin auf zwei
///   Zeilen begrenzt, die Karte bleibt also kurz.
/// * **Die Handlung bricht um statt zu enden** (`whiteSpace: nowrap`,
///   `textOverflow: ellipsis`, `:2050`): bei großer Schrift stand sonst nur
///   „WEG ZEI…“ da (P120). Bei normaler Schrift passt sie in eine Zeile.
/// * **Die Pfeilfläche liegt über der Karte und nicht in der Kopfzeile.** Die
///   Quelle zieht den 44-Pixel-Knopf mit negativem Rand über die Zeile
///   (`:2030`). In Flutter trifft ein Tipp nur, was innerhalb seines
///   Elternteils liegt; eine überstehende Fläche wäre sichtbar und tot. Der
///   Pfeil steht deshalb in der Zeile, die Tippfläche liegt im Stapel der
///   ganzen Karte oben rechts darüber.
/// * **Die inneren Lichtkanten** (`inset 0 1px 0 …`, `:2013`) fehlen:
///   `BoxShadow` kennt kein `inset`.
/// * **Die Einblendung** ist beim Tipp die der alten Vorschau, 250 ms,
///   Aufsteigen um zehn Pixel. `NextFactBadge` selbst erscheint ohne
///   Animation; nur das Aufklappen aus der Pille hat eine (`nfbCardIn`,
///   [FactTeaserEntrance.expand]).
library;

import 'dart:math' as math;

import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/rolling_area.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

/// [text] in Großbuchstaben, die Einheit bleibt klein: „263 M“ sind keine Meter
/// (E-337).
String factTeaserUpperCase(String text) => text.toUpperCase().replaceAllMapped(
  RegExp(r'(?<=\d )K?M(?!\p{L})', unicode: true),
  (Match unit) => unit[0]!.toLowerCase(),
);

/// Die Farben des Tons `orange`, `NFB_TONES.orange` in `screen-map.jsx:1927`.
///
/// Nur dieser Ton: die Karte zum Ballon benutzt keinen anderen, und die
/// übrigen drei wären Vorrat (ADR-002).
abstract final class FactTeaserPalette {
  /// `linear-gradient(135deg,#C82A06 0%,#E8430D 40%,#FF7A2E 100%)`, die
  /// Mitte und das helle Ende so weit abgedunkelt, dass weiße Schrift überall
  /// 4,5 : 1 hat. In der Quelle waren es rechts 2,6 : 1 (E-617).
  static const LinearGradient gradient = LinearGradient(
    // 135° in CSS läuft von links oben nach rechts unten.
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFC82A06), Color(0xFFD83808), Color(0xFFD14600)],
    stops: <double>[0, 0.4, 1],
  );

  /// `glow: rgba(255,196,120,0.35)`, der Lichtfleck. In der Quelle liegt er
  /// oben rechts unter der Münzzahl, hier unten rechts, wo kein Text steht.
  static const Color glow = Color.fromRGBO(255, 196, 120, 0.35);

  /// `shadow: 0 10px 26px rgba(168,37,8,0.42)`.
  static const BoxShadow shadow = BoxShadow(
    color: Color.fromRGBO(168, 37, 8, 0.42),
    offset: Offset(0, 10),
    blurRadius: 26,
  );

  /// Alle Schrift. Die Quelle nimmt für die Kategorie 88 % Weiß und für die
  /// Münzzahl `#FFE066`; das Gelb kam auf 1,9 : 1 (E-617).
  static const Color text = Color(0xFFFFFFFF);

  /// `rgba(255,255,255,0.92)`, der Pfeil zum Einklappen (`:2032`).
  static const Color chevron = Color.fromRGBO(255, 255, 255, 0.92);

  /// `0 1px 0 rgba(120,20,2,0.45)` unter der Münzzahl (`:2022`).
  static const Shadow coinShadow = Shadow(
    color: Color.fromRGBO(120, 20, 2, 0.45),
    offset: Offset(0, 1),
  );

  /// `0 1px 0 rgba(120,20,2,0.35)` unter der Zeile (`:2045`).
  static const Shadow lineShadow = Shadow(
    color: Color.fromRGBO(120, 20, 2, 0.35),
    offset: Offset(0, 1),
  );

  /// `background: rgba(0,0,0,0.22)` der Handlungspille (`:2050`).
  static const Color pillBackground = Color.fromRGBO(0, 0, 0, 0.22);

  /// `border: 1px solid rgba(255,255,255,0.22)` der Pille (`:2050`).
  static const Color pillBorder = Color.fromRGBO(255, 255, 255, 0.22);

  /// `rgba(0,0,0,0.18)`, der weiche Schatten des Ballonkopfs (`:1986`).
  static const Color headSoftShadow = Color.fromRGBO(0, 0, 0, 0.18);
}

/// Wie die Karte erscheint.
enum FactTeaserEntrance {
  /// Die Einblendung der alten Vorschau, siehe den Bibliothekskopf.
  fade,

  /// `nfbCardIn` (`index.html:83`, `screen-map.jsx:5991`): direkt nach dem
  /// Aufklappen aus der Pille „Nächster Fakt“ (P27c).
  expand,
}

/// Die Karte selbst.
///
/// Bekommt fertige Texte herein und liest keinen Provider: Kategoriename,
/// Zeile und Handlung hängen an Sprache, Ortung und Kamerazustand, und das
/// gehört dem Aufrufer. So ist diese Datei ohne Riverpod prüfbar.
class FactTeaserCard extends StatelessWidget {
  /// Erzeugt die Karte.
  const FactTeaserCard({
    required this.style,
    required this.categoryName,
    required this.coins,
    required this.coinsLabel,
    required this.line,
    required this.cta,
    required this.collapseLabel,
    required this.onOpen,
    this.wayLength,
    this.wholeLine = false,
    this.lineSpoken,
    this.readLabel,
    this.onRead,
    this.onCollapse,
    this.closes = false,
    this.entrance = FactTeaserEntrance.fade,
    this.maxHeight = double.infinity,
    super.key,
  });

  /// `left: 10, right: 10` des Halters, `screen-map.jsx:5990`.
  static const double horizontalInset = 10;

  /// `borderRadius: 16`, `:2012`.
  static const double cornerRadius = 16;

  /// Durchmesser des Ballonkopfs, `size={40}` (`:6001`).
  static const double headSize = 40;

  /// `gap: 10` zwischen Ballonkopf und Zeile, `:2036`.
  static const double bodyGap = 10;

  /// Die Tippfläche des Pfeils, `width:44, height:44` (`:2030`).
  static const double collapseTargetSize = 44;

  /// Was der Pfeil in der Kopfzeile wirklich belegt: 44 minus die negativen
  /// Ränder links 6 und rechts 12 (`margin:'-14px -12px -14px -6px'`).
  static const double collapseSlotWidth = 26;

  /// Dauer der Einblendung, siehe den Bibliothekskopf.
  static const Duration fadeIn = Duration(milliseconds: 250);

  /// Dauer von `nfbCardIn`, `0.28s` (`screen-map.jsx:5991`).
  static const Duration expandIn = Duration(milliseconds: 280);

  /// `cubic-bezier(.2,.8,.2,1)`, die Kurve von `nfbCardIn` und `nfbPillIn`.
  static const Curve nfbCurve = Cubic(0.2, 0.8, 0.2, 1);

  /// „Trotzdem lesen“.
  static const Key readKey = ValueKey<String>('fact-teaser-read');

  /// Der Lichtfleck, Kennung für Tests.
  static const Key glowKey = Key('fact-teaser-glow');

  /// Schlüssel der Verschiebung beim Erscheinen, für den Test.
  static const Key entranceKey = ValueKey<String>('fact-teaser-entrance');

  /// Schlüssel des Ballonkopfs, für Maßprüfungen im Test.
  static const Key balloonHeadKey = ValueKey<String>('fact-teaser-head');

  /// Schlüssel der Tippfläche zum Einklappen, für Maßprüfungen im Test.
  static const Key collapseTargetKey = ValueKey<String>('fact-teaser-collapse');

  /// Farbe und Zeichen der Kategorie.
  final FactCategoryStyle style;

  /// Der Name der Kategorie in der Sprache des Nutzers, `t('cat.'+…)`.
  final String categoryName;

  /// Die Münzen rechts oben (`:2023`). `null` zeigt keine: ein schon
  /// gesammelter Fakt bringt keine mehr (P101).
  final int? coins;

  /// Wie die Vorlesehilfe die Münzen nennt, `fact.coinsLabel`.
  final String coinsLabel;

  /// Die Zeile neben dem Ballonkopf, `title` (`:2045`).
  final String line;

  /// Wie die Vorlesehilfe [line] sagt, sonst wie sie dasteht.
  final String? lineSpoken;

  /// „Trotzdem lesen“ unter der Handlung, nur an einem geschlossenen Halt
  /// einer Tour (P170). Sonst gibt es auf der Karte keinen zweiten Weg.
  final String? readLabel;

  /// Der Tipp darauf.
  final VoidCallback? onRead;

  /// Ob [line] ganz dasteht, auch über zwei Zeilen hinaus. Für einen Hinweis,
  /// der auch bei großer Schrift nicht enden darf, bevor er das Wichtige
  /// gesagt hat (P117).
  final bool wholeLine;

  /// Die Beschriftung der Handlungspille, `cta` (`:2050`).
  final String cta;

  /// Wie weit der gezeigte Weg noch ist und was die Zahl bedeutet, „850 m zu
  /// Fuß“ oder „600 m Luftlinie“ (P41). `null` ohne Weg.
  ///
  /// Eine eigene Zeile und nicht in der Pille: dort bliebe für beide Angaben auf
  /// schmalen Telefonen kein Platz. Sie steht vom Tipp an da, die Antwort des
  /// Servers ändert nur die Wörter und verschiebt nichts.
  final String? wayLength;

  /// Die Vorlesehilfe des Pfeils, `map.nfb.collapse`.
  final String collapseLabel;

  /// Tipp auf die Karte, `onOpen` (`:2010`).
  final VoidCallback onOpen;

  /// Tipp auf den Pfeil, `onCollapse` (`:2028`).
  ///
  /// **`null` heißt: kein Pfeil.** Die Quelle übergibt im Sammelradius `null`
  /// (`:6000`), und `NextFactBadge` zeichnet ihn dann nicht (P27c).
  final VoidCallback? onCollapse;

  /// Ob [onCollapse] die Karte ganz schließt: dann steht ein Kreuz statt des
  /// Pfeils. So, wenn es keine Pille gibt, in die sie sich einklappen könnte
  /// (P173).
  final bool closes;

  /// Wie die Karte erscheint, siehe [FactTeaserEntrance].
  final FactTeaserEntrance entrance;

  /// Höher wird sie bei großer Schrift nicht: die Handlung bleibt stehen, der
  /// Text darüber lässt sich schieben (E-547). Bei gewohnter Schrift ist sie
  /// etwa 144 hoch und braucht das nicht.
  final double maxHeight;

  /// Ob die Schrift so groß ist, dass die Zeile ohne Grenze läuft.
  static bool _hasLargeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 14;

  @override
  Widget build(BuildContext context) {
    const BorderRadius radius = BorderRadius.all(Radius.circular(cornerRadius));
    // Der Pfeil gehört zum Text und schiebt sich mit ihm, sonst träfe ein Tipp
    // in die Ecke einen Pfeil, der nicht mehr da ist.
    final Widget text = Stack(
      children: <Widget>[
        Padding(
          // `padding: '11px 13px'`, `:2012`.
          padding: const EdgeInsets.fromLTRB(13, 11, 13, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _header(MediaQuery.textScalerOf(context).scale(11)),
              // `marginBottom: 8` der Kopfzeile, `:2016`.
              const SizedBox(height: 8),
              _body(context),
              if (wayLength case final String length) _wayLength(length),
            ],
          ),
        ),
        if (onCollapse != null)
          Positioned(top: 0, right: 1, child: _collapseTarget()),
      ],
    );
    final Widget content = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (maxHeight.isFinite && _hasLargeText(context))
            Flexible(
              child: RollingArea(
                barColor: RollingArea.onColor,
                physics: const ClampingScrollPhysics(),
                child: text,
              ),
            )
          else
            text,
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 0, 13, 11),
            // Auf einem kleinen Telefon nähme die Handlung bei dreifacher
            // Schrift die ganze Karte ein, samt Text und Pfeil (E-760).
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 2.3,
              child: onRead == null
                  ? _pill()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[_pill(), _readButton()],
                    ),
            ),
          ),
        ],
      ),
    );
    final Widget card = DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: FactTeaserPalette.gradient,
        boxShadow: <BoxShadow>[FactTeaserPalette.shadow],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: <Widget>[
            // Der Lichtfleck (`:2015`), kleiner als die 140 der Quelle. Bei großer
            // Schrift steht auch unten Text, dann fehlt er.
            if (!_hasLargeText(context))
              const Positioned(
                key: glowKey,
                bottom: -65,
                right: -45,
                width: 110,
                height: 110,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          FactTeaserPalette.glow,
                          Color(0x00FFC478),
                        ],
                        // `transparent 70%`.
                        stops: <double>[0, 0.7],
                      ),
                    ),
                  ),
                ),
              ),
            content,
          ],
        ),
      ),
    );
    final Widget tappable = Semantics(
      container: true,
      button: true,
      child: TapArea(
        // Opak, damit auch die Lücken zwischen den Texten treffen: die
        // ganze Karte ist die Tippfläche.
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: card,
      ),
    );
    // `.nfb-anim` fällt bei `prefers-reduced-motion: reduce` weg
    // (`index.html:84`). Hier gilt das für beide Einblendungen.
    if (MediaQuery.disableAnimationsOf(context)) {
      return tappable;
    }
    // **Ein Baum für beide Einblendungen**, nur Dauer, Kurve und Matrix
    // wechseln. Wechselt [entrance] an einer stehenden Karte (der Aufrufer
    // nimmt `expand` nach 400 ms zurück, wie `nfbJustExpanded`), bleibt der
    // Zustand erhalten und nichts spielt noch einmal ab; zwei getrennte
    // Bäume ließen die Karte dabei neu einblenden.
    final bool expand = entrance == FactTeaserEntrance.expand;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: expand ? expandIn : fadeIn,
      curve: expand ? nfbCurve : Curves.ease,
      builder: (BuildContext context, double t, Widget? child) => Opacity(
        // Die Kurve schießt nicht über, die Deckkraft bleibt trotzdem
        // sicher in ihrem Bereich.
        opacity: t.clamp(0, 1),
        child: Transform(
          key: entranceKey,
          // `transformOrigin: '100% 100%'`, rechts unten, wo die Pille
          // stand. Für das reine Aufsteigen ohne Bedeutung.
          alignment: Alignment.bottomRight,
          transform: expand
              // `nfbCardIn`: `translateY(14px) scale(0.96)`.
              ? (Matrix4.translationValues(0, 14 * (1 - t), 0)
                  ..scaleByDouble(0.96 + 0.04 * t, 0.96 + 0.04 * t, 1, 1))
              // Die alte Vorschau: zehn Pixel Aufsteigen.
              : Matrix4.translationValues(0, 10 * (1 - t), 0),
          child: child,
        ),
      ),
      child: tappable,
    );
  }

  /// Kopfzeile: Kategorie links, Münzen und Pfeil rechts (`:2016-2034`).
  /// [textHeight] ist die Schriftgröße auf dem Schirm, die Zeichen wachsen mit.
  Widget _header(double textHeight) => Row(
    children: <Widget>[
      Expanded(
        // Bei großer Schrift wird die Zeile kleiner statt gekürzt: „HISTORIS…“
        // liest niemand gern (E-373).
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: <Widget>[
                SymbolIcon(
                  style.symbol,
                  size: textHeight * 1.4,
                  colors: SymbolColors.ink(FactTeaserPalette.text),
                ),
                SizedBox(width: textHeight * 0.7),
                Text(
                  // `textTransform: 'uppercase'`. Wie überall im Neubau am
                  // Widget und nicht im Wörterbuch.
                  categoryName.toUpperCase(),
                  maxLines: 1,
                  softWrap: false,
                  // `JetBrains Mono, 11, 600, letterSpacing .2em`.
                  style: FactTypography.mono.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 11 * 0.2,
                    color: FactTeaserPalette.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (coins case final int coins) ...<Widget>[
        const SizedBox(width: 6),
        Text(
          '$coins',
          maxLines: 1,
          // Die Münze daneben ist stumm.
          semanticsLabel: '$coins $coinsLabel',
          // `JetBrains Mono, 9.5, 700, letterSpacing .18em`, in der Quelle gelb.
          // Hier 11 wie die Kategorie daneben (P123).
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 11 * 0.18,
            color: FactTeaserPalette.text,
            shadows: const <Shadow>[FactTeaserPalette.coinShadow],
          ),
        ),
        SizedBox(width: textHeight * 0.45),
        // Nicht größer als in der Pille oben, sonst fehlt der Kategorie Platz.
        AppCoin(size: math.min(textHeight * 1.35, 22)),
      ],
      // `gap: 2`, dann der Platz, den der Pfeil in der Zeile belegt. Gezeichnet
      // wird er hier, getroffen wird er über [_collapseTarget]. Ohne
      // [onCollapse] gibt es ihn nicht (`{onCollapse && …}`, `:2028`).
      if (onCollapse != null) ...<Widget>[
        const SizedBox(width: 2),
        SizedBox(
          width: collapseSlotWidth,
          child: Align(
            alignment: const Alignment(0.4, 0),
            child: closes
                ? Icon(Icons.close, size: 16, color: FactTeaserPalette.text)
                : const CustomPaint(
                    size: Size(16, 16),
                    painter: _ChevronDownPainter(),
                  ),
          ),
        ),
      ],
    ],
  );

  /// Die unsichtbare 44-Pixel-Fläche über dem Pfeil, siehe Bibliothekskopf.
  ///
  /// **`HitTestBehavior.opaque`**, eine bezahlte Lehre aus der Jagd-Pille:
  /// ohne sie träfe nur, was gezeichnet ist, und hier ist nichts gezeichnet.
  /// Als innerster Empfänger gewinnt sie gegen die Karte, das ist das
  /// `e.stopPropagation()` der Quelle.
  ///
  /// **`container: true`**, gemessen: ohne eigenen Knoten verschmilzt die
  /// Beschriftung mit dem Tipp-Knoten der Karte, und eine Vorlesehilfe fände
  /// den Knopf „Karte einklappen“ nicht als eigenen Knopf.
  Widget _collapseTarget() => Semantics(
    onTap: onCollapse,
    container: true,
    button: true,
    label: collapseLabel,
    excludeSemantics: true,
    child: TapArea(
      key: collapseTargetKey,
      behavior: HitTestBehavior.opaque,
      onTap: onCollapse,
      child: const SizedBox.square(dimension: collapseTargetSize),
    ),
  );

  /// Ballonkopf und Zeile, `:2036-2047`.
  ///
  /// Bei großer Schrift ohne Grenze: zwei Zeilen reichten dort nur für ein
  /// paar Wörter (E-349).
  Widget _body(BuildContext context) {
    final bool whole = wholeLine || _hasLargeText(context);
    // `Nunito, 900, 14, lineHeight 1.25, letterSpacing -0.005em`.
    final TextStyle lineStyle = FactTypography.emphasis.copyWith(
      fontSize: 14,
      height: 1.25,
      letterSpacing: 14 * -0.005,
      color: const Color(0xFFFFFFFF),
      shadows: const <Shadow>[FactTeaserPalette.lineShadow],
    );
    return Row(
      children: <Widget>[
        _balloonHead(),
        const SizedBox(width: bodyGap),
        Expanded(
          child: lineSpoken != null
              ? Semantics(
                  label: lineSpoken,
                  excludeSemantics: true,
                  child: WholeWordText(line, style: lineStyle),
                )
              : whole
              ? WholeWordText(line, style: lineStyle)
              : Text(
                  line,
                  // `WebkitLineClamp: 2`.
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: lineStyle,
                ),
        ),
      ],
    );
  }

  /// `NFBBalloonHead` mit `size={40} ring={false}` (`:1981-1991`, `:6001`):
  /// Kreis in Kategoriefarbe, 2 px Rand in der dunklen Kategoriefarbe,
  /// darin das Zeichen. Es wächst nicht mit der Schrift, der Kreis auch nicht.
  Widget _balloonHead() => Container(
    key: balloonHeadKey,
    width: headSize,
    height: headSize,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: style.color,
      border: Border.all(color: style.darkColor, width: 2),
      boxShadow: <BoxShadow>[
        // `0 2px 0 ${dk}, 0 3px 8px rgba(0,0,0,0.18)`.
        BoxShadow(color: style.darkColor, offset: const Offset(0, 2)),
        const BoxShadow(
          color: FactTeaserPalette.headSoftShadow,
          offset: Offset(0, 3),
          blurRadius: 8,
        ),
      ],
    ),
    child: SymbolIcon(
      style.symbol,
      size: headSize * symbolInBalloon,
      colors: style.symbolColors,
    ),
  );

  Widget _wayLength(String length) => Padding(
    // Bündig mit der Zeile neben dem Ballonkopf.
    padding: const EdgeInsets.only(top: 4, left: headSize + bodyGap),
    child: WholeWordText(
      length,
      style: FactTypography.emphasis.copyWith(
        fontSize: 13,
        height: 1.25,
        color: const Color(0xFFFFFFFF),
        shadows: const <Shadow>[FactTeaserPalette.lineShadow],
      ),
    ),
  );

  Widget _readButton() => Padding(
    padding: const EdgeInsets.only(left: 38),
    child: Semantics(
      container: true,
      button: true,
      child: TapArea(
        key: readKey,
        behavior: HitTestBehavior.opaque,
        onTap: onRead,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: WholeWordText(
                readLabel!,
                style: FactTypography.emphasis.copyWith(
                  fontSize: 14,
                  color: FactTeaserPalette.text,
                  decoration: TextDecoration.underline,
                  decorationColor: FactTeaserPalette.text,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Die Handlungspille, `:2050-2053`.
  Widget _pill() => Padding(
    // `marginTop: 9, marginLeft: 50`.
    padding: const EdgeInsets.only(top: 9, left: 50),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: FactTeaserPalette.pillBackground,
        // `borderRadius: 999` in der Quelle. Einzeilig sieht das gleich aus;
        // bei zwei Zeilen schnitte die volle Rundung in die Buchstaben.
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        border: Border.all(color: FactTeaserPalette.pillBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: WholeWordText(
              factTeaserUpperCase(cta),
              // `JetBrains Mono, 11, 700, letterSpacing .18em`.
              style: FactTypography.mono.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 11 * 0.18,
                color: const Color(0xFFFFFFFF),
              ),
            ),
          ),
          // `gap: 5`, dann der Pfeil nach rechts.
          const SizedBox(width: 5),
          const CustomPaint(size: Size(11, 11), painter: _ArrowRightPainter()),
        ],
      ),
    ),
  );
}

/// `<path d="M4 6l4 4 4-4"/>` in einem 16er-Feld, Strich 2, runde Enden.
class _ChevronDownPainter extends CustomPainter {
  const _ChevronDownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / 16;
    final Path path = Path()
      ..moveTo(4 * s, 6 * s)
      ..lineTo(8 * s, 10 * s)
      ..lineTo(12 * s, 6 * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = FactTeaserPalette.chevron
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ChevronDownPainter oldDelegate) => false;
}

/// `<path d="M5 12h14M13 6l6 6-6 6"/>` in einem 24er-Feld, Strich 2,4.
class _ArrowRightPainter extends CustomPainter {
  const _ArrowRightPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width / 24;
    final Path path = Path()
      ..moveTo(5 * s, 12 * s)
      ..lineTo(19 * s, 12 * s)
      ..moveTo(13 * s, 6 * s)
      ..lineTo(19 * s, 12 * s)
      ..lineTo(13 * s, 18 * s);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ArrowRightPainter oldDelegate) => false;
}
