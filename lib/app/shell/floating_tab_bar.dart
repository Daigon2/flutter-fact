import 'dart:math' show max;
import 'dart:ui' show ImageFilter;

import 'package:fact_app/app/shell/shell_tab.dart';
import 'package:fact_app/app/shell/shell_tab_icon.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die schwebende Glas-Leiste mit gleitender Linse, Pendant zu `TabBar` aus
/// `02_Frontend/app/chrome.jsx:52-181` am Stand der PWA vom Oktober 2026
/// (`286b4ab` Glas-Leiste, `511d0d7` Linse gleitet). Spezifikation mit allen
/// Werten: `docs/rebuild/p32-tabs.md`.
///
/// Was die Quelle als CSS-Variable setzt (`--stamp`), kommt aus
/// `context.factColors`. Was sie inline als `rgba(...)` setzt, steht weiter
/// unten als private Konstante: `FactColors` nimmt bewusst nur die Tokens aus
/// `styles.css` auf (siehe Abschnitt "Keine Schatten-Tokens" in
/// `core/theme/colors.dart`).
///
/// ## Die Linse braucht hier keinen Merkzettel
///
/// In der PWA bringt jeder Bildschirm seine eigene Leiste mit, deshalb merkt
/// sich `tabLensLastIdx` (`chrome.jsx:52-55`), wo die letzte stand, und setzt
/// die neue Linse vor dem ersten Bild dorthin zurück. Hier lebt die Leiste
/// einmal in `AppShell` und überlebt den Tabwechsel; ein `AnimatedAlign`
/// gleitet von selbst vom alten zum neuen Tab.
///
/// ## Nicht enthalten
///
/// * Der **Challenge-Punkt** (`chrome.jsx:157-164`) hängt an
///   `window.__huntActive`. Diesen Sitzungszustand gibt es in der Shell
///   nicht, und ihn hier zu erfinden hieße, einen Zustand zu bauen, den keine
///   Quelle deckt. Maße für den Nachbau: 8x8, Kreis, `top: 2`, `right: 6`,
///   Farbe `--stamp`, 2px Ring.
/// * Die **Inset-Schatten** von Leiste und Linse (`:114-115`, `:132-134`):
///   `BoxShadow` kennt keine. Die obere Lichtkante der Leiste (`:117-121`)
///   ist als eigene Linie gebaut und trägt den Glaseindruck; die übrigen
///   1px-Kanten fehlen bewusst.
class FloatingTabBar extends ConsumerWidget {
  /// [onSelected] bekommt den angetippten Tab, auch wenn er bereits aktiv ist.
  /// Der Aufrufer entscheidet, was ein erneuter Tipp auf den aktiven Tab tut.
  const FloatingTabBar({
    required this.current,
    required this.onSelected,
    this.marked = const <ShellTab>{},
    this.hints = const <ShellTab, String>{},
    this.tabs = defaultTabs,
    super.key,
  });

  /// Die vier der PWA. „Entdecken“ (E20) stellt `AppShell` mit seinem Schalter
  /// davor.
  static const List<ShellTab> defaultTabs = <ShellTab>[
    ShellTab.map,
    ShellTab.collection,
    ShellTab.challenges,
    ShellTab.profile,
  ];

  /// Mindestabstand der Leiste zum unteren Bildschirmrand.
  ///
  /// `chrome.jsx:101`: `bottom: max(14px, env(safe-area-inset-bottom, 0px))`.
  /// Also **Maximum**, keine Summe: auf einem Gerät mit Home-Indicator liegt
  /// die Leiste auf der sicheren Kante, nicht 14px darüber.
  ///
  /// **Die Rechnung der Quelle lautet anders, als dieser Vergleich vermuten
  /// lässt.** Das `bottom` der Quelle misst
  /// nicht ab der Bildschirmkante, sondern ab der Unterkante der
  /// `.app-frame`, und die ist auf dem Telefon schon um die Safe Area
  /// eingerückt: `index.html` legt `padding-bottom:
  /// env(safe-area-inset-bottom)` an den `body` und deckelt `#root` auf
  /// `100dvh` minus beide Einzüge, `ScreenFrame` gibt dem Rahmen darin
  /// `height: 100%` und `position: relative`. Die PWA zählt die Safe Area
  /// damit **zweimal**: auf einem Gerät mit 34 Pixel Home-Indicator schwebt
  /// ihre Leiste 68 statt 48 Pixel über der Kante.
  ///
  /// Übernommen ist deshalb die Absicht und nicht die Arithmetik.
  static const double minBottomInset = 14;

  /// Höhe der Pille bei Systemschriftgröße 1.0.
  ///
  /// 2x1 Rahmen (`chrome.jsx:110`), 2x6 Innenabstand (`:112`) und die Spalte
  /// eines Knopfs: 2 + 30 + 3 + 12 + 2 = 49, knapp über dem `minHeight: 48`
  /// (`:145-147`, `:151`, `:168`). Zusammen 63.
  ///
  /// Die 12 sind gemessen, nicht gerechnet: Schrift 11 mal Zeilenhöhe 1,1
  /// ergäbe 12,1, der Absatz meldet mit Nunito aber 12,0 (gemessen mit den
  /// echten Schriften aus `test/support/app_fonts.dart`).
  ///
  /// **Kein verlässliches Maß für andere Schriftgrößen.** Die Beschriftung
  /// wächst mit der Systemschrift und bricht um (G4, `:169-171`). Wer die
  /// Oberkante der Leiste genau braucht, misst sie über
  /// `ShellAnchors.bottomBar`. Diese Konstante taugt als Ersatzwert, solange
  /// noch nichts gemessen ist.
  static const double nominalPillHeight = 63;

  /// Seitenabstand der Leiste, `chrome.jsx:102`.
  static const double sideInset = 12;

  /// Dauer der Linsenfahrt, `TAB_LENS_TRANSITION` in `chrome.jsx:56`.
  static const Duration lensDuration = Duration(milliseconds: 380);

  /// Kurve der Linsenfahrt, `cubic-bezier(.2,.9,.25,1.15)` in `chrome.jsx:56`.
  /// Der letzte Wert über 1 lässt die Linse am Ziel leicht überschwingen.
  static const Curve lensCurve = Cubic(0.2, 0.9, 0.25, 1.15);

  /// Kennung der Linse, für Tests.
  static const Key lensKey = Key('tab-bar-lens');

  /// Kennung des Punkts, für Tests.
  static const Key dotKey = Key('tab-bar-dot');

  /// Tabs mit etwas Neuem: ein Punkt am Symbol und ein Wort im Screenreader
  /// (P129d).
  final Set<ShellTab> marked;

  /// Was ein Tipp noch tut, nur für Vorleser.
  final Map<ShellTab, String> hints;

  /// Die sichtbaren Tabs in ihrer Reihenfolge (P157).
  final List<ShellTab> tabs;

  /// Der gerade aktive Tab.
  final ShellTab current;

  /// Wird beim Antippen eines Tabs gerufen.
  final ValueChanged<ShellTab> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final strings = ref.watch(appStringsProvider);
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final int count = tabs.length;
    assert(count > 1, 'Die Linse braucht zwei Spalten, um zu gleiten.');
    // Ein Zweig ohne Reiter leitet um; bis dahin liegt die Linse vorn.
    final int column = max(0, tabs.indexOf(current));

    // P143: auf einem Tablet mittig und nicht breiter als [narrowColumn].
    final double side =
        sideInset + sideRoom(MediaQuery.sizeOf(context).width - 2 * sideInset);
    return Padding(
      padding: EdgeInsets.only(
        left: side,
        right: side,
        // `paddingOf` und nicht `viewPaddingOf`: bei offener Tastatur schiebt
        // der `Scaffold` die Leiste über die Tastatur, und dort gibt es keinen
        // Home-Indicator, dem man ausweichen müsste.
        bottom: max(minBottomInset, MediaQuery.paddingOf(context).bottom),
      ),
      child: Semantics(
        // `aria-label={t('tab.navLabel')}`, chrome.jsx:99.
        container: true,
        explicitChildNodes: true,
        label: strings.text('tab.navLabel'),
        child: DecoratedBox(
          // Der Schatten liegt außerhalb des Clips, sonst schneidet ihn das
          // ClipRRect für den Weichzeichner weg.
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.circular(_barRadius)),
            boxShadow: <BoxShadow>[isDark ? _barShadowDark : _barShadowLight],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(_barRadius)),
            child: BackdropFilter(
              filter: _glassFilter,
              child: Stack(
                children: <Widget>[
                  // `Container` und nicht `DecoratedBox` plus `Padding`: nur
                  // `Container` schlägt die Rahmenstärke als zusätzlichen
                  // Innenabstand auf, wie CSS mit `content-box`.
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark ? _glassDark : _glassLight,
                      ),
                      borderRadius: const BorderRadius.all(
                        Radius.circular(_barRadius),
                      ),
                      border: Border.all(color: isDark ? _rimDark : _rimLight),
                    ),
                    // `padding: '6px 6px'`, chrome.jsx:112.
                    padding: const EdgeInsets.all(6),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final TextScaler labelScaler = _labelScaler(
                          context,
                          <String>[
                            for (final tab in tabs) strings.text(tab.labelKey),
                          ],
                          constraints.maxWidth / count,
                        );
                        return Stack(
                          children: <Widget>[
                            Positioned.fill(
                              child: AnimatedAlign(
                                duration: reduceMotion
                                    ? Duration.zero
                                    : lensDuration,
                                curve: lensCurve,
                                // Bei vier Spalten -1, -1/3, 1/3, 1.
                                alignment: Alignment(
                                  -1 + column * 2 / (count - 1),
                                  0,
                                ),
                                child: FractionallySizedBox(
                                  widthFactor: 1 / count,
                                  heightFactor: 1,
                                  child: _Lens(isDark: isDark),
                                ),
                              ),
                            ),
                            // `IntrinsicHeight` plus `stretch`: alle vier
                            // Knöpfe so hoch wie der höchste. Bricht bei großer
                            // Schrift eine Beschriftung um, wachsen die anderen
                            // Knöpfe mit, und die Linse deckt jeden ganz ab. Ohne
                            // `IntrinsicHeight` dehnte `stretch` die Leiste auf
                            // die volle Höhe des Bildschirms.
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  for (final tab in tabs)
                                    Expanded(
                                      child: _TabButton(
                                        tab: tab,
                                        label: strings.text(tab.labelKey),
                                        newsLabel: marked.contains(tab)
                                            ? strings.text(
                                                'comments.newsAria',
                                                params: <String, String>{
                                                  'tab': strings.text(
                                                    tab.labelKey,
                                                  ),
                                                },
                                              )
                                            : null,
                                        hint: hints[tab],
                                        labelScaler: labelScaler,
                                        isActive: tab == current,
                                        isDark: isDark,
                                        reduceMotion: reduceMotion,
                                        onTap: () => onSelected(tab),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  // Lichtkante oben, wie bei Glas, chrome.jsx:117-121.
                  Positioned(
                    left: 18,
                    right: 18,
                    top: 0,
                    height: 1,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              const Color(0x00FFFFFF),
                              if (isDark)
                                _edgeHighlightDark
                              else
                                _edgeHighlightLight,
                              const Color(0x00FFFFFF),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Die gleitende Glas-Linse unter dem aktiven Tab, `chrome.jsx:122-136`.
class _Lens extends StatelessWidget {
  const _Lens({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      key: FloatingTabBar.lensKey,
      decoration: BoxDecoration(
        color: isDark ? _lensDark : _lensLight,
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        border: Border.all(color: isDark ? _lensRimDark : _lensRimLight),
        boxShadow: <BoxShadow>[isDark ? _lensShadowDark : _lensShadowLight],
      ),
    ),
  );
}

/// Ein einzelner Eintrag, `chrome.jsx:137-176`.
class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.label,
    required this.newsLabel,
    required this.hint,
    required this.labelScaler,
    required this.isActive,
    required this.isDark,
    required this.reduceMotion,
    required this.onTap,
  });

  final ShellTab tab;
  final String label;

  /// Ansage samt Neuem, `null` ohne Punkt.
  final String? newsLabel;

  /// Siehe [FloatingTabBar.hints].
  final String? hint;

  /// Für alle vier gleich, siehe [_labelScaler].
  final TextScaler labelScaler;
  final bool isActive;
  final bool isDark;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.factColors;
    // `color: isActive ? 'var(--stamp)' : inact`, chrome.jsx:148 und :172.
    // `--stamp` und `--red` tragen in beiden Themes denselben Wert.
    //
    // Im dunklen Design `redLight` statt `redText` (P60): auf der Linse über
    // dem dunklen Glas misst `redText` `#F2522A` nur 4,1 : 1, `#FF6B3D` 5,0.
    // Sichtbar wurde das erst mit dem Design-Schalter; P57 hat die Leiste
    // nur hell gemessen.
    final foreground = isActive
        ? (isDark ? colors.redLight : colors.redText)
        : (isDark ? _inactiveDark : _inactiveLight);

    // Der Anker sitzt ganz außen, damit sein Rechteck dem `<button>` der Quelle
    // entspricht: `chrome.jsx:141` hängt `data-tour-anchor` an den Knopf
    // selbst, und der hat `flex: 1`.
    return AnchorTarget(
      anchorId: tab.anchorId,
      child: Semantics(
        container: true,
        onTap: onTap,
        // `aria-label` und `aria-current="page"`, chrome.jsx:142-143. Die
        // sichtbare Beschriftung ist dort `aria-hidden`.
        button: true,
        selected: isActive,
        label: newsLabel ?? label,
        hint: hint,
        excludeSemantics: true,
        child: TapArea(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            // `minHeight: 48`, chrome.jsx:145.
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              // `padding: '2px 0'`, chrome.jsx:147.
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  AnimatedScale(
                    // `scale(1.08)`, `transition: transform 0.25s`
                    // (chrome.jsx:154), CSS-Standardkurve `ease`.
                    scale: isActive ? 1.08 : 1,
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 250),
                    curve: Curves.ease,
                    child: SizedBox(
                      // 42x30, chrome.jsx:151. Ohne eigene Fläche: die
                      // Linse der Glas-Leiste trägt die Hervorhebung.
                      width: 42,
                      height: 30,
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          ShellTabIcon(
                            tab: tab,
                            isActive: isActive,
                            color: foreground,
                          ),
                          if (newsLabel != null)
                            Positioned(
                              top: 1,
                              right: 4,
                              child: Container(
                                key: FloatingTabBar.dotKey,
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colors.redFill,
                                  border: Border.all(
                                    color: colors.surface2,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // `gap: 3`, chrome.jsx:146.
                  const SizedBox(height: 3),
                  Text(
                    label,
                    // Nie abschneiden (G4, chrome.jsx:169-171): bricht auf
                    // schmalen Geräten lieber in zwei Zeilen um, aber nur
                    // zwischen Wörtern.
                    textAlign: TextAlign.center,
                    softWrap: true,
                    textScaler: labelScaler,
                    style: _labelStyle(isActive: isActive).copyWith(
                      color: foreground,
                      shadows: <Shadow>[
                        if (isDark) _labelShadowDark else _labelShadowLight,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nunito 11, Zeilenhöhe 1.1, aktiv 900, inaktiv 700, `letterSpacing: -0.1`
/// (chrome.jsx:167-171). Gewicht 700 und 900 haben in `FactTypography` keine
/// eigene Rolle, die PWA setzt sie inline; deshalb die Ableitung aus `heading`
/// (Nunito 800).
TextStyle _labelStyle({required bool isActive}) =>
    FactTypography.heading.copyWith(
      fontSize: _labelSize,
      height: 1.1,
      letterSpacing: -0.1,
      fontWeight: isActive ? FontWeight.w900 : FontWeight.w700,
    );

const double _labelSize = 11;

/// Die Schriftgröße des Geräts, aber nur so groß, dass jedes Wort aus [labels]
/// in eine Spalte von [columnWidth] passt: „Reisebuch“ bräche sonst mitten im
/// Wort (E-341).
///
/// Eine Größe für alle vier, gemessen im breiteren Schnitt des aktiven Tabs.
/// So wechselt beim Antippen keine Beschriftung ihre Größe. Unter die Größe
/// ohne Vergrößerung geht es nicht.
TextScaler _labelScaler(
  BuildContext context,
  List<String> labels,
  double columnWidth,
) {
  final TextScaler device = MediaQuery.textScalerOf(context);
  final double scale = device.scale(_labelSize) / _labelSize;
  if (scale <= 1) {
    return device;
  }
  final double longest = labels
      .map((l) => longestWordWidth(context, l, _labelStyle(isActive: true)))
      .reduce(max);
  return longest <= columnWidth
      ? device
      : TextScaler.linear(
          max(1, scale * (columnWidth - _labelBreathing) / longest),
        );
}

/// Luft neben dem verkleinerten Wort, damit es nicht an der Linse klebt.
const double _labelBreathing = 6;

/// `borderRadius: 32`, chrome.jsx:111.
const double _barRadius = 32;

/// `backdropFilter: 'blur(22px) saturate(185%)'`, chrome.jsx:109.
///
/// Erst der Weichzeichner, dann die Sättigung, in der Reihenfolge der
/// CSS-Filterliste. Der Parameter von CSS `blur()` ist die Standardabweichung
/// der Gaußfunktion, also derselbe Wert, den `ImageFilter.blur` als Sigma
/// erwartet. Die Sättigungsmatrix ist die aus Filter Effects Level 1,
/// Abschnitt `saturate`, mit s = 1,85.
final ImageFilter _glassFilter = ImageFilter.compose(
  outer: const ColorFilter.matrix(_saturate185),
  inner: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
);

const List<double> _saturate185 = <double>[
  0.213 + 0.787 * 1.85, 0.715 - 0.715 * 1.85, 0.072 - 0.072 * 1.85, 0, 0, //
  0.213 - 0.213 * 1.85, 0.715 + 0.285 * 1.85, 0.072 - 0.072 * 1.85, 0, 0, //
  0.213 - 0.213 * 1.85, 0.715 - 0.715 * 1.85, 0.072 + 0.928 * 1.85, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// `linear-gradient(180deg, rgba(40,32,26,0.52), rgba(18,14,10,0.62))`,
/// chrome.jsx:74. 0.52 * 255 = 132.6, 0.62 * 255 = 158.1.
const List<Color> _glassDark = <Color>[Color(0x8528201A), Color(0x9E120E0A)];

/// `linear-gradient(180deg, rgba(255,255,255,0.58), rgba(255,255,255,0.40))`,
/// chrome.jsx:75. 0.58 * 255 = 147.9, 0.40 * 255 = 102.
const List<Color> _glassLight = <Color>[Color(0x94FFFFFF), Color(0x66FFFFFF)];

/// `rim`, chrome.jsx:76: `rgba(255,255,255,0.14)`.
const Color _rimDark = Color(0x24FFFFFF);

/// `rim`, chrome.jsx:76: `rgba(255,255,255,0.75)`.
const Color _rimLight = Color(0xBFFFFFFF);

/// `inact`, chrome.jsx:78: `rgba(255,255,255,0.78)`, 198.9.
const Color _inactiveDark = Color(0xC7FFFFFF);

/// `inact`, chrome.jsx:78: `rgba(0,0,0,0.70)`, 178.5.
const Color _inactiveLight = Color(0xB3000000);

/// `0 10px 30px rgba(0,0,0,0.40)`, chrome.jsx:114.
const BoxShadow _barShadowDark = BoxShadow(
  color: Color(0x66000000),
  offset: Offset(0, 10),
  blurRadius: 30,
);

/// `0 10px 30px rgba(60,40,20,0.20)`, chrome.jsx:115.
const BoxShadow _barShadowLight = BoxShadow(
  color: Color(0x333C2814),
  offset: Offset(0, 10),
  blurRadius: 30,
);

/// Lichtkante dunkel, `rgba(255,255,255,0.35)`, chrome.jsx:120.
const Color _edgeHighlightDark = Color(0x59FFFFFF);

/// Lichtkante hell, `rgba(255,255,255,1)`, chrome.jsx:120.
const Color _edgeHighlightLight = Color(0xFFFFFFFF);

/// Linse dunkel `rgba(255,255,255,0.12)`, chrome.jsx:130.
const Color _lensDark = Color(0x1FFFFFFF);

/// Linse hell `rgba(255,255,255,0.75)`, chrome.jsx:130.
const Color _lensLight = Color(0xBFFFFFFF);

/// Linsenrand dunkel `rgba(255,255,255,0.16)`, chrome.jsx:131.
const Color _lensRimDark = Color(0x29FFFFFF);

/// Linsenrand hell `rgba(255,255,255,0.95)`, chrome.jsx:131.
const Color _lensRimLight = Color(0xF2FFFFFF);

/// `0 4px 14px rgba(0,0,0,0.25)`, chrome.jsx:133.
const BoxShadow _lensShadowDark = BoxShadow(
  color: Color(0x40000000),
  offset: Offset(0, 4),
  blurRadius: 14,
);

/// `0 4px 14px rgba(120,80,40,0.16)`, chrome.jsx:134.
const BoxShadow _lensShadowLight = BoxShadow(
  color: Color(0x29785028),
  offset: Offset(0, 4),
  blurRadius: 14,
);

/// `textShadow: '0 1px 2px rgba(0,0,0,0.5)'`, chrome.jsx:173.
const Shadow _labelShadowDark = Shadow(
  color: Color(0x80000000),
  offset: Offset(0, 1),
  blurRadius: 2,
);

/// `textShadow: '0 1px 0 rgba(255,255,255,0.7)'`, chrome.jsx:173.
const Shadow _labelShadowLight = Shadow(
  color: Color(0xB3FFFFFF),
  offset: Offset(0, 1),
);
