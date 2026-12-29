/// Der Reiter „Entdecken“ (E20), hinter dem Schalter `discover`.
library;

import 'dart:async';

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/failed_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/live_content.dart';
import 'package:fact_app/features/discover_home/domain/news_rule.dart';
import 'package:fact_app/features/discover_home/domain/page_rules.dart';
import 'package:fact_app/features/discover_home/domain/stage_rules.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_entry_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_news_line.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_row.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Stadtname, Bühne, Zeile für Neues und die Reihen. Neu gemischt wird nach
/// einer Pause, an einem neuen Tag oder durch Ziehen von oben.
class DiscoverPage extends ConsumerStatefulWidget {
  /// Erzeugt die Seite.
  const DiscoverPage({
    required this.citySlug,
    required this.cityName,
    required this.onOpenCities,
    required this.onOpen,
    required this.pictureOf,
    required this.hasGames,
    required this.onRetry,
    this.blockedNews = const <NewsKind>{},
    this.overviewRequests = 0,
    super.key,
  });

  /// Die aktuelle Stadt, `null` ohne.
  final String? citySlug;

  /// Ihr Name in der Sprache der App, `null` ohne.
  final String? cityName;

  /// Öffnet die Stadtwahl.
  final VoidCallback onOpenCities;

  /// Öffnet das Ziel einer Karte.
  final ValueChanged<DiscoverTarget> onOpen;

  /// Die mitgelieferten Bilder.
  final DiscoverPictureOf pictureOf;

  /// Ob „Spielen“ an ist.
  final bool hasGames;

  /// Lädt nach, was an der Verbindung scheiterte.
  final VoidCallback onRetry;

  /// Anlässe, die in diesem Stand der App nicht erscheinen dürfen.
  final Set<NewsKind> blockedNews;

  /// Steigt, wenn der Reiter erneut angetippt wird: dann nach oben.
  final int overviewRequests;

  /// Kennung des Stadtnamens, für Tests.
  static const Key cityKey = Key('discover-city');

  /// Kennung der Zeile „kein Netz“, für Tests.
  static const Key missingKey = Key('discover-missing');

  /// „Nochmal versuchen“, für Tests.
  static const Key retryKey = Key('discover-missing-retry');

  /// Kennung der Tür am Ende, für Tests.
  static const Key doorKey = Key('discover-door');

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  final ScrollController _scroll = ScrollController();
  late final AppLifecycleListener _lifecycle;

  /// Der zuletzt gezeigte Inhalt. Eine andere Stadt ist ein neuer Schlüssel
  /// und kurz leer; so lange bleibt er stehen.
  ({String languageCode, DiscoverContent content})? _last;

  /// Ob der Reiter gerade zu sehen ist, `null` vor dem ersten Bild.
  bool? _isShown;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onShow: () => _report(isShown: true),
      onHide: () => _report(isShown: false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ein verdeckter Reiter hält seine Ticker an.
    final bool isShown = TickerMode.valuesOf(context).enabled;
    final bool? before = _isShown;
    _isShown = isShown;
    // Den ersten Besuch zählt der Provider selbst.
    if (before != null && before != isShown) {
      // Während des Bauens darf sich kein Provider ändern.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tell(isShown: isShown);
        }
      });
    }
  }

  @override
  void didUpdateWidget(DiscoverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.overviewRequests != oldWidget.overviewRequests &&
        _scroll.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(0);
      } else {
        unawaited(
          _scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Die App geht in den Hintergrund oder kommt zurück. Zählt nur, solange
  /// der Reiter vorn ist.
  void _report({required bool isShown}) {
    if (mounted && (_isShown ?? false)) {
      _tell(isShown: isShown);
    }
  }

  void _tell({required bool isShown}) {
    final DiscoverMixNotifier mix = ref.read(discoverMixProvider.notifier);
    if (isShown) {
      mix.visit();
    } else {
      mix.leave();
    }
  }

  void _reshuffle() => ref.read(discoverMixProvider.notifier).reshuffle();

  @override
  Widget build(BuildContext context) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final int mix = ref.watch(discoverMixProvider);
    final ({String? citySlug, String languageCode}) key = (
      citySlug: widget.citySlug,
      languageCode: ref.watch(appLanguageProvider).code,
    );
    final AsyncValue<DiscoverContent> content = ref.watch(
      discoverContentProvider(key),
    );
    if (content.value case final DiscoverContent value) {
      _last = (languageCode: key.languageCode, content: value);
    }
    final DiscoverContent? shown =
        content.value ??
        (content.isLoading && _last?.languageCode == key.languageCode
            ? _last?.content
            : null);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Builder(
          builder: (BuildContext context) => RefreshIndicator(
            onRefresh: () async => _reshuffle(),
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 16,
              ),
              children: <Widget>[
                _header(strings),
                if (shown != null)
                  ..._sections(strings, shown, mix)
                else if (content.hasError) ...<Widget>[
                  _note(strings.text('discover.failed')),
                  Center(
                    child: TextButton(
                      onPressed: () =>
                          ref.invalidate(discoverContentProvider(key)),
                      child: Text(strings.text('discover.retry')),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppStrings strings) {
    final FactColors colors = context.factColors;
    final String name = widget.cityName ?? strings.text('discover.city.choose');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          container: true,
          button: true,
          excludeSemantics: true,
          label: widget.cityName == null
              ? name
              : strings.text(
                  'discover.city.aria',
                  params: <String, String>{'city': name},
                ),
          onTap: widget.onOpenCities,
          // Für Vorleser, die nicht von oben ziehen können.
          customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
            CustomSemanticsAction(label: strings.text('discover.shuffle')):
                _reshuffle,
          },
          child: TapArea(
            key: DiscoverPage.cityKey,
            behavior: HitTestBehavior.opaque,
            onTap: widget.onOpenCities,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: WholeWordText(
                      name,
                      style: FactTypography.displayTitle.copyWith(
                        fontSize: 28,
                        color: colors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more, color: colors.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _sections(AppStrings strings, DiscoverContent loaded, int mix) {
    final DiscoverLive live = ref.watch(
      discoverLiveProvider(ref.watch(appLanguageProvider).code),
    );
    final DiscoverContent content = withLiveContent(loaded, live, mix: mix);
    final List<DiscoverRowKind> rows = visibleRows(
      content,
      hasGames: widget.hasGames,
    );
    if (content.isEmpty) {
      return <Widget>[_note(strings.text('discover.empty'))];
    }
    final List<StageCard> stage = composeStage(content.stage, mix: mix);
    final NewsItem? news = pickNews(content.news, blocked: widget.blockedNews);
    return <Widget>[
      // Ganz oben, damit man sie ohne Rollen sieht.
      if (live.missing case final DiscoverMissing missing)
        _missing(strings, missing, isRetrying: live.isRetrying),
      if (stage.isNotEmpty)
        DiscoverStage(
          // Nach dem Mischen beginnt die Bühne wieder vorn.
          key: ValueKey<int>(mix),
          cards: stage,
          pictureOf: widget.pictureOf,
          onOpen: widget.onOpen,
        ),
      if (news != null) DiscoverNewsLine(item: news, onOpen: widget.onOpen),
      for (final DiscoverRowKind kind in rows)
        DiscoverRow(
          key: DiscoverRow.rowKey(kind),
          kind: kind,
          items: content.itemsOf(kind),
          pictureOf: widget.pictureOf,
          onOpen: widget.onOpen,
        ),
      // Die Tür in den Feed der Geschichten und Rätsel (E21).
      Padding(
        padding: const EdgeInsets.only(top: 22),
        child: DiscoverEntryRow(
          key: DiscoverPage.doorKey,
          title: strings.text('discover.door.title'),
          meta: strings.text('discover.door.body'),
          onTap: () => widget.onOpen(const DailyTarget()),
        ),
      ),
    ];
  }

  /// Ruhig wie auf der Karte: was fehlt, woran es liegt, und ein Knopf.
  Widget _missing(
    AppStrings strings,
    DiscoverMissing missing, {
    required bool isRetrying,
  }) => Column(
    key: DiscoverPage.missingKey,
    children: <Widget>[
      _note(
        ref.watch(
          failedTextProvider(switch (missing) {
            DiscoverMissing.cities => 'map.cities.failed',
            DiscoverMissing.stories => 'map.stories.failed',
          }),
        ),
      ),
      TextButton(
        key: DiscoverPage.retryKey,
        onPressed: isRetrying ? null : widget.onRetry,
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        child: Text(
          strings.text(isRetrying ? 'rally.ui.loading' : 'rally.ui.retry'),
          textAlign: TextAlign.center,
        ),
      ),
    ],
  );

  Widget _note(String text) => Padding(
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
}
