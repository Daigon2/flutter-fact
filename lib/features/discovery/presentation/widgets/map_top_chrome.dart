/// Das Top-Chrome des Kartenbildschirms, eine geschlossene Einheit.
///
/// Nach außen trägt diese Bibliothek genau einen benutzbaren Namen,
/// [MapTopChrome]. Alles andere ist mit `@visibleForTesting` versehen und damit
/// außerhalb dieser Bibliothek und außerhalb von `test/` nicht aufrufbar.
///
/// ## Warum die Hilfstypen überhaupt einen Namen haben
///
/// Damit Tests **Rechtecke und Farben** messen können. Ohne benennbaren Typ
/// bliebe nur der Griff in den Widget-Baum über Ausdrücke wie
/// `find.byType(DecoratedBox).first`, und genau das verbietet
/// `docs/engineering/testing.md:85` („Do not assert deep widget-tree
/// implementation details"): so ein Ausdruck reißt bei jedem eingezogenen
/// `Container`, ohne dass sich am Bild etwas geändert hätte.
///
/// Nennbar heißt hier trotzdem nicht offen. `@visibleForTesting` ist keine
/// Konvention, sondern wird über Gate 2 durchgesetzt: eine Probe unter
/// `lib/app/`, die einen dieser Typen benutzt, lässt `dart analyze` mit
/// `invalid_use_of_visible_for_testing_member` und Exit-Code 2 abbrechen.
/// Gemessen, nicht angenommen.
///
/// Vier der sichtbaren Bauteile brauchen dafür gar keinen Typ: Coin-Pille,
/// Kompass und die beiden Modus-Knöpfe tragen einen [AnchorTarget], und die
/// Tests greifen sie über die Anker-Registry (`coins`, `compass`,
/// `mode-fact-finder`, `mode-tour`). Ein Anker ist die bessere Kante, weil ihn
/// auch das Tutorial benutzt: er ist bereits Vertrag, nicht Testkrücke.
///
/// ## Warum `part` und nicht neun eigene Dateien
///
/// Weil die Sichtbarkeitsgrenze in Dart die **Bibliothek** ist, nicht die
/// Datei. Als `part` bleiben `_Blurred`, `_fullRadius`, `_blurStrong`,
/// `_blurLight` und `_softShadow` privat, obwohl sie über mehrere dieser
/// Dateien hinweg gebraucht werden. Wären es neun eigenständige Bibliotheken,
/// hätten genau diese fünf öffentlich werden müssen, um geteilt werden zu
/// können: die Aufteilung hätte die Einheit aufgebrochen, statt sie zu ordnen.
/// (`_accentRed` und `_MapModeButton` sind davon nicht betroffen, sie stehen
/// jeweils in derselben Datei wie ihr einziger Nutzer.)
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_coin.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/big_screen.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/progression/application/level_symbol.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'map_top_chrome/map_chrome_palette.dart';
part 'map_top_chrome/map_chrome_surface.dart';
part 'map_top_chrome/map_city_pill.dart';
part 'map_top_chrome/map_coin_pill.dart';
part 'map_top_chrome/map_compass_button.dart';
part 'map_top_chrome/map_info_bubble.dart';
part 'map_top_chrome/map_level_badge.dart';
part 'map_top_chrome/map_mode_toggle.dart';
part 'map_top_chrome/map_notification_dot.dart';
part 'map_top_chrome/map_top_right_column.dart';

/// Die Bedienelemente, die oben über der Karte schweben.
///
/// Pendant zu vier Blöcken aus `02_Frontend/app/screen-map.jsx`:
///
/// | Element | Quelle | z-index | Anker |
/// |---|---|---|---|
/// | Stadt-Pille | `:3105-3116` | 50 | keiner |
/// | Coin-Pille | `:707-728` | 40 | `coins` |
/// | Level-Ring | `:730-742` | 40 | keiner |
/// | Münz- und Level-Blase (P35) | `:814-833`, `:5046-5081` | 60 | keiner |
/// | Kompass-Knopf | `:3152-3199` | 30 | `compass` |
/// | Modus-Umschalter | `:3203-3240` | 30 | `mode-fact-finder`, `mode-tour` |
///
/// ## Dieses Widget weiß nichts von einer Karte
///
/// Kein Import eines Kartenpakets, keine Kamera, keine Koordinaten. Alles, was
/// in der Quelle aus der Karte kommt, kommt hier als Parameter herein:
/// [cityName] (dort `detectCity(mapCenter)`, `:3006`), [bearingDegrees] (dort
/// `map.getBearing()`, `:1792`) und die drei Rückrufe. Der Karten-Host lebt
/// unter `lib/map/`, und ein Feature sieht davon nur `map/domain/`
/// (Regel 18).
///
/// ## Bezugskante ist die sichere Fläche, nicht der Bildschirmrand
///
/// Alle `top`-Werte der Quelle zählen ab der Oberkante der `.app-frame`, und
/// die liegt unterhalb der Notch: `index.html:101-107` setzt
/// `padding-top: env(safe-area-inset-top)` am **`body`**. Deshalb die
/// [SafeArea] nur oben. Links und rechts setzt die Quelle keinen Inset, also
/// zählen `left: 14` und `right: 14` dort ab der echten Gerätekante.
///
/// ## Was hier bewusst fehlt
///
/// - **Die Münz-Abzugsanimation** (`:3140-3151`). Sie hängt an `coinDelta`,
///   das nur beim Kauf eines Jagd-Hinweises entsteht. Werte für den Nachbau:
///   `top: 62`, `right: 58`, Nunito 900/16, `#E8380D`, `coinDeduct 0.85s`.
/// - **Der Nähe-Toast** (`:3125-3136`). Er zählt ungesammelte Fakten im
///   Kilometer-Umkreis, braucht also Fakten und GPS.
/// - **Die Münzdrehung** `coinFlip`. Sie liefe endlos und ließe jedes
///   `pumpAndSettle` hängen. Zur Quelle gehört eine Falle: `coinFlip` ist
///   **zweimal** definiert, `styles.css:249` staucht per `scaleX`,
///   `index.html:32` dreht per `rotateY`. Der Inline-Block steht nach dem
///   Stylesheet (`index.html:15-16`), bei gleichnamigen `@keyframes` gewinnt
///   die letzte Definition: es ist die Drehung. Derselbe Fallentyp wie bei
///   `slideUp` in Schritt 7.
/// - **Das Verstecken des Umschalters während einer laufenden Jagd**
///   (`:3203`, `{!activeHunt && ...}`). Den Zustand gibt es im Neubau nicht.
class MapTopChrome extends ConsumerStatefulWidget {
  /// Erzeugt das Top-Chrome.
  const MapTopChrome({
    required this.cityName,
    required this.coins,
    required this.level,
    required this.levelPercent,
    required this.mode,
    required this.onModeSelected,
    this.xp = 0,
    this.onShowAllLevels,
    this.onOpenKiosk,
    this.isGuest = false,
    this.onCreateAccount,
    this.onCityTap,
    this.onCompassTap,
    this.compassSymbol = MapCompassSymbol.recenter,
    this.bearingDegrees = 0,
    this.isCompassDead = false,
    this.tourReady = false,
    this.isDark = false,
    this.showModeToggle = MapMode.switcherVisible,
    this.isPlanning = false,
    super.key,
  });

  /// Seitenabstand von Stadt-Pille und rechter Spalte, `screen-map.jsx:3105`
  /// und `:705`.
  static const double sideInset = 14;

  /// Oberkante der Stadt-Pille, `screen-map.jsx:3105`.
  static const double cityTop = 54;

  /// Oberkante der rechten Spalte, `screen-map.jsx:705`.
  static const double topRightColumnTop = 60;

  /// Oberkante des Modus-Umschalters, 136 in der Quelle (`screen-map.jsx:3204`).
  /// Zwei Pixel mehr, weil die größeren Tippflächen bei doppelter Schrift sonst
  /// unter die Stadt-Pille reichen.
  static const double modeToggleTop = 138;

  /// Oberkante des Umschalters, solange geplant wird: dort, wo sonst die
  /// Stadt-Pille beginnt (P133).
  static const double planningToggleTop = cityTop;

  /// Bis wohin dann oben etwas über der Karte liegt, unter der Statusleiste
  /// gezählt. Der Umschalter ist bei normaler Schrift 50 hoch.
  static const double planningMapTop = planningToggleTop + 50;

  /// So lange fahren Kopf und Tab-Leiste weg und zurück (P133).
  static const Duration planningDuration = Duration(milliseconds: 340);

  /// Ihre gemeinsame Kurve.
  static const Curve planningCurve = Curves.easeInOutCubic;

  /// Oberkante des Kompass-Knopfes, `screen-map.jsx:3152`.
  ///
  /// Nur als Zusicherung: gesetzt wird sie nicht, sie **ergibt** sich aus der
  /// rechten Spalte, siehe [MapTopRightColumn].
  static const double compassTop = 148;

  /// Kantenlänge des Kompass-Knopfes, `btnStyle` in `screen-map.jsx:3027`.
  static const double compassSize = 44;

  /// Wie viel Platz die rechte Spalte dem Umschalter links und rechts frei
  /// hält.
  ///
  /// **Kein Wert der Quelle.** Dort sind Umschalter und rechte Spalte zwei
  /// unabhängige absolute Kästen, die sich bei fester Schriftgröße nie
  /// erreichen. Mit der Systemschrift auf 2.0 erreichen sie sich sehr wohl,
  /// und ein `Stack` schneidet dabei lautlos.
  ///
  /// Reserviert sind [sideInset], die Kompasskachel als breitestes Element der
  /// rechten Spalte im Höhenband des Umschalters, und acht Pixel Luft. Wird
  /// der Umschalter breiter, verkleinert er sich als Ganzes, siehe [build].
  static const double modeToggleSideBand = sideInset + compassSize + 8;

  /// Der rechte Abstand einer Karte, die [bottomOffset] über dem unteren Rand
  /// beginnt. Sonst [inset], auf einem geteilten Bildschirm so viel, dass der
  /// Kompass-Knopf nicht auf ihr liegt (P121, E-682). Kein Handy ist für sich
  /// so niedrig.
  static double cardRightInset(
    BuildContext context, {
    required double bottomOffset,
    required double inset,
  }) {
    final double highestTop =
        MediaQuery.sizeOf(context).height -
        bottomOffset -
        mapCardSmallestHeight;
    final double buttonBottom =
        MediaQuery.paddingOf(context).top + compassTop + compassSize;
    return highestTop < buttonBottom
        ? math.max(modeToggleSideBand, inset)
        : inset;
  }

  /// Name der Stadt unter der Kartenmitte, `screen-map.jsx:3114`.
  final String cityName;

  /// Der Münzstand, `screen-map.jsx:727`.
  ///
  /// `null` heißt unbekannt (P117, E-330): dann steht ein Strich da.
  final int? coins;

  /// Die Levelnummer, `screen-map.jsx:741`.
  ///
  /// `null` heißt unbekannt (P117, E-330): dann steht ein Strich da.
  final int? level;

  /// Fortschritt im Level in Prozent, `screen-map.jsx:732`.
  final double levelPercent;

  /// Die XP-Zahl, aus der die Level-Blase „Noch N Geschichten“ rechnet
  /// (P35). [level] und [levelPercent] kommen aus derselben Zahl.
  ///
  /// `null` heißt unbekannt, wie bei [level].
  final int? xp;

  /// Ziel von „Alle Level ansehen“ in der Level-Blase, `fact-open-levels`
  /// in der Quelle (`screen-map.jsx:5075`). `null` heißt: kein Knopf.
  ///
  /// Von außen gesetzt, weil das Blatt „Dein Weg“ zu `progression` gehört
  /// und dieses Feature dessen Oberfläche nicht sehen darf (Regel 8).
  final VoidCallback? onShowAllLevels;

  /// Ziel von „Zum Kiosk“ in der Münz-Blase, `fact-open-kiosk` in der Quelle
  /// (`screen-map.jsx:5050`). `null` heißt: kein Knopf. Von außen gesetzt
  /// aus demselben Grund wie [onShowAllLevels] (P44b).
  final VoidCallback? onOpenKiosk;

  /// Ob ohne Konto gespielt wird. Dann sagen beide Blasen, dass Coins und
  /// Level erst mit einem Konto kommen (P121, E-502).
  final bool isGuest;

  /// Ziel von „Konto erstellen“ in den Blasen eines Gastes, `null` heißt: kein
  /// Knopf. Die Route gehört der App-Komposition.
  final VoidCallback? onCreateAccount;

  /// Der gerade aktive Modus.
  final MapMode mode;

  /// Wird beim Antippen eines Modus gerufen, auch wenn er schon aktiv ist.
  final ValueChanged<MapMode> onModeSelected;

  /// Tipp auf die Stadt-Pille: öffnet das Städte-Blatt (P42,
  /// `screen-map.jsx:5020-5032`), auch ohne Ortung. `null` heißt: kein Knopf.
  final VoidCallback? onCityTap;

  /// Kurzer Tipp auf den Kompass, in der Quelle Neuzentrieren (`:3175-3185`).
  final VoidCallback? onCompassTap;

  /// Was der Kompass zeigt und was sein Tipp tut (P26e, P123). Die
  /// Beschriftung kommt aus demselben Wert.
  final MapCompassSymbol compassSymbol;

  /// Blickrichtung der Karte in Grad. Die Nadel dreht dagegen, `:1792`
  /// (`rotate(${-map.getBearing()}deg)`).
  final double bearingDegrees;

  /// Ob der Gerätekompass seit fünf Sekunden nichts mehr gemeldet hat,
  /// `screen-map.jsx:1358`.
  final bool isCompassDead;

  /// Ob eine Tour vorbereitet ist. Setzt den roten Punkt auf den Tour-Knopf,
  /// `screen-map.jsx:3227`.
  final bool tourReady;

  /// Ob die dunkle Fassung gezeichnet wird.
  ///
  /// In der Quelle `mapDark`, es folgt dem App-Theme, `mapDark = theme ===
  /// 'dark'` (`screen-map.jsx:2168`). `MapPage` reicht deshalb
  /// `Theme.of(context).brightness` herein (P36).
  final bool isDark;

  /// Ob der Modus-Umschalter gezeichnet wird. Vorgabe ist
  /// [MapMode.switcherVisible], in v1 also aus (J6, P32). Der Parameter
  /// besteht, damit der Umschalter getestet bleibt, solange er nicht zu
  /// sehen ist.
  final bool showModeToggle;

  /// Ob gerade etwas eingerichtet wird. Dann bleibt nur der Umschalter und
  /// rückt an den Platz der Stadt-Pille, damit die Karte neben dem Blatt noch
  /// zu sehen ist (P133).
  final bool isPlanning;

  @override
  ConsumerState<MapTopChrome> createState() => _MapTopChromeState();
}

/// Hält, welche Blase offen ist, und die beiden Verankerungen.
///
/// Der Zustand gehört hierher und nicht in den Kartenbildschirm: er betrifft
/// nur Pille, Ring und Blase, und die Quelle setzt ihn nur von dort
/// (`screen-map.jsx:5043-5044`, `:4694-4704`).
class _MapTopChromeState extends ConsumerState<MapTopChrome> {
  final LayerLink _coinsLink = LayerLink();
  final LayerLink _levelLink = LayerLink();

  /// Eine Gruppe für Pille, Ring und Blase: ein Tipp auf eins davon gilt nicht
  /// als „daneben“. Das ist `closest('[data-tour-anchor="coins"],
  /// [data-map-pop-anchor]')` der Quelle (`:4699`); ohne die Gruppe schlösse
  /// der Tipp auf die Pille die Blase und öffnete sie im selben Zug wieder.
  final Object _tapGroup = Object();

  _MapInfoTopic? _topic;

  @override
  void didUpdateWidget(MapTopChrome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlanning) {
      _topic = null;
    }
  }

  /// Gleiches Element schließt, anderes wechselt, `:5043-5044`.
  void _toggle(_MapInfoTopic topic) {
    setState(() => _topic = _topic == topic ? null : topic);
  }

  void _dismiss() {
    if (_topic != null) {
      setState(() => _topic = null);
    }
  }

  void _showAllLevels() {
    setState(() => _topic = null);
    widget.onShowAllLevels?.call();
  }

  void _openKiosk() {
    setState(() => _topic = null);
    widget.onOpenKiosk?.call();
  }

  void _createAccount() {
    setState(() => _topic = null);
    widget.onCreateAccount?.call();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final isDark = widget.isDark;
    final palette = isDark ? MapChromePalette.dark : MapChromePalette.light;
    final cityName = widget.cityName;
    final coins = widget.coins;
    final level = widget.level;
    final levelPercent = widget.levelPercent;
    final mode = widget.mode;
    final tourReady = widget.tourReady;
    final onModeSelected = widget.onModeSelected;
    final onCityTap = widget.onCityTap;
    final onCompassTap = widget.onCompassTap;
    final bearingDegrees = widget.bearingDegrees;
    final isCompassDead = widget.isCompassDead;
    final compassSymbol = widget.compassSymbol;
    final showModeToggle = widget.showModeToggle;
    const sideInset = MapTopChrome.sideInset;

    // P121, E-509: die Zurück-Taste schließt zuerst die Blase. Ohne das
    // verließe sie auf der Karte die App.
    return PopScope<Object?>(
      canPop: _topic == null,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          _dismiss();
        }
      },
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: widget.isPlanning ? 1 : 0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : MapTopChrome.planningDuration,
        curve: MapTopChrome.planningCurve,
        builder: (BuildContext context, double away, _) => SafeArea(
          left: false,
          right: false,
          bottom: false,
          child: Stack(
            children: <Widget>[
              // Reihenfolge = Malreihenfolge = z-index der Quelle, von hinten nach
              // vorn. Der Umschalter liegt auf 30, die Stadt-Pille auf 50: bei
              // sehr großer Systemschrift berühren sich beide, und dann deckt die
              // Stadt-Pille, genau wie im Browser.
              if (showModeToggle)
                Positioned(
                  // Mit Schlüssel: kommt oder geht der Umschalter, behält die
                  // Zeile mit Stadt und Coins ihren Zustand (E-611).
                  key: const ValueKey<String>('map-chrome-toggle'),
                  top:
                      MapTopChrome.modeToggleTop +
                      (MapTopChrome.planningToggleTop -
                              MapTopChrome.modeToggleTop) *
                          away,
                  left: MapTopChrome.modeToggleSideBand,
                  right: MapTopChrome.modeToggleSideBand,
                  child: Center(
                    // `BoxFit.scaleDown` und nicht Kürzen: der Umschalter wächst mit
                    // der Systemschrift, bis er an das freie Band stößt, und wird
                    // dann als Ganzes verkleinert. Zwei gekürzte Beschriftungen
                    // ("🔍 Fact Fi…") wären die schlechtere Antwort, und ohne
                    // Begrenzung liefe er bei Skalierung 2.0 unter den Kompass.
                    // Gemessen: bei Skalierung 1.0 ist er 196,8 breit und wird nicht
                    // angefasst, bei 2.0 auf 360 Pixeln misst er 296,2 und wird auf
                    // die 228 des Bandes gebracht.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MapModeToggle(
                        palette: palette,
                        mode: mode,
                        tourReady: tourReady,
                        onSelected: onModeSelected,
                        labelFor: (mapMode) => strings.text(mapMode.labelKey),
                      ),
                    ),
                  ),
                ),
              Positioned(
                // Beide Spalten beginnen am Rand der Tippfläche der Münzen, die
                // über der Pille liegt (P121, E-621).
                top:
                    MapTopChrome.topRightColumnTop -
                    MapTopRightColumn.tapTopInset,
                left: sideInset,
                right: sideInset,
                child: _leaving(
                  context,
                  away,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    // Die rechte Spalte an den rechten Rand, die Stadt-Pille an den
                    // linken. Ohne das säße die Spalte direkt neben der Pille und
                    // wanderte mit der Länge des Stadtnamens.
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      // `Flexible` und nicht `Expanded`: die Pille ist so breit wie
                      // ihr Text und weicht erst, wenn die rechte Spalte den Platz
                      // braucht. In der Quelle laufen beide Kästen ineinander, weil
                      // dort keine Schrift mitwächst.
                      Flexible(
                        child: Padding(
                          // Mindestabstand zur rechten Spalte. Kein Wert der Quelle:
                          // dort stehen beide Kästen absolut und dürfen sich
                          // überlagern.
                          padding: const EdgeInsets.only(
                            top:
                                MapTopChrome.cityTop -
                                MapTopChrome.topRightColumnTop +
                                MapTopRightColumn.tapTopInset,
                            right: 8,
                          ),
                          child: AnchorTarget(
                            anchorId: DiscoveryAnchors.city,
                            // Auf Handys wird der Name nur so groß, wie Platz
                            // ist. Auf einem Tablet ist immer Platz, und er
                            // wüchse bis unter die Standortmeldung (P143).
                            child: MediaQuery.withClampedTextScaling(
                              maxScaleFactor:
                                  isBigScreen(MediaQuery.sizeOf(context))
                                  ? 2
                                  : double.infinity,
                              child: MapCityPill(
                                palette: palette,
                                name: cityName,
                                onTap: onCityTap,
                                tooltip: strings.text(
                                  'map.cityListAria',
                                  params: <String, String>{'city': cityName},
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      MapTopRightColumn(
                        palette: palette,
                        coins: switch (coins) {
                          final int n => strings.number(n),
                          null => null,
                        },
                        level: level,
                        levelPercent: levelPercent,
                        compassSymbol: compassSymbol,
                        bearingDegrees: bearingDegrees,
                        isCompassDead: isCompassDead,
                        onCompassTap: onCompassTap,
                        compassTooltip: strings.text(compassSymbol.labelKey),
                        coinsLabel: coins == null
                            ? strings.text('map.coinsUnknownAria')
                            : strings.text(
                                'map.coinsAria',
                                params: <String, String>{
                                  'n': strings.number(coins),
                                },
                              ),
                        levelLabel: level == null
                            ? strings.text('map.levelUnknownAria')
                            : strings.text(
                                'map.levelAria',
                                params: <String, String>{'n': '$level'},
                              ),
                        onCoinsTap: () => _toggle(_MapInfoTopic.coins),
                        onLevelTap: () => _toggle(_MapInfoTopic.level),
                        coinsLink: _coinsLink,
                        levelLink: _levelLink,
                        tapGroup: _tapGroup,
                      ),
                    ],
                  ),
                ),
              ),
              // Zuletzt, also zuoberst: `zIndex: 60` in der Quelle (`:819`).
              if (_topic != null) _bubble(context, strings, isDark),
            ],
          ),
        ),
      ),
    );
  }

  /// Schiebt die Zeile mit Stadt, Coins, Level und Kompass nach oben aus dem
  /// Bild. Weg ist sie `Offstage` und behält so ihren Zustand.
  Widget _leaving(BuildContext context, double away, Widget row) => Offstage(
    offstage: away == 1,
    child: IgnorePointer(
      ignoring: widget.isPlanning,
      child: ExcludeSemantics(
        excluding: widget.isPlanning,
        child: FractionalTranslation(
          // Eine eigene Höhe reicht nicht: darüber liegt noch die Statusleiste.
          translation: Offset(0, -2 * away),
          child: row,
        ),
      ),
    ),
  );

  Widget _bubble(BuildContext context, AppStrings strings, bool isDark) {
    final _MapInfoTopic topic = _topic!;
    final bool coinsOpen = topic == _MapInfoTopic.coins;
    final String createAccountLabel = strings.text('auth.createAccount');
    final VoidCallback? createAccount =
        widget.isGuest && widget.onCreateAccount != null
        ? _createAccount
        : null;
    final double width = math.min(
      MapInfoBubble.maxWidth,
      MediaQuery.sizeOf(context).width - 2 * 12,
    );
    // Oben links an den Ursprung gelegt; wo sie erscheint, bestimmt allein der
    // Folger: ihre rechte obere Ecke an der rechten unteren des Elements.
    return Positioned(
      left: 0,
      top: 0,
      width: width,
      child: CompositedTransformFollower(
        link: coinsOpen ? _coinsLink : _levelLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomRight,
        followerAnchor: Alignment.topRight,
        offset: const Offset(MapInfoBubble.rightOverhang, MapInfoBubble.gap),
        child: TapRegion(
          groupId: _tapGroup,
          onTapOutside: (_) => _dismiss(),
          child: MapInfoBubble(
            // Ein neuer Schlüssel je Thema: der Wechsel spielt das Einblenden
            // neu ab, wie das Neumontieren in der Quelle.
            key: ValueKey<_MapInfoTopic>(topic),
            isDark: isDark,
            arrowRight: coinsOpen
                ? MapInfoBubble.coinsArrowRight
                : MapInfoBubble.levelArrowRight,
            child: coinsOpen
                ? _MapCoinInfo(
                    text: strings.text(
                      widget.isGuest
                          ? 'map.coinsGuest'
                          : 'map.coinsWithAccount',
                    ),
                    // Ein Gast hat nichts zum Ausgeben, sein Weg ist das Konto.
                    actionLabel: widget.isGuest
                        ? createAccountLabel
                        : strings.text('map.coinsOpenKiosk'),
                    onAction: widget.isGuest
                        ? createAccount
                        : widget.onOpenKiosk == null
                        ? null
                        : _openKiosk,
                  )
                : _MapLevelInfo(
                    xp: widget.xp,
                    strings: strings,
                    isDark: isDark,
                    isGuest: widget.isGuest,
                    onCreateAccount: createAccount,
                    onShowAll: widget.onShowAllLevels == null
                        ? null
                        : _showAllLevels,
                  ),
          ),
        ),
      ),
    );
  }
}
