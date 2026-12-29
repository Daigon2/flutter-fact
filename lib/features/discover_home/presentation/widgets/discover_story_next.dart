import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_detail_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// „Weiter“ unter einer Geschichte, die aus „Entdecken“ kommt (E20). Die Akte
/// gehört `facts`, `lib/app/` setzt das hier hinein.
class DiscoverStoryNext extends ConsumerWidget {
  /// Erzeugt den Abschnitt.
  const DiscoverStoryNext({
    required this.factId,
    required this.hasGames,
    required this.onOpen,
    super.key,
  });

  /// Die offene Geschichte, sie wird nicht vorgeschlagen.
  final int factId;

  /// Ob „Spielen“ an ist.
  final bool hasGames;

  /// Öffnet ein Ziel.
  final ValueChanged<DiscoverTarget> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DiscoverNextSection(
    key: const Key('discover-section-next'),
    candidates:
        ref
            .watch(
              discoverStoryNextProvider(ref.watch(appLanguageProvider).code),
            )
            .value ??
        const <DiscoverItem>[],
    self: StoryTarget(factId),
    hasGames: hasGames,
    onOpen: onOpen,
  );
}
