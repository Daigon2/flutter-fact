/// Die Karte unten, solange ein Rundgang läuft (RG7).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/card_with_action.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/rolling_area.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_look.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Farbe des laufenden Rundgangs. Blasses Weiß ([TourWalkCard.staleText])
/// hat darauf noch 4,6:1.
const Color tourTeal = Color(0xFF006B5E);

const Color _tealDark = Color(0xFF004F45);

/// Ein Knopf auf der Karte.
typedef TourCardAction = ({String label, VoidCallback onTap, Key? key});

/// Siehe Bibliothek. Sie weiß nichts vom Rundgang, nur, was da steht.
class TourWalkCard extends StatelessWidget {
  /// Erzeugt die Karte.
  const TourWalkCard({
    required this.title,
    this.corner = const <Widget>[],
    this.lines = const <Widget>[],
    this.primary,
    this.secondary,
    super.key,
  });

  /// Die Überschrift, etwa „Stopp 4 von 9“.
  final String title;

  /// Was rechts neben der Überschrift steht.
  final List<Widget> corner;

  /// Was darunter steht.
  final List<Widget> lines;

  /// Der helle Knopf.
  final TourCardAction? primary;

  /// Der Knopf daneben.
  final TourCardAction? secondary;

  /// Der Abstand zu den Seiten, wie bei der Karte zum Ballon.
  static const double sideInset = 10;

  /// Der Abstand nach unten, wie bei der Karte zum Ballon. Darunter bleibt die
  /// Quellenangabe der Karte lesbar.
  static double bottomInset(double safeBottom) => math.max(24, safeBottom) + 70;

  /// Fließtext auf der Karte.
  static final TextStyle text = FactTypography.bodyText.copyWith(
    fontSize: 14,
    height: 1.35,
    color: Colors.white,
  );

  /// Was nicht mehr ganz stimmt, etwa eine alte Entfernung.
  static const Color staleText = Color(0xBFFFFFFF);

  static final TextStyle _title = FactTypography.emphasis.copyWith(
    fontSize: 16,
    height: 1.2,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double bottom = bottomInset(media.padding.bottom);
    final bool isLarge = hasTourLargeText(context);
    final Widget heading = Semantics(
      header: true,
      child: WholeWordText(title, style: _title),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(sideInset, 0, sideInset, bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: mapCardMaxHeight(
            screenHeight: media.size.height,
            bottomOffset: bottom,
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(18)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[_tealDark, tourTeal],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Color(0x47000000),
                offset: Offset(0, 6),
                blurRadius: 18,
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 12),
              child: CardWithAction(
                barColor: RollingArea.onColor,
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (isLarge) ...<Widget>[
                      const SizedBox(height: 8),
                      heading,
                      Wrap(children: corner),
                    ] else
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: <Widget>[
                            Expanded(child: heading),
                            ...corner,
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          ...lines,
                          ..._buttons(
                            isLarge
                                ? <TourCardAction?>[secondary]
                                : <TourCardAction?>[primary, secondary],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Bei großer Schrift bleibt der helle Knopf stehen, sonst läge
                // er unter dem Rand (E-623).
                action: isLarge && primary != null
                    ? Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _buttons(<TourCardAction?>[primary]),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buttons(List<TourCardAction?> shown) {
    final List<(TourCardAction, bool)> actions = <(TourCardAction, bool)>[
      for (final TourCardAction? action in shown)
        if (action != null) (action, action == primary),
    ];
    if (actions.isEmpty) {
      return const <Widget>[];
    }
    final List<Widget> buttons = <Widget>[
      for (final (TourCardAction action, bool isPrimary) in actions)
        _CardButton(
          key: action.key,
          label: action.label,
          isPrimary: isPrimary,
          onTap: action.onTap,
        ),
    ];
    return <Widget>[
      const SizedBox(height: 10),
      if (buttons.length == 1)
        buttons.single
      else
        TourButtonPair(
          labels: <String>[
            for (final (TourCardAction action, _) in actions) action.label,
          ],
          children: buttons,
        ),
    ];
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({
    required this.label,
    required this.isPrimary,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      backgroundColor: isPrimary ? Colors.white : Colors.transparent,
      foregroundColor: isPrimary ? _tealDark : Colors.white,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(13)),
        side: isPrimary
            ? BorderSide.none
            : const BorderSide(color: Color(0xB3FFFFFF)),
      ),
      textStyle: TourQuietButton.style,
    ),
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// Ein Textknopf in der Ecke der Karte.
class TourCornerButton extends StatelessWidget {
  /// Erzeugt ihn.
  const TourCornerButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  /// Die Aufschrift, bei [icon] nur vorgelesen.
  final String label;

  /// Ein Zeichen statt der Aufschrift.
  final IconData? icon;

  /// Der Tipp.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => icon == null
      ? TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: TourQuietButton.style,
          ),
          child: Text(label),
        )
      : IconButton(
          onPressed: onPressed,
          tooltip: label,
          color: Colors.white,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(icon, size: 24),
        );
}

/// Ein Pfeil, der auf der Karte in die Richtung [bearing] zeigt. Dreht sich
/// die Karte, dreht er mit.
class TourArrow extends ConsumerStatefulWidget {
  /// Erzeugt ihn.
  const TourArrow({required this.bearing, super.key});

  /// Grad ab Norden.
  final double bearing;

  @override
  ConsumerState<TourArrow> createState() => _TourArrowState();
}

class _TourArrowState extends ConsumerState<TourArrow> {
  late final StreamSubscription<MapCameraView> _cameras;
  double _mapBearing = 0;

  @override
  void initState() {
    super.initState();
    final MapHost host = ref.read(mapHostProvider);
    _mapBearing = host.camera?.bearing ?? 0;
    _cameras = host.cameraChanges.listen((MapCameraView view) {
      // Unter einem Grad sieht es niemand, und die Kamera meldet sich bei
      // jedem Bild.
      if ((view.bearing - _mapBearing).abs() >= 1) {
        setState(() => _mapBearing = view.bearing);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_cameras.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0x33FFFFFF),
    ),
    child: SizedBox.square(
      dimension: 40,
      child: Transform.rotate(
        angle: (widget.bearing - _mapBearing) * math.pi / 180,
        child: const Icon(Icons.navigation, size: 24, color: Colors.white),
      ),
    ),
  );
}
