import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die schmale Zeile für Neues, antippbar, wenn der Anlass ein Ziel hat.
class DiscoverNewsLine extends ConsumerWidget {
  /// Erzeugt die Zeile.
  const DiscoverNewsLine({required this.item, required this.onOpen, super.key});

  /// Öffnet das Ziel.
  final ValueChanged<DiscoverTarget> onOpen;

  /// Der eine Anlass.
  final NewsItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final String kicker = switch (item.kind) {
      NewsKind.rallyInvite => strings.text('discover.news.rallyInvite'),
      NewsKind.yesterday => strings.text('discover.news.yesterday'),
      NewsKind.newContent => strings.text('discover.news.newContent'),
      NewsKind.thenAndNow => strings.text('discover.news.thenAndNow'),
      NewsKind.medal => strings.text('discover.news.medal'),
    };
    final Widget box = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          WholeWordText(
            kicker.toUpperCase(),
            style: FactTypography.mono.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 11,
              letterSpacing: 0.9,
              color: colors.goldText,
            ),
          ),
          const SizedBox(height: 2),
          ClampedText(
            item.title,
            maxLines: 2,
            style: FactTypography.heading.copyWith(
              fontSize: 15,
              color: colors.ink,
            ),
          ),
        ],
      ),
    );
    final VoidCallback? onTap = switch (item.target) {
      final DiscoverTarget target => () => onOpen(target),
      null => null,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: onTap == null
          ? MergeSemantics(child: box)
          : MergeSemantics(
              child: Semantics(
                button: true,
                child: TapArea(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: box,
                ),
              ),
            ),
    );
  }
}
