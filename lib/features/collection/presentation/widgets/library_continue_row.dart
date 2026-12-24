/// „Weiterlesen“ über dem Regal, `lastFact` in
/// `02_Frontend/app/screen-wallet.jsx` (P123, E-80).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/collection/presentation/library_reader_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Zeile mit dem Titel der zuletzt offenen Seite.
class LibraryContinueRow extends ConsumerWidget {
  /// Erzeugt die Zeile für [title].
  const LibraryContinueRow({
    required this.title,
    required this.onTap,
    super.key,
  });

  /// Der Titel der Geschichte.
  final String title;

  /// Schlägt sie auf.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: colors.border),
        ),
        child: MergeSemantics(
          child: Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: <Widget>[
                    const Positioned(
                      left: 0,
                      top: 12,
                      bottom: 12,
                      width: 4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: libraryReaderBrand,
                          borderRadius: BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                      child: Row(
                        spacing: 10,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  strings.text('wallet.continue').toUpperCase(),
                                  style: FactTypography.mono.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 11,
                                    letterSpacing: 1.2,
                                    color: dark
                                        ? const Color(0xFFFF8A65)
                                        : libraryReaderBrandDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FactTypography.heading.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    height: 1.2,
                                    color: colors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ExcludeSemantics(
                            child: Text(
                              '›',
                              style: TextStyle(
                                fontSize: 20,
                                color: colors.ink2,
                              ),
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
    );
  }
}
