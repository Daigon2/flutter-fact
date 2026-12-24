/// Die freien Geschichten der Stadt als Farbpunkte auf der Karte, dazu der
/// eigene Standort (`docs/rebuild/p133-einrichten.md`, Abschnitt 4).
///
/// Eine Ebene der Karte mit wenigen Bildern, keine Widgets: Es können 5.000
/// Punkte sein. Niemand hört auf ihre Tipps, und keiner trägt Text (E-378).
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/features/facts/application/fact_category.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Kennung der Ebene.
const String tourDotsOverlayId = 'tours.dots';

/// Der Punkt für den eigenen Standort.
const String tourMeDotId = 'me';

/// Die Farbe eines Themas: die seiner ersten Kategorie.
Color tourTopicColor(FactTopic topic) =>
    Color(topic.categories.first.colorArgb);

/// Die Farbe einer Kategorie: die ihres Themas, ohne Thema die eigene.
Color tourCategoryColor(FactCategory category) => Color(
  (FactTopic.values
              .where((FactTopic topic) => topic.categories.contains(category))
              .firstOrNull
              ?.categories
              .first ??
          category)
      .colorArgb,
);

/// Zeichnet die Punkte, solange es ihn gibt.
class TourDots extends ConsumerStatefulWidget {
  /// Erzeugt sie.
  const TourDots({
    required this.stories,
    required this.topics,
    required this.highlights,
    required this.here,
    super.key,
  });

  /// Welche Geschichten.
  final List<Fact> stories;

  /// Die gewählten Themen.
  final Set<FactTopic> topics;

  /// Die gewählten Highlights.
  final Set<FactId> highlights;

  /// Der eigene Standort.
  final MapPosition? here;

  @override
  ConsumerState<TourDots> createState() => _TourDotsState();
}

class _TourDotsState extends ConsumerState<TourDots> {
  late final MapHost _host;
  final Set<String> _drawn = <String>{};
  MapOverlay? _wanted;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _host = ref.read(mapHostProvider);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TourDots old) {
    super.didUpdateWidget(old);
    if (!identical(old.stories, widget.stories) ||
        old.topics != widget.topics ||
        old.highlights != widget.highlights ||
        old.here != widget.here) {
      _sync();
    }
  }

  @override
  void dispose() {
    _host.removeOverlay(tourDotsOverlayId);
    super.dispose();
  }

  void _sync() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final double pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final Color ground = context.factColors.mapBg;
    final Map<String, _Dot> dots = <String, _Dot>{};
    String use(_Dot dot) {
      final String id = dot.idAt(pixelRatio);
      dots[id] = dot;
      return id;
    }

    final Map<FactCategory, Color> colors = <FactCategory, Color>{
      for (final FactCategory category in FactCategory.values)
        category: isDark
            ? readableInkOn(
                tourCategoryColor(category),
                grounds: <Color>[ground],
                minimum: readableLargeTextContrast,
              )
            : tourCategoryColor(category),
    };
    final Color edge = isDark ? tourInk : Colors.white;
    final MapPosition? here = widget.here;
    final MapOverlay wanted = MapOverlay(
      id: tourDotsOverlayId,
      hasFixedSize: true,
      points: <MapOverlayPoint>[
        // Die gewählten zuletzt, dann liegen sie obenauf.
        for (final bool isChosen in const <bool>[false, true])
          for (final Fact story in widget.stories)
            if (_isChosen(story) == isChosen)
              _pointOf(
                story,
                isChosen: isChosen,
                color: colors[FactCategory.ofId(story.categoryId)]!,
                edge: edge,
                use: use,
              ),
        if (here != null)
          MapOverlayPoint(
            id: tourMeDotId,
            position: here,
            // Schwarz mit weißem Rand, im Dunkeln andersherum.
            styleId: use(
              _Dot(
                color: isDark ? Colors.white : tourInk,
                edge: isDark ? tourInk : Colors.white,
                size: 14,
                edgeWidth: 2.5,
              ),
            ),
            state: tourMeDotId,
          ),
      ],
    );
    if (wanted == _wanted) {
      return;
    }
    _wanted = wanted;
    reportDetached(
      _put(wanted, dots, pixelRatio, ++_turn),
      origin: 'tours.dots',
    );
  }

  bool _isChosen(Fact story) => tourWishMatches(
    story,
    topics: widget.topics,
    highlights: widget.highlights,
  );

  MapOverlayPoint _pointOf(
    Fact story, {
    required bool isChosen,
    required Color color,
    required Color edge,
    required String Function(_Dot dot) use,
  }) => MapOverlayPoint(
    id: '${story.id.value}',
    position: tourStopPosition(story),
    styleId: use(
      isChosen
          ? _Dot(color: color, edge: edge, size: 9, edgeWidth: 1.5)
          : _Dot(color: color.withValues(alpha: 0.8), size: 3.8),
    ),
    state: isChosen ? 'chosen' : 'other',
  );

  Future<void> _put(
    MapOverlay overlay,
    Map<String, _Dot> dots,
    double pixelRatio,
    int turn,
  ) async {
    final List<MapOverlayImage> fresh = <MapOverlayImage>[
      for (final MapEntry<String, _Dot> entry in dots.entries)
        if (!_drawn.contains(entry.key))
          MapOverlayImage(
            styleId: entry.key,
            bytes: await entry.value.draw(pixelRatio),
            pixelRatio: pixelRatio,
          ),
    ];
    // Eine neuere Fassung hat inzwischen gewonnen, oder die Ebene ist weg.
    if (!mounted || turn != _turn) {
      return;
    }
    if (fresh.isNotEmpty) {
      _host.registerOverlayImages(fresh);
      _drawn.addAll(fresh.map((MapOverlayImage image) => image.styleId));
    }
    _host.setOverlay(overlay);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Ein Punkt als Bild. [size] ist der Durchmesser samt Rand.
final class _Dot {
  const _Dot({
    required this.color,
    required this.size,
    this.edge,
    this.edgeWidth = 0,
  });

  final Color color;
  final Color? edge;
  final double size;
  final double edgeWidth;

  String idAt(double pixelRatio) => <Object>[
    'tour-dot',
    color.toARGB32().toRadixString(16),
    edge?.toARGB32().toRadixString(16) ?? 'bare',
    size,
    pixelRatio,
  ].join('.');

  Future<Uint8List> draw(double pixelRatio) async {
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Offset center = Offset(size / 2, size / 2);
    final Canvas canvas = Canvas(recorder)..scale(pixelRatio);
    if (edge case final Color edge) {
      canvas.drawCircle(center, size / 2, Paint()..color = edge);
    }
    canvas.drawCircle(center, size / 2 - edgeWidth, Paint()..color = color);
    final ui.Picture picture = recorder.endRecording();
    final int side = (size * pixelRatio).ceil();
    final ui.Image image = await picture.toImage(side, side);
    picture.dispose();
    final ByteData? bytes = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    return bytes!.buffer.asUint8List();
  }
}
