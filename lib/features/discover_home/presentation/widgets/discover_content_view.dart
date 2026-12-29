/// Der Inhalt von „Entdecken“ ohne eigenes Gerüst (P173, S1).
library;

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
/// einer Pause, an einem neuen Tag oder von Hand.
///
/// Das Gerüst bringt mit, wer den Inhalt einbaut: den Rollbalken, die Antwort
/// auf die Frage, ob er gerade zu sehen ist, und was beim Ziehen passiert.
class DiscoverContentView extends ConsumerStatefulWidget {
  /// Erzeugt den Inhalt.
  const DiscoverContentView({
    required this.scrollController,
    required this.isShown,
    required this.citySlug,
    required this.cityName,
    required this.onOpenCities,
    required this.onOpen,
    required this.pictureOf,
    required this.hasGames,
    required this.onRetry,
    this.blockedNews = const <NewsKind>{},
    super.key,
  });

  /// Rollt die Seite. Gehört dem Aufrufer.
  final ScrollController scrollController;

  /// Ob der Inhalt gerade zu sehen ist. Daran hängt das Neumischen.
  final bool isShown;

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

  /// Kennung des Stadtnamens, für Tests.
  static const Key cityKey = Key('discover-city');

  /// Kennung der Zeile „kein Netz“, für Tests.
  static const Key missingKey = Key('discover-missing');

  /// „Nochmal versuchen“, für Tests.
  static const Key retryKey = Key('discover-missing-retry');

  /// Kennung der Tür am Ende, für Tests.
  static const Key doorKey = Key('discover-door');

  @override
  ConsumerState<DiscoverContentView> createState() =>
      _DiscoverContentViewState();
}

class _DiscoverContentViewState extends ConsumerState<DiscoverContentView> {
  late final AppLifecycleListener _lifecycle;
  late final DiscoverMixNotifier _mix = ref.read(discoverMixProvider.notifier);

  /// Der zuletzt gezeigte Inhalt. Eine andere Stadt ist ein neuer Schlüssel
  /// und kurz leer; so lange bleibt er stehen.
  ({String languageCode, DiscoverContent content})? _last;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onShow: () => _report(isShown: true),
      onHide: () => _report(isShown: false),
    );
    _tellAfterFrame(isShown: widget.isShown);
  }

  @override
  void didUpdateWidget(DiscoverContentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isShown != widget.isShown) {
      _tellAfterFrame(isShown: widget.isShown);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tellAfterFrame(isShown: false);
    super.dispose();
  }

  /// Die App geht in den Hintergrund oder kommt zurück. Zählt nur, solange
  /// der Inhalt zu sehen ist.
  void _report({required bool isShown}) {
    if (mounted && widget.isShown) {
      _tell(isShown: isShown);
    }
  }

  /// Während des Bauens darf sich kein Provider ändern.
  void _tellAfterFrame({required bool isShown}) {
    final DiscoverMixNotifier mix = _mix;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isShown && mounted) {
        mix.enter(this);
      } else if (!isShown) {
        mix.exit(this);
      }
    });
  }

  void _tell({required bool isShown}) =>
      isShown ? _mix.enter(this) : _mix.exit(this);

  void _reshuffle() => _mix.reshuffle();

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
    return ListView(
      controller: widget.scrollController,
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
              onPressed: () => ref.invalidate(discoverContentProvider(key)),
              child: Text(strings.text('discover.retry')),
            ),
          ),
        ],
      ],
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
            key: DiscoverContentView.cityKey,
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
          key: DiscoverContentView.doorKey,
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
    key: DiscoverContentView.missingKey,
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
        key: DiscoverContentView.retryKey,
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
