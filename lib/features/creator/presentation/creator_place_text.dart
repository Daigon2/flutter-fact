/// Was der Creator über einen Ort sagt, in der Auswahl auf der Karte, in
/// Schritt 1 und in der Vorschau dasselbe (P99).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Breite und Länge mit Himmelsrichtung, vier Nachkommastellen.
///
/// Die Quelle schreibt immer „° N“ und „° E“ (`screen-creator.jsx:304`), auch
/// südlich des Äquators und westlich von Greenwich; dort stünde ein Minus vor
/// „N“ (E-176).
String creatorCoordinates(double latitude, double longitude) =>
    '${latitude.abs().toStringAsFixed(4)}° ${latitude < 0 ? 'S' : 'N'} · '
    '${longitude.abs().toStringAsFixed(4)}° ${longitude < 0 ? 'W' : 'E'}';

/// Stadt und Koordinaten eines Orts. Ohne Stadt steht [unnamed] da, und fehlt
/// auch das, nur die Koordinaten.
class CreatorPlaceLines extends ConsumerWidget {
  /// Erzeugt die Zeilen.
  const CreatorPlaceLines({
    required this.latitude,
    required this.longitude,
    this.unnamed,
    this.accuracyInMeters,
    super.key,
  });

  /// Breite.
  final double latitude;

  /// Länge.
  final double longitude;

  /// Name außerhalb jeder Stadt, etwa „Dein Standort“.
  final String? unnamed;

  /// Genauigkeit einer Ortung.
  final double? accuracyInMeters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    final String? name =
        ref.watch(creatorCityAtProvider)(latitude, longitude)?.name ?? unnamed;
    final double? accuracy = accuracyInMeters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (name != null) ...<Widget>[
          Text(
            name,
            style: FactTypography.heading.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: colors.ink,
            ),
          ),
          const SizedBox(height: 3),
        ],
        Text(
          '${creatorCoordinates(latitude, longitude)}'
          '${accuracy == null ? '' : ' · ±${accuracy.round()} m'}',
          style: FactTypography.mono.copyWith(
            fontSize: 11,
            color: colors.ink3Text,
          ),
        ),
      ],
    );
  }
}

/// Zwei Sätze, die dort stehen, wo man einen Ort bestätigt: ob es hier noch
/// keine FACT-Stadt gibt, und dass der Ort öffentlich wird.
class CreatorPlaceNotes extends ConsumerWidget {
  /// Erzeugt die Sätze.
  const CreatorPlaceNotes({
    required this.latitude,
    required this.longitude,
    super.key,
  });

  /// Breite.
  final double latitude;

  /// Länge.
  final double longitude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    // Ohne Städteliste ist „keine Stadt“ keine Auskunft, sondern Unwissen.
    final bool outside =
        ref.watch(creatorCitiesKnownProvider) &&
        ref.watch(creatorCityAtProvider)(latitude, longitude) == null;
    final TextStyle style = FactTypography.bodyText.copyWith(
      fontSize: 13,
      height: 1.45,
      color: context.factColors.ink2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (outside) ...<Widget>[
          Text(strings.text('creator.place.outside'), style: style),
          const SizedBox(height: 4),
        ],
        Text(strings.text('creator.place.public'), style: style),
      ],
    );
  }
}
