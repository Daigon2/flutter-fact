import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/page_back_header.dart';
import 'package:fact_app/core/widgets/picture_over_gradient.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/live_content.dart';
import 'package:fact_app/features/discover_home/domain/next_rule.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_entry_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Rahmen einer Detailseite: Kopf mit Zurück, darunter Laden, Fehler mit
/// „Nochmal“, „gibt es nicht mehr“ oder der Inhalt.
class DiscoverDetailFrame<T extends Object> extends ConsumerWidget {
  /// Erzeugt den Rahmen.
  const DiscoverDetailFrame({
    required this.kindLabel,
    required this.detail,
    required this.onRetry,
    required this.onClose,
    required this.sections,
    super.key,
  });

  /// Die Art der Seite, im Kopf.
  final String kindLabel;

  /// Was geladen wird, `null` darin heißt „gibt es nicht“.
  final AsyncValue<T?> detail;

  /// „Nochmal“.
  final VoidCallback onRetry;

  /// Zurück.
  final VoidCallback onClose;

  /// Die Abschnitte zum Inhalt.
  final List<Widget> Function(T value) sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PageBackHeader(
              title: kindLabel,
              backLabel: strings.text('common.back'),
              onClose: onClose,
            ),
            Expanded(
              child: Builder(
                builder: (BuildContext context) => ListView(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom + 16,
                  ),
                  children: _body(context, strings),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, AppStrings strings) {
    Widget note(String text) => Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: FactTypography.bodyText.copyWith(
          fontSize: 15,
          color: context.factColors.ink,
        ),
      ),
    );
    if (detail.hasValue) {
      final T? value = detail.value;
      return value == null
          ? <Widget>[note(strings.text('discover.detail.gone'))]
          : sections(value);
    }
    if (detail.hasError) {
      return <Widget>[
        note(strings.text('discover.failed')),
        Center(
          child: TextButton(
            onPressed: onRetry,
            child: Text(strings.text('discover.retry')),
          ),
        ),
      ];
    }
    return <Widget>[
      Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(
            semanticsLabel: strings.text('onboarding.loading'),
          ),
        ),
      ),
    ];
  }
}

/// Großes Bild mit Nachweis, darunter Titel und Leitfrage.
class DiscoverHero extends StatelessWidget {
  /// Erzeugt den Kopf.
  const DiscoverHero({
    required this.title,
    required this.question,
    required this.pictureId,
    required this.pictureOf,
    super.key,
  });

  /// Der Titel.
  final String title;

  /// Die Leitfrage.
  final String question;

  /// Die Bildkennung, `null` ohne.
  final String? pictureId;

  /// Die mitgelieferten Bilder.
  final DiscoverPictureOf pictureOf;

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final DiscoverPicture? picture = switch (pictureId) {
      final String id => pictureOf(id),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: (MediaQuery.sizeOf(context).height * 0.3).clamp(180, 280),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              PictureOverGradient(
                start: const Color(0xFF3B2A1E),
                end: const Color(0xFF8A6A4A),
                asset: picture?.asset,
              ),
              if (picture != null)
                Align(alignment: Alignment.topRight, child: picture.credit),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                header: true,
                child: WholeWordText(
                  title,
                  style: FactTypography.displayTitle.copyWith(
                    fontSize: 28,
                    height: 1.1,
                    color: colors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              WholeWordText(
                question,
                style: FactTypography.bodyText.copyWith(
                  fontSize: 16,
                  color: colors.ink2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// „Weiter“ am Ende einer Detailseite, leer ohne Einträge.
class DiscoverNextSection extends ConsumerWidget {
  /// Erzeugt den Abschnitt.
  const DiscoverNextSection({
    required this.candidates,
    required this.self,
    required this.hasGames,
    required this.onOpen,
    super.key,
  });

  /// Woraus gewählt wird.
  final List<DiscoverItem> candidates;

  /// Die Seite selbst.
  final DiscoverTarget self;

  /// Ob „Spielen“ an ist.
  final bool hasGames;

  /// Öffnet ein Ziel.
  final ValueChanged<DiscoverTarget> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final List<DiscoverItem> next = pickNext(
      withLiveNext(
        candidates,
        ref.watch(discoverLiveProvider(ref.watch(appLanguageProvider).code)),
        mix: ref.watch(discoverMixProvider),
        self: self,
      ),
      self: self,
      hasGames: hasGames,
    );
    if (next.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DiscoverHeading(strings.text('discover.next')),
        for (final DiscoverItem item in next)
          DiscoverEntryRow(
            key: Key('discover-entry-${item.id}'),
            kicker: discoverTargetLabel(strings, item.target!),
            title: item.title,
            meta: discoverMeta(
              strings,
              minutes: item.minutes,
              storyCount: item.storyCount,
            ),
            onTap: () => onOpen(item.target!),
          ),
      ],
    );
  }
}

/// Die Art eines Ziels in Worten.
String discoverTargetLabel(AppStrings strings, DiscoverTarget target) =>
    switch (target) {
      TourTarget() => strings.text('discover.kind.tour'),
      ThemeTarget() => strings.text('discover.kind.theme'),
      DistrictTarget() => strings.text('discover.kind.district'),
      StoryTarget() => strings.text('discover.kind.story'),
      CityTarget() => strings.text('discover.kind.city'),
      DailyTarget() => strings.text('daily.kicker'),
      PlayTarget() => strings.text('tab.challenge'),
      BookTarget() => strings.text('tab.facts'),
    };
