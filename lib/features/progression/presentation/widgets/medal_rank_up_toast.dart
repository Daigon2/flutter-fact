import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/medal_rank_up.dart';
import 'package:fact_app/features/progression/presentation/medal_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Hinweis beim Aufstieg (P62), `app.jsx:1919-1934`: oben mittig, dunkel,
/// Rand und Kopfzeile in der Farbe der Stufe, 4,2 Sekunden, ohne Berührung.
///
/// Die App-Shell legt ihn über jeden Reiter. Er hält [medalRankUpProvider]
/// wach, sonst prüfte niemand, solange weder Profil noch Reisebuch offen
/// ist. Kommen mehrere Aufstiege auf einmal, zeigt er sie nacheinander; die
/// PWA zeigte nur den letzten (E-162).
class MedalRankUpToast extends ConsumerStatefulWidget {
  /// Erzeugt den Hinweis.
  const MedalRankUpToast({super.key});

  /// `setTimeout(() => setMedalToast(null), 4200)`, `app.jsx:293`.
  static const Duration visibleFor = Duration(milliseconds: 4200);

  /// `top: 80`, `app.jsx:1921`.
  static const double topOffset = 80;

  /// `background: 'rgba(20,16,12,0.96)'`, `app.jsx:1923`.
  static const Color background = Color.fromRGBO(20, 16, 12, 0.96);

  /// `color: '#F5F0E8'`, `app.jsx:1931`.
  static const Color textColor = Color(0xFFF5F0E8);

  @override
  ConsumerState<MedalRankUpToast> createState() => _MedalRankUpToastState();
}

class _MedalRankUpToastState extends ConsumerState<MedalRankUpToast> {
  Timer? _timer;
  MedalRankUp? _shown;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(MedalRankUp? head) {
    if (head == _shown && _timer != null) {
      return;
    }
    _timer?.cancel();
    _timer = null;
    _shown = head;
    if (head == null) {
      return;
    }
    _timer = Timer(MedalRankUpToast.visibleFor, () {
      _timer = null;
      if (mounted) {
        ref.read(medalRankUpProvider.notifier).dismiss();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<MedalRankUp> queue = ref.watch(medalRankUpProvider);
    final MedalRankUp? head = queue.isEmpty ? null : queue.first;
    _schedule(head);
    if (head == null) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final Color tierColor = MedalLook.color(head.tier);
    final (String glyph, String name) = _describe(strings, head);
    final double top = math.max(
      MedalRankUpToast.topOffset,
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
                  color: MedalRankUpToast.background,
                  borderRadius: const BorderRadius.all(Radius.circular(16)),
                  border: Border.all(color: tierColor, width: 2),
                  boxShadow: const <BoxShadow>[
                    // `0 8px 28px rgba(0,0,0,0.45)`, `app.jsx:1924`.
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
                      ExcludeSemantics(
                        child: Text(
                          glyph,
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(fontSize: 28),
                        ),
                      ),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              strings
                                  .text(
                                    'medal.toast',
                                    params: <String, String>{
                                      'tier': MedalLook.tierNameOf(
                                        strings,
                                        head.tier,
                                      ),
                                    },
                                  )
                                  .toUpperCase(),
                              style: FactTypography.emphasis.copyWith(
                                fontSize: 12,
                                letterSpacing: 1,
                                color: tierColor,
                              ),
                            ),
                            Text(
                              name,
                              style: FactTypography.heading.copyWith(
                                fontSize: 16,
                                color: MedalRankUpToast.textColor,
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

  /// Symbol und Name, `app.jsx:286-291`.
  (String, String) _describe(AppStrings strings, MedalRankUp rankUp) {
    final String? account = ref.read(progressionAccountProvider);
    final MedalBoard? board = account == null
        ? null
        : ref.read(myMedalsProvider(account)).value;
    switch (rankUp.kind) {
      case MedalRankUpKind.medal:
        final String title =
            board?.medals
                .where((MedalProgress m) => m.key == rankUp.key)
                .firstOrNull
                ?.title ??
            rankUp.key;
        return (
          MedalLook.glyphOf(rankUp.key),
          MedalLook.nameOf(strings, rankUp.key, title),
        );
      case MedalRankUpKind.city:
        final String city =
            board?.cities
                .where((CityMedalProgress c) => c.slug == rankUp.key)
                .firstOrNull
                ?.nameIn(strings.language.code) ??
            rankUp.key;
        return (MedalLook.cityGlyph, MedalLook.cityExpert(strings, city));
    }
  }
}
