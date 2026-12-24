import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/color_symbol.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/css_gradient_geometry.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/features/rally/presentation/widgets/round_look.dart';
import 'package:flutter/material.dart';

const Color _cream = RouteTicket.ink;
const Color _creamSoft = Color(0xFFD9CFC2);
const Color _gold = RouteTicket.gold;

/// Der dunkle Kasten oben: Worum es geht und darunter die Route, die gleich
/// gespielt wird. In beiden Themes dunkel, wie der Kopf der Schnitzeljagd.
class RouteTicket extends StatelessWidget {
  /// Erzeugt den Kasten.
  const RouteTicket({
    required this.title,
    required this.text,
    required this.child,
    super.key,
  });

  /// Schrift auf dem Kasten.
  static const Color ink = Color(0xFFF5F0E8);

  /// Was auf dem Kasten leuchtet.
  static const Color gold = Color(0xFFF5C518);

  /// Die Einladung.
  final String title;

  /// Ein, zwei Sätze.
  final String text;

  /// Die Route oder warum noch keine da ist.
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      final ({Alignment begin, Alignment end}) ends = cssLinearGradientEnds(
        angleDegrees: 135,
        box: Size(box.maxWidth, 400),
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          border: Border.all(color: const Color.fromRGBO(232, 56, 13, 0.22)),
          gradient: LinearGradient(
            begin: ends.begin,
            end: ends.end,
            colors: const <Color>[
              Color(0xFF1A0830),
              Color(0xFF2D1408),
              Color(0xFF1A0A04),
            ],
            stops: const <double>[0, 0.6, 1],
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color.fromRGBO(0, 0, 0, 0.28),
              offset: Offset(0, 8),
              blurRadius: 32,
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: WholeWordText(
                  title,
                  style: roundHeading(context.factColors, 25, color: _cream),
                ),
              ),
              const SizedBox(height: 6),
              WholeWordText(
                text,
                style: roundText(context.factColors, color: _creamSoft),
              ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      );
    },
  );
}

/// Ein Satz auf dem dunklen Kasten, solange es keine Route gibt.
class TicketStatus extends StatelessWidget {
  /// Erzeugt den Satz.
  const TicketStatus({
    required this.symbol,
    required this.text,
    this.actions = const <Widget>[],
    super.key,
  });

  /// Das Sinnbild.
  final AppSymbol symbol;

  /// Der Satz.
  final String text;

  /// Was man dagegen tun kann.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Center(child: ColorSymbol(symbol, size: 40, isOnDark: true)),
      const SizedBox(height: 8),
      Semantics(
        liveRegion: true,
        child: WholeWordText(
          text,
          textAlign: TextAlign.center,
          style: roundText(context.factColors, size: 15, color: _cream),
        ),
      ),
      if (actions.isNotEmpty) ...<Widget>[
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: actions,
        ),
      ],
    ],
  );
}

/// Ein Knopf auf dem dunklen Kasten.
class TicketButton extends StatelessWidget {
  /// Erzeugt den Knopf.
  const TicketButton({
    required this.label,
    required this.onPressed,
    this.isFilled = false,
    super.key,
  });

  /// Die Beschriftung.
  final String label;

  /// Was er tut.
  final VoidCallback onPressed;

  /// Golden gefüllt, für das Wichtigste auf dem Kasten.
  final bool isFilled;

  @override
  Widget build(BuildContext context) => RoundQuietButton(
    label: label,
    onPressed: onPressed,
    color: isFilled ? const Color(0xFF1A1208) : _cream,
    ground: isFilled ? _gold : null,
    borderColor: isFilled ? _gold : const Color.fromRGBO(245, 240, 232, 0.35),
  );
}

/// Die Route: gezeichnet, in Zahlen und wo sie beginnt.
class RouteOverview extends StatelessWidget {
  /// Erzeugt die Übersicht.
  const RouteOverview({
    required this.route,
    required this.hasChosenStart,
    required this.strings,
    required this.language,
    required this.actions,
    this.note,
    super.key,
  });

  /// Die Route.
  final RoundRoute route;

  /// Wurde der Startpunkt auf der Karte gewählt?
  final bool hasChosenStart;

  /// Die Texte.
  final AppStrings strings;

  /// Die Sprache, für Zahlen.
  final AppLanguage language;

  /// „Andere Route“ und Verwandte.
  final List<Widget> actions;

  /// Ein Satz unter den Knöpfen.
  final String? note;

  /// „23 von 60“ gibt es nicht zu sehen, also wird auf Minuten gerundet.
  int get _minutes => math.max(1, (route.time.inSeconds / 60).round());

  String get _start {
    if (route.isMoved) {
      return strings.text(
        hasChosenStart
            ? 'round.setup.start.movedChosen'
            : 'round.setup.start.moved',
        params: <String, String>{
          'name':
              route.startName ?? strings.text('round.setup.start.somewhere'),
          'distance': distanceText(route.walkMeters, language),
        },
      );
    }
    return strings.text(
      hasChosenStart ? 'round.setup.start.chosen' : 'round.setup.start.here',
    );
  }

  @override
  Widget build(BuildContext context) {
    final String length = distanceText(route.lengthMeters, language);
    final int walk = math.max(1, (route.walkTime.inSeconds / 60).round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          image: true,
          liveRegion: true,
          label: strings.text(
            'round.setup.sketch',
            params: <String, String>{
              'stations': '${route.stations.length}',
              'distance': length,
              'minutes': '$_minutes',
            },
          ),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              RouteSketch(route: route),
              const SizedBox(height: 12),
              _Figures(<(String, String)>[
                (
                  '${route.stations.length}',
                  strings.text('round.setup.stations'),
                ),
                (length, strings.text('round.setup.length')),
                ('$_minutes', strings.text('round.setup.time')),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _line(context, AppSymbols.pin, _start, isStrong: true),
        if (route.isMoved)
          _line(
            context,
            AppSymbols.shoe,
            strings.plural('round.setup.walk', walk),
          )
        else if (!hasChosenStart)
          _line(
            context,
            AppSymbols.eye,
            strings.text('round.setup.start.hereBody'),
          ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: actions),
        if (note case final String note)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: WholeWordText(
                note,
                style: roundText(
                  context.factColors,
                  size: 13,
                  color: _creamSoft,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _line(
    BuildContext context,
    AppSymbol symbol,
    String text, {
    bool isStrong = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: <Widget>[
        ColorSymbol(symbol, size: 20, isOnDark: true),
        Expanded(
          child: WholeWordText(
            text,
            style: isStrong
                ? FactTypography.heading.copyWith(
                    fontSize: 14.5,
                    height: 1.35,
                    color: _cream,
                  )
                : roundText(context.factColors, color: _creamSoft),
          ),
        ),
      ],
    ),
  );
}

/// Drei Zahlen nebeneinander, bei großer Schrift untereinander.
class _Figures extends StatelessWidget {
  const _Figures(this.figures);

  final List<(String, String)> figures;

  static final TextStyle _number = FactTypography.emphasis.copyWith(
    fontSize: 23,
    height: 1.1,
    color: _gold,
  );
  static final TextStyle _unit = FactTypography.bodyText.copyWith(
    fontSize: 12.5,
    height: 1.3,
    color: _creamSoft,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) {
      const double gap = 8;
      final double width =
          (box.maxWidth - gap * (figures.length - 1)) / figures.length;
      double widthOf(String text, TextStyle style) {
        final TextPainter painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final double width = painter.width;
        painter.dispose();
        return width;
      }

      final bool isBeside = figures.every(
        ((String, String) figure) =>
            widthOf(figure.$1, _number) <= width &&
            longestWordWidth(context, figure.$2, _unit) <= width,
      );
      final List<Widget> cells = <Widget>[
        for (final (String number, String unit) in figures)
          isBeside
              ? Expanded(
                  child: Column(
                    children: <Widget>[
                      Text(number, style: _number),
                      Text(unit, textAlign: TextAlign.center, style: _unit),
                    ],
                  ),
                )
              : Wrap(
                  spacing: gap,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(number, style: _number),
                    Text(unit, style: _unit),
                  ],
                ),
      ];
      return isBeside
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: gap,
              children: cells,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: cells,
            );
    },
  );
}

/// Der Weg als Skizze: Startfahne, Stationen mit Nummer, gestrichelt
/// verbunden. Norden ist oben, der Maßstab stimmt. Eine neue Route zeichnet
/// sich einmal ein.
class RouteSketch extends StatelessWidget {
  /// Erzeugt die Skizze.
  const RouteSketch({required this.route, super.key});

  /// Die Route.
  final RoundRoute route;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 168,
    child: TweenAnimationBuilder<double>(
      key: ValueKey<String>(route.puzzleVersionIds.join(' ')),
      tween: Tween<double>(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double progress, _) => CustomPaint(
        painter: _SketchPainter(<RoundPoint>[
          route.start,
          for (final RouteStation station in route.stations) station.point,
        ], progress),
      ),
    ),
  );
}

class _SketchPainter extends CustomPainter {
  const _SketchPainter(this.points, this.progress);

  /// Der Start zuerst.
  final List<RoundPoint> points;

  /// 0 bis 1.
  final double progress;

  static const double _radius = 12;
  static const EdgeInsets _inset = EdgeInsets.fromLTRB(22, 30, 22, 18);

  @override
  void paint(Canvas canvas, Size size) {
    final List<Offset> dots = _onto(_inset.deflateRect(Offset.zero & size));
    final Path way = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (final Offset dot in dots.skip(1)) {
      way.lineTo(dot.dx, dot.dy);
    }
    final Paint line = Paint()
      ..color = const Color.fromRGBO(245, 197, 24, 0.75)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    for (final metric in way.computeMetrics()) {
      final double drawn = metric.length * progress;
      for (double at = 0; at < drawn; at += 11) {
        canvas.drawPath(metric.extractPath(at, math.min(at + 5, drawn)), line);
      }
    }
    // Die Fahne weht von der ersten Station weg, sonst verdeckt sie deren
    // Nummer.
    paintStartFlag(
      canvas,
      dots.first,
      isFlipped: dots.length > 1 && dots[1].dx > dots.first.dx,
    );
    // Von hinten nach vorn: Liegen zwei übereinander, ist die frühere zu
    // sehen.
    for (int i = dots.length - 1; i > 0; i--) {
      if (progress >= i / dots.length) {
        _station(canvas, dots[i], '$i');
      }
    }
  }

  List<Offset> _onto(Rect area) {
    final double squeeze = math.cos(points.first.latitude * math.pi / 180);
    final List<Offset> flat = <Offset>[
      for (final RoundPoint point in points)
        Offset(point.longitude * squeeze, -point.latitude),
    ];
    Rect bounds = flat.first & Size.zero;
    for (final Offset dot in flat) {
      bounds = bounds.expandToInclude(dot & Size.zero);
    }
    final double scale = math.min(
      bounds.width == 0 ? double.infinity : area.width / bounds.width,
      bounds.height == 0 ? double.infinity : area.height / bounds.height,
    );
    return <Offset>[
      for (final Offset dot in flat)
        area.center +
            (scale.isFinite ? (dot - bounds.center) * scale : Offset.zero),
    ];
  }

  void _station(Canvas canvas, Offset at, String number) {
    canvas
      ..drawCircle(at, _radius + 3, Paint()..color = const Color(0xFF2D1408))
      ..drawCircle(at, _radius, Paint()..color = _gold);
    final TextPainter label = TextPainter(
      text: TextSpan(
        text: number,
        style: FactTypography.emphasis.copyWith(
          fontSize: 13,
          color: const Color(0xFF1A1208),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, at - label.size.center(Offset.zero));
    label.dispose();
  }

  @override
  bool shouldRepaint(_SketchPainter old) =>
      old.progress != progress || !identical(old.points, points);
}

/// Die Startfahne. [at] ist der Fuß der Stange, [isFlipped] lässt sie nach
/// links wehen.
void paintStartFlag(
  Canvas canvas,
  Offset at, {
  double scale = 1,
  bool isFlipped = false,
}) {
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(isFlipped ? -scale : scale, scale)
    ..drawCircle(Offset.zero, 7, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(Offset.zero, 4.5, Paint()..color = const Color(0xFFE8380D))
    ..drawLine(
      Offset.zero,
      const Offset(0, -26),
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    )
    ..drawPath(
      Path()
        ..moveTo(1, -27)
        ..lineTo(19, -21.5)
        ..lineTo(1, -15)
        ..close(),
      Paint()..color = const Color(0xFFE8380D),
    )
    ..drawPath(
      Path()
        ..moveTo(1, -27)
        ..lineTo(19, -21.5)
        ..lineTo(1, -15)
        ..close(),
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    )
    ..restore();
}
