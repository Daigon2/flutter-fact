/// Die Geschichte des Tages als goldener Kreis auf der Karte (P134).
///
/// Bis dahin schwebte ein Ballon neben der Figur und war mal da und mal nicht.
/// Der Kreis hat einen festen Platz rechts unten. Plan, Maße und die Tabelle,
/// wann er da ist: `docs/rebuild/p134-tageskreis.md`.
///
/// Er misst nach jedem Bild, was unten und oben an ihn grenzt
/// (`map_neighbours.dart`), und rückt über eine Karte. Reicht der Platz bis zur
/// Knopfspalte nicht, weicht er.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/core/widgets/word_fit.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/map_daily_speech_store.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/map_credit.dart';
import 'package:fact_app/features/discovery/presentation/map_neighbours.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo der Kreis steht: sein Abstand von unten, wie viel Platz es von dort nach
/// oben gibt und ob er gerade sprechen darf. Die Blase beginnt frühestens bei
/// [left] und steht um [lift] höher als er.
typedef _Place = ({
  double bottom,
  double room,
  double left,
  double lift,
  bool isQuiet,
});

/// Der Kreis. Öffnet über [onOpen] die Geschichte des Tages.
class MapDailyCircle extends ConsumerStatefulWidget {
  /// Erzeugt den Kreis.
  const MapDailyCircle({required this.onOpen, super.key});

  /// Öffnet `/daily`.
  final VoidCallback onOpen;

  /// Kennung des Kreises, für Tests.
  static const Key circleKey = Key('map-daily-circle');

  /// Kennung der Sprechblase, für Tests.
  static const Key bubbleKey = Key('map-daily-bubble');

  /// So groß ist er, solange die Geschichte ungelesen ist.
  static const double size = 60;

  /// So groß ist er danach, auf derselben Mitte.
  static const double readSize = 46;

  /// Sein Abstand vom rechten Rand.
  static const double rightInset = 18;

  /// So lange rückt er, wenn unten eine Karte kommt oder geht.
  static const Duration moveDuration = Duration(milliseconds: 200);

  /// Sein Abstand von dem, was unter ihm liegt.
  static const double gap = 12;

  /// So nah darf er der Knopfspalte über ihm kommen. Mehr hätte ein kleines
  /// Telefon mit dreifacher Schrift nicht, und er wäre dort nie da.
  static const double smallestGapAbove = 4;

  /// Der weiße Ring.
  static const Color ringColor = Color(0xFFFFFFFF);

  /// Die feine Linie um den Ring. Weiß allein verschwindet auf hellen Straßen
  /// und Häusern.
  static const Color edgeColor = _ink;

  /// Wie weit Ring und Linie über den Kreis hinausstehen.
  static const double outline = 5;

  static const Color _ink = Color(0xFF5A4300);
  static const Color _readFill = Color(0xFFF4E9CB);
  static const Color _readInk = Color(0xFF6E5B30);

  @override
  ConsumerState<MapDailyCircle> createState() => _MapDailyCircleState();
}

class _MapDailyCircleState extends ConsumerState<MapDailyCircle>
    with FollowsMapNeighbours<MapDailyCircle> {
  /// Höher fände die Spitze der Blase den Kreis nicht mehr.
  static const double _highestLift = 22;

  late final DateTime Function() _clock;
  late final MapDailySpeechStore _speech;

  /// `null`, bis das erste Mal gemessen ist. Vorher zu zeichnen hieße, ihn
  /// unter eine offene Karte zu legen.
  _Place? _place;

  /// Die Blase, die gerade steht, und ihre beiden Zeitgeber.
  MapDailyBubble? _bubble;
  Timer? _bubbleDelay;
  Timer? _bubbleHide;

  @override
  void initState() {
    super.initState();
    _clock = ref.read(mapDailyClockProvider);
    _speech = ref.read(mapDailySpeechStoreProvider);
  }

  @override
  void dispose() {
    _bubbleDelay?.cancel();
    _bubbleHide?.cancel();
    super.dispose();
  }

  @override
  void onNeighbours(MapNeighbours near) {
    final _Place place = _placeAmong(near);
    if (place != _place) {
      setState(() => _place = place);
    }
    _syncSpeech();
  }

  _Place _placeAmong(MapNeighbours near) {
    final double height = near.screen.height;
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    // Ohne Pille steht er dort, wo er über ihr stünde.
    final double below = math.max(
      mapCardBottom(safe.bottom) + FactNextPill.usualHeight,
      height - near.cardTop,
    );
    final double above = <double>[
      safe.top,
      ?near.compass?.bottom,
      ?near.locationStatus?.bottom,
    ].reduce(math.max);
    final double bottom = below + MapDailyCircle.gap + MapDailyCircle.outline;

    // Steht der Kartennachweis mit auf der Karte, bleibt die Blase rechts vom
    // „i“ und über dem Text, solange ihre Spitze dann noch zum Kreis zeigt.
    double left = MapAttribution.sideInset;
    double lift = 0;
    if (near.credit case final Rect credit
        when credit.bottom <= near.cardTop &&
            credit.bottom > height - bottom - MapDailyCircle.size) {
      left += MapAttribution.infoSize + MapCredit.sideGap;
      if (credit.right > left) {
        lift = math.max(0, height - bottom - credit.top + MapCredit.gap);
      }
    }
    return (
      bottom: bottom,
      room: height - bottom - above - MapDailyCircle.smallestGapAbove,
      left: left,
      lift: lift,
      isQuiet:
          near.locationStatus != null ||
          near.locationQuestion != null ||
          lift > _highestLift,
    );
  }

  bool _fits(_Place place) =>
      place.room >= MapDailyCircle.size + MapDailyCircle.outline;

  /// Plant die Blase, sobald sie Platz hat, und räumt sie weg, wenn nicht.
  void _syncSpeech() {
    final _Place? place = _place;
    final MapDailyInvite? invite = ref.read(mapDailyInviteProvider);
    if (place == null ||
        place.isQuiet ||
        !_fits(place) ||
        invite == null ||
        invite.answered ||
        !showsDailyCircle(invite, huntActive: ref.read(huntRunningProvider))) {
      _bubbleDelay?.cancel();
      _bubbleDelay = null;
      _bubbleHide?.cancel();
      _bubbleHide = null;
      if (_bubble != null) {
        setState(() => _bubble = null);
      }
      return;
    }
    if (_bubble == null &&
        _bubbleDelay == null &&
        mapDailyBubbleFor(invite, said: _speech.read(), now: _clock()) !=
            null) {
      _bubbleDelay = Timer(mapDailyBubbleDelay, _speak);
    }
  }

  void _speak() {
    _bubbleDelay = null;
    final MapDailyInvite? invite = ref.read(mapDailyInviteProvider);
    if (invite == null) {
      return;
    }
    final DateTime now = _clock();
    final MapDailyBubble? bubble = mapDailyBubbleFor(
      invite,
      said: _speech.read(),
      now: now,
    );
    if (bubble == null) {
      return;
    }
    // Erst jetzt gemerkt, wo sie wirklich erscheint. Die Erklärung zählt
    // zugleich als Blase des Tages.
    reportDetached(
      _speech.write(
        MapDailySpeech(
          introSeen: true,
          saidOn: mapDailyBubbleDay(invite, now: now),
        ),
      ),
      origin: 'discovery.daily_circle.speech',
    );
    setState(() => _bubble = bubble);
    // Mit Screenreader bleibt sie: wer sich vorlesen lässt, braucht dafür mehr
    // als 3,5 s (WCAG 2.2.1).
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _bubbleHide = Timer(bubble.shownFor, () {
        _bubbleHide = null;
        setState(() => _bubble = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final MapDailyInvite? invite = ref.watch(mapDailyInviteProvider);
    final bool isHunting = ref.watch(huntRunningProvider);
    final _Place? place = _place;
    if (invite == null ||
        place == null ||
        !_fits(place) ||
        !showsDailyCircle(invite, huntActive: isHunting)) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final String? said = _bubbleText(strings, invite);
    final bool isStill = MediaQuery.disableAnimationsOf(context);
    return AnimatedPositioned(
      duration: isStill ? Duration.zero : MapDailyCircle.moveDuration,
      curve: Curves.easeOut,
      left: place.left,
      right: MapDailyCircle.rightInset,
      bottom: place.bottom,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: said == null
                ? const SizedBox.shrink()
                : IgnorePointer(
                    child: _SpeechBubble(
                      text: said,
                      // Höher deckte sie bei großer Schrift die halbe Karte zu.
                      maxHeight: math.min(place.room, 200) - place.lift,
                      lift: place.lift,
                      isStill: isStill,
                    ),
                  ),
          ),
          AnchorTarget(
            anchorId: DiscoveryAnchors.dailyCircle,
            child: SizedBox.square(
              dimension: MapDailyCircle.size,
              child: Center(child: _circle(strings, invite)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circle(AppStrings strings, MapDailyInvite invite) {
    final bool isRead = invite.answered;
    final DateTime day = mapDailyBubbleDay(invite, now: _clock());
    final String month = strings
        .text('daily.circle.months')
        .split(' ')[day.month - 1];
    final Color ink = isRead ? MapDailyCircle._readInk : MapDailyCircle._ink;
    final double size = isRead ? MapDailyCircle.readSize : MapDailyCircle.size;
    final double ring = isRead ? 3 : 4;
    return Semantics(
      container: true,
      button: true,
      label: strings.text(
        'daily.circle.label',
        params: <String, String>{'day': '${day.day}', 'month': month},
      ),
      value: isRead ? strings.text('reader.relatedRead') : null,
      onTap: widget.onOpen,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onOpen,
        child: SizedBox.square(
          dimension: math.max(48, size),
          child: Center(
            child: Container(
              key: MapDailyCircle.circleKey,
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isRead
                    ? MapDailyCircle._readFill
                    : context.factColors.gold,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: isRead
                        ? const Color(0x332B1A10)
                        : const Color(0x552B1A10),
                    offset: Offset(0, isRead ? 2 : 5),
                    blurRadius: isRead ? 8 : 16,
                  ),
                  BoxShadow(
                    color: MapDailyCircle.edgeColor,
                    spreadRadius: ring + 1,
                  ),
                  BoxShadow(
                    color: MapDailyCircle.ringColor,
                    spreadRadius: ring,
                  ),
                ],
              ),
              // Größer passt die Zahl nicht mehr hinein.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      '${day.day}',
                      style: FactTypography.displayTitle.copyWith(
                        fontSize: isRead ? 18 : 22,
                        height: 1,
                        color: ink,
                      ),
                    ),
                    if (!isRead)
                      Text(
                        // In beiden Sprachen kürzen drei Buchstaben jeden
                        // Monat eindeutig ab.
                        month.substring(0, 3),
                        style: FactTypography.emphasis.copyWith(
                          fontSize: 12,
                          height: 1.1,
                          color: ink,
                        ),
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

  /// Der Text der stehenden Blase.
  String? _bubbleText(AppStrings strings, MapDailyInvite invite) {
    if (invite.answered) {
      return null;
    }
    switch (_bubble) {
      case null:
        return null;
      case MapDailyBubble.intro:
        return strings.text('daily.circle.intro');
      case MapDailyBubble.today:
        final String? city = invite.hidesCity
            ? strings.text('daily.mystery')
            : invite.cityName;
        return city == null
            ? null
            : strings.text(
                'daily.balloon.today',
                params: <String, String>{'city': city},
              );
    }
  }
}

/// Die Sprechblase links neben dem Kreis (P56).
///
/// Ein eigener Knoten für den Screenreader, der beim Erscheinen vorgelesen
/// wird (E-153). Blendet in 0,25 s ein, bei reduzierter Bewegung sofort. Hohe
/// Blasen wachsen nach oben, unten liegt vielleicht eine Karte.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({
    required this.text,
    required this.maxHeight,
    required this.lift,
    required this.isStill,
  });

  final String text;
  final double maxHeight;

  /// So viel höher als der Kreis steht sie, ihre Spitze bleibt.
  final double lift;
  final bool isStill;

  static const Color _ground = Color(0xFF1A1208);
  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 11,
    vertical: 8,
  );
  static const Size _tail = Size(6, 12);
  static final TextStyle _style = FactTypography.bodyText.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: const Color(0xFFFDF5E8),
  );

  @override
  Widget build(BuildContext context) {
    final Widget body = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints room) {
        final double maxWidth = math.min(
          MediaQuery.textScalerOf(context).scale(190),
          room.maxWidth - MapDailyCircle.outline - 4 - _tail.width,
        );
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            AnimatedContainer(
              duration: isStill ? Duration.zero : MapDailyCircle.moveDuration,
              curve: Curves.easeOut,
              margin: EdgeInsets.only(bottom: lift),
              constraints: BoxConstraints(
                minHeight: MapDailyCircle.size - lift,
                maxWidth: maxWidth,
              ),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                child: Container(
                  key: MapDailyCircle.bubbleKey,
                  padding: _padding,
                  decoration: const BoxDecoration(
                    color: _ground,
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Color(0x4D000000),
                        offset: Offset(0, 6),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: _style.copyWith(
                      fontSize: fittingFontSize(
                        context,
                        text,
                        _style,
                        maxWidth: maxWidth - _padding.horizontal,
                        maxHeight: maxHeight - _padding.vertical,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                right: MapDailyCircle.outline + 4,
                bottom: (MapDailyCircle.size - _tail.height) / 2,
              ),
              child: const CustomPaint(
                size: _tail,
                painter: _TailPainter(_ground),
              ),
            ),
          ],
        );
      },
    );
    return Semantics(
      container: true,
      liveRegion: true,
      child: isStill
          ? body
          : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 250),
              builder: (_, double shown, Widget? child) => Opacity(
                opacity: shown,
                // Vorgelesen ab dem ersten Bild, nicht erst nach dem
                // Einblenden.
                alwaysIncludeSemantics: true,
                child: child,
              ),
              child: body,
            ),
    );
  }
}

/// Die Spitze der Blase, nach rechts zum Kreis.
class _TailPainter extends CustomPainter {
  const _TailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..lineTo(size.width, size.height / 2)
      ..lineTo(0, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_TailPainter oldDelegate) => oldDelegate.color != color;
}
