import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/facts/application/viewing_guide.dart';
import 'package:fact_app/features/facts/application/viewing_heading_provider.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Rechnet den Weg zum Standpunkt mit, solange er zu sehen ist (F3).
class ViewingGuideBuilder extends ConsumerStatefulWidget {
  /// Erzeugt den Rahmen um [builder].
  const ViewingGuideBuilder({
    required this.standpoint,
    required this.position,
    required this.now,
    required this.builder,
    super.key,
  });

  /// Der Ort der Kamera. Ohne ihn läuft kein Kompass.
  final Standpoint? standpoint;

  /// Wo man ist, `null` ohne Freigabe.
  final DevicePosition? position;

  /// Die Uhr.
  final DateTime Function() now;

  /// Zeichnet die Antwort.
  final Widget Function(BuildContext context, ViewingGuide guide) builder;

  @override
  ConsumerState<ViewingGuideBuilder> createState() =>
      _ViewingGuideBuilderState();
}

class _ViewingGuideBuilderState extends ConsumerState<ViewingGuideBuilder> {
  ViewingGuide _guide = const GuideNone();
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    if (widget.standpoint != null) {
      // Auch eine stehengebliebene Ortung wird alt, ohne dass etwas kommt.
      _clock = Timer.periodic(const Duration(seconds: 10), (_) {
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _guide = viewingGuide(
      previous: _guide,
      fix: widget.position,
      heading: widget.standpoint == null
          ? null
          : ref.watch(viewingHeadingProvider).value,
      standpoint: widget.standpoint,
      now: widget.now(),
    ),
  );
}

/// Der Satz zum Weg, mit Pfeil oder Haken davor (F3).
class ViewingGuideRow extends StatelessWidget {
  /// Erzeugt die Zeile zu [guide].
  const ViewingGuideRow({
    required this.guide,
    required this.standpoint,
    required this.strings,
    super.key,
  });

  /// Die Antwort.
  final ViewingGuide guide;

  /// Der Ort der Kamera.
  final Standpoint standpoint;

  /// Die Texte.
  final AppStrings strings;

  /// Der Pfeil.
  @visibleForTesting
  static const Key arrowKey = Key('viewing-guide-arrow');

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    String text(String key, {double? meters}) => strings.text(
      'thenAndNow.guide.$key',
      params: <String, String>{
        'direction': strings
            .text('puzzle.compass.${compassPointOf(standpoint.bearing)}')
            .inSentence(strings),
        if (meters != null) 'distance': distanceText(meters, strings.language),
      },
    );
    final (String sentence, double? arrow) = switch (guide) {
      GuideNone() || GuideUnknown() => (text('unknown'), null),
      GuideFar(:final double meters) => (text('far', meters: meters), null),
      GuideWalk(:final double meters, :final double? arrow) => (
        text('walk', meters: meters),
        arrow,
      ),
      GuideHold() => (text('hold'), null),
      GuideTurn(degrees: null) => (text('look'), null),
      GuideTurn(:final double degrees?) => (
        text(degrees < 0 ? 'left' : 'right'),
        degrees,
      ),
      GuideAligned() => (text('aligned'), null),
    };
    final bool aligned = guide is GuideAligned;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: <Widget>[
          if (arrow != null)
            Transform.rotate(
              key: arrowKey,
              angle: arrow * math.pi / 180,
              child: Icon(Icons.navigation, size: 28, color: colors.ink),
            )
          else
            Icon(
              aligned ? Icons.check_circle : Icons.place_outlined,
              size: 28,
              color: aligned ? alignedColor : colors.ink,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              // Nur das Ankommen wird angesagt. Die Meter wechseln ständig,
              // und wer sie wissen will, liest die Zeile.
              liveRegion: aligned,
              child: WholeWordText(
                sentence,
                style: FactTypography.bodyEmphasis.copyWith(
                  fontSize: 15,
                  color: colors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Das Grün für Rahmen und Haken.
  static const Color alignedColor = Color(0xFF5BC77A);
}

extension on String {
  /// Das Englische schreibt Himmelsrichtungen im Satz klein, das Rätsel nennt
  /// sie als einzelnes Wort groß.
  String inSentence(AppStrings strings) =>
      strings.language.code == 'en' ? toLowerCase() : this;
}
