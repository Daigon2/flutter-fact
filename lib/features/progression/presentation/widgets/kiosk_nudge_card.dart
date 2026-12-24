import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/card_with_action.dart';
import 'package:fact_app/features/progression/application/kiosk_nudge_provider.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Du hast genug Coins für den Kiosk“, einmal je Konto (P131e),
/// `app.jsx:1937-1953`.
///
/// Steht auf der Karte dort, wo sonst der nächste Fakt steht. In der PWA liegt
/// er darüber und verdeckt den Mini-Player. Der Knopf steht unter dem Satz und
/// nicht daneben: auf einem schmalen Handy blieben dem Satz sonst vier Zeilen.
class KioskNudgeCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const KioskNudgeCard({required this.onOpenKiosk, super.key});

  /// „Zum Kiosk“.
  final VoidCallback onOpenKiosk;

  /// Kennungen für Tests.
  static const Key openKey = Key('kiosk-nudge-open');

  /// Das ✕.
  static const Key closeKey = Key('kiosk-nudge-close');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Erst wer ihn sehen kann, hat ihn gesehen: die Karte bleibt gebaut,
    // während ein anderer Reiter oder eine Akte davorliegt.
    if (TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(kioskNudgeProvider.notifier).shown();
        }
      });
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final KioskNudgeNotifier nudge = ref.read(kioskNudgeProvider.notifier);

    final Widget text = Text(
      strings.text('kiosk.nudge'),
      style: FactTypography.bodyText.copyWith(
        fontSize: 15,
        height: 1.4,
        color: colors.ink,
      ),
    );
    final Widget open = FilledButton(
      key: openKey,
      style: FilledButton.styleFrom(
        backgroundColor: colors.redFill,
        foregroundColor: const Color(0xFFFFFFFF),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        textStyle: FactTypography.heading.copyWith(fontSize: 14),
      ),
      onPressed: () {
        nudge.dismiss();
        onOpenKiosk();
      },
      child: Text(strings.text('kiosk.nudgeCta')),
    );
    final Widget close = IconButton(
      key: closeKey,
      tooltip: strings.text('common.close'),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: nudge.dismiss,
      icon: Icon(Icons.close, color: colors.ink2),
    );
    return Material(
      color: colors.surface,
      elevation: 8,
      shadowColor: const Color(0x4D000000),
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: mapCardMaxHeight(
            screenHeight: MediaQuery.sizeOf(context).height,
            bottomOffset:
                math.max(24, MediaQuery.paddingOf(context).bottom) + 70,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: CardWithAction(
          content: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Bei großer Schrift braucht der Satz die ganze Breite.
              if (MediaQuery.textScalerOf(context).scale(1) < 1.6)
                const Padding(
                  padding: EdgeInsets.only(top: 4, right: 12),
                  child: ExcludeSemantics(
                    child: Text(
                      '🛍️',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 28),
                    ),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: text,
                ),
              ),
              close,
            ],
          ),
          action: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, right: 10),
              child: open,
            ),
          ),
        ),
      ),
    );
  }
}
