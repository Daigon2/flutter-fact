import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:fact_app/map/presentation/map_spot_surface.dart';
import 'package:fact_app/services/reachability/server_reachability.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Karte der Rallye. Ohne Netz sagt sie, warum sie leer ist (E-876).
///
/// Ob ihre Kacheln da sind, verrät das Kartenpaket nicht. Ein Stück kann von
/// früher noch gespeichert sein, darum nur „oft“.
class RallySpotMap extends ConsumerWidget {
  /// Erzeugt sie.
  const RallySpotMap({required this.picker, super.key});

  /// Führt die Karte.
  final MapSpotPicker picker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FactColors colors = context.factColors;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        MapSpotSurface(picker: picker),
        if (!ref.watch(serverReachableProvider))
          Align(
            alignment: Alignment.topCenter,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: Container(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border2),
                ),
                child: PlayText(
                  ref.watch(appStringsProvider).text('rally.map.offline'),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
