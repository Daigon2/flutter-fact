/// Der Schalter „Geschichte des Tages auf der Karte“ im Profil,
/// `screen-profil.jsx:2007-2029` (P54).
library;

import 'package:fact_app/app/localization/app_strings.dart';
import 'package:fact_app/app/localization/localization_providers.dart';
import 'package:fact_app/app/theme/fact_colors.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/daily/application/daily_map_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Schaltet Ballon und Karte auf der Karte ab. Die Zeile im Reisebuch bleibt,
/// wie in der PWA.
class DailyMapSwitch extends ConsumerWidget {
  /// Erzeugt den Schalter.
  const DailyMapSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final bool on = ref.watch(
      dailyMapSettingsProvider.select((settings) => settings.balloonOn),
    );
    return MergeSemantics(
      child: Semantics(
        label: strings.text('daily.setting'),
        child: Switch(
          value: on,
          activeTrackColor: context.factColors.red,
          onChanged: (bool next) => reportDetached(
            ref.read(dailyMapSettingsProvider.notifier).setBalloonOn(on: next),
            origin: 'daily.map_switch',
          ),
        ),
      ),
    );
  }
}
