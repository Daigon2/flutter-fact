import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/symbol_tones.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/level_symbol.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Hinweis beim Level-Aufstieg (P44b), `app.jsx:297-316`: Kopfzeile
/// „Level N erreicht“, darunter Name und gezahlte Münzen, Rand in Gold,
/// 4,6 Sekunden.
///
/// Die Quelle nutzt dafür denselben Platz wie den Medaillen-Hinweis und
/// überschreibt ihn, wenn beide zugleich kommen. Hier wartet der Level-Hinweis,
/// bis keine Medaille mehr ansteht, und mehrere Level kommen nacheinander.
/// Die App-Shell legt ihn über jeden Reiter und hält damit
/// [levelUpNoticeProvider] wach.
class LevelUpToast extends ConsumerStatefulWidget {
  /// Erzeugt den Hinweis.
  const LevelUpToast({super.key});

  /// `setTimeout(() => setMedalToast(null), 4600)`, `app.jsx:313`.
  static const Duration visibleFor = Duration(milliseconds: 4600);

  /// Gold der Quelle, `color: '#F5C518'`, `app.jsx:309`.
  static const Color gold = Color(0xFFF5C518);

  @override
  ConsumerState<LevelUpToast> createState() => _LevelUpToastState();
}

class _LevelUpToastState extends ConsumerState<LevelUpToast> {
  Timer? _timer;
  LevelUpNotice? _shown;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(LevelUpNotice? head) {
    if (head == _shown && _timer != null) {
      return;
    }
    _timer?.cancel();
    _timer = null;
    _shown = head;
    if (head == null) {
      return;
    }
    _timer = Timer(LevelUpToast.visibleFor, () {
      _timer = null;
      if (mounted) {
        ref.read(levelUpNoticeProvider.notifier).dismiss();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<LevelUpNotice> queue = ref.watch(levelUpNoticeProvider);
    final bool medalShowing = ref.watch(medalRankUpProvider).isNotEmpty;
    final LevelUpNotice? head = queue.isEmpty || medalShowing
        ? null
        : queue.first;
    _schedule(head);
    if (head == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final LevelTier tier = levelTierFor(head.level.clamp(1, levelTiers.length));
    final String levelName = strings.language == AppLanguage.de
        ? tier.nameDe
        : tier.nameEn;
    final String coins = head.coins > 0
        ? ' · +${strings.text('kiosk.price', params: <String, String>{'n': strings.number(head.coins)})}'
        : '';
    return Positioned(
      top: math.max(80, MediaQuery.paddingOf(context).top + 16),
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
                  color: const Color.fromRGBO(20, 16, 12, 0.96),
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  border: Border.all(color: LevelUpToast.gold, width: 2),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color.fromRGBO(0, 0, 0, 0.45),
                      offset: Offset(0, 8),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: <Widget>[
                      TonedSymbol(
                        levelSymbolFor(tier.level),
                        size: 38,
                        isDark: true,
                      ),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              strings
                                  .text(
                                    'level.toastHead',
                                    params: <String, String>{
                                      'n': '${head.level}',
                                    },
                                  )
                                  .toUpperCase(),
                              style: FactTypography.emphasis.copyWith(
                                fontSize: 12,
                                letterSpacing: 1,
                                color: LevelUpToast.gold,
                              ),
                            ),
                            Text(
                              '$levelName$coins',
                              style: FactTypography.heading.copyWith(
                                fontSize: 16,
                                color: const Color(0xFFF5F0E8),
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
