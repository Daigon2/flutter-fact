import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Meldung „Schnitzeljagd fortgesetzt" nach einem Neustart mitten in der
/// Jagd (P21b), `app.jsx:1720-1742`.
///
/// Wie in der PWA über allem, oben mittig, 4,5 Sekunden lang und ohne
/// Berührung (`pointerEvents: 'none'`). Die App-Shell legt sie über jeden
/// Reiter, denn die Quelle zeigt sie auf dem Bildschirm, mit dem die App
/// startet.
///
/// Sie hält außerdem [huntRunProvider] wach. Ohne einen Zuhörer liefe die
/// Wiederherstellung erst, wenn jemand die Karte oder den Challenge-Reiter
/// öffnet, und die Meldung käme zu spät.
///
/// ## Abweichung von der Quelle
///
/// Die Fläche ist `FactColors.redFill` statt `rgba(232,56,13,0.96)`. Weiße
/// Schrift in 11 und 13 Pixeln erreicht auf dem Markenrot nur etwa 4,2 : 1;
/// Für genau diesen Fall gibt es `redFill` (P57, Weiß darauf 4,6 : 1).
/// Die Deckkraft 0,85 der oberen Zeile fällt aus demselben Grund weg.
class HuntResumedToast extends ConsumerStatefulWidget {
  /// Erzeugt die Meldung.
  const HuntResumedToast({super.key});

  /// `setTimeout(..., 4500)`, `app.jsx:421`.
  static const Duration visibleFor = Duration(milliseconds: 4500);

  /// `top: 70`, `app.jsx:1722`, gemessen ab der Bildschirmoberkante.
  static const double topOffset = 70;

  /// `border: '1px solid rgba(245,197,24,0.55)'`, `app.jsx:1725`.
  static const Color borderColor = Color.fromRGBO(245, 197, 24, 0.55);

  /// `color: '#fff'`, `app.jsx:1733`.
  static const Color textColor = Color(0xFFFFFFFF);

  @override
  ConsumerState<HuntResumedToast> createState() => _HuntResumedToastState();
}

class _HuntResumedToastState extends ConsumerState<HuntResumedToast> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(HuntResumed? notice) {
    _timer?.cancel();
    if (notice == null) {
      return;
    }
    _timer = Timer(HuntResumedToast.visibleFor, () {
      if (mounted) {
        ref.read(huntResumedProvider.notifier).dismiss();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(huntRunProvider, (_, _) {});
    ref.listen<HuntResumed?>(
      huntResumedProvider,
      (_, HuntResumed? next) => _schedule(next),
    );
    final HuntResumed? notice = ref.watch(huntResumedProvider);
    // Während einer Runde mit Freunden ruht die Jagd, da stimmte der Satz nicht.
    if (notice == null || ref.watch(groupRoundRunningProvider)) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final double top = math.max(
      HuntResumedToast.topOffset,
      MediaQuery.paddingOf(context).top + 16,
    );
    return Positioned(
      top: top,
      left: 16,
      right: 16,
      child: IgnorePointer(
        child: Semantics(
          liveRegion: true,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.factColors.redFill,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  border: Border.all(color: HuntResumedToast.borderColor),
                  boxShadow: const <BoxShadow>[
                    // `0 6px 24px rgba(0,0,0,0.45)`, `app.jsx:1728`.
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.45),
                      offset: Offset(0, 6),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SymbolIcon(
                        AppSymbols.target,
                        size: math.min(
                          MediaQuery.textScalerOf(context).scale(28),
                          44,
                        ),
                        colors: SymbolColors.ink(HuntResumedToast.textColor),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              // `textTransform: 'uppercase'`, `app.jsx:1735`. Die
                              // Deckkraft 0,85 der Quelle fällt weg, sie kostet Kontrast.
                              strings.text('hunt.resumed').toUpperCase(),
                              style: FactTypography.heading.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                                color: HuntResumedToast.textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.text(
                                'hunt.stationOf',
                                params: <String, String>{
                                  'n': '${notice.stationOrdinal}',
                                  'total': '${notice.stationCount}',
                                },
                              ),
                              style: FactTypography.heading.copyWith(
                                fontSize: 13,
                                color: HuntResumedToast.textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
