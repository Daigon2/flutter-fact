/// Die Seite eines Themas oder Viertels (P168).
library;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_detail_frame.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_entry_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bild, Titel, Leitfrage, Touren, Geschichten, „Weiter“. Leere Abschnitte
/// erscheinen nicht.
class DiscoverTopicPage extends ConsumerWidget {
  /// Erzeugt die Seite, mit [isDistrict] für ein Viertel.
  const DiscoverTopicPage({
    required this.id,
    required this.isDistrict,
    required this.onClose,
    required this.onOpen,
    required this.pictureOf,
    required this.hasGames,
    super.key,
  });

  /// Die Kennung.
  final String id;

  /// Viertel statt Thema.
  final bool isDistrict;

  /// Zurück.
  final VoidCallback onClose;

  /// Öffnet ein Ziel.
  final ValueChanged<DiscoverTarget> onOpen;

  /// Die mitgelieferten Bilder.
  final DiscoverPictureOf pictureOf;

  /// Ob „Spielen“ an ist.
  final bool hasGames;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final DiscoverDetailKey key = (
      id: id,
      languageCode: ref.watch(appLanguageProvider).code,
    );
    final provider = isDistrict
        ? discoverDistrictProvider(key)
        : discoverTopicProvider(key);
    return DiscoverDetailFrame<TopicDetail>(
      kindLabel: strings.text(
        isDistrict ? 'discover.kind.district' : 'discover.kind.theme',
      ),
      detail: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      onClose: onClose,
      sections: (TopicDetail topic) => <Widget>[
        DiscoverHero(
          key: const Key('discover-hero'),
          title: topic.title,
          question: topic.question,
          pictureId: topic.pictureId,
          pictureOf: pictureOf,
        ),
        if (topic.tours.isNotEmpty)
          _section(
            strings,
            const Key('discover-section-tours'),
            isDistrict ? 'discover.district.tours' : 'discover.topic.tours',
            topic.tours,
          ),
        if (topic.stories.isNotEmpty)
          _section(
            strings,
            const Key('discover-section-stories'),
            'discover.topic.stories',
            topic.stories,
          ),
        DiscoverNextSection(
          key: const Key('discover-section-next'),
          candidates: topic.next,
          self: isDistrict ? DistrictTarget(topic.id) : ThemeTarget(topic.id),
          hasGames: hasGames,
          onOpen: onOpen,
        ),
      ],
    );
  }

  Widget _section(
    AppStrings strings,
    Key key,
    String headingKey,
    List<DiscoverItem> items,
  ) => Column(
    key: key,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      DiscoverHeading(strings.text(headingKey)),
      for (final DiscoverItem item in items)
        DiscoverEntryRow(
          title: item.title,
          meta: discoverMeta(
            strings,
            minutes: item.minutes,
            storyCount: item.storyCount,
          ),
          onTap: switch (item.target) {
            final DiscoverTarget target => () => onOpen(target),
            null => null,
          },
        ),
    ],
  );
}
